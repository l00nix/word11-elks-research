"""Generate the keyboard, graphics or multiline control probe for the experimental W16 build."""
from pathlib import Path
import re
import sys
from struct import pack, pack_into
from subprocess import run
from tempfile import TemporaryDirectory

if sys.argv[1:] not in ([], ['edit'], ['draw'], ['pattern'], ['focus'], ['alt'], ['blit'], ['scroll']):
    raise SystemExit('usage: keys.py [edit|draw|pattern|focus|alt|blit|scroll]')
stem = sys.argv[1] if len(sys.argv) == 2 else 'keys'
with TemporaryDirectory() as temp:
    binary = Path(temp) / 'keys.bin'
    folder = Path(__file__).resolve().parent
    flags = ['-DPATTERN', '-I', str(folder) + '/'] if stem in ('pattern', 'blit') else []
    if stem == 'blit':
        flags.append('-DBLIT')
    if stem == 'alt':
        flags = ['-DALTKEY']
    source = folder / ('keys.asm' if flags else stem + '.asm')
    run(['nasm','-f','bin',*flags,source,'-o',binary],check=True)
    code = bytearray(binary.read_bytes())

refs = []
for match in re.finditer(rb'\x9a\xff\xff(.)([\x01\x02\x03])', code, re.S):
    refs.append(pack('<BBHHH',3,1,match.start()+1,match[2][0],match[1][0]))
    code[match.start()+3:match.start()+5] = bytes(2)

image = bytearray(1024)
image[:2] = b'MZ'
pack_into('<H',image,24,64)
pack_into('<I',image,60,64)
image[64:66] = b'NE'
for field,val in [(4,112),(6,2),(12,2),(14,1),(18,2048),(22,2),
                  (26,1),(28,2),(30,2),(34,64),(36,80),(38,84),
                  (40,88),(42,92),(50,4),(54,2)]:
    pack_into('<H',image,64+field,val)
pack_into('<4H',image,128,32,512,65,512)
pack_into('<4H',image,136,64,len(code),0x140,len(code))
pack_into('<HH',image,152,0,5)
image[156:165] = b'\x04USER\x03GDI'
if stem == 'blit':
    # Add KERNEL.25 for GlobalCompact between bitmap copies.
    pack_into('<H', image, 64+4, 114)
    pack_into('<H', image, 64+30, 3)
    pack_into('<H', image, 64+42, 94)
    pack_into('<HHH', image, 152, 0, 5, 9)
    image[158:174] = b'\x04USER\x03GDI\x06KERNEL'
    bits = b''.join(bytes([0xff ^ (1 << i)] * 4 + [0x0f if i < 4 else 0xf0] * 4)
                    for i in range(8))
    data = [(112, b'Blit'), (128, b'W16 bitmap copy   q to close'),
            (160, b'OriginalLeft halfRight half'), (416, bits)]
elif stem == 'edit':
    pack_into('<H', image, 64+16, 4096)  # local heap for the edit buffer
    data = [(112,b'EditTest'), (128,b'W16 multiline check'),
            (160,b'Read back A and B. Quit with q'), (275,b'EDIT'),
            (400,b'Two lines verified. Press Enter.')]
elif stem == 'pattern':
    label = b'OriginalOne passTwo passes'
    data = [(112,b'Pattern'), (128,b'W16 pattern test   q to close'),
            (160,label),
            (416,b'\xf0'*8 + b'\x0f'*8)]
elif stem == 'alt':
    data = [(112,b'AltCheck'),(128,b'W16 menu keys'),
            (160,b'Alt-F, s, Enter, q. Expect Ffs+'.ljust(32)),(224,b'Input: ')]
elif stem == 'focus':
    data = [(112,b'Focus'),(128,b'Focus check')]
elif stem in ('draw', 'scroll'):
    data = []
else:
    data = [(112,b'KeyCheck'), (128,b'W16 input check'),
            (160,b'Type a b 3 without spaces then q'), (224,b'Input: ')]
for offset,value in data:
    image[512+offset:512+offset+len(value)] = value
with open(stem+'.exe','xb') as output:
    output.write(image + code + pack('<H',len(refs)) + b''.join(refs))
