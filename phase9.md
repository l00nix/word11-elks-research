# Phase 9 · PPC512 performance and segment arithmetic

[Research log](README.md) · [Physical timing and QEMU baseline](phase8.md) · [Final findings and PPC512 video](README.md#final-findings)

## What happens if I add 8 to a segment?

[Greg suggested](https://github.com/ghaerr/elks/discussions/2855#discussioncomment-20787001) allocating each segment separately. I wrote a [small ELKS program](probe/segpair.c) to check how those allocations behave. I ran the same 2,944-byte program on three fresh QEMU boots per mode. All six passed. The program uses no W16 or Word code.

In real mode, adding eight paragraphs to the start of A addresses byte 128 of A. In protected mode, the value returned by `_fmemalloc()` selects a descriptor. In every pair I saw, **A + 8 was the selector for B**. The kernel need not assign adjacent selectors. The program only prints the sum. It never uses it to access memory.

| 512-byte allocations | A | B | A + 8 | Byte at A, offset 128 | Byte at B, offset 0 |
| --- | --- | --- | --- | --- | --- |
| Real mode | 18a4 | 18c4 | 18ac | 22 | 33 |
| Protected mode | 1150 | 1158 | 1158 | 22 | 33 |

Values above are hexadecimal. I can reach the same byte in both modes by keeping A unchanged and using offset 128.

![Real-mode ELKS console showing separate blocks and three successful pairs](images/p9real.png)

![Protected-mode ELKS console showing A plus eight equals B at every size](images/p9pm.png)

### Repeating the check

I used the [same ELKS revision](https://github.com/ghaerr/elks/tree/585da2068dddb78ec89507e8f0e781f0476ddb7b) with `CONFIG_286_PMODE` off and on, 8 MiB of guest RAM and QEMU’s 486 CPU. I checked the kernel files before booting and confirmed each mode in the serial boot log. The mode caption comes from the test launcher.

```sh
ia16-elf-gcc -mcmodel=small -melks-libc -march=i8086 -mtune=i8086 -Os \
  -Wall -Werror -maout-heap=1024 -maout-stack=2048 segpair.c -o segpair
```

The first version stopped twice during protected-mode cleanup after printing the first pair. I restored ES from DS after the last far access and before releasing either block. The revised version completed all three sizes and returned zero on each boot. I’ll check the lifetime of segment registers as well as the arithmetic in W16.

## Can W16 load the retail file on its own?

[Greg also asked](https://github.com/ghaerr/elks/discussions/2855#discussioncomment-20787078) whether W16 could take over loading. I checked what W16’s ordinary reader would find immediately after each stored segment. For every deferred code segment marked for relocation I bounded the search by the start of the next segment. A conventional table needs a two-byte count followed by eight bytes per record.

| Private input | Deferred segments | Marked for relocation | No room for count | Count zero | Nonempty tables | Records in those tables |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Retail 1.1a | 192 | 115 | 15 | 100 | 0 | 0 |
| Research build with self-loader | 192 | 115 | 14 | 101 | 0 | 0 |
| Research build with ordinary loader | 192 | 115 | 0 | 0 | 115 | 745 |

Simply ignoring the self-loading flag would leave W16 without those ordinary relocation records. The last row is a comparison build. I cannot assume that its tables apply to a user’s own executable.

The two questions are separate. W16 can give each segment it manages an independent allocation. In the current real-mode run, Word’s startup routine asks for two blocks for five preloaded code segments. Before changing their placement I need to account for how that routine locates the individual segments.

### Do the loaded bytes actually differ?

I compared the retail file with the two placements of every deferred segment from my earlier loader-only QEMU run. I applied W16’s ordinary adjustments to exported function entries before comparing. Both placements agreed on all 192 segments.

- All 77 segments without the relocation flag matched the ordinary read.
- All 115 marked for relocation differed. For example, segment 12 would have a zero count in the ordinary reader, yet 53 of its 3,010 bytes differed. Segment 7 matched across all 5,658 bytes. Neither example needed an exported entry adjustment.

This comparison establishes that a simple read misses work. It does not identify the meaning of each changed byte. The [earlier research build comparison](phase4.md) and the retail test use different inputs.

## How does the retail startup routine choose a path?

I repeated the first loader callback in a private 16-bit instruction model. I varied the value W16 supplies for the direct import of `__AHINCR` and changed the later lookup values for `__AHINCR` and `__AHSHIFT` independently. I used three memory layouts and recorded 36 runs in total. The CPU stayed in the same mode throughout. I left the file unchanged.

| Direct import | Runs | Instructions in the loader | Allocation requests | File reads | Resident segments on return |
| --- | ---: | ---: | ---: | ---: | ---: |
| 4096 | 12 | 39,405 | 197 | 3 | 7 |
| 8 | 24 | 42 | 0 | 0 | 1 |

At 8 the routine looked up KERNEL ordinal 170. [Wine’s Win16 export table](https://github.com/wine-mirror/wine/blob/master/dlls/krnl386.exe16/krnl386.exe16.spec#L171) identifies it as `AllocCStoDSAlias`. I tried both a simulated address and a failed lookup. In both cases the startup callback returned without calling the function. Only the original loader segment was marked resident. This would fail my current W16 startup checks.

Changing the direct import alone selected the short path. I saw no CPU mode query in the instructions traced during this callback. The result points to a Win16 selector service and gives me no evidence that this path requires 32-bit execution. The trace ends at the first callback return. It does not establish what happens in a complete protected-mode session.

## Where W16 still assumes real mode

| Area in my G60 build | What I found | What I need to test |
| --- | --- | --- |
| Deferred code | W16 already allocates each page separately. It can round the segment up to an odd value and undo the adjustment when freeing it. | Keep the exact returned selector and store bookkeeping separately. |
| Preloads | Two allocations cover five code segments. I release the three movable ones together after startup. The loader uses metadata immediately before the groups. | Separate the allocation model from the grouped layout before splitting these blocks. |
| Global memory | Handle calculations use odd and even segment values. | Resolve handles through a table and free by the original owner. |
| Executable code | The entry gates and W16’s reloadable code banks need executable memory. Some routines also write through CS. | Check how the protected-mode implementation supplies executable selectors and writable aliases. |
| System calls | The real-mode path installs interrupt handlers and reads the interrupt vector table. | Check the protected-mode routing separately. |

I’ll keep the existing protected-mode guard on this build. The independent allocation test ran under both ELKS kernels. Word on the PPC512 still runs in real mode.

## W16 chooses the startup segments

**G80 reached Document1, opened File and exited cleanly in real-mode QEMU.** I also saved a line and reopened the same file on another boot. This is the original retail executable on a copy of my PPC512 setup. I have yet to time this build on the Amstrad.

![ELKS console showing G80’s separate startup, 199 handles, four resident segments, intact guards and exit code zero](images/p9split.png)

I captured the log in the guest after closing Word. The ordinary W16 fixup counter says zero because Word’s segment routine performs the relocations. I compared the [File menu](images/p7menu.png) with the previous capture. The pixels matched, so I reused the image.

### What changed after Greg’s suggestion?

I split the job in two. W16 decides which segments to load, allocates each one separately and assigns the handles. Word still reads and relocates each requested segment through its own `LoadAppSeg` callback. [Wine’s Win16 loader](https://github.com/wine-mirror/wine/blob/master/dlls/krnl386.exe16/ne_segment.c#L427-L461) also distinguishes startup from the later per-segment requests.

1. I first tried assigning a handle to every segment in a private model. That failed for the data segment. Leaving its handle empty let the callback request memory for it.
2. I then omitted the grouped `BootApp` callback, kept the real-mode import values and loaded data first. I compared the data segment, five preload code segments and two placements of each of the other 192 code segments with my earlier QEMU captures. **All 1,688,582 bytes matched** across 390 requests. I used the earlier addresses and the same simulated lookup answers for this comparison.
3. In G80 I let ELKS choose the actual allocations. At the checkpoint before loading the application entry point, only the loader, data and two fixed code segments were resident. The previous path also loaded three movable segments together and then released them. I can now wait for a call to bring each one in.

This is still a private experiment for a known layout. It uses real-mode address adjustments, still checks the old spacing on disk and changes which callbacks run. Programs that need their own startup callback require separate handling. I have kept the earlier loader available for comparison.

## Does separate startup make the PPC512 workload faster?

I ran three fresh real-mode QEMU boots per build with 735 KiB, networking running, saved settings, NX49 and a 13-page limit. The table shows medians. Work is measured in millions of weighted guest instructions. The [popup interval](phase8.md#how-much-work-does-opening-file-take) ends when the drawing routine returns. The 512-byte sector counts for File extend through screen capture.

| Build | Change | Work to Document1 | Sectors to Document1 | Popup work | File sectors |
| --- | --- | ---: | ---: | ---: | ---: |
| G60 | Phase 8 baseline | 64.13 | 2,832 | 2.67 | 114 |
| G77 | Reuse a validated entry lookup | 63.16 | 2,850 | 2.97 | 194 |
| G78 | Also remember which segments contain exported code | 61.42 | 2,848 | 2.78 | 146 |
| G75 | Phase 8 larger buffers and page replacement change | 57.05 | 2,744 | 2.41 | 156 |
| G79 | G78 with G75’s buffers and replacement policy | 53.48 | 2,680 | 2.15 | 188 |
| G80 | G79 with separate startup | 53.09 | 2,636 | 2.09 | 158 |

**The isolated startup change was small.** From G79 to G80 I saved 44 sector reads and about 0.7% of estimated startup work. The main benefit is that I no longer need a contiguous 27,760-byte movable group. G80 also reduced the W16 file from 271,410 to 270,806 bytes.

Across all the changes from G60 to G80, estimated startup work fell 17% and popup work fell 22%. File took 44 more sector reads. All 18 runs drew the menu bar once, matched the reference menu and exited with code 0. I need the physical timing to judge the tradeoff.

The two smaller changes help explain the CPU measurements. I reduced work in the entry lookup routine from 3.76 to 2.50 million by avoiding a duplicate scan. I added a 32-byte map per module to skip scans for exported functions in segments that have none. Work in that routine fell from 2.03 to 0.19 million between G77 and G78. The larger 512-byte buffers still need more stack than G60’s.

## What happens after a failed load?

G81 checks the loader and data handles after loading the fixed segments, checks the number of owners before allocation and waits for the interrupt router on the error path. I adapted the independent seven-segment program to the new callback order. It verifies nested calls, return values and data at the ends of the loaded blocks.

I ran eight tests on one QEMU boot. The left column on the console is the test number and the right column is the exit status.

![ELKS console with the eight statuses and the final successful three-page run](images/p9recover.png)

| Test | Condition | Result |
| --- | --- | --- |
| 0 | Two pages | Success after 13 loads |
| 1–3 | Fail the data, fixed code or entry segment request, one per run | Each rejected with status 11 |
| 4 | Older test that needs its grouped startup callback | Rejected with status 11 |
| 5 | One page, nested call | Status 14 when the caller could not be discarded |
| 6 | Two pages again | Success with the same log as test 0, byte for byte |
| 7 | Three pages | Success after four loads |

The old program is a real compatibility loss in this experiment. I would keep separate startup opt-in. The repeated success demonstrates recovery for these tests. I have not proved that every error restores every interrupt vector.

## Does the data segment have to be odd?

I removed the address adjustments from deferred code in G83, then from the fixed code, loader and tables in G84. Both reached File. I kept the data segment odd, with space around it. Removing all the adjustments together had stalled G82.

To isolate the data segment I used **one W16 binary** (G89) and changed one test setting. ELKS returned the same allocation each time. Both addresses were inside that allocation. I ran each condition three times in real-mode QEMU with the same saved settings.

| Data segment | Result |
| --- | --- |
| Odd | All three reached the reference Document1 screen, opened File and exited with status 0 |
| Even, one paragraph lower | All three were back at login at both the six- and twelve-second checks |

I also ran the data callback alone at three other pairs of addresses in the private 16-bit model. I varied the imported increment and the returned handle. All 12 odd cases completed. The model stopped all 12 even cases at its read bounds check. This is evidence that the individual loading routine also distinguishes addresses from handles. It does not establish a rule for every segment or every Windows program.

I’ll keep the working real-mode data layout. A protected-mode implementation still needs a way to represent these handles without changing the selector returned by ELKS.

### Can a separate data handle solve it?

I put the handle in the segment table and the address in a separate lookup table before calling the data loader. In the isolated model, both addresses now passed all 390 requests. Each run matched 1,688,582 reference bytes after relocation.

I repeated the address test with that change in G92. All three odd runs reached Document1. **All three even runs now reached application code and displayed the same error.** I checked the screen and W16 state at six and twelve seconds. The even runs stayed at nine loads with zero loader errors. Both conditions used the same W16 file, original Word file, initial data allocation and page limit. I changed only the test setting that selects the address within the allocation.

![Microsoft Word dialog saying Not enough memory to run Word](images/p9data.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU, real mode, G92 with the even data address.*

I checked both G92 placements against the ELKS allocation list. The base was `a02b` and the handle was `040c` in both cases. The 53,840-byte allocation included a 53,760-byte test area with space for the callback stack. At `a02d` there were 32 bytes ahead of the area and 48 behind it. At `a02c` there were 16 ahead and 64 behind. The two placements change both parity and headroom.

The original model used addresses below 640 KiB. To check the actual G92 addresses I had to allow the data read into upper memory. I restricted this exception to the selected base and the initial 48,604 bytes. The model matched the reference bytes at both addresses with the G92 handle.

Word’s message alone cannot tell me whether a memory allocation failed. The isolated test covers loading and relocation. The application also has to work with the resulting data segment after startup.

I repeated one pair with the Win16 increment and shift set to 8 and 3 for the loader alone, and one pair with those values for both the loader and the application. All four runs reproduced the corresponding G92 screens. I kept the CPU in real mode and the grouped startup callback disabled. These controls change the constants without providing actual protected-mode selectors.

I also logged API calls in a separate diagnostic build. On the working path, a call to GlobalHandle identified the data segment and GlobalSize returned 52,704 bytes. At the same point in the even run, the argument identified no known block. Both calls returned zero. Earlier lookups of the even data segment itself had succeeded. The instrumented even run stopped on a blank screen, so I cannot yet connect that lookup to G92’s dialog.

## Which changes would I time on the Amstrad?

I [timed G60 first](#g60-on-the-physical-ppc512) with the network running so I could compare it with [the earlier physical run](phase8.md) without changing the boot configuration. My next candidate for a separate, locally operated trial is G86 with the network temporarily stopped and 32 application pages. I have only tried the second configuration in QEMU.

G86 changes the inner loop of the CRC-32 check that runs when W16 reads one of its own code banks. It uses 8086 instructions and the same 512-byte read buffer as G81. The W16 file remained 270,918 bytes. I ran the compiled loop against a reference implementation on 1,286 inputs, including short final reads and buffers at the end of a segment. The results matched and the stack and saved registers were restored.

### CPU work and reads

I repeated the earlier 735 KiB QEMU test. Each row gives medians from three boots. The work columns use millions of weighted instructions. The File sector count extends through the capture, beyond the popup work interval. Each run drew the menu bar once and produced the [same menu](images/p7menu.png).

| Network / page limit | Build | Work to Document1 | Sectors to Document1 | Popup work | File sectors |
| --- | --- | ---: | ---: | ---: | ---: |
| On / 13 | G60 | 64.13 | 2,832 | 2.67 | 114 |
| On / 13 | G81 | 53.44 | 2,698 | 1.68 | 100 |
| On / 13 | G86 | 50.62 | 2,620 | 1.81 | 174 |
| Stopped / 32 | G60 | 51.79 | 1,848 | 2.68 | 100 |
| Stopped / 32 | G81 | 45.30 | 1,758 | 1.38 | 34 |
| Stopped / 32 | G86 | 44.13 | 1,758 | 1.29 | 34 |

At 32 pages G81 and G86 read the same number of sectors. G86 needed about 3% less startup work and 6% less popup work. At 13 pages G86 reached Document1 with less work, yet File cost 74 more sectors than G81. I can’t infer the time saved on the PPC512 from these counters.

### What happened while typing?

I measured 512-byte sectors on three separate save and reopen pairs per row. Each pair used a fresh guest, saved a line and reopened it on the next boot. The first three letters are part of the save session. I checked the reopened pixels and all 1,709 bytes in each document.

| Network / page limit | Build | First three letters | Whole save session | Whole reopen session |
| --- | --- | ---: | ---: | ---: |
| On / 13 | G60 | 304 | 7,066 | 6,172 |
| On / 13 | G80 | 474 | 6,686 | 5,520 |
| On / 13 | G81 | 412 | 6,606 | 5,664 |
| On / 13 | G86 | 474 | 6,708 | 5,442 |
| Stopped / 32 | G60 | 76 | 3,056 | 2,962 |
| Stopped / 32 | G80 | 56 | 2,882 | 2,786 |
| Stopped / 32 | G81 | 56 | 2,900 | 2,786 |
| Stopped / 32 | G86 | 56 | 2,890 | 2,786 |

With both services running, G86 took 56% more reads than G60 for the first three letters. That matters on a machine where every key can feel slow. Changing both the network state and page limit on G86 cut the first three letters from 474 reads to 56. I checked the guest process list before stopping networking, while it was stopped and after restarting it.

I extended one pair each for G80, G81 and G86 at 13 pages and for G80 and G86 at 32 pages. On a third boot I corrected a typo with Backspace and saved again. On a fourth I reopened the [corrected line](images/p7edit.png). All five final screens matched and the 2,048-byte files survived the last reboot byte for byte.

### Does a higher page limit help with networking running?

I ran the two missing combinations on G86. I used the same kernel, W16, graphics server and saved settings throughout. The page limit is a ceiling on resident application code pages. It does not reserve that much RAM.

| Networking | Page limit | Free bytes before launch | First three letters | Whole save | Whole reopen | Demand loads on reopen |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Running | 13 | 439,184 | 474 | 6,708 | 5,442 | 329 |
| Running | 32 | 439,184 | 536 | 7,374 | 6,182 | 364 |
| Stopped | 13 | 556,960 | 236 | 5,226 | 4,476 | 315 |
| Stopped | 32 | 556,960 | 56 | 2,890 | 2,786 | 146 |

The three middle activity columns count 512-byte sectors. The last column counts application segment loads during the entire reopen session. Each row gives medians from three save and reopen pairs.

**With networking running, raising the limit made all three disk counts worse.** With networking stopped I had another 117,776 bytes available before launch. Raising the limit then cut reads for the first three letters by 76% and reads for the reopen session by 38%. At Document1 the largest free block in the 32-page tests was 2,688 bytes with networking running and 6,816 with it stopped.

I have kept networking and the 13-page limit for the first PPC timing. The 32-page offline test needs someone at the machine to restore networking. I have made no changes to the Amstrad’s network or startup settings for this experiment.

### Does the faster check still reject a damaged bank?

I changed one byte away from the relocation sites in a disposable copy of W16’s own loader bank. I ran the independent seven-segment test with that copy and then with the clean one on the same QEMU boot. I repeated the experiment on a second boot.

![ELKS console showing W16 rejecting bank 14 at stage 4 and the clean control exiting with status zero](images/p9bank.png)

Both times the checksum check rejected the bank at stage 4. Both clean runs passed. I also checked the exact return codes and failure stages for the [eight launches](#what-happens-after-a-failed-load) that followed on each boot.

The outer W16 error says “out of memory” even though I deliberately triggered a checksum mismatch. That misleading diagnostic is separate from the Word dialog in the data address experiment.

## Can I use the original address for every movable block?

I kept the working odd data segment and varied the placement of global memory that Word asked for after startup. I checked each block against W16’s handle table and ELKS’s allocation list. These are real-mode QEMU tests.

In G100 I used one W16 file and changed a single launch setting. All three runs with the five movable blocks at odd addresses reached Document1, opened File and exited with code 0. With the original ELKS addresses, three of the five were even. All three runs showed a blank work area at six and twelve seconds. Placing every block at an even address gave the same result on three more boots.

### Changing one address at a time

I used a second W16 build, G101, to change one of the five blocks per boot. I ran each row and the all-odd control three times. Each allocation included 16 extra bytes. The addresses below are hexadecimal segment values. The handle stayed the same within each row.

| Handle | Block bytes | ELKS base | Control | Test | Result with that one change |
| --- | ---: | --- | --- | --- | --- |
| f000 | 272 | cc2d | cc2d | cc2e | Document1, File, exit 0 |
| f002 | 4,096 | deb8 | deb9 | deb8 | Blank work area |
| f004 | 240 | 3606 | 3607 | 3606 | Partly drawn window |
| f006 | 12,288 | ad4d | ad4d | ad4e | Document1, File, exit 0 |
| f008 | 8,560 | b04e | b04f | b04e | Blank work area |

I saw the same result on all three boots of each setting. All three controls passed. Where the window failed to finish drawing, I compared the six- and twelve-second captures without sending input. I cannot tell from those two frames whether the program would eventually have recovered.

![Partially drawn Word frame with a black rectangle covering the centre of the menu bar and window](images/p9partial.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU, G101, 240-byte block at the allocation base, twelve seconds into the run.*

### Is there a rule that every address has to be odd?

I repeated the three failing cases with 48 extra bytes per block in G102. For one block at a time I tried the first odd address, one paragraph above it (even) and two paragraphs above it (odd). I kept the other blocks at the first odd address. That put the middle address between two controls within the same allocation.

I ran three boots per setting, 21 in all. The shared control and all three upper odd placements reached Document1, opened File and exited with code 0. In this layout the 240-byte block **worked at an even address**. Its earlier failure at the base of the allocation does not establish a general odd-address requirement. The 4,096-byte and 8,560-byte blocks still failed at the middle address. The last case was already back at login when I checked, so I could not verify its live allocation table. I would keep the existing real-mode arrangement while investigating how the application uses each handle. I cannot change an ELKS selector to reproduce this layout in protected mode.

## Can W16 get to a movable entry faster?

The NE entry table groups records into bundles. In G96 I remembered where the first large movable bundle begins, how many code slots precede it and which ordinal starts there. I use this shortcut only after validating the table. Ordinals count gaps and code slots skip them. I compared both lookup methods on synthetic tables with gaps and movable data, and checked that a damaged entry or gate still fails validation.

With networking stopped and 32 pages, median work in the lookup routine fell from 2.09 million weighted instructions in G86 to 0.83 million in G96. Total work to Document1 fell from 44.13 to 42.86 million. File still took 34 sector reads. I used three fresh boots per build. The change added 160 bytes to W16.

With networking running at 13 pages, median startup work fell only from 50.62 to 50.01 million and File rose from 174 to 196 sector reads. At 32 pages with networking stopped, three G96 save and reopen pairs took a median 2,888 and 2,782 reads respectively. I repeated the four-boot correction test on one pair and verified the file and final screen. That leaves little reason to change the first hardware trial.

## Can I reproduce the redraws on current W16 without Word?

[Chad suggested starting with the repaint fix and keyboard test](https://github.com/ghaerr/elks/discussions/2855#discussioncomment-20789977). I adapted the change to [W16 master at 3861c66](https://github.com/astrobleem/elks-w16/commit/3861c66c3ad7ccb156a06ac1e0d69698cdabc036). The [earlier patch](w16/menu.patch) targets my research tree and does not apply directly to this revision.

I used the existing keyboard test with a synthetic Window menu. I opened it with Alt+W and issued six ChangeMenu calls and nine EnableMenuItem calls during WM_INITMENUPOPUP. Those are the [call counts I saw when opening File](phase7.md#one-menu-bar-draw-instead-of-sixteen). I counted the full-width rule W16 draws under the menu bar. Short mnemonic underlines are excluded. The host test uses the real menu code and simulated drawing functions.

| W16 at 3861c66 | Bar draws in three trials | Expanded keyboard checks | Native file bytes |
| --- | --- | --- | ---: |
| Original | 16, 16, 16 | 202 passed, 6 failed | 291,842 |
| With the menu change | 1, 1, 1 | 208 passed, 0 failed | 291,922 |

The extra 80 bytes are for the native build I tested. The keyboard checks passed with address and undefined behavior sanitizers on both hosts. I also checked raw keyboard handling, system keys, menu strings and menu capacity on Linux. The test counts drawing operations. It cannot tell me how fast Nano-X paints a physical display.

The fix skips bar repainting for submenu edits while all popups are closed. It still updates labels, measurements and state. I checked that top-level items and visible popups repaint, including when a change to the document list closes a popup during lookup.

I copied G60, NX49 and the launcher to separate files on the PPC512, read each one back and compared it byte for byte. The saved settings and earlier G43 log matched my baseline. I left networking on and the G43 files in place. The physical comparison includes the graphics server and page limit changes as well as the menu fix.

## G60 on the physical PPC512

**File opened in about nine seconds.** I saw one left-to-right repaint of the menu bar, down from 16 in [the G43 recording](phase8.md#what-i-timed-on-the-amstrad). The longest pause now comes before there is anything new to see.

I timed one complete run per build on the Amstrad PPC512 with the original retail executable, saved settings and networking running. I used the key sounds and the screen because the keyboard was out of view. The elapsed times are rounded to the nearest second.

| From and to | G43 | G60 | Time saved |
| --- | ---: | ---: | ---: |
| Enter to Document1 showing Sec 1 and Col 1 | 3 min 21 s | 2 min 36 s | 45 s |
| Alt+F to the complete File menu including Exit | 21 s | 9 s | 12 s |
| X to the ELKS login prompt | 28 s | 19 s | 9 s |

In the G60 video I submitted the command at about 0:02.6. Both status fields were filled by 2:38.3. I heard the Alt+F sequence around 2:48.6. The first visible change under File was at 2:55.3 and the last shortcut was visible by 2:57.4. That leaves about 6.7 seconds before the first visible change and about 2.1 seconds to finish drawing. I pressed X around 3:00.8 and saw the login prompt by 3:19.7.

![Document1 on the PPC512 with the status fields populated](images/p9ppcdoc.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. PPC512, G60, 2:52 in the recording, during the wait after Alt+F.*

![File menu fully open on the PPC512 with Exit and Alt+F4 visible](images/p9ppcfile.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. PPC512, G60, 2:58.5 in the recording.*

The G60 log recorded 165 demand loads, 1,820 lookups and 20 adjustments. G43 recorded 176, 2,160 and 26. Both passed their heap checks and exited with code 0. The login prompt is expected because I launched with `exec`.

I changed W16, switched the graphics server to NX49 and reduced the page limit from 14 to 13. The timing covers all three changes. The [independent keyboard test](#can-i-reproduce-the-redraws-on-current-w16-without-word) isolates the repaint count. G60 still used the grouped loader. I have tested the later separate allocations in QEMU only.

I want to measure which segments and W16 banks load between the key event and the first visible change. The recording tells me where to look, but it cannot tell me how much of that pause is disk access. This run did not test typing or saving a document.
