/* QEMU plugin API 7. Single-CPU real-mode experiments only.
 * Count translated block entries and their static instruction lengths.
 * Never sample memory or record instruction bytes. */
#include <qemu-plugin.h>
#include <sys/mman.h>
#include <unistd.h>
#include <fcntl.h>
QEMU_PLUGIN_EXPORT int qemu_plugin_version = QEMU_PLUGIN_VERSION;
struct counters { uint64_t weight, hits; };
static struct counters *map;
static void hit(unsigned cpu, void *opaque)
{
    uintptr_t v = (uintptr_t)opaque;
    struct counters *c = map + (v & 0xfffff);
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
    qemu_plugin_register_vcpu_tb_trans_cb(id, translate, NULL);
    return 0;
}
