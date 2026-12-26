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

I tried [Greg’s settings](https://github.com/ghaerr/elks/discussions/2855#discussioncomment-20778192) and followed his [advice to focus on real mode](https://github.com/ghaerr/elks/discussions/2855#discussioncomment-20782017). I left the Amstrad’s boot options alone. These are **QEMU** runs on a copy of the [735 KiB setup](phase5.md#can-networking-stay-up-at-735-kib), using the same real-mode ELKS kernel, G60, NX49, a 13-page limit and saved Word settings.

I ran each row three times. Counts and free memory agreed at Document1. The second row changes only the buffers. The third uses the complete suggestion, `task=6 buf=8 cache=4 file=20 inode=24 heap=15000`.

| Boot options | Buffer hits | Misses | 512-byte reads | Used bytes | Free bytes | Largest free block | Kernel heap free |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Usual, 16 buffers / 8 cache | 19,724 | 1,416 | 2,832 | 638,336 | 14,912 | 5,408 | 11,696 |
| 8 buffers / 4 cache | 19,362 | 1,476 | 2,952 | 630,640 | 22,608 | 8,240 | 15,692 |
| Full suggestion | 16,881 | 1,288 | 2,576 | 627,952 | 56,496 | 23,168 | 204 |

I counted ELKS `readbuf` calls from launch to Document1. Each request that needed a fresh 1 KiB block counted as a miss. The disk trace recorded two sector reads per miss in aggregate. These counters measure block requests. The separate `cache` setting controls how many external buffers ELKS can map at once. The counts include other guest activity. I summed the kernel’s allocated and free memory segments, including upper memory, and measured the kernel heap separately. The size of the managed pool varies with the boot options.

The full suggestion saved 256 sector reads, but Telnet and FTP failed to start with “No more processes”. Reducing just the buffers **added 120 reads**. The hit rate actually fell from 93.30% to 92.91%. The guest made fewer requests overall, 18,169 versus 21,140, with fewer services running.

In a separate test with all six settings I typed `ppc test`, saved, exited and reopened the same file after a fresh boot. Its bytes matched. After the first three letters I measured just **172 bytes** free on the kernel heap.

![Word in QEMU with ppc visible while the status line still shows Col 1](images/p8keys.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU after the first three letters. The status line still shows Col 1.*

I also tried restoring 16 buffers and 8 cache slots while keeping the small tables and 15,000-byte heap. ELKS stopped at boot trying to allocate 8,192 bytes. I would keep this combination off a working disk.

![ELKS reports a failed 8192-byte allocation and stops during boot](images/p8heap.png)

*QEMU, before login. This failure occurs before W16 starts.*

## Keeping the network services

I tried `task=10 buf=16 cache=8 file=32 inode=32 heap=24576` in a fresh disk copy. I retained the 64 KiB of upper memory and left XMS off. A separate boot of the same configuration showed the TCP stack, Telnet and FTP in the process list. The guest network was isolated. I didn’t test a simultaneous login or file transfer.

In three launches, G60 took 2,496 sector reads to reach Document1, down from 2,832. I counted 17,428 buffer hits and 1,248 misses. Here is one of those runs in bytes.

| Checkpoint | Used | Free | Largest free block | Kernel heap free |
| --- | ---: | ---: | ---: | ---: |
| Shell, before launch | 214,064 | 460,800 | 343,200 | 4,000 |
| Document1 | 639,328 | 35,536 | 9,520 | 1,290 |
| File menu | 648,912 | 25,952 | 9,680 | 1,250 |
| After exit, before login | 153,440 | 521,424 | 343,200 | 3,980 |

The launcher replaces the shell. That explains why the last row has more free memory than the first.

## Where the reads went when I reopened the file

For each configuration I ran three pairs of boots with G60. I typed `ppc test`, saved and exited. On a fresh boot I opened the file from the recent list and exited again. All 12 sessions passed the heap checks and exited with code 0. Each reopened screen matched the reference and the 1,709-byte file stayed byte-for-byte identical.

![PPC.DOC open in QEMU after a fresh boot, showing the line ppc test](images/p8open.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU with ten task slots and eight mapping slots, after reopening the file.*

These are median 512-byte reads. The two whole sessions include startup and exit. The two shorter intervals are part of those sessions. I excluded the separate sync after exit.

| Interval | Usual settings | Ten task slots, smaller tables and heap |
| --- | ---: | ---: |
| Whole save session | 7,066 | 5,878 |
| Document1 to first three visible letters | 304 | 314 |
| Whole reopen session | 6,172 | 4,644 |
| Open File menu to reopened document | 2,868 | 1,820 |

I mapped the disk trace back to the guest files. In the last row, **838 of the 1,048 reads saved came from W16**. Its executable went from 1,114 reads to 276. Word’s went from 1,744 to 1,534. The document itself accounted for six reads in every run, with four other reads.

The improvement is specific to the operation. The first three letters still took slightly more reads. The lowest kernel heap reading across these checkpoints fell from 11,664 bytes to 1,186. These are snapshots, so the true minimum could be lower.

## Would more buffers help?

I kept the ten-task configuration and varied only the number of external buffers, with eight mapping slots. One startup per setting took 2,578 reads at 8 buffers, 2,538 at 12, 2,496 at 16, 2,598 at 20, 2,620 at 24 and 2,642 at 32. Each additional buffer also takes memory that Word and W16 could use.

With 16 buffers I then changed only the mapping slots from eight to six. That left **3,338 bytes** of kernel heap at Document1, up by 2,048, for just two more sector reads in that run. I’ll check whether that holds through typing, saving and reopening before considering any change to the PPC.

## Checking the counts

I used the [QEMU counter plugin](probe/count.c) on a single CPU. I paused the guest at each checkpoint and copied `tb.bin` on the host. The [reader](probe/readbuf.py) uses the block entry counts, the second number in each row. I tested it against 11 synthetic cases and 27 startup traces. Keep the raw snapshots local.

For my build of the real-mode ELKS 0.9.2 kernel, I checked four blocks against the running code and the symbol map. For a different build, find the linear addresses in your own disassembly. Check that each is a translated block start and that all successful paths reach the same return block exactly once.

| Address in my guest | Block |
| --- | --- |
| 0x3598 | Entry to `readbuf` |
| 0x35b4 | Buffer stale, about to request a disk read |
| 0x35cf | Buffer still stale after waiting, read failed |
| 0x35d8 | Common return path |

For the baseline startup, I passed the independent QEMU sector count as a cross-check. The two-sectors-per-miss comparison assumes 1 KiB blocks, single-sector reads and no unrelated disk reads. Omit the last option if that model does not apply.

```sh
python3 probe/readbuf.py begin.tb ready.tb 3598 35b4 35cf 35d8 --sectors 2832
```

```text
requests 21140  hits 19724  misses 1416
hit rate 93.30%
```

The reader rejects unbalanced entry and return counts. I saw this happen when a screenshot caught an in-flight read. For the typing intervals I use the disk counters directly. A consistent result still requires the right addresses and two snapshots from the same boot.

## Can W16 do less work per read?

I changed two local buffers in private W16 builds. One reads W16’s own code banks. The other transfers data for a guest file request. I also tested reading eight NE segment descriptors at a time using the 64-byte header buffer after decoding it.

The table shows three-run medians to Document1 in QEMU with the usual ELKS settings, NX49 and 13 pages. I used [weighted guest instructions](phase7.md) to estimate CPU work. The disk column counts 512-byte reads.

| W16 | Bank / file buffer in bytes | Segment descriptors per read | Estimated CPU work, millions | Disk reads |
| --- | ---: | ---: | ---: | ---: |
| G60 | 128 / 256 | 1 | 64.23 | 2,832 |
| G63 | 512 / 256 | 1 | 61.55 | 2,810 |
| G64 | 128 / 512 | 1 | 61.00 | 2,832 |
| G65 | 512 / 512 | 1 | 58.24 | 2,810 |
| G66 | 128 / 256 | 8 | 64.10 | 2,846 |
| G67 | 512 / 512 | 8 | 58.05 | 2,824 |

In the first G60 and G65 traces I counted returns from the bank read call and the file transfer read call. The former fell from 1,888 to 504, the latter from 2,852 to 1,467. Both builds still opened 35 banks. That explains how estimated work could fall 9% while disk reads fell less than 1%.

G66 eliminated 174 seeks by reading the 199 segment descriptors in 25 batches. The overall change was small. I would leave that extra code out for now.

The larger buffers use more of W16’s 6 KiB stack. G65 passed 428 synthetic bank checks, 106 file transfer checks and the seven loader and four compatibility controls. The file tests covered short reads and writes, interruptions, a 65,535-byte transfer and an exact segment boundary. Deeper callbacks remain a risk. I’m keeping G60 as the next hardware comparison.
