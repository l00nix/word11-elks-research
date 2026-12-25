#!/usr/bin/env python3
"""Read two headers locally. Never execute the input or print its path."""
import argparse
import json
import os
import stat
import struct
import sys


def inspect(f):
    meta = os.fstat(f.fileno())
    if not stat.S_ISREG(meta.st_mode):
        raise ValueError("choose a regular file")
    dos = f.read(64)
    if dos.startswith((b"SZDD", b"KWAJ", b"MSCF", b"PK\x03\x04")):
        raise ValueError("archive or compressed file, inspect the installed EXE")
    if len(dos) != 64 or dos[:2] != b"MZ":
        raise ValueError("missing DOS header")
    if struct.unpack_from("<H", dos, 24)[0] < 64:
        raise ValueError("DOS executable without a Windows header")
    pos = struct.unpack_from("<I", dos, 60)[0]
    if not 64 <= pos <= meta.st_size - 64:
        raise ValueError("Windows header offset outside file")
    f.seek(pos)
    h = f.read(64)
    if len(h) != 64 or h[:2] != b"NE":
        raise ValueError("expected a 16-bit NE executable")

    def word(i):
        return struct.unpack_from("<H", h, i)[0]

    flags = word(12)
    reasons = []
    if h[54] not in (0, 2):
        reasons.append("non-Windows target")
    for bit, description in ((0x8000, "library"), (0x2000, "link error"),
                             (0x0800, "custom loader"), (8, "protected mode"),
                             (32, "286"), (64, "386")):
        if flags & bit:
            reasons.append(description)
    if flags & 3 != 2:
        reasons.append("application data model")
    count, modules = word(28), word(30)
    if not 1 <= count <= 254:
        reasons.append("segment count")
    if not (1 <= word(14) <= count and 1 <= word(22) <= count and word(26) == word(14)):
        reasons.append("automatic data, code or stack segment")
    if modules > 8:
        reasons.append("module count")
    if word(50) > 15:
        reasons.append("alignment")
    if word(6) > 4096:
        reasons.append("entry table size")
    if not 0 <= word(38) - word(36) <= 4096:
        reasons.append("resource table size")
    return dict(file_bytes=meta.st_size, flags=f"0x{flags:04x}",
                self_loading=bool(flags & 0x0800), segments=count,
                module_references=modules, entry_bytes=word(6),
                revision_107_header_objections=reasons)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("executable")
    args = parser.parse_args()
    try:
        with open(args.executable, "rb", buffering=0) as f:
            result = inspect(f)
    except (ValueError, OSError) as error:
        print(error.strerror if isinstance(error, OSError) else str(error), file=sys.stderr)
        return 2
    print(json.dumps(result, indent=2))
    return int(bool(result["revision_107_header_objections"]))


if __name__ == "__main__":
    sys.exit(main())
