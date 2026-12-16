"""Validate complete host probes and guest serial transcripts (stdlib only)."""
import argparse
import re
import sys
from pathlib import Path

CASES = Path(__file__).resolve().parents[1] / "tests/conformance/cases.txt"
ANSI = re.compile(r"\x1b\[[0-?]*[ -/]*[@-~]")
PROTOCOL = ("RINUX_PROBE_EXIT", "GUEST_", "CONFORMANCE_", "TEST", "RESULT", "REPRO_", "DYN_", "NET_", "DISK_", "THREADS_")
STORAGE_SIZES = (0, 1, 4095, 4096, 4097, 65553)
THREAD_RECORDS = (
    "THREADS_START", "THREADS_MUTEX_PASS", "THREADS_CONDITION_PASS", "THREADS_TIMEOUT_PASS", "THREADS_END",
)

# Only protocol records are compared: QEMU also logs firmware and kernel messages.
EXPECTED = {
    "threads": THREAD_RECORDS,
    "procfs-sleep": ("REPRO_START", "REPRO_MOUNT_RC=0", "REPRO_SURVIVED"),
    "proc-self-exe": (
        "REPRO_START", "REPRO_MOUNT_RC=0", "REPRO_INIT_EXE_OK", "REPRO_EXE_OK", "REPRO_SURVIVED",
    ),
    "ifconfig-addr": (
        "REPRO_START", "REPRO_INITIAL_IP_OK", "REPRO_ADDR_PRESERVES_MASK",
        "REPRO_MASK_PRESERVES_ADDR", "REPRO_FLAGS_HONEST", "REPRO_INVALID_REJECTED",
        "REPRO_CAPABILITY_OK", "REPRO_NO_MUTATION_ON_ERROR", "REPRO_IOCTL_RC=0",
        "REPRO_IOCTL_READBACK_OK", "REPRO_BIND_NEW_ADDR_OK", "REPRO_ADDRESS_OK", "REPRO_SURVIVED",
    ),
    "local-ipv4": (
        "REPRO_LOCAL_START", "REPRO_LOCAL_LOOPBACK=PASS", "REPRO_LOCAL_INITIAL=PASS",
        "REPRO_LOCAL_TCP_BEFORE=PASS", "REPRO_LOCAL_RECONFIGURED=PASS", "REPRO_LOCAL_TCP_AFTER=PASS",
    ),
    "connected-route": (
        "REPRO_ROUTE_START", "REPRO_ROUTE_BEFORE=PASS",
        "REPRO_ROUTE_RECONFIGURED=PASS", "REPRO_ROUTE_AFTER=PASS",
    ),
    "netlink-newaddr": (
        "REPRO_START", "REPRO_DUPLICATE=EEXIST", "REPRO_ADD_RC=0",
        "REPRO_SHOW_RC=0", "REPRO_ADDRESS_OK", "REPRO_SURVIVED",
    ),
    "dynamic-glibc": (
        "DYN_START", "DYN_TRUE_OK", "DYN_ECHO_OK", "DYN_DASH_OK",
        "DYN_GIT_OK", "DYN_PYTHON_OK", "DYN_GIT_PYTHON_OBJECT_OK", "DYN_END",
    ),
    "storage-write": (
        "DISK_WRITE_START", "DISK_MOUNTED_RW",
        *(f"DISK_STORED={size}" for size in STORAGE_SIZES),
        "DISK_SHRUNK=49149", "DISK_EXTENDED=65553",
        "DISK_MOVE_SAME_INODE", "DISK_REPLACE_NAME_OK", "DISK_REPLACE_OLD_FD_OK",
        "DISK_WRITE_SYNCED", "DISK_WRITE_UNMOUNTED",
    ),
    "storage-read": (
        "DISK_READ_START", "DISK_MOUNTED_RO", "DISK_WRITE_REFUSED",
        "DISK_READ_EXACT",
        *(f"DISK_VERIFIED={size}" for size in STORAGE_SIZES),
        "DISK_ZERO_FILL_OK", "DISK_MOVE_PERSISTED",
        "DISK_REPLACE_PERSISTED", "DISK_READ_UNMOUNTED",
    ),
    "net-http-stdlib": ("NET_STDLIB_START", "NET_SERVER_UP", "NET_SERVED=2", "NET_STDLIB_STOPPED"),
    "net-http": (
        "NET_START", "NET_ADDRESS_OK", "NET_LOOPBACK_OK", "NET_SERVER_UP",
        "NET_SERVED=2", "NET_END",
    ),
}


BOOT_RECORDS = {
    "boot": ["RINUX_BOOT_COMPLETE"],
    "stability": [
        "RINUX_BOOT_COMPLETE", "RINUX_MODE=stability", "MOUNT proc -> /proc: OK",
        "MOUNT sysfs -> /sys: OK", "MOUNT devtmpfs -> /dev: OK", "MOUNT tmpfs -> /tmp: OK",
        "RINUX_MOUNTS_DONE", *(f"RINUX_ALIVE {n}" for n in range(1, 13)), "RINUX_STABLE_60S",
    ],
}


SHELL_RECORDS = [
    "RINUX_BOOT_COMPLETE", "RINUX_MODE=shell", "MOUNT proc -> /proc: OK",
    "MOUNT sysfs -> /sys: OK", "MOUNT devtmpfs -> /dev: OK",
    "MOUNT tmpfs -> /tmp: OK", "RINUX_MOUNTS_DONE", "RINUX_SHELL_READY",
    "RINUX_SHELL_CWD=/tmp", "RINUX_SHELL_IO_OK", "RINUX_SHELL_EXIT=0",
]


def manifest(path=CASES):
    cases = path.read_text(encoding="ascii").splitlines()
    if (len(cases) < 20 or len(set(cases)) != len(cases)
            or not all(re.fullmatch(r"[a-z0-9_]+", name) for name in cases)):
        raise ValueError("invalid or incomplete case manifest")
    return cases


def validate(text, suite):
    host = suite in ("reference", "threads-reference")
    prefixes = PROTOCOL
    if suite == "shell-smoke":
        text = re.sub(r"\r+\n", "\n", text)
        expected = SHELL_RECORDS
        prefixes = ("RINUX_BOOT_COMPLETE", "RINUX_MODE=", "MOUNT ", "RINUX_MOUNTS_DONE",
                    "RINUX_SHELL_")
    elif suite in BOOT_RECORDS:
        expected = BOOT_RECORDS[suite]
        prefixes = ("RINUX_BOOT_COMPLETE",) if suite == "boot" else (
            "RINUX_BOOT_COMPLETE", "RINUX_MODE=", "MOUNT ", "RINUX_MOUNTS_DONE",
            "RINUX_ALIVE", "RINUX_STABLE_60S",
        )
    elif suite == "threads-reference":
        expected = THREAD_RECORDS
    elif suite in ("reference", "conformance"):
        cases = manifest()
        expected = ["CONFORMANCE_START", *(f"TEST {name} PASS" for name in cases),
                    f"RESULT pass={len(cases)} fail=0 skip=0", "CONFORMANCE_END"]
        if not host:
            expected = ["GUEST_START", *expected, "GUEST_EXIT=0"]
    else:
        expected = list(EXPECTED[suite])

    if not host and suite not in BOOT_RECORDS and suite != "shell-smoke":
        expected = [*expected, "RINUX_PROBE_EXIT=0"]
    if not host:
        if "Uncaught panic" in text or "Kernel panic" in text:
            raise ValueError(f"{suite}: guest kernel panic")

    # Require a full last line; a partial write of GUEST_EXIT=01 must not pass.
    records = []
    for line in ANSI.sub("", text).splitlines(keepends=True):
        value = line.rstrip("\r\n")
        if host or value.startswith(prefixes):
            if not line.endswith("\n"):
                raise ValueError(f"{suite}: truncated record {value!r}")
            records.append(value)
    for index, (actual, wanted) in enumerate(zip(records, expected), start=1):
        if actual != wanted:
            raise ValueError(f"{suite} record {index}: expected {wanted!r}, got {actual!r}")
    if len(records) != len(expected):
        raise ValueError(f"{suite}: expected {len(expected)} records, got {len(records)}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("suite", choices=["reference", "conformance", "threads-reference", "shell-smoke", *EXPECTED, *BOOT_RECORDS])
    parser.add_argument("log", type=Path)
    args = parser.parse_args()
    try:
        # Keep CRLF intact; decoding errors outside guest records are not results.
        validate(args.log.read_bytes().decode("utf-8", errors="replace"), args.suite)
    except (OSError, ValueError) as error:
        print(f"FAIL: {error}", file=sys.stderr)
        return 1
    print(f"PASS: {args.suite} transcript")
    return 0


if __name__ == "__main__":
    sys.exit(main())
