/* Two independent ELKS far allocations. Compile for ia16-elf, small model.
 * Never access a computed segment. Use the returned owner and a byte offset. */
#include <malloc.h>
#include <stdio.h>

static volatile unsigned char __far *address(unsigned short owner)
{
    return (volatile unsigned char __far *)((unsigned long)owner << 16);
}

static int trial(unsigned int paras)
{
    unsigned short a, b;
    volatile unsigned char __far *p;
    volatile unsigned char __far *q;
    int failed;

    if (_fmemalloc(paras, &a)) return 1;
    if (_fmemalloc(paras, &b)) {
        _fmemfree(a);
        return 1;
    }
    p = address(a);
    q = address(b);
    p[0] = 0x11;
    p[128] = 0x22;
    q[0] = 0x33;
    failed = (p[0] != 0x11 || p[128] != 0x22 || q[0] != 0x33);
    printf("%5u   %04x    %04x    %04x    %02x      %02x      %02x\n",
           paras * 16, a, b, (unsigned short)(a + 8), p[0], p[128], q[0]);
    /* End the lifetime of the last far reference before releasing its owner. */
    __asm__ volatile ("push %%ds; pop %%es" : : : "es", "memory");
    if (_fmemfree(b)) failed = 1;
    if (_fmemfree(a)) failed = 1;
    return failed;
}

int main(void)
{
    puts("ELKS far memory test");
    puts("Bytes   A       B       A+8     A[0]    A[128]  B[0]");
    if (trial(32) || trial(64) || trial(128)) {
        puts("Allocation, contents or release failed");
        return 1;
    }
    puts("PASS   Both owners released after each pair");
    puts("A+8 is displayed only. It is never dereferenced.");
    return 0;
}
