"""Fixture and transcript tests only, not a substitute for the two QEMU boots."""
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts"))
from check_results import EXPECTED, validate
from run_guest import storage_fixtures


class StorageTests(unittest.TestCase):
    def test_read_oracle_includes_overwrite_and_unchanged_tail(self):
        with tempfile.TemporaryDirectory() as tmp:
            src, dst = Path(tmp) / "write", Path(tmp) / "read"
            src.mkdir()
            dst.mkdir()
            storage_fixtures(src, "storage-write")
            storage_fixtures(dst, "storage-read")
            for size in (0, 1, 4095, 4096, 4097):
                data = (src / "samples" / str(size)).read_bytes()
                self.assertEqual(len(data), size)
                self.assertEqual(data, (dst / "samples" / str(size)).read_bytes())

            chunks = [(src / name).read_bytes() for name in ("prefix", "middle", "tail")]
            self.assertEqual(list(map(len, chunks)), [4093, 45056, 16404])
            initial = b"".join(chunks)
            expected = (dst / "expected-multipart").read_bytes()
            self.assertEqual(len(expected), 65553)
            self.assertEqual(expected[:49149], initial[:49149])
            self.assertEqual(expected[49149:49159], (src / "patch").read_bytes())
            self.assertNotEqual(expected[49149:49152], initial[49149:49152])
            self.assertNotEqual(expected[49152:49159], initial[49152:49159])
            self.assertEqual(expected[49159:], initial[49159:])
            self.assertFalse((src / "expected-multipart").exists())
            self.assertFalse((dst / "patch").exists())

    def test_resize_oracle_clears_the_whole_discarded_range(self):
        with tempfile.TemporaryDirectory() as tmp:
            src, dst = Path(tmp) / "write", Path(tmp) / "read"
            src.mkdir()
            dst.mkdir()
            storage_fixtures(src, "storage-write")
            storage_fixtures(dst, "storage-read")
            initial = (src / "resize-source").read_bytes()
            expected = (dst / "expected-resize").read_bytes()
            self.assertEqual(len(expected), len(initial))
            self.assertEqual(len(expected), 65553)
            self.assertEqual(expected[:49149], initial[:49149])
            self.assertNotIn(0, initial[49149:])
            self.assertEqual(expected[49149:], bytes(16404))
            self.assertFalse((src / "expected-resize").exists())
            self.assertFalse((dst / "resize-source").exists())

    def test_reject_legacy_or_wrong_size_even_with_clean_exit(self):
        for suite, marker in [("storage-write", "DISK_STORED"), ("storage-read", "DISK_VERIFIED")]:
            records = EXPECTED[suite]
            for bad in ([line for line in records if not line.startswith(marker)],
                        [line.replace("65553", "65552") for line in records]):
                with self.subTest(suite=suite, records=bad), self.assertRaises(ValueError):
                    validate("\n".join(bad) + "\nRINUX_PROBE_EXIT=0\n", suite)


    def test_move_markers_belong_to_different_boots(self):
        write = "DISK_MOVE_SAME_INODE"
        read = "DISK_MOVE_PERSISTED"
        for suite, marker, other in [("storage-write", write, read), ("storage-read", read, write)]:
            records = EXPECTED[suite]
            self.assertIn(marker, records)
            for substitute in ("", other, "DISK_MOVE_COPIED"):
                log = "\n".join(record if record != marker else substitute
                                 for record in records if record != marker or substitute)
                with self.subTest(suite=suite, substitute=substitute), self.assertRaises(ValueError):
                    validate(log + "\nRINUX_PROBE_EXIT=0\n", suite)


    def test_replacement_needs_open_descriptor_and_persistent_name(self):
        for suite, marker in [("storage-write", "DISK_REPLACE_OLD_FD_OK"),
                              ("storage-read", "DISK_REPLACE_PERSISTED")]:
            records = EXPECTED[suite]
            self.assertIn(marker, records)
            for substitute in ("", "DISK_REPLACE_NAME_OK"):
                mutated = [line if line != marker else substitute for line in records]
                log = "\n".join(filter(None, mutated)) + "\nRINUX_PROBE_EXIT=0\n"
                with self.subTest(suite=suite, substitute=substitute), self.assertRaises(ValueError):
                    validate(log, suite)


if __name__ == "__main__":
    unittest.main()
