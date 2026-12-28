# Word for Windows 1.1a on ELKS

**Development is paused for now.** I got the original Word for Windows 1.1a executable running on my Amstrad PPC512 under [ELKS](https://github.com/ghaerr/elks) and [W16](https://github.com/astrobleem/elks-w16). I typed “Test one small fox”, saved it as `TEST.DOC` and exited Word with status 0.

**[Watch the PPC512 demonstration on YouTube](https://www.youtube.com/watch?v=INOiu3XwW8I)** · [Typing at 2:02](https://www.youtube.com/watch?v=INOiu3XwW8I&t=122s) · [Saving at 4:04](https://www.youtube.com/watch?v=INOiu3XwW8I&t=244s) · [ELKS discussion #2855](https://github.com/ghaerr/elks/discussions/2855#discussioncomment-20833585)

## Final findings

The recording covers **9 minutes 2 seconds** from the launch command through the return to the ELKS login prompt. I shortened 25 waits to make the 5:04 video. The clock below the screen shows the original elapsed time, and the yellow indicator shows when playback speeds up.

My PPC512 had a PicoMEM 2.0, giving it 640 KB of conventional memory plus 64 KB of upper memory. Even with that extra memory, I spent much of the session waiting for Word to load or redraw the screen. Based on this run, I don’t think Word is practical for everyday use at the moment on an 8088/8086 IBM PC/XT-class machine with 512 or 640 KB of RAM.

- **PPC512.** In [earlier timed runs](phase9.md#g60-on-the-physical-ppc512), startup fell from 3:21 to 2:36 and opening File from 21 seconds to about 9. The menu bar redrew once instead of 16 times. In the later video, Word displayed `TEST.DOC` in the title bar after saving. I haven’t verified reopening it on the PPC512.
- **QEMU.** I [reopened a saved document after a reboot](phase5.md#did-the-edit-survive-the-fourth-boot) and verified that the edit survived. [Longer documents exposed scrolling problems](phase7.md#the-longer-document-still-scrolls-incorrectly).
- **HP 200LX.** [Demand loading worked](phase6.md#demand-loading-on-the-hp-200lx) in a small test program. Keyboard input and recovery of the shell prompt remained unresolved. I didn’t verify Word on the physical palmtop.

If I pick this up again, I’d start with a faster machine with more RAM and revisit native Win16 execution as W16’s protected-mode support develops. So far I’ve tested Word in real mode only.

## Five pull requests for W16

I submitted these changes to [astrobleem/elks-w16](https://github.com/astrobleem/elks-w16/pulls).

- [#2 · CGA graphics](https://github.com/astrobleem/elks-w16/pull/2) adds the option to build Nano-X with dynamic clipping regions.
- [#3 · Runtime and build fixes](https://github.com/astrobleem/elks-w16/pull/3) corrects character order, `-u` entry lookup and the native overlay build with regions enabled.
- [#4 · Smaller code banks](https://github.com/astrobleem/elks-w16/pull/4) splits infrequently used W16 code into five banks so less code needs to be in memory at once.
- [#5 · Demand loading](https://github.com/astrobleem/elks-w16/pull/5) adds experimental support for self-loading Windows 2.x programs behind `W16_SELFLOAD=1`, disabled by default.
- [#6 · Menu bar repaints](https://github.com/astrobleem/elks-w16/pull/6) skips redrawing the menu bar when a program changes an item in a closed submenu. It is my [menu repaint fix](phase9.md#can-i-reproduce-the-redraws-on-current-w16-without-word) for current W16 and doesn’t depend on Word.

The video shows an earlier version of the code in #5. In the [Phase 9 prototype](phase9.md#w16-chooses-the-startup-segments), Word’s own routine still read and relocated individual segments. In #5, [W16 reads the relocation tables itself](phase10.md#where-are-the-relocation-records), loads code on first use and discards idle segments when memory runs short. Drawing faults remain, and I haven’t tested printing or spelling.

## Research log

This independent, AI-assisted research log records the experiments, including failures. The project began with [toncho11's suggestion in the ELKS discussion](https://github.com/ghaerr/elks/discussions/2855#discussioncomment-20731612).

**[Phase 10 · A loader inside W16 and what became pull request #5](phase10.md)**

W16 now [reads Word’s own relocation tables](phase10.md#where-are-the-relocation-records) without running Word’s loader. I list the [step times from the video](phase10.md#how-long-did-the-steps-in-the-video-take) and the drawing faults I saw. In QEMU, Word loaded [46 different segments 546 times](phase10.md#why-is-it-still-slow) before the document was ready. Upper memory needs [a recent ELKS kernel](phase10.md#what-else-did-word-need-at-640200).

**[Phase 9 · PPC512 performance and segment arithmetic](phase9.md)**

**[G60 on the physical PPC512](phase9.md#g60-on-the-physical-ppc512)** opened File in about 9 seconds, down from 21. I saw one menu bar repaint instead of 16. Startup still took 2 min 36 s. I left networking running for both tests.

I tried [Greg’s suggestion to allocate segments separately](phase9.md#w16-chooses-the-startup-segments). In my private G80 and later test builds, W16 chooses what to load at startup. The original retail program still handles individual segment reads and relocations. In real-mode QEMU I could open, edit and save a document. [The data address still matters](phase9.md#can-a-separate-data-handle-solve-it). So far I’ve run only the [independent allocation test](phase9.md#what-happens-if-i-add-8-to-a-segment) in protected mode.

**[PPC512 performance tests in QEMU](phase9.md#which-changes-would-i-time-on-the-amstrad)** showed a tradeoff. G86 needed 21% less estimated startup work than G60 with networking on, yet it read 56% more sectors for the first three letters. [Raising the limit from 13 to 32 pages](phase9.md#does-a-higher-page-limit-help-with-networking-running) increased those reads from 474 to 536 with networking on. With networking stopped the same change cut them from 236 to 56.

**[Phase 8 · Real-mode memory and disk reads](phase8.md)**

I timed G43 on the physical PPC512. Word took about **3 min 21 s** to reach Document1 and **21 s** to open File. I counted 16 draws of the menu bar. In a separate QEMU comparison, [G46 drew the bar 16 times and G60 drew it once](phase8.md#how-much-work-does-opening-file-take). Estimated CPU work inside the popup operation fell 45%.

- [Greg’s smaller kernel settings](phase8.md#how-small-can-the-kernel-tables-go) · [Keeping Telnet and FTP](phase8.md#keeping-the-network-services) · [Counting buffer hits](phase8.md#checking-the-counts)
- [Stopping networking temporarily and raising the page limit](phase8.md#how-many-pages-can-i-use) cut reads 75% for the first three letters and 52% for a whole reopen session in the 735 KiB guest.
- [Why W16 opened fewer code banks](phase8.md#what-cut-the-disk-reads-for-file) · [The next PPC512 trial](phase8.md#which-build-would-i-try-on-the-ppc512)
- [Returning to the same shell](phase8.md#can-i-get-back-to-the-shell) · [Four boots with the offline HP filesystem](phase8.md#a-low-memory-check-using-the-hp-disk)
- [XMS buffers on a 4 MiB guest](phase8.md#what-extended-memory-changes) · [Reading relocation records in batches](phase8.md#a-separate-test-in-the-elks-executable-loader)

**[Phase 7 · Improving PPC512 performance](phase7.md)**

On the physical PPC512 I reached [Document1 and the File menu](phase6.md#word-on-the-physical-ppc512) with G27. The delay made Word too slow to use.

On a copy of the PPC disk in **QEMU**, G43 reduced estimated CPU work through Document1 by [66% on first launch](phase7.md#fifteen-matched-trials) and [54% with saved settings](phase7.md#starting-with-saved-settings). With saved settings it also took 242 more disk reads. I have no comparable G27 stopwatch time.

- [Startup patch and host test](w16/README.md#optional-entry-and-bank-loading-experiment) · [CGA drawing](phase7.md#measuring-the-cost-of-drawing) · [One menu bar draw instead of sixteen](phase7.md#one-menu-bar-draw-instead-of-sixteen) · [Menu patch and tests](w16/README.md#optional-menu-repaint-experiment)
- [The cost of typing three letters](phase7.md#how-much-work-does-one-keystroke-cause) · [Disk reads on reopen](phase7.md#where-do-the-reads-go-when-reopening-a-file) · [Comparing 11 page limits](phase7.md#does-keeping-more-pages-in-memory-help)
- [A correction survives the fourth boot](phase7.md#correcting-and-reopening-the-line) · [The scrolling problem remains](phase7.md#the-longer-document-still-scrolls-incorrectly) · [Emulator and physical displays](phase7.md#matching-the-physical-display)

**Phase 6** · [Before and after the scrolling fix](phase6.md#a-stale-line-during-scrolling) · [Optional W16 patch and standalone test](w16/README.md#optional-scrolldc-experiment)

**[Retail Word reached Document1 on my PPC512](phase6.md#word-on-the-physical-ppc512)** and I opened the File menu. Word exited with code 0. Loading and drawing were too slow for practical use. The [HP 200LX input window](phase6.md#keyboard-on-the-physical-hp-200lx) displayed two characters before the test exited with code 13.

[Demand loading passed on the physical HP 200LX](phase6.md). My compact seven-segment test matched QEMU at two and three pages. The [HP console capture](images/p6hptiny.png) shows the two runs. In QEMU I saved a document, exited Word and [reopened it without rebooting](phase6.md#reopening-a-new-file-without-rebooting) on both disk copies.

**Phase 5 · private W16 builds** · [First checks on the PPC512 and its saved disk](phase5.md). On the physical PPC512 I verified [nested calls and repeated demand loading](phase5.md#nested-calls-and-repeated-loads-on-the-ppc512) using an independent 8086 program. In QEMU I [edited and reopened a Word document](phase5.md#did-the-edit-survive-the-fourth-boot) on copies of the PPC system disk, including [a modified guest with network services running](phase5.md#can-networking-stay-up-at-735-kib).

[G27 completed 12 sessions across three fresh 620 KiB trials](phase5.md#repeating-the-four-boots-with-g27). I tested the same Word executable with [a smaller resident W16 graphics implementation](phase5.md#moving-bitmap-copies-out-of-resident-memory). On [a fifth boot at 620 KiB](phase5.md#does-a-second-edit-survive-backspace-and-another-save), the second edit survived, but Word failed while closing. At 735 KiB in the modified guest, all six sessions exited cleanly.

[On a copy of the HP filesystem](phase5.md#keeping-the-hp-filesystems-original-shell), Word saved and reopened four lines after I started a smaller shell in memory. I verified that the original shell on disk stayed unchanged. This used a PC kernel in QEMU. The physical HP still needs a complete keyboard pass before I try Word.

**Phase 4 · private W16 G16** · [Three fresh trials at 620 KiB each passed four QEMU boots](phase4.md#three-fresh-trials-with-the-reduced-shell). I used the original 899,408-byte Word for Windows 1.1a executable unchanged. In each trial I saved four lines, reopened the document, added five characters and reopened the edit. All 12 sessions exited cleanly. [Two more trials with just 1 MiB of guest RAM](phase4.md#all-reduced-shell-four-boot-trials) passed at 620 and 636 KiB.

![Word for Windows 1.1a displaying the edited FOUR.DOC after the fourth boot](images/p4edit.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU. All three fourth-boot screenshots were byte-identical to this [earlier 636 KiB capture](phase4.md#updating-an-existing-document). [Earlier Phase 3 example before editing, 636 KiB](images/p3four.png) · [CGA palette comparison](native.md#experiment-47-why-the-screen-looked-washed-out).*

I used a private 269,278-byte W16 build and [kept a reduced shell running](phase4.md#can-word-return-to-the-console). The [normal test launcher](phase4.md#four-boots-at-620-kib) completed one of three trials at the same memory limit. I also found [a failure on the ordinary loading path](phase4.md#checking-both-loading-paths-again). A separate [second launch without rebooting](phase4.md#removing-extended-ram-from-the-test) failed on exit in the 1 MiB guest.

You can [build and inspect my five-segment test](phase4.md#build-the-five-segment-test-without-word) without Word. I used a private W16 build for the self-loading test and the Phase 4 retail trials.

The [published W16 revision 107](w16/README.md) rejects this executable. [Phase 3](compatibility.md) explains the custom loader, a dropped character and the repeat test. No Word software is hosted here. See the [final findings](#final-findings) for the later physical hardware results.

## Earlier source-build and hardware tests

The earlier QEMU results in this table use the 906,256-byte build from the Computer History Museum source with its custom loader disabled. It [saved and reopened four lines at 620 and 636 KiB](native.md#experiment-57-four-lines-at-620-kib).

| Test environment | Verified | Still open |
| --- | --- | --- |
| QEMU, conventional memory | [Save and reopen at 636 and 639 KiB](native.md#experiment-43-four-document-tests-on-revision-95), [fresh save and reopen at 612 KiB](native.md#experiment-59-what-does-the-missing-file-alert-mean) | [Memory placement](native.md#experiment-53-is-630-kib-enough) and [kernel settings](native.md#experiment-60-buffers-and-kernel-tables) |
| QEMU, kernel in high memory | Revision 71 completed edit, save, exit, reboot, reopen and exit | Longer documents and repeated edits |
| [Physical PPC512](native.md#experiment-21-amstrad-ppc512) | Five loader checks, [demand loading and nested calls](phase5.md#nested-calls-and-repeated-loads-on-the-ppc512) and [a graphical keyboard test](native.md#experiment-45-keyboard-input-on-the-physical-ppc512), [retail Document1 and File menu](phase6.md#word-on-the-physical-ppc512), [typing, saving and exit 0](#final-findings) | Reopen the saved file on the PPC512 and verify its contents |
| HP 200LX | [Headless demand loading and nested calls](phase6.md#demand-loading-on-the-hp-200lx), [console capture](images/p6hptiny.png) | [Complete keyboard sequence and prompt recovery](phase6.md#keyboard-on-the-physical-hp-200lx), then Word |

[Revision 107 W16 patch](w16/README.md) · [CGA pattern comparison](native.md#how-to-see-the-difference) · [25 missing imports in revision 92 for the reference build](native.md#which-calls-still-stop) · [Checking which code can be released](native.md#experiment-37-which-code-can-w16-release) · [Remaining hardware and installation plan](#hardware-and-installation-plan)

[Undo and Undo Undo at 620 KiB](native.md#experiment-58-undo-and-undo-undo) · **Memory tests** · [Releasing idle startup code](native.md#experiment-55-releasing-idle-startup-code) let QEMU reopen a saved file at ten tested memory settings from 612 to 636 KiB. At 608 KiB [the first Open failed and a retry succeeded](native.md#experiment-59-what-does-the-missing-file-alert-mean). W16 recorded one failed bank load.

**Earlier results** · [Stock W16 0.1.2 rejected the private build before execution](#experiment-4-can-w16-load-word) · [Host experiments](loading.md) · [Startup model and import matrix](imports.md)

## Experiment 1. Establish a CGA control

Before introducing Word, I tested a known executable with the stable W16 package. This separates problems with the guest, graphics or loader from problems specific to Word.

![W16 program selector listing the bundled pinball.exe on an emulated monochrome display](images/cga-browser.png)

*QEMU screen capture. The W16 browser opened in monochrome CGA mode and Esc returned to the shell. QEMU displays the 640×200 mode with doubled scanlines.*

For a similar test on a compatible ELKS installation, use the local console. The package includes its own matching Nano-X servers and a small Win16 program.

```sh
ept install w16
export MODE=CGA
cd /lib/w16
meminfo -mf
w16 -n pinball.exe
w16
```

For this offline experiment I staged the files from the [stable EPT index](https://ept-repo.com/index) in a disposable image and checked their sizes and package checksums. The test used ELKS 0.9.2, [W16 0.1.2](https://github.com/astrobleem/elks-w16/releases/tag/v0.1.2) and QEMU 11.1.0 emulating a 486 with 8 MiB, an 8 KiB disk cache and networking disabled. This establishes a software baseline. The target CPUs and their memory layouts still need separate tests.

![ELKS shell showing 380K free before a load check and 27,904 bytes loaded for pinball.exe](images/loader-check.png)

*The shell reported 380K of main memory free before launching W16. The no-execution check loaded three segments, processed 271 fixups and freed the segments. The 27,904 bytes reported for this control exclude W16 and the graphics server.*

## Experiment 2. The cost of a waiting shell

I set the BIOS conventional-memory count to 512 KiB in QEMU before the boot sector ran and verified the ELKS boot banner. The cache was 8 KiB, XMS was off and the extra dmesg buffer was disabled. The W16 browser still opened. The loader test gave two different results on fresh boots.

| Command from /lib/w16 | Result |
| --- | --- |
| `w16 -n pinball.exe` | 253K free before launch. ELKS could not start the W16 runtime (error 12). |
| `exec w16 -n pinball.exe` | Replacing the login shell freed enough memory for the same check. W16 loaded all three segments and returned to login. |

![Load check fails to start W16 with the login shell resident](images/512-shell.png)

![512K boot banner and successful load check after replacing the shell](images/512-exec.png)

This is a useful control for the PPC512. Opening the program selector alone tells us little about how much room remains for an application. The check does not execute Pinball or establish that Word fits.

### Running with graphics

The next command was `exec w16 pinball.exe`. With a 512 KiB BIOS limit, the loader could not connect to Nano-X. On the same disk with the normal BIOS memory setting (639 KiB reported), the game drew its board and Alt+F4 returned exit code 0. This is a reason to record the actual conventional RAM on each machine, even when it also has expanded memory.

| 512 KiB BIOS limit | Normal BIOS setting |
| --- | --- |
| ![W16 cannot connect to Nano-X at 512 KiB](images/512-graphics.png) | ![W16 renders its bundled control on CGA](images/cga-control.png) |

## Experiment 3. Reconstruct the DOS build

I used the museum archive with SHA-256 `b424c3c1c1d7083cc74c9b1b77823eb511739c4237cb7a2f1650b75391f43ff6`. Keep an untouched copy and work on a private duplicate. The archive contains the period tools, including the CSL compiler and the assembler. [Richard Lewis's DOS build notes](https://richardlewis.org/blog/2020/7/31/opus-compiling-word-for-windows-1-1a) provide useful context.

1. Boot [FreeDOS 1.4](https://www.ibiblio.org/pub/micro/pc-stuff/freedos/files/distributions/1.4/) in a separate network-disabled QEMU 486 guest with 32 MiB, JemmEx, 80 file handles and a 4 KiB shell environment. This is the development machine.
2. Put Opus in `C:\OPUS`. Create `C:\BUILD` for objects and `C:\TEMP` for both temporary-directory variables. Put the DOS tools and then the main tools directory on PATH.
3. Copy the supplied fast configuration to `FAST.INI` under the tools directory. Point the source and WordTech paths at the local tree, the build directory at `C:\BUILD` and the output at `C:\OPUS\PROGRAM`. Keep the non-debug full link.
4. The first attempt asked for the 386MAX driver. Remove the 386MAX option (digit 3) to get `OPFL=+fkvls` and omit the MMEM setting entirely. Add `NOAPPLOADER=` to skip custom-loader installation.
5. Run `MAKEOPUS @FAST.INI` from `C:\OPUS\TOOLS`. Check the generated command list in the build directory. In this run the custom-loader postprocessor was absent, the resource step ran, and the compiler produced its first objects.

For the local experiment I split independent compiler and assembler commands from the generated batch across private copies of the FreeDOS guest. The generated resources and compiler options are common to those copies. A serial build can use the original generated sequence.

![FreeDOS reporting compilation progress for one group of modules](images/compile.png)

*FreeDOS compiler progress, including the initialization module. This is a build log. It shows filenames only and contains no source listing.*

### Recovering from a compiler failure

The compiler ran out of conventional memory on `WPROC.C`. The later complaint about a missing intermediate file was a consequence of that failure. The size of the largest executable block mattered even though the guest had 32 MiB of RAM.

| First run | After the retry and link |
| --- | --- |
| ![FreeDOS build log with the compiler out of memory and a missing object](images/compiler-memory.png) | ![Resources written after segment 199, followed by the Windows executable marker](images/resources.png) |

I reduced the file handles to 25 and buffers to eight, set the last drive to C, enabled high DOS with upper memory blocks, moved DOS data and the command interpreter high, and reduced the shell environment to 1,024 bytes. In this disposable FreeDOS guest, the largest executable block grew from 634,144 to 641,008 bytes. Repeating the same compiler command on the unchanged file succeeded. The exact minimum remains unknown.

I collected the 180 C and 44 assembly outputs, then ran the generated link, resource and marking steps together on the leaner guest. LINK reported L4046 about the module and output names. The [W16 host build](https://github.com/astrobleem/elks-w16/tree/v0.1.2/src) subsequently read the internal module name as `MSWORD` from `WINWORD.EXE`. The final file measured **906,256 bytes**.

## Experiment 4. Can W16 load Word?

I copied the private build into a disposable ELKS disk, read it back and compared it byte for byte. I used the same W16 installation as the working CGA control, with the normal BIOS memory setting and no extra Windows libraries. From the guest directory containing the executable, I ran the following check.

```sh
export MODE=CGA
meminfo -mf
w16 -n winword.exe
```

![ELKS W16 reporting no built-in SYSTEM module, listing missing imports and rejecting winword.exe](images/word-check.png)

**W16 rejected the executable during import validation.** The host loader also returned 13 (unsupported imports). The guest never executed a Word instruction. The [header checks](https://github.com/astrobleem/elks-w16/blob/v0.1.2/src/ne.c#L251-L368) had passed. The NE flags were `0x0012`, with no custom loader, protected-mode requirement or 286/386 requirement declared. That says nothing about which instructions an actual 8086-class CPU would encounter.

### Which Windows services are missing?

I ran the [W16 census tool](https://github.com/astrobleem/elks-w16/blob/v0.1.2/tools/w16census.py) against the API table from the same release. To repeat this from a checkout of W16 v0.1.2, replace the example path with the location of your own private build.

```sh
python3 tools/w16census.py --api src/api.c --exports . --detail /private/path/winword.exe
```

| Module | Distinct imports | Missing from built-ins |
| --- | ---: | ---: |
| USER | 147 | 29 |
| GDI | 69 | 19 |
| KERNEL | 47 | 14 |
| KEYBOARD | 3 | 1 |
| SYSTEM | 1 | 1 |
| **Total** | **267** | **64** |

The console lists 16 entries and says 49 more. The [loader](https://github.com/astrobleem/elks-w16/blob/v0.1.2/src/ne.c#L720-L760) remembers only its first 16 distinct missing entries when checking for duplicates. In this build, `USER.235` occurs in segments 187 and 199, outside that initial list. Counting each module and ordinal pair once gives 64.

I grouped the import relocations by the segment containing each reference. The seven segments marked for preloading already reference **62** of the missing entries, including 55 in the automatic data segment. Only `KEYBOARD.4` and `SYSTEM.1` appear exclusively outside that group. A reference in a table does not tell us whether Word would actually call the function during startup. W16 checks all the references before execution.

### Would it fit if the imports resolved?

The [W16 allocation loop](https://github.com/astrobleem/elks-w16/blob/v0.1.2/src/ne.c#L911-L942) allocates every segment at load time. I calculated the following requirements from the NE segment table. The failed guest check stopped before making these allocations.

| Allocation | Bytes |
| --- | ---: |
| Seven segments marked for preloading, including the automatic data segment | 93,488 |
| Other 192 code segments, all marked discardable | 814,416 |
| All 199 segments | 907,904 |
| [Program prefix and environment](https://github.com/astrobleem/elks-w16/blob/v0.1.2/src/kernel.c#L36-L42) | 320 |
| **Minimum for this build under W16 0.1.2** | **908,224** |

That exceeds an entire 640 KiB conventional-memory area by **252,864 bytes** before allowing for ELKS, W16, Nano-X or additional application allocations. The XMS shown in the screenshot cannot directly hold real-mode code for this loader.

To reproduce the calculation, take the larger of each segment's expanded length and minimum allocation. For automatic data, add the stack, round up to an even address and add the local heap. Round each result up to a 16-byte paragraph. In this build segment 199 takes 48,608 bytes including a 14,452-byte stack and a 13,880-byte heap. The same calculation on the Pinball control predicts 27,584 + 320 = 27,904 bytes, matching the guest.

### What to test next

The preload total gives a starting point for an experiment. Even the entry point is in a different segment (186). We still need to measure how much code must stay in memory while a document is being edited.

1. Test eviction, reload and far returns in a small independent program. See Experiment 5 below.
2. Check the first calls reached in the [private startup trace](imports.md). Verify their behavior before attempting to edit or save anything.
3. Recheck in the offline guest. Move to the [PPC512](https://www.homecomputermuseum.nl/en/collectie/amstrad/amstrad-ppc-512/) and [HP 200LX](https://palmtops.net/DOSPALMTOP/hp200lx.html) once there is a viable real-mode path on their pre-286 CPUs.

## Experiment 5. Reloading code at a different address

**The test program completed 21 far calls on unmodified W16 0.1.2.** The test program itself manages the disk reads and relocations. W16 still loads every segment it sees in the NE table.

I built two 166,208-byte test files from the same original [8086 assembly](probe/bank.asm) and [NE generator](probe/build.py). Both carry twenty 8 KiB code blocks. The blocks are mostly padding so the memory cost is easy to measure.

| File | What W16 sees | Result in the 639 KiB guest |
| --- | --- | --- |
| `eager.exe` | Two resident segments and 20 discardable code segments | The no-execution check ran out of memory allocating segment 17. |
| `bank.exe` | Two resident segments with the same 20 blocks stored after them | W16 reported 2,064 bytes including the PSP and environment. The program allocated its own code buffer after launch. |

![ELKS runs both checks and reports an allocation failure for eager.exe and a successful load for bank.exe](images/bank-load.png)

The resident routine reads a block and its relocation record, patches an internal far pointer, calls into the block and checks the returned block number and code segment. It reuses one 8 KiB buffer for blocks 0 through 19. Then it frees the buffer, reserves an 8 KiB spacer to occupy the old address and reloads block 0 in a fresh buffer. Peak extra allocation in that last step is 16 KiB. The test fails if the address stays the same.

![W16 returns zero and the program reports 21 calls with page zero moved from 2F53 to 324F](images/bank-return.png)

*The first attempt with a 256-byte spacer returned 24 because the allocator reused the address. With the larger spacer, block 0 moved from 2F53 to 324F. A separate run with the last block's relocation offset changed from 8 to 7 returned 18 as intended.*

### Repeat the test

Run `python3 /path/to/probe/build.py` on a host with NASM in an empty directory. Copy the two resulting files into the same empty, writable directory in a disposable ELKS guest. Use the filenames exactly as generated. The probe opens its own `bank.exe` and writes `bank.txt`. Use only the pair you just built.

```sh
export MODE=CGA
w16 -n eager.exe
w16 -n bank.exe
w16 bank.exe
cat bank.txt
```

Memory layout affects which allocation fails and which addresses appear. The key result is exit code 0 and two different addresses. The test always returns to resident code before changing the buffer. A general loader must also protect suspended callers, callbacks and pointers stored in application data.

### Keeping the 512 KiB limit in view

With the 512 KiB BIOS limit, even `exec w16 bank.exe` failed to connect to Nano-X before executing the probe. Application code loading alone cannot solve that startup problem.

![ELKS reports 512K of RAM and W16 cannot connect to Nano-X for the small test application](images/bank-low.png)

## Hardware and installation plan

The tests below record where I stopped. The private EPT installation experiment is on hold.

| Target | Checks and prerequisites | Remaining test |
| --- | --- | --- |
| Amstrad PPC512 with PicoMEM | 412 KiB free during preflight. The Nano-X keyboard test displayed `ab3` and exited with code 0. A [separate headless probe](phase5.md#nested-calls-and-repeated-loads-on-the-ppc512) passed nested calls. The [physical menu-key test](phase5.md#physical-ppc512-menu-key-check) passed on repeat with `Ffs+` and exit 0. | Reopen `TEST.DOC` after a reboot and compare the text with the [recorded run](#final-findings). |
| HP 200LX | The input window appeared and the character count check failed. The [published kernel configuration](https://github.com/l00nix/elks-on-hp200lx/blob/175418de208c356711eae7e6e58aadea6e2b930c/configs/hp200lx_newton.config) enables the NE and medium-model loaders but lacks direct console and scancode input used in [W16's CGA build](https://github.com/astrobleem/elks-w16/blob/v0.1.2/docs/build.md). | Keep the shell alive and verify input and exit on the offline image. |
| Private EPT experiment | Only after direct hardware tests. Keep the Word build local and use independently written installation logic or a harmless fixture for any shared package test. | Verify install, launch and removal without disturbing existing W16 files or documents. |

## Research materials

Obtain the source independently from the [Computer History Museum](https://computerhistory.org/blog/microsoft-word-for-windows-1-1a-source-code/) and read the [Microsoft Research License](https://computerhistory.org/blog/microsoft-research-license-agreement-msword-v-1-1a/). It permits noncommercial experimentation and publication of research findings, and prohibits distribution of the software and derivative works. Restricting a server to an internal network does not grant redistribution rights.

This repository contains original notes, reviewed screenshots, independent test sources, and a W16-only patch. Please keep Word source, modified files, build tools, executables, archives and disk images out of issues and pull requests.
