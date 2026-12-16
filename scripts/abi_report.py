"""Summarize one real differential run without counting traces as test cases."""
import argparse
import hashlib
import json
import re
import sys
from pathlib import Path

from check_results import ANSI, manifest, validate

# Linux x86-64 LP64 UAPI. Names also match the Rinux dispatcher labels.
DIRECT = {
    0: "read", 1: "write", 3: "close", 5: "fstat", 7: "poll", 8: "lseek",
    17: "pread64", 18: "pwrite64", 32: "dup", 33: "dup2", 72: "fcntl",
    77: "ftruncate", 79: "getcwd", 80: "chdir", 82: "rename", 83: "mkdir",
    84: "rmdir", 87: "unlink", 257: "openat", 293: "pipe2",
}
DISPATCH = re.compile(r"\[pid=\d+\]\[tid=\d+\]\[id=(\d+)\]\[SYS_([A-Z0-9_]+)\]")
WARNING = re.compile(r"WARN\s*:\s*Unimplemented syscall number: (\d+)")


def inventory(linux, serial):
    validate(linux, "reference")
    validate(serial, "conformance")
    cases = manifest()
    if {"abi_" + name for name in DIRECT.values()} != {c for c in cases if c.startswith("abi_")}:
        raise ValueError("the direct syscall inventory and manifest differ")

    lines = ANSI.sub("", serial).splitlines()
    probe = lines[lines.index("CONFORMANCE_START") + 1:lines.index("CONFORMANCE_END")]
    seen = {}
    for line in probe:
        match = DISPATCH.search(line)
        if not match:
            continue
        number, name = int(match[1]), match[2].lower()
        if seen.setdefault(number, name) != name:
            raise ValueError(f"conflicting syscall labels for {number}")
    for number, name in DIRECT.items():
        if seen.get(number) != name:
            raise ValueError(f"missing dispatcher evidence for {number} ({name})")

    # Warnings during init can precede the probe; they have a separate scope.
    missing = {int(n) for n in WARNING.findall("\n".join(lines))}
    if missing.intersection(DIRECT):
        raise ValueError("a direct test number also appears as unimplemented")
    return {
        "linux_and_rinux_cases_passed": len(cases),
        "direct_abi_cases_in_probe": DIRECT,
        "other_dispatches_in_probe_not_direct_tests": {
            n: name for n, name in seen.items() if n not in DIRECT
        },
        "unimplemented_warnings_whole_guest": sorted(missing),
    }


def report(directory):
    linux = (directory / "linux.log").read_bytes()
    serial = (directory / "serial.log").read_bytes()
    data = inventory(linux.decode("utf-8"), serial.decode("utf-8", errors="replace"))
    hashes = {}
    for line in (directory / "SHA256SUMS").read_text(encoding="ascii").splitlines():
        match = re.fullmatch(r"([0-9a-f]{64})  (conformance|kernel\.elf|initramfs\.cpio\.gz|rinux\.iso)", line)
        if not match or match[2] in hashes:
            raise ValueError("invalid or duplicate SHA256SUMS record")
        hashes[match[2]] = match[1]
    if len(hashes) != 4:
        raise ValueError("missing artifact hashes")
    hashes["linux.log"] = hashlib.sha256(linux).hexdigest()
    hashes["serial.log"] = hashlib.sha256(serial).hexdigest()
    data["sha256"] = hashes
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path, help="exact artifact directory from make conformance")
    args = parser.parse_args()
    try:
        data = report(args.directory)
    except (OSError, ValueError) as error:
        print(f"FAIL: {error}", file=sys.stderr)
        return 1
    print(json.dumps(data, indent=2, sort_keys=True))
    return 0


if __name__ == "__main__":
    sys.exit(main())
