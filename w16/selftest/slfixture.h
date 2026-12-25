/*
 * Standalone ELKS experiment for the independent three-row fixture.
 * Included from main.c in a disposable build. No arbitrary NE image is
 * dispatched. The loader, header and code are checked before invocation.
 */
#include "slbytes.h"
extern u32 k_lopen(u16,u16);
volatile u16 sl_ret_sp,sl_ret_ss;
enum { SL_DATA=74, SL_CODE=84, SL_BLOCK=160, SL_STACK=1024, SL_TOP=1008 };
static u16 hblk, stackseg, sltext, hfile, data_sel, code_sel, gap;
static u16 data_owner, code_owner, sl_calls, sl_errors, sl_opened;
#define MB(o) rd16(hblk,o)
#define MW(o,v) wr16(hblk,o,v)
#define ARG(o) rd16(ss,ap+(o))

/* The private API slots don't implement named or ordinal Windows imports. */
u32 sl_alloc(u16 ss,u16 ap)
{
    u16 flags, *slot;
    if (!stackseg || ss!=stackseg || ap>SL_TOP-6 || !hblk || ARG(0) || ARG(2)!=16) return 0;
    flags=ARG(4);
    if (flags==0x41) slot=&data_sel;
    else if (flags==0x1010) slot=&code_sel;
    else return 0;
    if (*slot) return 0;
    *slot=global_alloc(16,0x40);
    return ((u32)*slot<<16)|*slot;
}
u32 sl_owner(u16 ss,u16 ap)
{
    u16 sel;
    if(!stackseg || ss!=stackseg || ap>SL_TOP-4) {++sl_errors;return 0;}
    sel=ARG(2);
    if (!sel || !hblk || ARG(0)!=hblk) ++sl_errors;
    else if (sel==data_sel && !data_owner) data_owner=hblk;
    else if (sel==code_sel && !code_owner) code_owner=hblk;
    else ++sl_errors;
    return 0;
}
u32 sl_entry(u16 ss,u16 ap)
{
    u16 e;
    if (!stackseg || ss!=stackseg || ap>SL_TOP-4 || !hblk || ARG(2)!=hblk || ARG(0)!=1 || !code_sel) return 0;
    e=MB(4);
    if (e!=104 || MB(6)!=10 || MB(e)!=0xff01 || MB(e+2)!=0xcd01 ||
        MB(e+4)!=0x033f || MB(e+6)!=2 || MB(e+8)!=0 ||
        MB(SL_CODE+4)!=0x1016 || MB(SL_CODE+8)!=code_sel || code_owner!=hblk) return 0;
    ++sl_calls;
    return ((u32)code_sel<<16)|MB(e+6);
}
#undef ARG

/* Feed Pascal words down the separate registered stack. Accept a result
 * only after a far return to the trampoline with the expected SS and SP. */
static int sl_call(u16 cs,u16 ip,u16 nargs,u16 id,u16 *result)
{
    u16 r[13], sp=SL_TOP;
    memset(r,0,sizeof(r));
    if(nargs){sp-=2;wr16(stackseg,sp,hblk);}
    if(nargs>1){sp-=2;wr16(stackseg,sp,hfile);}
    if(nargs>2){sp-=2;wr16(stackseg,sp,id);}
    wr16(stackseg,0,0xb175);
    wr16(stackseg,SL_TOP,0x7c33);
    r[0]=ip;r[1]=cs;r[2]=stackseg;r[3]=sp;r[4]=stackseg;r[5]=hblk;
    sl_ret_sp=sl_ret_ss=0;
    *result=w16_init16(r);
    return sl_errors || sl_ret_ss!=stackseg || sl_ret_sp!=SL_TOP ||
           rd16(stackseg,0)!=0xb175 || rd16(stackseg,SL_TOP)!=0x7c33;
}
static int sl_service(int index,u16 at)
{
    u16 seg,off;
    if(api_target(api_count-3+index,&seg,&off))return 1;
    wr16(sltext,at,off);wr16(sltext,at+2,seg);
    return 0;
}
static int sl_read(u16 pos,u16 dest,u16 size)
{
    u16 done;
    u32 at;
    return files_seek(hfile,pos,0,&at) || at!=pos ||
           files_transfer(hfile,dest,0,size,0,&done) || done!=size;
}
static int sl_match(u16 seg,u16 size,const u8 W16_RO_FAR *bytes)
{
    u16 i;
    for(i=0;i<size;i++) if(rd8(seg,i)!=bytes[i])return 0;
    return 1;
}
static int sl_header(void)
{
    u16 i;
    /* Compare with the generated, fixed layout, then insert the handle
     * fields. Copy in descending order because every row grows by 2. */
    if(sl_read(64,hblk,108) || !sl_match(hblk,108,sl_header_bytes))return 11;
    for(i=108;i>88;i-=2)MW(i+4,MB(i-2));
    for(i=88;i>80;i-=2)MW(i+2,MB(i-2));
    for(i=80;i>72;i-=2)MW(i,MB(i-2));
    MW(72,sltext);MW(82,0);MW(92,0);
    MW(68,MB(68)|6);
    MW(4,MB(4)+6);
    for(i=36;i<=42;i+=2)MW(i,MB(i)+6);
    if(sl_read(512,sltext,sizeof(sl_loader_bytes)) ||
       !sl_match(sltext,sizeof(sl_loader_bytes),sl_loader_bytes))return 12;
    /* Three internal segment fixups at the known callback pointers.
     * The exact input comparison above includes the relocation records. */
    wr16(sltext,6,sltext);wr16(sltext,10,sltext);wr16(sltext,26,sltext);
    if(sl_service(0,16)||sl_service(1,20)||sl_service(2,36))return 13;
    return 0;
}
static int sl_cycle(void)
{
    u16 a;
    if(sl_call(sltext,rd16(sltext,8),3,3,&a))return 31;
    if(!a || a!=code_sel || a!=MB(SL_CODE+8) || code_owner!=hblk ||
       MB(SL_CODE+4)!=0x1016) return 32;
    if(!sl_match(a,8,sl_marker))return 33;
    if(sl_call(a,MB(110),0,0,&a)||a!=0x7351)return 34;
    return 0;
}
static int sl_experiment(void)
{
    int fd,e;
    u16 a,old;
    stackseg=global_alloc(SL_STACK,0x40);
    if(!stackseg)return 14;
    fcopy_out(stackseg,64,"slapp.exe",10);
    wr16(stackseg,12,0);
    wr16(stackseg,14,64);
    wr16(stackseg,16,stackseg);
    fd=(int)k_lopen(stackseg,12);
    if(fd<0)return 10;
    hfile=fd;sl_opened=1;
    hblk=global_alloc(SL_BLOCK,0x40);
    sltext=global_alloc(sizeof(sl_loader_bytes),0x40);
    if(!hblk||!sltext)return 14;
    if((e=sl_header()))return e;
    dos_init();
    signal(SIGINT,SIG_IGN);signal(SIGQUIT,SIG_IGN);signal(SIGTSTP,SIG_IGN);
    if(launch_attach(stackseg))return 15;
    sl_opened=2;
    wlog("sl: 3 NE rows, separate stack, guest file handle %u\n",hfile);
    if(sl_call(sltext,rd16(sltext,4),2,0,&a))return 21;
    if(!data_sel||data_owner!=hblk||MB(SL_DATA+8)!=data_sel||
       rd16(data_sel,0)!=0x1234||MB(128)!=1||MB(SL_DATA+4)!=0x47)return 22;
    if(sl_call(sltext,rd16(sltext,8),3,4,&a)||a||code_sel)return 23;
    if((e=sl_cycle()))return e;
    old=code_sel;
    if(global_free(code_sel))return 35;
    code_sel=code_owner=0;
    MW(SL_CODE+8,0);MW(SL_CODE+4,MB(SL_CODE+4)&~6u);
    gap=global_alloc(16,0x40);
    if(!gap)return 36;
    if((e=sl_cycle()))return e;
    if(old==code_sel||sl_calls!=2||MB(132)!=3)return 37;
    wlog("sl: code reloaded %04x -> %04x, both returned 7351\n",old,code_sel);
    if(sl_call(sltext,rd16(sltext,24),1,0,&a)||MB(130)!=1)return 38;
    return 0;
}

static int sl_probe(void)
{
    int e=sl_experiment(),bad=0;
    if(sl_opened==2)int21_router_leave();
    if(sl_opened&&files_close(hfile))bad=1;
    if(code_sel&&global_free(code_sel))bad=1;
    if(data_sel&&global_free(data_sel))bad=1;
    if(gap&&global_free(gap))bad=1;
    if(sltext&&global_free(sltext))bad=1;
    if(hblk&&global_free(hblk))bad=1;
    if(stackseg&&global_free(stackseg))bad=1;
    if(bad) return 41;
    return e;
}
