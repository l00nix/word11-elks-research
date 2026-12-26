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
