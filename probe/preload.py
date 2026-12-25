"""Mark the discardable code in the independent probe set for preload."""
from pathlib import Path
from struct import unpack_from, pack_into
for src,dst in [('compact','prelock'),('cycle','precycle'),('deep','predeep'),('raw','preraw'),('direct','predir'),('reloc','preabi')]:
    image=bytearray(Path(src+'.exe').read_bytes())
    ne=unpack_from('<I',image,60)[0]
    table=ne+unpack_from('<H',image,ne+34)[0]
    n=unpack_from('<H',image,ne+28)[0]
    for i in range(1,n-1):
        pos=table+8*i+4
        flags=unpack_from('<H',image,pos)[0]
        assert flags & 0x1011 == 0x1010
        pack_into('<H',image,pos,flags|0x40)
    with open(dst+'.exe','xb') as out:
        out.write(image)
