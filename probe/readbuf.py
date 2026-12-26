#!/usr/bin/env python3
"""Summarize ELKS readbuf paths from two paused count.c snapshots.

Supply four linear hexadecimal block addresses from your own kernel build.
Use uncompressed files taken on the same host during a single guest boot.
"""
import argparse
import os
import struct

ROW = struct.Struct("=QQ")  # host byte order, weighted work then block entries
ROWS = 1 << 20


def counters(path, addresses):
    with open(path, "rb") as stream:
        if os.fstat(stream.fileno()).st_size != ROWS * ROW.size:
            raise ValueError("expected a 16 MiB count.c snapshot")
        values = []
        for address in addresses:
            stream.seek(address * ROW.size)
            values.append(ROW.unpack(stream.read(ROW.size))[1])
        return values


def summarize(before, after, addresses, sectors=None):
    if len(set(addresses)) != 4 or not all(0 <= x < ROWS for x in addresses):
        raise ValueError("supply four distinct block addresses below 1 MiB")
    start = counters(before, addresses)
    end = counters(after, addresses)
    delta = [b - a for a, b in zip(start, end)]
    calls, misses, errors, returns = delta
    if min(delta) < 0 or not errors <= misses <= calls:
        raise ValueError("inconsistent counts, check the addresses and snapshot order")
    if calls != returns or start[0] != start[3]:
        raise ValueError("unbalanced entries and returns, check both checkpoints")
    if errors:
        raise ValueError("read errors occurred during this interval")
    if sectors is not None and sectors != 2 * misses:
        raise ValueError("sector count disagrees with the two-sector model")
    return calls, calls - misses, misses


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before")
    parser.add_argument("after")
    for name in ("entry", "miss", "error", "leave"):
        parser.add_argument(name, type=lambda s: int(s, 16), help="hex linear address")
    parser.add_argument("--sectors", type=int,
                        help="check an independent count of 512-byte reads")
    args = parser.parse_args()
    try:
        calls, hits, misses = summarize(args.before, args.after,
            (args.entry, args.miss, args.error, args.leave), args.sectors)
    except (OSError, ValueError, struct.error) as error:
        parser.error(str(error))
    print(f"requests {calls}  hits {hits}  misses {misses}")
    if calls:
        print(f"hit rate {100 * hits / calls:.2f}%")


if __name__ == "__main__":
    main()
