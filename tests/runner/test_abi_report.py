"""Synthetic fixtures only. A transcript is not evidence of executing a VM."""
import re
import shutil
import subprocess as sp
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts"))
from abi_report import DIRECT, inventory, report
from check_results import manifest


def trace(number, name):
    return f"[0.5] INFO : [pid=1][tid=1][id={number}][SYS_{name.upper()}]\n"


class InventoryTests(unittest.TestCase):
    def setUp(self):
        names = manifest()
        self.linux = ("CONFORMANCE_START\n" + "".join(f"TEST {n} PASS\n" for n in names)
                      + f"RESULT pass={len(names)} fail=0 skip=0\nCONFORMANCE_END\n")
        dispatches = "".join(trace(n, name) for n, name in DIRECT.items())
        self.guest = ("GUEST_START\n" + self.linux.replace(
            "CONFORMANCE_START\n", "CONFORMANCE_START\n" + dispatches)
                      + "GUEST_EXIT=0\nRINUX_PROBE_EXIT=0\n")

    @unittest.skipUnless(shutil.which("gcc"), "GCC and x86-64 Linux UAPI required")
    def test_direct_number_matches_build_headers(self):
        output = sp.check_output(["gcc", "-dM", "-E", "-include", "sys/syscall.h", "-"],
                                 input="", text=True)
        headers = dict(re.findall(r"^#define __NR_(\w+) (\d+)$", output, re.MULTILINE))
        for number, name in DIRECT.items():
            self.assertEqual(headers[name], str(number))

    def test_dispatches_and_warnings_are_not_additional_passes(self):
        sample = "[0.4] WARN  : Unimplemented syscall number: 334\n" + trace(41, "socket")
        sample += self.guest.replace("CONFORMANCE_END", trace(9, "mmap") * 3 + "CONFORMANCE_END")
        data = inventory(self.linux, sample)
        self.assertEqual(data["unimplemented_warnings_whole_guest"], [334])
        self.assertEqual(data["other_dispatches_in_probe_not_direct_tests"], {9: "mmap"})
        self.assertEqual(data["linux_and_rinux_cases_passed"], len(manifest()))

    def test_disagreeing_traces_and_failed_runs_are_rejected(self):
        read = trace(0, "read")
        for change in ("", trace(0, "write"), read + trace(0, "other"),
                       read + "WARN : Unimplemented syscall number: 0\n"):
            with self.subTest(change=change), self.assertRaises(ValueError):
                inventory(self.linux, read + self.guest.replace(read, change))
        with self.assertRaises(ValueError):
            inventory(self.linux.replace(" PASS", " FAIL", 1), self.guest)
        with self.assertRaises(ValueError):
            inventory(self.linux, self.guest.rstrip())

    def test_artifact_hashes_must_be_complete_and_unique(self):
        with tempfile.TemporaryDirectory() as work:
            folder = Path(work)
            (folder / "linux.log").write_text(self.linux)
            (folder / "serial.log").write_text(self.guest)
            fields = ["conformance", "kernel.elf", "initramfs.cpio.gz", "rinux.iso"]
            lines = ["0" * 64 + "  " + name + "\n" for name in fields]
            for bad in (lines[1:], lines + lines[:1], ["unknown\n"] + lines[1:]):
                (folder / "SHA256SUMS").write_text("".join(bad))
                with self.assertRaises(ValueError):
                    report(folder)
            (folder / "SHA256SUMS").write_text("".join(lines))
            self.assertEqual(len(report(folder)["sha256"]), 6)


if __name__ == "__main__":
    unittest.main()
