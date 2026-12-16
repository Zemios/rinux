"""Synthetic transcripts test only the validator, never Rinux itself."""
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts"))
from check_results import BOOT_RECORDS, EXPECTED, SHELL_RECORDS, THREAD_RECORDS, manifest, validate


class TranscriptTests(unittest.TestCase):
    def setUp(self):
        names = manifest()
        self.cases = "".join(f"TEST {name} PASS\n" for name in names)
        self.summary = f"RESULT pass={len(names)} fail=0 skip=0\n"
        self.host = "CONFORMANCE_START\n" + self.cases + self.summary + "CONFORMANCE_END\n"
        self.guest = "GUEST_START\n" + self.host + "GUEST_EXIT=0\nRINUX_PROBE_EXIT=0\n"

    def test_complete_native(self):
        validate(self.host, "reference")

    def test_serial_noise_ansi_and_crlf(self):
        trace = "UEFI\n" + self.guest.replace("TEST ", "[kernel] INFO\n\x1b[32mTEST \x1b[0m")
        validate(trace.replace("\n", "\r\n"), "conformance")

    def test_truncation_at_every_record(self):
        for suite, data in [("reference", self.host), ("conformance", self.guest)]:
            for n in range(len(data.splitlines())):
                with self.subTest(suite=suite, n=n), self.assertRaises(ValueError):
                    validate("".join(data.splitlines(True)[:n]), suite)

    def test_bad_cases_on_either_side(self):
        first = self.cases.splitlines(True)[0]
        for suite, data in [("reference", self.host), ("conformance", self.guest)]:
            for replacement in ("", first * 2, "TEST unknown PASS\n", "TEST\n",
                                first.replace("PASS", "SKIP"), first.replace("PASS", "FAIL"),
                                first.replace("PASS", "OK")):
                with self.subTest(suite=suite, replacement=replacement), self.assertRaises(ValueError):
                    validate(data.replace(first, replacement), suite)

    def test_summary_exit_and_repeated_init(self):
        for bad in (self.guest * 2, self.guest[:-1], self.guest.replace("EXIT=0", "EXIT=1"),
                    self.guest.replace(self.summary, ""), self.guest.replace("fail=0", "fail=1"),
                    self.guest.replace(self.summary, self.summary * 2), self.host,
                    self.guest.replace("CONFORMANCE_END\n", "")):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                validate(bad, "conformance")

    def test_interleaved_syscall_trace_does_not_count_as_a_marker(self):
        bad = self.guest.replace("CONFORMANCE_START", "CONFORMANCE_START[ 1.0] INFO : [SYS_WRITE]")
        with self.assertRaises(ValueError):
            validate(bad, "conformance")

    def test_no_pass_on_init_failure_or_kernel_panic_after_results(self):
        for bad in (self.guest.replace("RINUX_PROBE_EXIT=0", "RINUX_PROBE_EXIT=2"),
                    self.guest + "[1.0] ERROR : Uncaught panic:\\n"):
            with self.assertRaises(ValueError):
                validate(bad, "conformance")

    def test_boot_cannot_claim_stability(self):
        boot = "RINUX_BOOT_COMPLETE\n"
        validate(boot, "boot")
        with self.assertRaises(ValueError):
            validate(boot, "stability")
        with self.assertRaises(ValueError):
            validate(boot * 2, "boot")

    def test_stability_requires_ordered_heartbeats_mounts_and_no_panic(self):
        log = "\n".join(BOOT_RECORDS["stability"]) + "\n"
        validate(log, "stability")
        for bad in (log + "Kernel panic\n", log.replace("ALIVE 9", "ALIVE 8"),
                    log.replace("proc: OK", "proc: rc=1"), log.replace("ALIVE 1\n", ""),
                    log.replace("RINUX_STABLE_60S\n", ""), log + "RINUX_BOOT_COMPLETE\n"):
            with self.assertRaises(ValueError):
                validate(bad, "stability")

    def test_shell_requires_typed_commands_and_normal_exit(self):
        log = "\n".join(SHELL_RECORDS) + "\n"
        validate(log, "shell-smoke")
        for bad in (log.replace("RINUX_SHELL_IO_OK", "rinux# echo RINUX_SHELL_IO_OK"),
                    log.replace("RINUX_SHELL_EXIT=0", "RINUX_SHELL_EXIT=1"),
                    log.replace("RINUX_SHELL_EXIT=0\n", ""),
                    log + "Uncaught panic:\n"):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                validate(bad, "shell-smoke")

    def test_thread_reference_and_guest_are_not_interchangeable(self):
        host = "\n".join(THREAD_RECORDS) + "\n"
        guest = host + "RINUX_PROBE_EXIT=0\n"
        validate(host, "threads-reference")
        validate(guest, "threads")
        for suite, bad in (("threads-reference", guest), ("threads", host),
                           ("threads", guest.replace("THREADS_TIMEOUT_PASS\n", "")),
                           ("threads", guest.replace("EXIT=0", "EXIT=1"))):
            with self.subTest(suite=suite, bad=bad), self.assertRaises(ValueError):
                validate(bad, suite)

    def test_bad_manifest(self):
        with tempfile.TemporaryDirectory() as root:
            path = Path(root) / "cases"
            for data in ("", "same\n" * 22, "a\nb\n", "\n".join(manifest()) + "\nBAD!\n"):
                path.write_text(data)
                with self.assertRaises(ValueError):
                    manifest(path)

    def test_guest_gates_require_every_record_once(self):
        for suite, records in EXPECTED.items():
            text = "\n".join(records) + "\nRINUX_PROBE_EXIT=0\n"
            validate(text, suite)
            for record in records:
                for replacement in ("", record + "\n" + record + "\n", record + "_FAILED\n"):
                    with self.subTest(suite=suite, record=record), self.assertRaises(ValueError):
                        validate(text.replace(record + "\n", replacement), suite)

    def test_survival_alone_does_not_clear_a_netlink_timeout(self):
        with self.assertRaises(ValueError):
            validate("REPRO_START\nip_add_rc=143\nREPRO_SURVIVED\n", "netlink-newaddr")


if __name__ == "__main__":
    unittest.main()
