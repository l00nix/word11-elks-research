# Phase 7 · Why does Word take so long on the PPC512?

[Research log](README.md) · [Physical test](phase6.md#word-on-the-physical-ppc512)

I want to shorten the wait for a usable document and make the File menu respond quickly enough to save one line. My [first run on the Amstrad](phase6.md#word-on-the-physical-ppc512) reached the menu and exited with code 0. The log recorded 213 demand loads and 2,445 entry lookups. It contained no timings.

## Matching the physical display

![Word on the Amstrad PPC512 with Document1 and the File menu open](images/p6ppcfile.jpg)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. Photograph of the PPC512 external display. I also photographed the [first dialog](images/p6ppcname.jpg).*

![Word in QEMU with the File menu open and New highlighted](images/p7menu.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU, G27, 640 × 400 capture. I used this frame as the reference for the File menu.*

## What I measured

I ran the same private G27 build, Nano-X server and original retail executable on a copy of the [modified 735 KiB PPC guest](phase5.md#can-networking-stay-up-at-735-kib). QEMU emulates a 486 here. The network adapter is isolated. Each run starts with a fresh disk copy.

1. Submit the launcher command and wait for the name and initials dialog.
2. Enter synthetic details and wait for the complete Document1 window.
3. Press Alt+F and wait for the File menu. Press X to exit. Verify the log after syncing the guest disk.

I used a host-side QEMU plugin to count executions of translated blocks below 1 MiB. I multiplied each count by the number of instructions in that block. This estimates guest CPU work. An interrupted block can count in full, and instructions have different costs on an 8086. I also read the virtual disk counters. Neither metric predicts elapsed seconds on the PPC.

In my first full G27 run, the interval through Document1 measured 308.45 million weighted instructions. Two W16 functions accounted for about 69% of that estimate. I identified them using the private build's symbols and the loaded addresses of its three resident code segments.

| W16 function | Estimated work through Document1 | What it does |
| --- | ---: | --- |
| `stable_entries` | 117.39 million | Maps an exported entry to a stable address as code moves in and out of memory |
| `load_bank` | 94.18 million | Reads, validates and relocates a group of W16 routines |

The first attempt sent input before Word was ready. I excluded it. A fixed wait after Alt+F also counted extra polling when the menu appeared early. For comparisons I wait for matching screen pixels at all three checkpoints.

## Fifteen matched trials

**G43 cut the median estimate through Document1 by 66% in QEMU.** Opening the menu showed a smaller change, about 19% less estimated CPU work. The menu also required more disk reads, which could matter on a slow drive.

I ran each private build three times. Each row gives the median for each column. CPU estimates are in millions of weighted guest instructions. Disk reads are 512-byte requests at the virtual disk. The first interval includes typing the name and initials. The second starts after the Document1 capture and ends at the matching File menu.

| Build and change from G27 | Through Document1 | Reads | Open File menu | Reads |
| --- | ---: | ---: | ---: | ---: |
| G27, original trial | 303.16 | 4,202 | 13.62 | 160 |
| G38, direct entry lookup | 146.71 | 3,560 | 14.09 | 150 |
| G39, 64-byte CRC table | 229.05 | 3,752 | 12.29 | 200 |
| G40, both changes | 119.41 | 3,686 | 12.05 | 172 |
| G43, direct lookup and 1,024-byte CRC table | 103.28 | 3,530 | 10.97 | 184 |

Through Document1 the G27 estimates ranged from 303.01 to 303.95 million. G43 ranged from 102.90 to 105.46 million. The corresponding menu ranges were 12.37–13.68 and 10.41–11.06 million. I polled the screen every 220 ms and allowed another 150 ms before capture. These intervals include polling and guest activity while waiting. I would give more weight to the larger startup change.

All 15 runs matched the three reference screens pixel for pixel, passed the heap checks and exited with code 0. The median demand-load count for the entire session actually rose from 203 to 209 between G27 and G43. Counting loads alone misses how much work each load requires.

### Two changes in W16

- **Entry lookup.** The loader already validates the entire entry table when it creates the stable addresses. If every movable record has a code slot, I can skip whole bundles and index the requested record directly. A movable data record forces the original walk. The runtime still checks the selected record and the live jump target.
- **Bank loading.** I replaced the bit-by-bit CRC calculation with a table lookup. The check still covers all original entry, payload and relocation bytes before W16 publishes the bank. This increased the private executable from 269,514 to 270,714 bytes including the lookup change.

The [optional patch and host test](w16/README.md#optional-entry-and-bank-loading-experiment) cover these changes for the published W16 tree. The retail self-loader remains private. The [counter source](probe/count.c) uses QEMU plugin API 7 on a single virtual CPU. It creates a fresh private file called `tb.bin` in the working directory. I paused the guest at each checkpoint, copied the counters and subtracted successive snapshots. Each row contains two native 64-bit unsigned integers, weighted work followed by block entries, indexed by the block start address. Only aggregate results appear here.

## Can G43 still save a document?

![QEMU showing PPC.DOC with the text ppc test and the insertion point at column 9](images/p7save.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. G43 on the PPC disk copy in QEMU after saving. The filename identifies the test, not the machine running it.*

I ran a separate two-boot trial without the profiler. I saved `ppc test`, exited, booted from a copy of the saved disk and opened `PPC.DOC`. The 1,713-byte document matched byte for byte. The [reopened screen](images/p6ppcemu.png) matched the earlier G27 capture exactly. W16 recorded 453 demand loads for the save session and 435 for the reopen. Both sessions exited with code 0.

Two G43 builds matched byte for byte. I also ran seven loader controls, four keyboard and launch controls and 300 synthetic bank tests. G43 starts from G27 to isolate the performance changes. It still has the [earlier scrolling defect](phase6.md#a-stale-line-during-scrolling). I am keeping the physical trial to one line.

## Starting with saved settings

I put G43 and its launcher beside G27 in the PPC512 test directory and verified both transfers byte for byte. The machine already had Word settings. That matters when comparing startup times because Word can go straight to Document1.

I repeated the QEMU comparison with those settings in each fresh disk copy. Each guest booted from scratch and skipped the name dialog. I kept the 14-page limit. These are medians of three trials per row, in millions of weighted guest instructions and 512-byte disk reads. All 12 runs reproduced the reference Document1 and File menu screens, passed the heap check and exited with code 0.

| Private W16 build | Through Document1 | Reads | Open File menu | Reads |
| --- | ---: | ---: | ---: | ---: |
| G27 | 192.18 | 3,096 | 12.12 | 128 |
| G43 | 88.28 | 3,338 | 11.55 | 162 |
| G45, speed changes on the [scrolling branch](phase6.md#scrolling-down-and-back-up) | 83.82 | 3,148 | 11.34 | 180 |
| G46, G45 with a second chance for recently used pages | 82.67 | 2,922 | 12.36 | 176 |

G43 reduced the startup estimate by 54% with saved settings. The cost was 242 more disk reads. To find out why, I traced one G27 and one G43 run and mapped the virtual sectors back to the files on each Minix disk. I checked the reconstructed files byte for byte. Reads from the W16 executable rose from 1,036 to 1,274. Reads from Word rose from 1,790 to 1,794. All other reads together stayed at 270.

G46 gives a recently used page another turn in memory when the loader looks for space. It still protects active calls. This reduced the startup read count in these runs, but opening File still took 176 reads. Even small changes in code size can change which pages fit together. I am keeping G45 as the control for drawing tests.

## Scrolling after the speed changes

I saved a 14-line document with G45, restarted the guest and reopened it. The 2,225 bytes matched exactly. Both sessions exited with code 0. On another boot I opened the same file and pressed Down 13 times and Up 13 times.

![Last four lines of NOTES.DOC after moving down in Word](images/p7down.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. G45 in QEMU on the PPC disk copy. The final lines matched the reference.*

![Heading and first three numbered lines shifted upward after moving back up](images/p7up.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. G45 in QEMU after moving back up. Compare the [earlier return to the top](images/p6return.png).*

The heading returned four capture rows higher than when I first opened the document. That corresponds to two CGA scanlines in this doubled capture. I excluded this navigation run from the passes. It used the original graphics server.

## Measuring the cost of drawing

I found a second source of work in the Nano-X CGA driver. Its horizontal line routine calculated the screen address for each full byte. It drew partial bytes one pixel at a time. My experimental server, NX49, calculates the address once per line, writes the full bytes in order and masks the edges to preserve neighboring pixels. It also simplifies single-pixel writes in monochrome mode. The server grew by 112 bytes, from 71,104 to 71,216. I kept the same [palette change](native.md#experiment-47-why-the-screen-looked-washed-out) in both servers.

I compared the extracted routine with a pixel-by-pixel reference on the host under address and undefined-behavior sanitizers. It passed 939,684 monochrome and 474,352 two-bit spans, including single-byte lines, clipped edges and logical operations. The hardware target is monochrome.

For the following **separate set of 15 QEMU runs**, I used saved settings and a 14-page limit. I reduced the screen polling interval and final delay to 15 ms each. I also paused the guest during PNG conversion. These changes reduce the idle activity counted for short operations. Compare rows within this table. Each row shows three-run medians in millions of weighted instructions and 512-byte reads.

| W16 | Graphics server | Through Document1 | Reads | Open File menu | Reads |
| --- | --- | ---: | ---: | ---: | ---: |
| G27 | Original | 191.05 | 3,096 | 10.64 | 112 |
| G43 | Original | 84.51 | 3,320 | 7.58 | 146 |
| G45 | Original | 81.08 | 3,130 | 7.95 | 156 |
| G45 | NX49 | 69.64 | 3,130 | 6.60 | 156 |
| G46 | NX49 | 66.00 | 2,870 | 6.70 | 182 |

With G45 held constant, changing the server reduced the CPU estimate by 14% through Document1 and 17% for File. Both median read counts stayed the same. All 15 trials reached both reference screens and exited with code 0. On G46 with NX49, menu reads varied from 116 to 184. A physical timing still matters here.

I repeated the [scrolling test](#scrolling-after-the-speed-changes) on G45 with 2.5 seconds between arrow keys instead of 1.3. I also tried G45 with NX49 at the original pace. Both produced the same shifted frame. The 14-line document saved and reopened byte for byte in each server configuration. The navigation comparison remains open.

## Where do the reads go when reopening a file?

![Word's File menu in a fresh QEMU guest showing PPC.DOC as recent file number 1](images/p7recent.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU, G46 with NX49 and a 13-page limit, after a fresh boot.*

I typed `ppc test`, chose Save As and saved `PPC.DOC`. Word added the file to its history. In a fresh guest I pressed Alt+F and then 1. The [reopened screen](images/p6ppcemu.png) matched the earlier reference. The document retained all 1,709 bytes. Both sessions exited with code 0. This run started with existing settings. The earlier 1,713-byte file came from a different first-launch test.

Opening that small document required 2,388 sector reads after the File menu. I repeated the reopen with sector tracing. That time I counted **2,398 reads across 480 distinct sectors**.

| File supplying the sectors | Reads |
| --- | ---: |
| Word executable | 1,710 |
| W16 executable | 678 |
| Document | 6 |
| Other | 4 |

Only six reads came from the document itself. I am testing how much of the repeated work I can avoid by keeping the right code in memory. These measurements are from the emulated disk.

## One menu bar draw instead of sixteen

Opening File in G46 called the menu bar drawing routine 16 times. I counted six ChangeMenu calls and nine EnableMenuItem calls. W16 painted the entire bar for each change even when the command was inside a closed submenu.

I changed W16 to update those hidden commands without painting the bar. A top-level change still repaints it, and an open popup still gets its update. I also keep track of any open popup before looking up the command. A change to the list of document windows can close a popup during that lookup and leave a highlight to clear.

I ran three pairs on the PPC disk copy with NX49, saved settings, the 13-page limit and the shorter polling interval. I counted entries to the drawing routine at its first instruction. Both builds reached the [same File menu](images/p7menu.png) in all six runs and exited with code 0.

| W16 | Bar draws for Alt+F | Median CPU estimate for Alt+F | Median reads for Alt+F | Median CPU estimate through Document1 |
| --- | ---: | ---: | ---: | ---: |
| G46 | 16 | 6.51 million | 138 | 64.19 million |
| G60 | 1 | 4.63 million | 134 | 64.21 million |

**The estimated work for File fell by 29%.** Startup was essentially unchanged. G60 took 2,832 reads to reach Document1, up from 2,820. Reopening a document is still expensive. In separate trials, the interval from choosing recent file 1 to the reopened screen took 2,868 reads on G60 and 2,388 on G46. I would check that trade-off before picking a default.

I published the [menu patch and host checks](w16/README.md#optional-menu-repaint-experiment). The public build can run those checks without Word. The private G60 build measured 271,330 bytes. Two builds matched byte for byte. G60 passed seven loader controls and four keyboard and launch checks.

### Does typing resume after Esc?

![Word's Save As dialog over Document1 with ppc test visible in the document](images/p7as.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU running G60 and NX49 on a copy of the PPC disk. The filename field is empty and the text has been entered into the document.*

I launched the test from a separate set of filenames alongside the earlier versions. In one trial I typed directly. In the other I pressed Alt+F and Esc, waited for the original Document1 screen, then typed `ppc test`. I saved using Alt+F, A and the filename `PPC.DOC`. After each save I exited, started a fresh guest and chose recent file 1. Both documents matched their own saved bytes and the reference display. All four sessions exited with code 0. This checks the ordinary keyboard path. The separate case where a document-window change closes a popup still needs a focus test.

## Correcting and reopening the line

![Word in QEMU after the fourth boot, with edit ppc test visible in PPC.DOC](images/p7edit.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. G60 and NX49 in QEMU on the PPC disk copy, with a 13-page limit.*

I extended both trials by two more boots. On the third boot I opened recent file 1 and typed `edix` at the start of the line. I pressed Backspace, typed `t` and a space, then pressed Alt+F followed by S to save. On the fourth boot I opened recent file 1 again. I saw **edit ppc test** both times. The two captures matched pixel for pixel.

| Guest boot | Action | File size after exit | Demand loads, direct start | Demand loads, Alt+F then Esc on first boot |
| --- | --- | ---: | ---: | ---: |
| 1 | Type and save | 1,709 bytes | 395 | 419 |
| 2 | Reopen | 1,709 bytes | 327 | 327 |
| 3 | Correct and save | 2,048 bytes | 449 | 449 |
| 4 | Reopen the correction | 2,048 bytes | 327 | 327 |

I compared each reopened file byte for byte with its own preceding save. I also checked the display because the saved file stored the prefix separately from the original text. All eight sessions passed the heap check and exited with code 0.

### The longer document still scrolls incorrectly

I repeated the [14-line test](#scrolling-after-the-speed-changes) on G60 with NX49. The bottom of the document matched the [reference](images/p7down.png). After 13 presses of Up I got the [same shifted heading](images/p7up.png) as on G45. Ctrl+Home left the screen unchanged. The document retained all 2,225 bytes and Word exited with code 0. I count this as a failed display test.

## How much work does one keystroke cause?

I waited for the same Document1 screen in QEMU, typed `p` and waited until I could see it. I repeated this for the second `p` and then `c`. Each screen matched the reference pixels for the letters entered so far. I checked for each letter every 18 ms and waited another 10 ms before pausing the guest to take the reading. The counts include guest activity while I waited.

Each cell shows the median **millions of weighted guest instructions / 512-byte reads** for that additional letter. I ran three trials per configuration with saved settings on the PPC disk copy.

| W16 | Nano-X | Page limit | First p | Second p | c |
| --- | --- | ---: | ---: | ---: | ---: |
| G27 | Original | 14 | 8.76 / 238 | 5.13 / 92 | 4.27 / 56 |
| G43 | Original | 14 | 2.48 / 206 | 1.25 / 66 | 1.28 / 52 |
| G46 | NX49 | 13 | 2.10 / 180 | 1.25 / 68 | 0.98 / 46 |
| G60 | NX49 | 13 | 2.08 / 180 | 1.30 / 72 | 1.02 / 44 |

G43 is the build I staged on the physical PPC512. In QEMU it took **72% less estimated CPU work** than G27 to display the first letter. The read count fell only 13%. G60 combines several changes. Comparing G46 with G60 shows how little the menu change affected typing. I still need elapsed times from the Amstrad.

### A screen can match before painting finishes

![G43 in QEMU with ppc test saved and most of the menu bar labels temporarily missing](images/p7paint.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. G43 in QEMU during a redraw after saving.*

After each three-letter check I completed the line and saved it. In two of the three G43 runs the screen matched twice, then changed again as I took the capture. The only differences from the [fully drawn screen](images/p7save.png) were in the menu bar. The next Alt+F capture matched across all three runs. All twelve sessions saved the text and exited with code 0. I kept the earlier letter measurements and excluded those two frames as evidence of a completed redraw.

### Which files supply the first three letters?

I ran separate trials with sector tracing enabled. I mapped each read from Document1 through the visible `ppc` back to its file and checked the reconstructed executables against the originals in that guest.

| Trial | Total reads | Distinct sectors | Word executable reads | W16 executable reads |
| --- | ---: | ---: | ---: | ---: |
| G27 | 386 | 192 | 310 | 76 |
| G60, first run | 312 | 188 | 242 | 70 |
| G60, second run | 292 | 170 | 222 | 70 |
| G60, third run | 286 | 164 | 216 | 70 |

On G60 the first letter alone took 182 reads in every trace. Of these, 158 came from Word and 24 came from W16. Across all three letters, the 70 W16 reads in each run covered the same 30 distinct sectors. I want to find out which code I can keep in memory between keystrokes without displacing more of Word.

## Does keeping more pages in memory help?

I varied the page limit from 8 through 18 with G60 and NX49 in QEMU. For each limit I ran one pair of boots with saved settings. I typed `ppc test`, saved the document and exited. On the next boot I opened recent file 1 and exited. I counted disk reads from launch through exit, excluding the later filesystem sync. Both session read counts include startup.

| Page limit | Demand loads across both boots | Save session reads | Reopen session reads | Total reads |
| ---: | ---: | ---: | ---: | ---: |
| 8 | 1,129 | 9,046 | 6,810 | 15,856 |
| 9 | 993 | 8,166 | 6,772 | 14,938 |
| 10 | 872 | 7,476 | 6,100 | 13,576 |
| 11 | 825 | 7,484 | 6,354 | 13,838 |
| 12 | 787 | 7,252 | 6,048 | 13,300 |
| 13 | 724 | 7,414 | 6,152 | 13,566 |
| 14 | 696 | 7,722 | 6,896 | 14,618 |
| 15 | 686 | 7,260 | 6,810 | 14,070 |
| 16 | 698 | 7,484 | 6,972 | 14,456 |
| 17 | 715 | 7,638 | 6,550 | 14,188 |
| 18 | 719 | 7,690 | 6,808 | 14,498 |

The 15-page run had the fewest demand loads. It still required 770 more sector reads than the 12-page run. The 12-page and 13-page totals differed by only 2%. I would repeat those two before choosing a setting. All 11 files retained their 1,709 bytes and reopened to the same screen. All 22 sessions exited with code 0.

## What I need to measure on the PPC512

I staged G43 separately so I can compare it with the [original G27 trial](phase6.md#word-on-the-physical-ppc512) using the same graphics server and 14-page limit. I want two elapsed times, from submitting the command to a usable Document1 and from Alt+F to a fully drawn menu. I will record whether the name dialog appeared and whether the login prompt returned after exit. A one-line save and reopen on the physical machine is still pending.
