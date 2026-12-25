"""Create small 8086 Win16 tests for movable code. Python 3, no SDK."""
from pathlib import Path
from struct import pack, pack_into

def make(name, nested=False, direct=False, abi=None, raw=False, compact=None):
    # One resident caller, two or three movable procedures, one DGROUP.
    n = 3 if nested else 2
    image = bytearray((n + 3) * 512)
    def word(off, val):
        pack_into('<H', image, off, val)
    image[:2] = b'MZ'
    word(24, 64)
    word(60, 64)
    image[64:66] = b'NE'
    entries = bytes([n, 255]) + b''.join(pack('<BBBBH', 0, 205, 63, s, 0)
                                         for s in range(2, n + 2)) + bytes(2)
    entry_off = 128 if compact else 120
    for k, v in [(4, entry_off), (6, len(entries)), (12, 2), (14, n+2), (18, 1024),
                 (22, 1), (26, n+2), (28, n+2), (34, 64), (36, 104),
                 (38, 108), (40, 112), (42, 112), (50, 4), (54, 2)]:
        word(64 + k, v)
    image[64+entry_off:64+entry_off+len(entries)] = entries

    def segment(i, flags, body, reloc=()):
        p = i * 512
        pack_into('<4H', image, 128+8*(i-1), p//16, len(body),
                  flags | (0x100 if reloc else 0), len(body))
        image[p:p+len(body)] = body
        p += len(body)
        if reloc:
            word(p, len(reloc))
            for j, rec in enumerate(reloc):
                # Import records supply a target type before the three fields.
                fields = (0, *rec) if len(rec) == 3 else rec
                pack_into('<BBHHH', image, p+2+8*j, 3, *fields)
    call = bytes.fromhex('9a ff ff 00 00')
    # Capture SP in BP. Check AX after each far call. Exit 42 on a mismatch.
    body = bytearray.fromhex('89 e5')
    records = []
    for ordinal, result in ([(1, 0x111)] if nested else [(1, 2), (2, 3), (1, 2)]):
        records.append((len(body)+1, ordinal+1, 0) if direct else (len(body)+1, 255, ordinal))
        body += call + b'\x3d' + pack('<H', result) + bytes.fromhex('74 05 b8 2a 4c cd 21')
    body += bytes.fromhex('39 ec 74 05 b8 2b 4c cd 21 b8 00 4c cd 21')
    segment(1, 0x40, body, records)
    if compact:
        # One KERNEL import module. Keep the entry table clear of its name.
        word(64+30, 1)
        word(64+40, 112)
        word(64+42, 114)
        image[178:185] = b"\x06KERNEL"
        for i, (code, fixes) in enumerate(compact, 1):
            segment(i, 0x40 if i==1 else 0x1010, code, fixes)
    elif raw:
        # Ask A for its address, then call its second routine via DS:0.
        # A now calls B with no outer loader frame protecting A.
        body = call + bytes.fromhex(
            'a3 02 00 c7 06 00 00 03 00 ff 1e 00 00 '
            '3d 34 12 74 05 b8 2a 4c cd 21 b8 00 4c cd 21')
        segment(1, 0x40, body, [(1, 255, 1)])
        segment(2, 0x1010, bytes.fromhex('8c c8 cb') + call +
                bytes.fromhex('40 cb'), [(4, 255, 2)])
        segment(3, 0x1010, bytes.fromhex('b8 33 12 cb'))
    elif abi:
        caller, records, routines = abi
        segment(1, 0x40, caller, records)
        for i, routine in enumerate(routines, 2):
            segment(i, 0x1010, routine, [(8, i, 12)])
    elif nested:
        segment(2, 0x1010, call + bytes.fromhex('05 00 01 cb'), [(1,255,2)])
        segment(3, 0x1010, call + bytes.fromhex('05 10 00 cb'), [(1,255,3)])
        segment(4, 0x1010, bytes.fromhex('b8 01 00 cb'))
    else:
        for i in (2, 3):
            # CALL FAR [CS:6], RETF, far pointer to a local helper, MOV AX,id, RETF.
            helper = bytes.fromhex('2e ff 1e 06 00 cb ff ff 00 00 b8') + pack('<H', i) + b'\xcb'
            segment(i, 0x1010, helper, [(6, i, 10)])
    segment(n+2, 0x41, bytes(64))
    with Path(name).open("xb") as output:
        output.write(image)

if __name__ == "__main__":
    make('cycle.exe')
    make('deep.exe', nested=True)
    make('direct.exe', direct=True)
    make('raw.exe', raw=True)
