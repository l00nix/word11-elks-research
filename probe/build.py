"""Generate two tiny Win16 NE test cases. Run in a scratch directory."""
from pathlib import Path
from struct import pack, pack_into
from subprocess import run
from tempfile import TemporaryDirectory
import re

source = Path(__file__).with_name("bank.asm")
with TemporaryDirectory() as folder:
    raw = Path(folder) / "bank.bin"
    run(["nasm", "-f", "bin", source, "-o", raw], check=True)
    code = bytearray(raw.read_bytes())

# The NASM kernel macro leaves an ordinal in the segment half of each far call.
fixups = []
for match in re.finditer(rb"\x9a\xff\xff(.)\x00", code, re.S):
    pos = match.start() + 1
    fixups.append(pack("<BBHHH", 3, 1, pos, 1, match[1][0]))
    code[pos + 2] = 0
assert len(fixups) == 12 and len(code) + 8 * len(fixups) + 2 <= 1024


def build(eager):
    # Fixed file layout shared with bank.asm. MZ at 0, NE at 64, segment
    # table at 128, DGROUP at 512, resident code at 1024, pages at 2048.
    count = 22 if eager else 2
    image = bytearray(2048)

    def word(offset, value):
        pack_into("<H", image, offset, value)

    def segment(index, offset, size, flags):
        pack_into("<4H", image, 128 + 8 * (index - 1), offset // 16, size, flags, size)

    image[:2] = b"MZ"
    word(24, 64)
    word(60, 64)
    image[64:66] = b"NE"
    table_end = 64 + 8 * count
    for field, value in [(4, table_end + 18), (6, 2), (12, 2), (14, 1),
                         (18, 1024), (22, 2), (26, 1), (28, count), (30, 1),
                         (34, 64), (36, table_end), (38, table_end + 4),
                         (40, table_end + 8), (42, table_end + 10),
                         (50, 4), (54, 2)]:
        word(64 + field, value)
    image[74 + table_end:81 + table_end] = b"\x06KERNEL"
    segment(1, 512, 192, 0x41)
    segment(2, 1024, len(code), 0x140)
    msg = b"PASS 21 calls, page 0 from 0000 to   0000, far returns OK"
    image[560:624] = msg.ljust(63) + b"\n"
    image[640:648] = b"bank.exe"
    image[656:664] = b"bank.txt"
    image[1024:1024 + len(code)] = code
    word(1024 + len(code), len(fixups))
    image[1026 + len(code):1026 + len(code) + 8 * len(fixups)] = b"".join(fixups)
    for page in range(20):
        if eager:
            segment(3 + page, len(image), 8192, 0x1110)
        # CALL FAR [CS:6], RETF, far pointer to offset 10, MOV DX,CS,
        # MOV AX,page, RETF. One segment relocation at offset 8 in each page.
        body = bytes.fromhex("2e ff 1e 06 00 cb 0a 00 ff ff 8c ca b8")
        image += (body + pack("<H", page) + b"\xcb").ljust(8192, b"\0")
        image += pack("<HBBHHH", 1, 2, 0, 8, 3 + page, 0) + bytes(6)
    return image


for name in ("eager.exe", "bank.exe"):
    with open(name, "xb") as output:
        output.write(build(name == "eager.exe"))
