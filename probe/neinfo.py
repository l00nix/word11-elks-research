#!/usr/bin/env python3
"""Inspect local DOS and NE headers with an optional preload summary. Never execute the input or print its path."""
import argparse
import json
import os
import stat
import struct
import sys


def preload_groups(f, ne, word, size):
    """Measure the two contiguous code groups in the Phase 4 test layout."""
    count, table, align = word(28), word(34), word(50)
    if not (5 <= count <= 254 and table == 64 and align == 4
            and table + 8 * count == word(36) and word(14) == count):
        raise ValueError("expected the Phase 4 segment table layout")
    f.seek(ne + table)
    raw = f.read(8 * count)
    if len(raw) != 8 * count:
        raise ValueError("short segment table")
    rows = list(struct.iter_unpack("<4H", raw))
    # Exclude the loader itself and the final automatic data segment.
    if (rows[0][2] & 0x151) != 0x140 or (rows[-1][2] & 0x51) != 0x51:
        raise ValueError("expected a loader and a final data segment")
    lengths = [0, 0]
    spans = [0, 0]
    previous_end = ne + word(36)
    # The automatic data segment may precede code in the file.
    sector, stored, _, minimum = rows[-1]
    data_start = sector << align
    data_end = data_start + stored
    if not stored or not minimum or data_start < previous_end or data_end > size:
        raise ValueError("unexpected data segment location")
    phase = 0
    for index, (sector, stored, flags, minimum) in enumerate(rows[:-1]):
        start = sector << align
        end = start + stored
        if (flags & 0xf or not stored or stored != minimum
                or start < previous_end or end > size
                or (start < data_end and end > data_start)):
            raise ValueError("unexpected code length, type or location")
        if index:
            if flags & 0x40:
                if (flags & 0x1010) not in (0, 0x1010):
                    raise ValueError("expected fixed or discardable movable code")
                group = int(bool(flags & 0x10))
                if group < phase or stored % 16:
                    raise ValueError("unexpected preload order or size")
                phase = group
                if lengths[group]:
                    if start - previous_end != 16:
                        raise ValueError("unexpected preload spacing")
                    spans[group] += 16
                lengths[group] += 1
                spans[group] += stored
            else:
                if (flags & 0x1010) != 0x1010:
                    raise ValueError("unexpected demand-loaded code flags")
                phase = 2
        previous_end = end
    if phase != 2 or not all(lengths) or max(spans) > 65535:
        raise ValueError("expected two 16-bit groups followed by demand-loaded code")
    if not (sum(lengths) + 1 < word(22) < count):
        raise ValueError("expected entry point in demand-loaded code")
    return {name: dict(segments=n, span_bytes=b)
            for name, n, b in zip(("fixed", "movable"), lengths, spans)}


def inspect(f, preloads=False):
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
    result = dict(
        file_bytes=meta.st_size, flags=f"0x{flags:04x}",
        self_loading=bool(flags & 0x0800), segments=count,
        module_references=modules, entry_bytes=word(6),
        revision_107_header_objections=reasons,
    )
    if preloads:
        result["preload_groups"] = (preload_groups(f, pos, word, meta.st_size)
                                     if result["self_loading"] else None)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--preloads", action="store_true",
                        help="read the segment table for a Phase 4 self-loading file")
    parser.add_argument("executable")
    args = parser.parse_args()
    try:
        with open(args.executable, "rb", buffering=0) as f:
            result = inspect(f, args.preloads)
    except (ValueError, OSError) as error:
        print(error.strerror if isinstance(error, OSError) else str(error), file=sys.stderr)
        return 2
    print(json.dumps(result, indent=2))
    return int(bool(result["revision_107_header_objections"]))


if __name__ == "__main__":
    sys.exit(main())
