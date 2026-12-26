"""Build a disposable 8086 clipboard test in an empty directory."""
from pathlib import Path
import re, subprocess, tempfile
from struct import pack,pack_into
with tempfile.TemporaryDirectory() as tmp:
    f=Path(tmp)/'code'
    subprocess.run(['nasm','-f','bin',Path(__file__).with_suffix('.asm'),'-o',f],check=True)
    code=bytearray(f.read_bytes())
records=[]
ordinals=set()
for match in re.finditer(rb'\x9a\xff\xff(..)',code,re.S):
    n=int.from_bytes(match[1],'little')
    ordinals.add(n)
    records.append(pack('<BBHHH',3,1,match.start()+1,1,n))
    code[match.start()+3:match.end()]=b'\0\0'
assert len(records)==15 and ordinals==set(range(137,147))|{193,402}
image=bytearray(1024)
image[:2]=b'MZ'
pack_into('<H',image,24,64)
pack_into('<H',image,60,64)
image[64:66]=b'NE'
for off,val in [(4,98),(6,2),(12,2),(14,1),(18,1024),(22,2),(26,1),
                (28,2),(30,1),(34,64),(36,80),(38,84),(40,88),(42,90),(50,4),(54,2)]:
    pack_into('<H',image,64+off,val)
image[154:159]=b'\x04USER'
image[608:613]=b'ELKS\0'
pack_into('<H',image,616,1)
image[644]=255
pack_into('<4H',image,128,32,512,65,512)
pack_into('<4H',image,136,64,len(code),0x140,len(code))
with Path('clip.exe').open('xb') as out:
    out.write(image+code+pack('<H',len(records))+b''.join(records))
