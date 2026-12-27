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

## How much work does opening File take?

A screenshot can arrive well after the menu is drawn. In three G60 runs at 13 pages I checked the screen as soon as I could after Alt+F, then again after a 120 ms host delay. Each time the first matching screen came after 98 sector reads. I counted another 16 reads and 213 to 222 calls to the ELKS `select` system call before the second capture. The pixels stayed identical.

I added an optional measurement to the [QEMU counter](probe/count.c). I started counting at entry to W16’s `open_popup` and stopped when `draw_popup` returned to `menu_event`. The interval includes guest activity in Word, W16, Nano-X and ELKS. It excludes earlier key handling and can miss painting Nano-X completes later.

I used saved settings, the usual PPC kernel tables and both network services. Each row covers three fresh QEMU boots. The work estimate is in millions of weighted guest instructions. All 15 runs reached [the same File menu](images/p7menu.png) and exited with code 0.

| W16 | Graphics server | Page limit | Bar draws | Median work | Range |
| --- | --- | ---: | ---: | ---: | ---: |
| G43 | Original | 14 | 16 | 6.12 | 6.11–6.12 |
| G46 | NX49 | 13 | 16 | 4.90 | 4.88–4.92 |
| G60 | NX49 | 13 | 1 | 2.67 | 2.66–2.69 |
| G75 | NX49 | 13 | 1 | 2.41 | 2.40–2.43 |
| G76 | NX49 | 13 | 1 | 2.88 | 2.47–2.88 |

**G46 to G60 isolates the [menu change](w16/README.md#optional-menu-repaint-experiment).** I measured 45% less work between the two W16 calls. The [earlier 29% figure](phase7.md#one-menu-bar-draw-instead-of-sixteen) used a wider interval ending at a screen capture. Neither estimate tells me how many seconds I’ll save on the Amstrad.

### Repeating the measurement

1. Build [count.c](probe/count.c) for QEMU plugin API 7 with `-DCOUNT_MARKS`. Use one virtual CPU and a fresh working directory. The default build still creates only `tb.bin`.
2. Pause the guest after startup. Verify that the last of the 13 native unsigned 64-bit integers in `marks.bin` is positive. The first 12 should still be zero.
3. Using your own loaded addresses, write four distinct, nonzero translated block starts below 1 MiB into slots 0–3. I used `open_popup`, `menu_draw_bar`, `draw_popup` and the return site in `menu_event`. I checked that the far call there targeted the loaded `draw_popup`. Arm the counter only once, with the guest stopped.
4. Save the starting counters. Resume, press Alt+F and pause again once the menu is visible. Slots 4–7 give the cumulative work just before each first entry and 8–11 give the last. Subtract slot 4 from slot 7. Check that the three boundary blocks each ran once and use the change in the bar block’s entry count in `tb.bin` for the redraws.
5. At each stop I checked that slot 12 equalled the sum of the block weights in `tb.bin`. I rejected missing or out-of-order marks and checked the screenshot, heap and exit status separately. Keep the local traces private.

I tested repeated visits, unrelated blocks, visits before arming and the upper address boundary with sanitizers. On my host the default build generated identical assembly before and after this change.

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

With 16 buffers I then changed only the mapping slots from eight to six. That left **3,338 bytes** of kernel heap at Document1, up by 2,048, for just two more sector reads in that run. In three subsequent pairs, six mapping slots left at least 3,254 bytes free at the measured checkpoints. Median reads were 5,588 for the save session and 4,642 for the reopen session. I also corrected the line and reopened it on a fourth boot. The screen matched [the earlier correction](images/p7edit.png) exactly.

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

## What extended memory changes

I tried Greg’s idea of keeping more disk buffers in extended memory on an emulated 486 with 4 MiB of RAM. **This is a separate real-mode QEMU test.** Neither of my physical trials has this memory configuration.

I removed `hma=kernel` from the disposable copies so that the kernel stayed within the first MiB that the plugin observes. I held G60, NX49, the 13-page limit, eight mapping slots and the usual ELKS tables constant. The baseline used `xms=off` and 16 external buffers. For the other rows I used `xms=on` and varied `xmsbuf`. I checked the active buffer mode in the running guest.

![ELKS meminfo in a 4 MiB QEMU guest showing 265 KiB of XMS used before Word starts](images/p8xms.png)

*ELKS in QEMU with 256 KiB of XMS buffers. The total shown includes other XMS allocations.*

I measured startup to Document1 and then Alt+F to the fully drawn menu. Each row gives medians where I repeated it. Work and list searches cover startup only.

| Buffer location and size | Runs | Startup reads | Menu reads | Average entries checked per buffer lookup | Estimated work, millions |
| --- | ---: | ---: | ---: | ---: | ---: |
| Conventional, 16 KiB | 3 | 2,832 | 134 | 4.1 | 64.31 |
| XMS, 16 KiB | 1 | 2,642 | 76 | 4.1 | 61.47 |
| XMS, 64 KiB | 1 | 2,254 | 60 | 9.8 | 64.41 |
| XMS, 128 KiB | 1 | 1,562 | 56 | 14.6 | 66.86 |
| XMS, 256 KiB | 3 | 1,214 | 0 | 22.3 | 71.68 |
| XMS, 512 KiB | 3 | 1,200 | 0 | 37.6 | 84.16 |
| XMS, 1,024 KiB | 1 | 1,200 | 0 | 64.5 | 106.92 |

At 256 KiB **all three menu trials needed zero disk reads**. In three separate save and reopen pairs, I counted 16 reads to display the first three letters and 76 from the open File menu to the reopened document each time. One corresponding pair with XMS off took 296 and 2,912 reads. All eight sessions exited cleanly and the files reopened unchanged.

Why does estimated work rise? One contributor is the kernel’s `find_buffer` loop. It walks backwards from the most recently used buffer. I counted one return from the buffer-header lookup per list entry examined, checking that function entries and returns balanced. At 256 KiB, 20,745 lookups examined 461,882 entries. At 1,024 KiB, 22,392 lookups examined 1,443,558 entries. The last doubling saved no startup reads. The best elapsed time will depend on the CPU and the storage device.

## A separate test in the ELKS executable loader

The real-mode ELKS loader reads W16’s own relocation records before W16 loads Word. I rebuilt the archived kernel and checked that the baseline matched the PPC kernel byte for byte apart from its build timestamp. In a separate private QEMU build I reused the decoded DOS header’s storage for up to eight relocation records. The last read stops at the end of each segment’s records.

G60 has 3,714 records in five segments. That part of the loader now requests them in **467 reads**. Many of the original requests were already served from memory.

| G60 with usual buffers, three launches each | Baseline kernel | Batched kernel |
| --- | ---: | ---: |
| Kernel image bytes | 117,752 | 117,896 |
| Calls to block_read through Document1 | 8,772 | 5,637 |
| Calls to readbuf | 21,140 | 14,937 |
| Disk sector reads | 2,832 | 2,880 |
| Median estimated work, millions | 64.32 | 59.75 |

I measured about 7% less CPU work. The image grew by 144 bytes and moved subsequent allocations. I can’t isolate the effect of layout on the extra 48 sector reads. In three further pairs with the batched kernel the median whole save and reopen sessions took 7,052 and 6,278 reads respectively. The files reopened unchanged.

I tested one launch at a time. This experiment leaves the loader’s existing shared state in place. I haven’t tested concurrent launches or installed this kernel on either machine.

## Can I get back to the shell?

I ran this test on a disposable copy of the PPC setup in QEMU, back at 735 KiB with no XMS. I left the kernel and boot options unchanged. At the **local guest console** I stopped the network with `net stop`, kept the shell in memory and launched G60 at 18 pages. I saved the test line, exited, synced the disk and opened Word again without rebooting. Both runs exited with code 0. The file matched all 1,709 bytes and the reopened document matched the reference screen.

![The ELKS prompt echoes ready and accepts another command](images/p8shell.png)

*QEMU after exiting to the original shell. I issued the same command after each exit in the two-launch test and got the same screen.*

After `net start ne0` I checked the process list. The TCP stack, Telnet and FTP were running again in the isolated guest. I haven’t tested a connection from another computer. Stopping the network would disconnect remote sessions. I left both physical systems untouched.

## How much room does networking take?

In a separate comparison I omitted network startup on copies of the disk. I replaced the shell on launch in both rows, using G60 and 13 pages. The usual ELKS table and heap sizes stayed in place. Each row shows three-run medians.

| Network services | Free bytes before launch | Largest free block at Document1 | Startup reads | File menu reads | Whole save session | Whole reopen session |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Started | 439,184 | 5,408 | 2,832 | 114 | 7,066 | 6,172 |
| Omitted | 556,976 | 74,928 | 2,436 | 46 | 5,182 | 4,362 |

Omitting the network freed 117,792 bytes before launch. The shell takes another 66,624 bytes. I checked its two segments with `meminfo -mf` in a separate boot.

![ELKS lists 43,936 bytes of code and 22,688 bytes of data for the shell](images/p8ram.png)

*QEMU with network startup omitted. The memory report includes the running meminfo command.*

## How many pages can I use?

I kept the usual ELKS kernel settings and changed the limit on the number of discardable code segments W16 can keep resident. The segments vary in size. With G60 and NX49, I ran **three save and reboot pairs per row**. The numbers are median 512-byte reads. I replaced the login shell on launch in each case.

| Network | Page limit | To Document1 | First three letters | Whole save session | File menu to document | Whole reopen session |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Running | 13 | 2,832 | 304 | 7,066 | 2,868 | 6,172 |
| Running | 32 | 2,942 | 272 | 7,192 | 2,990 | 6,428 |
| Omitted at boot | 13 | 2,436 | 244 | 5,182 | 1,632 | 4,362 |
| Omitted at boot | 24 | 1,914 | 116 | 3,258 | 880 | 2,972 |
| Omitted at boot | 32 | 1,848 | 70 | 2,804 | 624 | 2,668 |
| Started, then stopped | 13 | 2,436 | 236 | 5,272 | 1,632 | 4,528 |
| Started, then stopped | 32 | 1,848 | 76 | 3,056 | 736 | 2,962 |

The last two rows need **no boot changes**. I stopped networking from the isolated guest console, logged in again after Word exited and restarted the services. On each of these 12 boots I checked the process list before stopping the services, while they were stopped and after restarting them. I checked the reopened screen and all 1,709 document bytes in every pair.

**Raising the limit alone made reopening worse on G60.** With networking active, raising it from 13 to 32 added 256 reads to the whole reopen session. With services stopped, the same change saved 1,566 reads. More code could stay in memory once the network processes were gone.

Compared with leaving the network running at 13 pages, the last row took **75% fewer reads to display `ppc`** and **52% fewer over the whole reopen session**. Both the services and the page limit changed. This is a disk count in QEMU. I still need to time the physical PPC512.

In single pairs at 40 and 48 pages with the network temporarily stopped, startup fell to 1,772 reads but both reopen sessions rose to 3,026. The largest free block fell as low as 1,184 bytes at the checkpoints, compared with 4,848 at 32 pages.

Keeping the original shell changes the result. I ran one save and reopen pair **without rebooting** at each of 13, 18, 24 and 32 pages, again stopping the network temporarily. At 18 pages the two sessions took 4,704 and 4,234 reads, the lowest totals of the four. At 32 pages they took 5,410 and 4,536. I would keep the 18-page option for tests that need to return to the same shell.

## What happens when two kinds of code compete for memory?

W16 loads some of its own routines in groups called banks. When a bank allocation failed, I tried three different ways to make room.

- G60 first releases an idle W16 bank, then tries a discardable application page if needed.
- G68 keeps the general API bank until it has tried the other idle banks. In one networked launch it opened banks 58 times and read 3,170 sectors. G60 opened banks 35 times and read 2,832 sectors. I dropped this approach.
- G69 tries an eligible application page first, only during bank allocation. In three networked save and reopen pairs it took a median 2,428 reads from the File menu to the document, down from 2,868. Total demand loads on the reopen boot went **up** from 327 to 344. The costs of loading different pieces of code vary.

I also tested a possible problem with locking code outside the usual call path. A synthetic test requested memory while a page was still being filled. In four of 16 cases the replacement code tried to release that same page. This test counts attempts. I haven’t seen a live Word failure from this cause.

In G75 and G76 I temporarily pinned the page during the fill. I saw zero such attempts in the same 16 cases for each build. Both builds try an application page first when a bank allocation fails. G75 uses 512-byte bank and file buffers. G76 keeps the original 128 and 256 bytes.

Each build passed seven loader and four compatibility controls. I also tested both at 8, 13 and 18 pages with ten task slots and six mapping slots. All 12 sessions exited with code 0 and passed the heap checks. All six reopened documents matched the original bytes and screen.

## What cut the disk reads for File?

I ran three menu trials per build in QEMU, all with NX49, the usual kernel tables, networking temporarily stopped, the login shell replaced and a 32-page limit. Every build drew the bar once. I counted from Document1 to the matching menu capture, including any activity during the short wait for the screen check. I traced the sectors back to the two executables.

| Build | First choice to release | Bank / file buffer bytes | Bank opens | W16 sectors | Word sectors | Total sectors |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| G60 | Idle bank | 128 / 256 | 4 | 76 | 24 | 100 |
| G65 | Idle bank | 512 / 512 | 4 | 72 | 24 | 96 |
| G69 | Application page | 128 / 256 | 1 | 18 | 16 | 34 |
| G74 | Application page | 512 / 512 | 1 | 18 | 16 | 34 |
| G75 | Eligible application page | 512 / 512 | 1 | 16 | 16 | 32 |
| G76 | Eligible application page | 128 / 256 | 1 | 18 | 16 | 34 |

These are median counts of 512-byte guest sector reads and bank opens. The choice applies when W16 needs room for a bank. In G75 and G76 the page being loaded is ineligible for release. G60 to G65 reduced calls to read bank data from 258 to 68 but saved only four sector reads. G60 to G69 changed just the order of release. That avoided three bank opens and saved **66 sector reads**. Most of the saving came from W16’s own file.

I repeated the [measurement between W16 calls](#how-much-work-does-opening-file-take) three times per build for G60, G75 and G76. At 32 pages with networking stopped the medians were 2.68, 1.40 and 1.51 million weighted instructions respectively. The menu images matched. With 13 pages and both services running the measures point in different directions. G75 used less estimated work between calls than G60 (2.41 versus 2.67 million) but more reads through capture (138 versus 114 in the separate disk trials). In the runs with the extra counter enabled, those read counts were 156 and 114. The exact capture point matters. I need the physical timing to judge responsiveness.

## What if I keep Telnet?

I changed the daemon list on a disposable PPC disk copy. A separate QEMU boot showed the TCP stack and Telnet running, with FTP absent. I kept the normal kernel tables. I haven't tested a remote login during a Word session.

![ELKS ps lists the TCP stack and Telnet in a PC guest](images/p8tel.png)

*QEMU with Telnet as the only network daemon alongside the TCP stack.*

At 13 pages with G60, the median of three pairs was **5,724** reads for the save session and **4,880** for the reopen session. With both services running the figures were 7,066 and 6,172. The extra room helped. Raising the limit to 18, 24 or 32 pages increased both totals in my single pairs at those settings.

## Which build would I try on the PPC512?

I’d start with **G60 and NX49 at 13 pages**, leaving networking and the boot disk configuration alone. I’ll time the same three intervals as in the [G43 video](#what-i-timed-on-the-amstrad). This compares two complete setups. The graphics server changes too, and G43 used 14 pages. In the three instrumented QEMU runs per setup, G43 took a median 84.38 million weighted instructions and 3,320 reads to Document1. G60 took 64.13 million and 2,832 reads.

I compared G60, G75 and G76 with both services at 13 pages, then with services stopped at 32 pages. Each row reports median 512-byte reads across three pairs of boots. The first two intervals are part of the save session.

| Build | Network / pages | To Document1 | First three letters | Whole save session | Whole reopen session |
| --- | --- | ---: | ---: | ---: | ---: |
| G60 | Running / 13 | 2,832 | 304 | 7,066 | 6,172 |
| G75 | Running / 13 | 2,744 | 376 | 6,778 | 5,706 |
| G76 | Running / 13 | 2,730 | 274 | 6,722 | 5,648 |
| G60 | Stopped / 32 | 1,848 | 76 | 3,056 | 2,962 |
| G75 | Stopped / 32 | 1,806 | 56 | 2,936 | 2,830 |
| G76 | Stopped / 32 | 1,806 | 56 | 2,938 | 2,832 |

With both services running at 13 pages, G76 had the fewest reads. G75 took 72 more reads than G60 for the first three letters. At 32 pages with the network stopped, G75 and G76 were within two reads of each other in both sessions. G76 keeps the smaller stack buffers. I’d time the keyboard response before picking a default.

In separate four-boot tests I reopened the line on boot two, corrected a typo with Backspace and saved on boot three, then opened the file again on boot four. I checked G75 and G76 with both services at 13 pages, and G60 and G75 with network startup omitted at 32 pages. I also repeated this test with networking temporarily stopped at 32 pages on G60, G75 and G76. All seven final screens matched [the earlier correction](images/p7edit.png). Each 2,048-byte document matched the file I had saved on the previous boot.

## A low-memory check using the HP disk

I ran one four-boot test per build using the [offline HP filesystem](phase6.md#preparing-the-offline-hp-test), its reduced shell, NX49 and a 14-page limit. This was a **626 KiB PC guest in QEMU**. The table counts demand loads over each boot’s Word session, a different measure from disk reads.

| Build | Save four lines | Reopen | Edit and save | Reopen edit |
| --- | ---: | ---: | ---: | ---: |
| G60 | 1,462 | 812 | 2,184 | 810 |
| G75 | 1,812 | 642 | 2,136 | 636 |

All eight sessions exited with code 0 and passed the heap checks. The 1,713-byte and 2,048-byte documents survived their respective reboots byte for byte. Both final captures matched [the reference edit](images/p4edit.png). This check leaves the physical HP keyboard and the missing shell prompt after exit unresolved. I made no change to the HP.
