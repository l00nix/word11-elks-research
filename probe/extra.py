"""Build the API and relocation probes in an empty directory using NASM."""
from pathlib import Path
from struct import pack, pack_into
from subprocess import run
from tempfile import TemporaryDirectory
import re

from native import make

folder = Path(__file__).resolve().parent

def assemble(name, *flags):
    with TemporaryDirectory() as tmp:
        out = Path(tmp) / "test.bin"
        run(["nasm", "-f", "bin", *flags, folder / name, "-o", out], check=True)
        return bytearray(out.read_bytes())

def calls(code):
    for match in re.finditer(rb"\x9a\xff\xff(.)\x00", code, re.S):
        n = match[1][0]
        code[match.start()+3] = 0
        yield match.start()+1, n

caller = assemble("trialabi.asm")
records = [(p, 255, n) for p, n in calls(caller)]
assert len(records) == 4
routines = [assemble("helper.asm", "-DID=" + str(i)) for i in (2, 3, 4)]
make("reloc.exe", nested=True, abi=(caller, records, routines))

code = assemble("apis.asm")
imports = [pack("<BBHHH", 3, 1, p, 1, n) for p, n in calls(code)]
assert len(imports) == 16
image = bytearray(1024)
image[:2] = b"MZ"
pack_into("<H", image, 24, 64)
pack_into("<H", image, 60, 64)
image[64:66] = b"NE"
for field, val in [(4,98), (6,2), (12,2), (14,1), (18,1024), (22,2), (26,1),
                   (28,2), (30,1), (34,64), (36,80), (38,84), (40,88),
                   (42,90), (50,4), (54,2)]:
    pack_into("<H", image, 64+field, val)
image[154:161] = b"\x06KERNEL"
image[812:820] = b"apis.exe"
pack_into("<4H", image, 128, 32, 512, 65, 512)
pack_into("<4H", image, 136, 64, len(code), 0x140, len(code))
with Path("apis.exe").open("xb") as output:
    output.write(image + code + pack("<H", len(imports)) + b"".join(imports))

parts = []
for part in (1, 2, 3):
    body = assemble("compact.asm", "-DPART=" + str(part))
    fixes = [(p, 255, n-200) if n > 200 else (1, p, 1, n) for p, n in calls(body)]
    parts.append((body, fixes))
make("compact.exe", compact=parts)
