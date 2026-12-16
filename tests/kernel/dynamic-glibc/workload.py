"""Write a known JSON object; independently check the bytes that Git returns."""
import hashlib
import json
import sys
from pathlib import Path

FIXTURE = {"system": "Rinux", "ok": True, "values": [1, 2, 3]}
SERIALIZED = json.dumps(FIXTURE, sort_keys=True, separators=(",", ":")).encode("utf-8") + b"\n"


def main():
    operation, filename = sys.argv[1:]
    path = Path(filename)
    if operation == "write":
        path.write_bytes(SERIALIZED)
        # Git's SHA-1 object identity includes a type and length prefix.
        header = f"blob {len(SERIALIZED)}\0".encode("ascii")
        print(hashlib.sha1(header + SERIALIZED, usedforsecurity=False).hexdigest())
    elif operation == "read":
        data = path.read_bytes()
        if data != SERIALIZED or json.loads(data) != FIXTURE:
            raise SystemExit("Git blob did not preserve the JSON bytes")
    else:
        raise SystemExit("Unknown workload operation")


if __name__ == "__main__":
    main()
