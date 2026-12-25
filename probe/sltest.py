"""Build two independent 8086 test cases in an empty scratch directory."""
from pathlib import Path
from struct import pack_into, pack
from subprocess import run
from tempfile import TemporaryDirectory
import re
import argparse

damage = {
    "flags": (77, 0), "size": (130, 0), "loader": (512, 0),
    "segment": (167, 2), "offset": (168, 3), "code": (-3, 1)
}
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--reject", choices=[*damage, "short"],
                    help="generate a negative input for sltest.exe only")
args = parser.parse_args()

base = Path(__file__).resolve().parent
msg = b"PASS boot, owner, entry, reload at new CS, exit, stack"
with TemporaryDirectory() as folder:
    def assemble(src, *options):
        run(["nasm", "-fbin", *options, str(base / (src+".asm")), "-o", src+".bin"],
            check=True, cwd=folder)
        return (Path(folder)/(src+".bin")).read_bytes()
    loader = assemble("sload")
    host = bytearray(assemble("sltest", f"-Dloader_size={len(loader)}",
                             f"-Dreport_size={len(msg)}"))

def header(rows, custom):
    out = bytearray(512)
    out[:2] = b"MZ"
    out[64:66] = b"NE"
    off = 64 + 8*rows
    for pos, val in [(24, 64), (60, 64)]:
        pack_into("<H", out, pos, val)
    for pos, val in [(4, off+10 if custom else off+18), (6, 10 if custom else 2),
                     (12, 0x802 if custom else 2), (14, 2), (18, 1024),
                     (20, 2 if custom else 0), (22, 3 if custom else 1), (26, 2), (28, rows),
                     (30, 0 if custom else 1), (34, 64), (36, off),
                     (38, off+4), (40, off+8), (42, off+8 if custom else off+10),
                     (48, 1 if custom else 0), (50, 4), (54, 2)]:
        pack_into("<H", out, 64+pos, val)
    return out

def segment(buf, number, pos, flags, code, relocs=(), minimum=None):
    assert len(buf) <= pos and pos%16 == 0
    buf.extend(bytes(pos-len(buf)))
    pack_into("<4H", buf, 128+8*(number-1), pos//16, len(code),
              flags | (0x100 if relocs else 0), minimum or len(code))
    buf.extend(code)
    if relocs:
        buf.extend(pack("<H", len(relocs)))
        for rec in relocs:
            buf.extend(pack("<BBHHH", *rec))

app = header(3, True)
app[162:172] = bytes([1, 255, 1, 0xcd, 0x3f, 3, 2, 0, 0, 0])
# Segment references for the three callback pointers. The independent
# driver checks the loader byte for byte, then binds the known three slots.
segment(app, 1, 512, 0x40, loader, [(2, 0, i, 1, 0) for i in (6, 10, 26)])
segment(app, 2, 1536, 0x41, b"\x34\x12"+bytes(14))
segment(app, 3, 1792, 0x1010, bytes.fromhex("90 90 8c ca b8 51 73 cb"), minimum=16)
driver = header(2, False)
driver[154:161] = b"\x06KERNEL"
fix = []
for m in list(re.finditer(rb"\x9a\xff\xff(.)\x00", host, re.S)):
    fix.append((3, 1, m.start()+1, 1, m[1][0]))
    host[m.start()+3] = 0
assert len(fix)==7, len(fix)
segment(driver, 1, 512, 0x40, host, fix)
data = bytearray(160)
data[32:41] = b"slapp.exe"
data[48:48+len(msg)] = msg
segment(driver, 2, 2560, 0x41, data)
if args.reject == "short":
    app.pop()
elif args.reject:
    pos, value = damage[args.reject]
    assert app[pos] != value
    app[pos] = value
for name, content in [("slapp.exe", app), ("sltest.exe", driver)]:
    with open(name, "xb") as f:
        f.write(content)
