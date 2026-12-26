# Phase 8 · Real-mode performance on the PPC512

## What I timed on the Amstrad

I filmed one complete G43 run with saved settings and the original Word for Windows 1.1a executable. The name dialog did not appear. The keyboard was out of frame, so I used the key sounds and the visible screen changes. Times are approximate.

| From | To | Elapsed |
| --- | --- | ---: |
| Enter at the shell | Document1 with the status line populated | 3 min 21 s |
| Alt+F | File menu fully visible | 21 s |
| X | Login prompt | 28 s |

I counted **16 left-to-right draws of the menu bar** in about 15 seconds, including the final pass with File highlighted. Six G43 runs in QEMU also counted 16. The [menu change](phase7.md#one-menu-bar-draw-instead-of-sixteen) brings that to one in QEMU. I still need the second physical timing to see how much of the delay that saves.

G43 logged 176 demand loads, 2,160 lookups and 26 adjustments. The heap checks passed and Word exited with code 0. Opening a menu is still too slow for practical work.

## How small can the kernel tables go?

I tried [Greg’s settings](https://github.com/ghaerr/elks/discussions/2855#discussioncomment-20778192) and measured [buffer use and memory](https://github.com/ghaerr/elks/discussions/2855#discussioncomment-20782017). I left the Amstrad’s boot options alone. These are **QEMU** runs on a copy of the [735 KiB setup](phase5.md#can-networking-stay-up-at-735-kib), using the same real-mode ELKS kernel, G60, NX49, a 13-page limit and saved Word settings.

I ran each row three times. Counts and free memory agreed at Document1. The second row changes only the buffers. The third uses the complete suggestion, `task=6 buf=8 cache=4 file=20 inode=24 heap=15000`.

| Boot options | Buffer hits | Misses | 512-byte reads | Used bytes | Free bytes | Largest free block | Kernel heap free |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Usual, 16 buffers / 8 cache | 19,724 | 1,416 | 2,832 | 638,336 | 14,912 | 5,408 | 11,696 |
| 8 buffers / 4 cache | 19,362 | 1,476 | 2,952 | 630,640 | 22,608 | 8,240 | 15,692 |
| Full suggestion | 16,881 | 1,288 | 2,576 | 627,952 | 56,496 | 23,168 | 204 |

I counted ELKS `readbuf` calls from launch to Document1. Each request that needed a fresh 1 KiB block counted as a miss. Each miss matched two sector reads in the guest disk trace. The counts include other guest activity. I summed the kernel’s allocated and free memory segments, including upper memory, and measured the kernel heap separately. The size of the managed pool varies with the boot options.

The full suggestion saved 256 sector reads, but Telnet and FTP failed to start with “No more processes”. Reducing just the buffers **added 120 reads**. I can’t attribute the first result to a better cache hit rate.

In a separate test with all six settings I typed `ppc test`, saved, exited and reopened the same file after a fresh boot. Its bytes matched. After the first three letters I measured just **172 bytes** free on the kernel heap.

![Word in QEMU with ppc visible while the status line still shows Col 1](images/p8keys.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU after the first three letters. The status line still shows Col 1.*

I also tried restoring 16 buffers and 8 cache slots while keeping the small tables and 15,000-byte heap. ELKS stopped at boot trying to allocate 8,192 bytes. I would keep this combination off a working disk.

![ELKS reports a failed 8192-byte allocation and stops during boot](images/p8heap.png)

*QEMU, before login. This failure occurs before W16 starts.*
