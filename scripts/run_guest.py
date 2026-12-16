"""Run one native reference or one Rinux guest test in an isolated workspace."""
import argparse
import hashlib
import os
import pty
import re
import selectors
import shutil
import subprocess as sp
import sys
import tempfile
import time
from pathlib import Path

from check_results import (ANSI, BOOT_RECORDS, EXPECTED, SHELL_RECORDS,
                           STORAGE_SIZES, manifest, validate)

ROOT = Path(os.environ.get("RINUX_HOME", Path(__file__).resolve().parents[1])).resolve()
KERNEL = ROOT / "build/kernel.elf"
BUSYBOX = Path(os.environ.get("RINUX_BUSYBOX", "/bin/busybox"))
OVMF = Path(os.environ.get("RINUX_OVMF_DIR", "/usr/share/OVMF"))
CODE = OVMF / "OVMF_CODE_4M.fd"
VARS = OVMF / "OVMF_VARS_4M.fd"
QEMU = "qemu-system-x86_64"
HTTP_SUITES = ("net-http", "net-http-stdlib")
STORAGE_CASES = ("storage-write", "storage-read")


class Blocked(Exception):
    """The machine does not have a required tool or image."""


def require_tools(*tools):
    missing = [name for name in tools if not shutil.which(name)]
    if missing:
        raise Blocked("missing tools: " + ", ".join(missing))


def sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as artifact:
        for chunk in iter(lambda: artifact.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def fingerprint(path, report):
    with (report / "SHA256SUMS").open("a", encoding="ascii") as output:
        print(f"{sha256(path)}  {path.name}", file=output)


def build_probe(target, *sources):
    require_tools("gcc")
    sp.run(["gcc", "-static", "-O2", "-Wall", "-Wextra", "-Werror",
            "-o", target, *sources], check=True)


def reference(work, report, threads=False):
    if threads:
        probe = work / "threads"
        reference_suite = "threads-reference"
        build_probe(probe, "-pthread", ROOT / "tests/kernel/threads/probe.c")
    else:
        probe = work / "conformance"
        reference_suite = "reference"
        build_probe(probe, ROOT / "tests/conformance/syscalls.c",
                    ROOT / "tests/conformance/abi.c")
    fingerprint(probe, report)
    log = report / "linux.log"
    with log.open("wb") as stream:
        result = sp.run([probe], stdout=stream, stderr=sp.STDOUT, timeout=30)
    text = log.read_text(encoding="utf-8")
    print(text, end="", flush=True)
    result.check_returncode()
    validate(text, reference_suite)
    if threads:
        print("PASS: Linux threads reference (3 cases)", flush=True)
    else:
        print(f"PASS: Linux reference ({len(manifest())} cases)", flush=True)
    return probe


def acceleration():
    mode = os.environ.get("RINUX_ACCEL", "auto")
    kvm = os.access("/dev/kvm", os.R_OK | os.W_OK)
    if mode == "auto":
        mode = "kvm" if kvm else "tcg"
    if mode == "kvm" and not kvm:
        raise Blocked("KVM requested but /dev/kvm is inaccessible")
    if mode not in ("kvm", "tcg"):
        raise ValueError("RINUX_ACCEL must be auto, kvm or tcg")
    return mode


def requirements(suite):
    require_tools(QEMU)
    for path in (CODE, VARS):
        if not path.is_file():
            raise Blocked(f"missing {path}")
    if suite in BOOT_RECORDS:
        if not (ROOT / "build/rinux.iso").is_file():
            raise Blocked("missing build/rinux.iso; run make image first")
        return
    if not KERNEL.is_file():
        raise Blocked("missing build/kernel.elf; run make build first")
    require_tools("cpio", "gzip", "xorriso", "file")
    if os.environ.get("RINUX_GRUB_DIR"):
        require_tools("grub-mkimage", "mformat", "mmd", "mcopy")
    else:
        require_tools("grub-mkrescue")
    if not BUSYBOX.is_file():
        raise Blocked(f"missing {BUSYBOX}")
    if not re.search(r"static(ally linked|-pie linked)", sp.check_output(
            ["file", "-Lb", BUSYBOX], text=True, env={**os.environ, "LC_ALL": "C"})):
        raise Blocked("the guest requires a static BusyBox")
    if suite in HTTP_SUITES:
        require_tools("curl")
    if suite in (*HTTP_SUITES, "dynamic-glibc"):
        require_tools("ldd")


def dynamic_binary(root, source, destination):
    # Only use known system executables. Do not copy the host's ld.so.cache.
    if not Path(source).is_file():
        raise Blocked(f"missing system binary {source}")
    target = root / destination
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, target)
    deps = sp.check_output(["ldd", source], text=True, env={"PATH": "/usr/bin:/bin", "LC_ALL": "C"})
    if "not found" in deps or "libc.so.6" not in deps:
        raise Blocked(f"missing glibc dependencies for {source}")
    for lib in re.findall(r"(/\S+) \(0x[0-9a-f]+\)", deps):
        target = root / lib.lstrip("/")
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(lib, target)


def storage_fixtures(root, suite):
    """Prepare separate write inputs and read oracles, never from the disk under test."""
    samples = root / "samples"
    samples.mkdir()
    for size in STORAGE_SIZES[:-1]:
        data = hashlib.shake_256(f"rinux-ext2-{size}".encode("ascii")).digest(size)
        (samples / str(size)).write_bytes(data)

    # Offset 49152 starts the first indirect block with a 4 KiB block size.
    data = hashlib.shake_256(b"rinux-ext2-multipart").digest(STORAGE_SIZES[-1])
    # A nonzero source makes both the in-block tail and the later hole observable.
    resize_size, resize_cut = 65553, 49149
    source = b"\xa7" * resize_size
    patch = b"Rinux-ext2"
    if suite == "storage-write":
        (root / "prefix").write_bytes(data[:4093])
        (root / "middle").write_bytes(data[4093:49149])
        (root / "tail").write_bytes(data[49149:])
        (root / "patch").write_bytes(patch)
        (root / "resize-source").write_bytes(source)
    else:
        expected = data[:49149] + patch + data[49149 + len(patch):]
        (root / "expected-multipart").write_bytes(expected)
        (root / "expected-resize").write_bytes(source[:resize_cut] + bytes(resize_size - resize_cut))


def prepare(suite, work, report, probe):
    root = work / "root"
    for folder in ("bin", "dev", "proc", "sys", "tmp", "etc"):
        (root / folder).mkdir(parents=True)
    shutil.copy2(BUSYBOX, root / "bin/busybox")
    for applet in ("sh", "mount", "sleep", "cat", "readlink", "timeout", "ip", "ifconfig", "grep"):
        (root / "bin" / applet).symlink_to("busybox")
    shutil.copy2(ROOT / "tests/kernel/driver-init", root / "init")
    shutil.copy2(ROOT / "tests/kernel" / suite / "init", root / "test-case")
    (root / "init").chmod(0o755)
    if probe:
        shutil.copy2(probe, root / probe.name)
    if suite in STORAGE_CASES:
        (root / "mnt").mkdir()
        storage_fixtures(root, suite)
        for applet in ("chmod", "cmp", "dd", "ls", "mkdir", "mv", "stat", "sync", "truncate", "umount"):
            (root / "bin" / applet).symlink_to("busybox")
    if suite == "ifconfig-addr":
        target = root / "ifconfig-probe"
        build_probe(target, ROOT / "tests/kernel/ifconfig-addr/probe.c")
        fingerprint(target, report)
    if suite in ("local-ipv4", "connected-route"):
        shutil.copy2(ROOT / "tests/kernel/local-ipv4/setup", root / "local-ipv4-setup")
    if suite == "local-ipv4":
        target = root / "local-ipv4-probe"
        build_probe(target, ROOT / "tests/kernel/local-ipv4/probe.c")
        fingerprint(target, report)
    if suite == "net-http":
        shutil.copy2(ROOT / "tests/kernel/net-http/probe.py", root / "http-probe.py")
    if suite == "net-http-stdlib":
        (root / "srv").mkdir()
    if suite == "dynamic-glibc":
        shutil.copy2(ROOT / "tests/kernel/dynamic-glibc/workload.py", root / "git-workload.py")
        for source, target in [("/bin/true", "bin/true"), ("/bin/echo", "bin/echo-dyn"),
                               ("/bin/dash", "bin/dash"), ("/usr/bin/git", "usr/bin/git")]:
            dynamic_binary(root, source, target)
    if suite in (*HTTP_SUITES, "dynamic-glibc"):
        dynamic_binary(root, "/usr/bin/python3", "usr/bin/python3")
        stdlib = sp.check_output(["/usr/bin/python3", "-ISc",
                                 "import sysconfig; print(sysconfig.get_path('stdlib'))"], text=True).strip()
        shutil.copytree(stdlib, root / stdlib.lstrip("/"), symlinks=True,
                        ignore=shutil.ignore_patterns("__pycache__", "dist-packages", "site-packages", "test"))
    # Stage outside the guest tree, and normalize archive metadata.
    initrd = work / "initramfs.cpio.gz"
    image = work / "rinux.iso"
    sp.run(["bash", ROOT / "scripts/pack-initramfs.sh", root, initrd], check=True)
    with (report / "image.log").open("wb") as stream:
        sp.run(["bash", ROOT / "scripts/build-iso.sh", image], check=True, stdout=stream, stderr=sp.STDOUT,
               env={**os.environ, "RINUX_HOME": str(ROOT), "KERNEL": str(KERNEL), "INITRD": str(initrd)})
    for artifact in (KERNEL, initrd, image):
        fingerprint(artifact, report)
    return image


def check_http(port, report):
    for index in (1, 2):
        body = report / f"response-{index}.txt"
        status = sp.check_output([
            "curl", "-q", "--noproxy", "*", "--silent", "--show-error", "--max-time", "30",
            "--output", body, "--write-out", "%{http_code}", f"http://127.0.0.1:{port}/",
        ], text=True, timeout=32)
        if status != "200" or body.read_bytes() != b"HTTP_BODY_OK\n":
            raise ValueError(f"request {index}: unexpected HTTP status or body ({status})")
        print(f"HTTP {index}: 200 HTTP_BODY_OK", flush=True)


def qemu_command(work, image, mode, serial):
    variables = work / "vars.fd"
    shutil.copy2(VARS, variables)
    cpus = os.environ.get("BOOT_CPUS", "2" if mode == "kvm" else "1")
    memory = os.environ.get("BOOT_MEM", "2G")
    command = [QEMU, "-m", memory, "-smp", cpus, "-accel", mode,
               "-cpu", "host" if mode == "kvm" else "max", "-machine", "q35", "-vga", "std",
               "-display", "none", "-monitor", "none", "-boot", "d", "-no-reboot",
               "-cdrom", image, "-serial", serial,
               "-drive", f"if=pflash,format=raw,readonly=on,file={CODE}",
               "-drive", f"if=pflash,format=raw,file={variables}"]
    for directory in os.environ.get("RINUX_QEMU_DATA", "").split(os.pathsep):
        if directory:
            command += ["-L", directory]
    return command, cpus, memory


def stop(process):
    if process.poll() is None:
        process.terminate()
        try:
            process.wait(timeout=5)
        except sp.TimeoutExpired:
            process.kill()
            process.wait()


def probe_timeout(mode):
    default = "480" if mode == "tcg" else "150"
    return int(os.environ.get("RINUX_TIMEOUT", os.environ.get("BOOT_TIMEOUT", default)))


def shell_image(work, report):
    initrd = work / "initramfs.cpio.gz"
    image = work / "rinux.iso"
    env = {**os.environ, "RINUX_HOME": str(ROOT), "RINUX_INIT_MODE": "shell",
           "KERNEL": str(KERNEL), "INITRD": str(initrd), "RINUX_BOOT_LOGLEVEL": "warn"}
    with (report / "image.log").open("wb") as stream:
        for builder, artifact in [("build-initramfs.sh", initrd), ("build-iso.sh", image)]:
            sp.run(["bash", ROOT / "scripts" / builder, artifact], env=env, check=True,
                   stdout=stream, stderr=sp.STDOUT)
    for artifact in (KERNEL, initrd, image):
        fingerprint(artifact, report)
    return image


def shell_smoke(command, report, timeout):
    master, slave = pty.openpty()
    data = b""
    sent = False
    cursor_reports = 0
    process = None
    try:
        process = sp.Popen(command, stdin=slave, stdout=slave, stderr=slave)
        os.close(slave)
        slave = None
        deadline = time.monotonic() + timeout
        with selectors.DefaultSelector() as selector, (report / "serial.log").open("wb") as log:
            selector.register(master, selectors.EVENT_READ)
            while time.monotonic() < deadline:
                if not selector.select(timeout=0.25):
                    if process.poll() is not None:
                        raise ValueError(f"QEMU exited during shell test: {process.returncode}")
                    continue
                chunk = os.read(master, 8192)
                if not chunk:
                    raise ValueError("QEMU console closed during shell test")
                log.write(chunk)
                log.flush()
                data += chunk
                if len(data) > 1024 * 1024:
                    raise ValueError("QEMU shell wrote too much output")
                # BusyBox line editing may ask the terminal for its cursor position.
                requests = data.count(b"\x1b[6n")
                if requests > cursor_reports:
                    os.write(master, b"\x1b[1;1R" * (requests - cursor_reports))
                    cursor_reports = requests
                text = ANSI.sub("", data.decode("utf-8", errors="replace"))
                text = re.sub(r"\r+\n", "\n", text)
                if "Uncaught panic" in text or "Kernel panic" in text:
                    raise ValueError("guest kernel panic during shell test")
                lines = text.split("\n")[:-1]
                if not sent and "RINUX_SHELL_READY" in lines and text.endswith("rinux# "):
                    # None of the expected result lines is present in the input.
                    os.write(master, b"cd /tmp && printf 'RINUX_%s=%s\\n' SHELL_CWD \"$PWD\"\n")
                    os.write(master, b"printf '%s\\n' test > /tmp/roundtrip && "
                              b"[ \"$(cat /tmp/roundtrip)\" = test ] && "
                              b"test -r /proc/version && printf 'RINUX_%s\\n' SHELL_IO_OK\n")
                    os.write(master, b"exit $?\n")
                    sent = True
                if sent and SHELL_RECORDS[-1] in lines:
                    validate(text, "shell-smoke")
                    # Exit QEMU the same way a person does at the terminal.
                    os.write(master, b"\x01x")
                    if process.wait(timeout=8) != 0:
                        raise ValueError(f"QEMU shell quit with exit {process.returncode}")
                    return
            raise ValueError("timeout waiting for a real shell prompt and clean exit")
    finally:
        if process is not None:
            stop(process)
        os.close(master)
        if slave is not None:
            os.close(slave)


def shell(suite, work, report, mode):
    if suite == "shell" and not sys.stdin.isatty():
        raise Blocked("make shell requires a terminal; use make shell-smoke for automation")
    command, cpus, memory = qemu_command(work, shell_image(work, report), mode, "mon:stdio")
    command += ["-nic", "none"]
    if suite == "shell":
        print(f"QEMU: shell, {mode}, cpus={cpus}, ram={memory}. Ctrl-A then X to stop.", flush=True)
        sp.run(command, check=True)
    else:
        timeout = probe_timeout(mode)
        print(f"QEMU: shell-smoke, {mode}, cpus={cpus}, ram={memory}, timeout={timeout}s", flush=True)
        shell_smoke(command, report, timeout)


def guest(suite, work, report, image, mode, disk=None):
    serial = report / "serial.log"
    serial.touch()
    command, cpus, memory = qemu_command(work, image, mode, f"file:{serial}")
    port = None
    if suite in ("netlink-newaddr", "ifconfig-addr", "local-ipv4", "connected-route", *HTTP_SUITES):
        network = "user,id=n0,restrict=on"
        if suite in HTTP_SUITES:
            port = int(os.environ.get("RINUX_HTTP_PORT", "18000"))
            if not 1024 <= port <= 65535:
                raise ValueError("RINUX_HTTP_PORT must be between 1024 and 65535")
            network += f",hostfwd=tcp:127.0.0.1:{port}-:8000"
        command += ["-netdev", network, "-device", "virtio-net-pci,netdev=n0,disable-legacy=on,romfile="]
    else:
        command += ["-nic", "none"]

    if disk is not None:
        readonly = "on" if suite == "storage-read" else "off"
        command += [
            "-drive", f"if=none,id=rinux-disk,format=raw,cache=writethrough,readonly={readonly},file={disk}",
            "-device", "virtio-blk-pci,drive=rinux-disk,disable-legacy=on,romfile=",
        ]

    timeout = probe_timeout(mode)
    deadline = time.monotonic() + timeout
    end = BOOT_RECORDS[suite][-1] if suite in BOOT_RECORDS else "RINUX_PROBE_EXIT="
    contacted = False
    print(f"QEMU: {suite}, {mode}, cpus={cpus}, ram={memory}, timeout={timeout}s", flush=True)
    with (report / "qemu.log").open("wb") as stream:
        process = sp.Popen(command, stdout=stream, stderr=sp.STDOUT)
        try:
            while time.monotonic() < deadline:
                data = ANSI.sub("", serial.read_bytes().decode("utf-8", errors="replace"))
                lines = data.replace("\r\n", "\n").split("\n")[:-1]
                if port and not contacted and "NET_SERVER_UP" in lines:
                    check_http(port, report)
                    contacted = True
                if "Uncaught panic" in data or "Kernel panic" in data:
                    raise ValueError("guest kernel panic; see serial.log")
                if any(line.startswith(end) for line in lines):
                    time.sleep(0.25)
                    break
                if process.poll() is not None:
                    raise ValueError(f"QEMU stopped before {end} (exit {process.returncode})")
                time.sleep(0.25)
            else:
                raise ValueError(f"timeout waiting for {end}")
        finally:
            stop(process)
    if port and not contacted:
        raise ValueError("guest ended without two HTTP checks")
    validate(serial.read_bytes().decode("utf-8", errors="replace"), suite)


def storage_smoke(work, report, mode):
    """Reuse only a newly created regular file in two isolated VMs."""
    disk = work / "disk.ext2"
    with disk.open("xb") as file:
        file.truncate(16 * 1024 * 1024)
    with (report / "mkfs.log").open("wb") as stream:
        # The pinned ext2 implementation accepts only 4096-byte blocks.
        sp.run([BUSYBOX, "mke2fs", "-F", "-b", "4096", "-L", "RINUX-TEST",
                disk], check=True, stdout=stream, stderr=sp.STDOUT)
    start = sha256(disk)
    (report / "DISK_SHA256SUMS").write_text(f"{start}  formatted\n", encoding="ascii")
    written = None
    for suite in STORAGE_CASES:
        scratch = work / suite
        output = report / suite
        scratch.mkdir()
        output.mkdir()
        image = prepare(suite, scratch, output, None)
        guest(suite, scratch, output, image, mode, disk=disk)
        result = sha256(disk)
        with (report / "DISK_SHA256SUMS").open("a", encoding="ascii") as stream:
            print(f"{result}  {suite}", file=stream)
        if suite == "storage-write" and result == start:
            raise ValueError("the guest did not persist changes to the disk image")
        if suite == "storage-read" and (written is None or result != written):
            raise ValueError("the read-only boot changed the disk image")
        written = result
        print(f"PASS: Rinux {suite} ({mode})", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    cases = [name for name in EXPECTED if name not in STORAGE_CASES]
    parser.add_argument("suite", choices=["reference", "conformance", "threads-reference", "shell", "shell-smoke",
                                          "storage-smoke", *cases, *BOOT_RECORDS])
    suite = parser.parse_args().suite
    try:
        (ROOT / "build").mkdir(exist_ok=True)
        reports = ROOT / "tests/artifacts"
        reports.mkdir(parents=True, exist_ok=True)
        report = Path(tempfile.mkdtemp(prefix=suite + ".", dir=reports))
        print(f"Artifacts: {report}", flush=True)
        with tempfile.TemporaryDirectory(prefix="run.", dir=ROOT / "build") as directory:
            work = Path(directory)
            probe = None
            if suite in ("reference", "conformance", "threads-reference", "threads"):
                probe = reference(work, report, threads=suite.startswith("threads"))
            if suite in ("reference", "threads-reference"):
                return 0
            mode = acceleration()
            requirements(suite)
            if suite == "storage-smoke":
                storage_smoke(work, report, mode)
                print(f"PASS: Rinux storage-smoke ({mode})")
                return 0
            if suite in ("shell", "shell-smoke"):
                shell(suite, work, report, mode)
                print(f"PASS: Rinux {suite} ({mode})")
                return 0
            if suite in BOOT_RECORDS:
                image = ROOT / "build/rinux.iso"
                fingerprint(image, report)
            else:
                image = prepare(suite, work, report, probe)
            guest(suite, work, report, image, mode)
            print(f"PASS: Rinux {suite} ({mode})")
            if suite in BOOT_RECORDS:
                print("RESULTADO: PASS")
    except Blocked as error:
        print(f"BLOCKED: {error}", file=sys.stderr)
        return 2
    except (OSError, sp.SubprocessError, ValueError) as error:
        print(f"FAIL: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
