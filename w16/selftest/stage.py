"""Prepare an isolated, test-only tree using only the independent fixture."""
from pathlib import Path
import shutil, sys, struct
from hashlib import sha256
here=Path(__file__).resolve().parent
if len(sys.argv)!=3:
    sys.exit("usage: stage.py /scratch/w16-revision107 /scratch/slapp.exe")
src=Path(sys.argv[1])/'src'
expected={
 "main.c":"72eca975867b0ec233f3e6fed8d4167b4d200f808af14672cadcfde5d2c85506",
 "api.c":"76329bad4dc9a9a682b1c6d06d1d50ad8826b3fc33819d2c1364ac76f226df4b",
 "api-slots.h":"ab09c57402f0bff2309685ddbc4451eedf3e9d53f25207b036d92f5968865e9e",
 "thunk.S":"4be39227eb80743b680b49f7eeb072f78daa99ca2aca9ec1bb73a0a4f58c56d4"}
for name, digest in expected.items():
    p=src/name
    if p.is_symlink() or sha256(p.read_bytes()).hexdigest()!=digest:
        sys.exit("expected clean revision 107 source: "+name)
for name in ("slfixture.h","slbytes.h"):
    if (src/name).exists() or (src/name).is_symlink():
        sys.exit("refusing to overwrite "+name)
image=Path(sys.argv[2]).read_bytes()
if sha256(image).hexdigest()!="50274dc639d7f853e475ef711d28eda7cb80e0a238489fc351267f90bb267f4f":
    sys.exit("expected the unmodified synthetic fixture from sltest.py")
n=struct.unpack_from('<H',image,130)[0]
with (src/'slbytes.h').open('x') as f:
 for label,b in [('header_bytes',image[64:172]),('loader_bytes',image[512:512+n+26]),('marker',image[1792:])]:
  print('static const u8 W16_RO_FAR sl_'+label+'[]={',file=f)
  for k in range(0,len(b),16):print(' '+','.join(str(v) for v in b[k:k+16])+',',file=f)
  print('};',file=f)
shutil.copyfile(here/'slfixture.h',src/'slfixture.h')
def before(path,key,line):
 p=src/path
 t=p.read_text()
 if t.count(key)!=1:sys.exit("unexpected source in "+path)
 p.write_text(t.replace(key,line+'\n'+key))
before('api.c','const struct api W16_RO_FAR api_table[] = {','extern u32 sl_alloc(u16,u16),sl_entry(u16,u16),sl_owner(u16,u16);')
before('api.c','};\nconst int api_count =','''    { K,65533,W16_RO_STRING("SlAlloc"),6,0,H(sl_alloc) },
    { K,65534,W16_RO_STRING("SlEntry"),4,0,H(sl_entry) },
    { K,65535,W16_RO_STRING("SlOwner"),4,0,H(sl_owner) },''')
p=src/'api-slots.h'
p.write_text(p.read_text().replace('W16_API_SLOTS 314','W16_API_SLOTS 317'))
p=src/'thunk.S'
s=p.read_text()
m=s.index('init_invoke:')
needle='    mov %bx, %ds'
n=s.index(needle,m)+len(needle)
p.write_text(s[:n]+'\n    mov %sp,sl_ret_sp\n    mov %ss,sl_ret_ss'+s[n:])
before('main.c','void w16_run(const char *path', '#include "slfixture.h"')
before('main.c','    e = ne_open(&m, path);\n    if(!e && program_heap_min', '''    if(!strcmp(path,"slapp.exe") && !checkonly && !w16_pm && !dllpath && !auxpath && page_diag) {
        e=sl_probe();
        nativeovl_finish();
        w16_thunk_done();
        while(int21_router_close()){launch_poll();usleep(50000);}
        launch_finish();
        if(!e)wlog("sl: PASS boot, owner, entry, reload, exit and stack checks\\n");
        wlog("sl: synthetic test exit %d\\n",e);
        exit(e);
    }''')

before('main.c','    w16_pm_init();','    if(strcmp(path,"slapp.exe") || !page_diag || !page_limit || checkonly || tasks || dllpath || auxpath || i+1 != argc) usage();')
before('api.c','    if(mod==MOD_KERNEL && ord==93)return page_diag;',
       '    if(mod==MOD_KERNEL && ord>=65533u)return 0;')
