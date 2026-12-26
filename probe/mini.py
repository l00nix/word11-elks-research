"""Build one independent segmented NE exercise in a scratch directory."""
import argparse
from pathlib import Path
from struct import pack, pack_into, unpack_from
from subprocess import run
from tempfile import TemporaryDirectory


def assemble(*defines):
    src = Path(__file__).resolve().with_suffix(".asm")
    with TemporaryDirectory() as folder:
        run(["nasm", "-fbin", *defines, str(src), "-o", "test.bin"],
            cwd=folder, check=True)
        return bytearray((Path(folder) / "test.bin").read_bytes())


def build(test, wide=False, cycle=False, compact=False):
    cycle = cycle or compact
    image = bytearray(512)
    ne = 96
    image[:2] = b"MZ"
    pack_into("<H", image, 24, 64)
    pack_into("<I", image, 60, ne)
    image[ne:ne+2] = b"NE"
    # One imported module. The cycle variant exports three movable entries.
    fields = {4: 121, 6: 2, 12: 0x802, 14: 5, 16: 512, 18: 2048,
              22: 4, 26: 5, 28: 5, 30: 1, 34: 64, 36: 104,
              38: 108, 40: 112, 42: 114, 50: 4, 54: 2}
    shift = 16 if cycle else 0
    if cycle:
        wide = True
        entries = bytes((3, 0xff)) + b"".join(
            pack("<BBBBH", 1, 0xcd, 0x3f, row, 0) for row in (5, 6, 3)
        ) + bytes(2)
        fields.update({6: len(entries), 14: 7, 26: 7, 28: 7, 48: 3})
        for field in (4, 36, 38, 40, 42):
            fields[field] += shift
        start = ne + fields[4]
        image[start:start + len(entries)] = entries
    for offset, value in fields.items():
        pack_into("<H", image, ne + offset, value)
    image[ne+114+shift:ne+121+shift] = b"\x06KERNEL"

    def segment(row, offset, data, flags, minimum=None):
        if len(image) > offset or offset % 16:
            raise ValueError("check the segment layout")
        image.extend(bytes(offset - len(image)))
        pack_into("<4H", image, ne + 64 + (row - 1) * 8,
                  offset // 16, len(data), flags, minimum or len(data))
        image.extend(data)

    if wide and test:
        raise ValueError("use the standard layout for rejection checks")
    defines = ["-DWIDE"] if wide else []
    if cycle:
        defines.append("-DCYCLE")
    if compact:
        defines.append("-DCOMPACT")
    code = assemble("-DSKIP") if test == "skip" else assemble(*defines)
    relocations = []
    for pos in (4, 8, 24):
        target = unpack_from("<H", code, pos)[0]
        if test == "pointer" and pos == 8:
            target = len(code)
        relocations.append((3, 0, pos, 1, target))
        pack_into("<H", code, pos, 0xffff)
    for pos, ordinal in ((40, 16), (44, 110)):
        kind = 5 if test == "kind" and pos == 44 else 3
        relocations.append((kind, 1, pos, 1, ordinal))
        pack_into("<H", code, pos, 0xffff)
    segment(1, 512, code, 0x140)
    image.extend(pack("<H", 48 if test == "trailer" else len(relocations)))
    for record in relocations:
        image.extend(pack("<BBHHH", *record))
    if compact:
        # Keep the nested calls and stable entries with much smaller segments.
        segment(2, 2048, bytes(512), 0x40)
        segment(3, 2560, assemble("-DWORKER=3", "-DCOMPACT"), 0x1050)
        segment(4, 3072, assemble("-DENTRY", *defines), 0x1010)
        segment(5, 4096, assemble("-DWORKER=5", "-DCOMPACT"), 0x1010)
        segment(6, 4608, assemble("-DWORKER=6", "-DCOMPACT"), 0x1010)
        segment(7, 5120, bytes(128), 0x51, 4096 - 512 - 2048)
    elif cycle:
        segment(2, 24576, bytes(16384), 0x40)
        segment(3, 40960, assemble("-DWORKER=3"), 0x1050)
        segment(4, 69632, assemble("-DENTRY", *defines), 0x1010)
        segment(5, 86016, assemble("-DWORKER=5"), 0x1010)
        segment(6, 94208, assemble("-DWORKER=6"), 0x1010)
        segment(7, 102400, bytes(128), 0x51, 49152 - 512 - 2048)
    elif wide:
        # Row four starts at byte 69,632. The read must seek beyond 64 KiB.
        segment(2, 24576, bytes(16384), 0x40)
        segment(3, 40960, bytes(28672), 0x1050)
        segment(4, 69632, assemble("-DENTRY", *defines), 0x1010)
        segment(5, 86016, bytes(128), 0x51, 49152 - 512 - 2048)
    else:
        segment(2, 1024, bytes(48), 0x40, 32 if test == "mislen" else 48)
        segment(3, 1072, bytes(80), 0x1050)
        segment(4, 1152, assemble("-DENTRY"), 0x1010)
        segment(5, 1168, bytes(128), 0x51)
    if test == "overlap":
        pack_into("<H", image, ne + 64 + 2*8, 64)
    return image


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--wide", action="store_true",
                      help="exercise larger allocations and a seek past 64 KiB")
    mode.add_argument("--cycle", action="store_true",
                      help="test nested calls and repeated loading with a two-page limit")
    mode.add_argument("--compact", action="store_true",
                      help="exercise the same nested calls in a 5,248-byte image")
    mode.add_argument("--reject", help="select a negative test for the private loader",
                        choices=("skip", "mislen", "pointer", "kind", "overlap", "trailer"))
    args = parser.parse_args()
    data = build(args.reject, args.wide, args.cycle, args.compact)
    name = ("compact" if args.compact else "cycle" if args.cycle else "wide" if args.wide else args.reject or "mini") + ".exe"
    with open(name, "xb") as out:
        out.write(data)
    print(name, len(data), "bytes")
