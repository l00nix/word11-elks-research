/* QEMU plugin API 7. Single-CPU real-mode experiments only.
 * Count translated block entries and their static instruction lengths.
 * Never sample guest memory or record instruction bytes. */
#include <qemu-plugin.h>
#include <sys/mman.h>
#include <unistd.h>
#include <fcntl.h>
QEMU_PLUGIN_EXPORT int qemu_plugin_version = QEMU_PLUGIN_VERSION;
struct counters { uint64_t weight, hits; };
static struct counters *map;
#ifdef COUNT_MARKS
/* Arm once after startup, while the single vCPU is stopped.
 * The host sets four nonzero TB start addresses after total is positive.
 * 0..3 addresses, 4..7 first and 8..11 last weights BEFORE the block.
 * All fields native uint64_t. Slot 12 holds the running total. */
static volatile uint64_t *marks;
static uint64_t total;
#endif
static void hit(unsigned cpu, void *opaque)
{
    uintptr_t v = (uintptr_t)opaque;
    struct counters *c = map + (v & 0xfffff);
#ifdef COUNT_MARKS
    if (marks[0]) {
        const unsigned addr = v & 0xfffff;
        for (int i = 0; i < 4; ++i) {
            if (addr != marks[i]) continue;
            if (!marks[4+i]) marks[4+i] = total;
            marks[8+i] = total;
        }
    }
    total += v >> 20;
    marks[12] = total;
#endif
    c->weight += v >> 20;
    c->hits++;
}
static void translate(struct qemu_plugin_tb *tb, void *unused)
{
    uint64_t addr = qemu_plugin_tb_vaddr(tb);
    if (addr < (1u << 20)) {
        uintptr_t packed = addr | ((uintptr_t)qemu_plugin_tb_n_insns(tb) << 20);
        qemu_plugin_register_vcpu_tb_exec_cb(tb,hit,QEMU_PLUGIN_CB_NO_REGS,(void *)packed);
    }
}
QEMU_PLUGIN_EXPORT int qemu_plugin_install(qemu_plugin_id_t id,
        const qemu_info_t *info, int argc, char **argv)
{
    size_t size = sizeof(*map) << 20;
    if (!info->system_emulation || info->system.smp_vcpus != 1) return -1;
    int fd = open("tb.bin",O_RDWR|O_CREAT|O_EXCL,0600);
    if(fd < 0) return -1;
    if(ftruncate(fd,size)) {close(fd); return -1;}
    map=mmap(NULL,size,PROT_READ|PROT_WRITE,MAP_SHARED,fd,0);
    close(fd);
    if(map==MAP_FAILED) return -1;
#ifdef COUNT_MARKS
    size_t bytes = 13 * sizeof(*marks);
    fd = open("marks.bin",O_RDWR|O_CREAT|O_EXCL,0600);
    if (fd < 0) return -1;
    if (ftruncate(fd, bytes)) {close(fd); return -1;}
    marks = mmap(NULL,bytes,PROT_READ|PROT_WRITE,MAP_SHARED,fd,0);
    close(fd);
    if (marks == MAP_FAILED) return -1;
#endif
    qemu_plugin_register_vcpu_tb_trans_cb(id, translate, NULL);
    return 0;
}
