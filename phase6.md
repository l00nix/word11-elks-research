# Phase 6 · Word on the PPC512 and input on the HP 200LX

[Research log](README.md) · [Phase 5](phase5.md)

**Retail Word 1.1a reached Document1 on my Amstrad PPC512.** I opened the File menu and exited, but the delays made Word unusable for writing. On my HP 200LX I got as far as a graphical keyboard test. All successful Word save and reopen results on this page come from QEMU.

## Word on the physical PPC512

I used the original 899,408-byte executable, my private G27 W16 build and Nano-X. My photos show the name and initials prompt and, later, Document1 with the File menu open and New highlighted.

| Recording | What I saw |
| --- | --- |
| Launch | The console was still visible at 20 seconds. The screen was partly painted at 30 seconds. At 52 seconds the graphics background was visible with no Word window. |
| First dialog | The OK button was blank at 14 seconds and labelled at 18 seconds. The dialog had disappeared by 50 seconds. At 103 seconds the window still lacked the Document1 title and ruler visible in the later photo. |

These are positions within two separate clips. I cannot time the entire launch or a specific keystroke from them.

After the login prompt returned I retrieved the 618-byte log. W16 recorded **213 demand loads, 2,445 entry lookups and exit 0**. The heap checks passed and W16 reported releasing all 199 segments. I found no `ppc.doc` in the test directory. Saving and reopening on the PPC512 remain unverified.

I want to time loading and relocation separately from screen drawing before another long document trial. The counters cover the whole session. They cannot tell me which operation caused the wait.

## Keyboard on the physical HP 200LX

My first launch returned to the shell. Retrying with `exec` replaced the local shell and overwrote the first log. Freeing the shell's memory may explain why the second launch worked. I have no error from the first attempt to confirm that.

The W16 input window was visible by 12 seconds. I can read `ab` at 24 seconds. At 25 seconds only the cursor remained. The log records exit **13** and release of both segments. I rebuilt the [keyboard probe](https://github.com/l00nix/word11-elks-research/blob/4fa73df/probe/keys.asm#L96-L123) and compared it byte for byte with the staged test. Code 13 means the window was created but the input count differed from three. The test requires `ab3` followed by `q`. I cannot tell whether the third character was pressed or lost.

**Keep the console shell running on this HP.** Before the test, process 1 was the local shell. After the test, Telnet still worked and process 1 was a zombie. No shell remained to print a prompt. My next test will run the probe as a child of the smaller shell on the separate offline image. I will check for the full input sequence, exit 0 and a working prompt before trying Word.

## Demand loading on the HP 200LX

I ran an independent 8086 program on the physical HP 200LX under ELKS 0.9.2 with the HP 4.0 local kernel. I used my private G23 diagnostic build of W16 over Telnet. It skips Nano-X and window creation. No Word files went onto the HP.

The [five-segment exercise](phase4.md#build-the-five-segment-test-without-word) passed on the first run. W16 recorded one demand load, 46 bytes of callback stack use, intact heap guards and exit 0. It freed all five segments. With networking and a Telnet shell running, I measured 276 KiB free before and after.

The bigger [seven-segment test that ran on the PPC512](phase5.md#nested-calls-and-repeated-loads-on-the-ppc512) could not start. It requests a 48 KiB data group. Both page limits failed with startup code 10. I tried again after letting the test take the place of the remote shell. It reached the preload allocation and stopped with code 42. The old diagnostic labels these failures as an invalid executable. Both codes refer to memory allocation. The HP's local shell stayed running.

### Same nested calls in a smaller program

I kept the call sequence and reduced the data group to 4 KiB. The resulting test file is 5,248 bytes. With Python 3 and NASM installed, run `python3 /path/to/probe/mini.py --compact` in a fresh directory. This creates `compact.exe`. I used the name `mini.exe` in a separate directory for the restricted diagnostic loader. The generator and [assembly](probe/mini.asm) are public. The experimental loader is private.

| Available pages | Physical HP, headless G23 | QEMU, graphical G27 |
| --- | --- | --- |
| 1 | Untested | 2 loads, exit 14 |
| 2 | 13 loads, 39 lookups, exit 0 | 13 loads, 39 lookups, exit 0 |
| 3 | 4 loads, 12 lookups, exit 0 | 4 loads, 12 lookups, exit 0 |

The one-page QEMU run is a negative control. A caller still needs its own page while the nested procedure runs. With three pages, W16 can keep all three workers available.

![Physical HP console showing 13 loads with 39 lookups, then 4 loads with 12 lookups and both exits returning zero](images/p6hptiny.png)

*Physical HP 200LX. I displayed the two Telnet test logs on tty1 and captured the console with scrcap using the HP firmware font. This is a 640 × 200 text screen. The test itself draws no windows.*

## Space on the two machines

The HP had 956 KiB free on its 3 MiB filesystem before testing. The four input files for a retail trial total 1,240,197 bytes before filesystem overhead, logs and documents. I kept the installed HP shell and boot configuration intact.

![Physical HP text display with 276 KiB free, an 8192-byte buffer and a 238896-byte free block](images/p6hpram.png)

*Physical HP 200LX, 640 × 200. I sent meminfo output to the local console over Telnet and captured it with scrcap. Networking, the local shell and the remote session were running. These measurements include the memory used to make the observation.*

After saving and checking the loader probes and captures locally, I removed those temporary copies. I verified 595 KiB free with the keyboard kit still on the HP. I kept the 3 MiB offline test image on the development machine.

On the PPC512 I verified the [Alt-F test](phase5.md#physical-ppc512-menu-key-check) before staging the retail trial in a scratch directory. The transfer timed out waiting for its final acknowledgement. I waited for the write to finish and read the complete file back. All 899,408 bytes matched my private original. I verified the private G27 runtime, Nano-X and launcher separately.

## Releasing startup code earlier in QEMU

I tried a small change to the private W16 build. After the executable header has been read, the custom loader can give back the 7,536-byte startup section before opening Nano-X. G28 still releases the separate custom startup section after loading. This changes the order of allocations. The file grew by 64 bytes to 269,578 bytes. Two builds matched byte for byte.

I reran the [612 KiB Save As failure](phase5.md#repeating-the-four-boots-with-g27) from a fresh disk. G28 completed the save, reopen, edit and second reopen with 1,654, 795, 1,338 and 831 loads. I compared the 1,713-byte and 2,048-byte files across the two reopens. All four exits returned zero and the [final screen](images/p4edit.png) matched the reference.

I also started from a copy of the disk just before the [second edit at 620 KiB](phase5.md#does-a-second-edit-survive-backspace-and-another-save). I typed the same correction using Backspace. G28 saved and exited after 1,230 loads. The next boot reopened the same 2,048 bytes and exited after 670 loads. The screen matched the [earlier six-boot capture](images/p5rev.png). These are two successful replays. [Repeating the 612 KiB trial](#repeating-save-as-at-612-kib) exposed another failure.

On the HP filesystem with the original shell as process 1 in QEMU, G28 got past the previous preload failure. It entered Word and then stopped at segment 6 (16,432 bytes) after nine demand loads, before the first dialog. I kept that failure separate from tests with a smaller shell. My seven loader controls and four keyboard and launch controls passed, including rejection of the retail executable without the experimental switch.

### Four boots on two more disks

I ran the same four steps at 620 KiB with G28, a 20 KiB kernel heap and a reduced shell. These runs used QEMU and a PC kernel.

| Disk | Save | Reopen | Edit and save | Reopen edit |
| --- | ---: | ---: | ---: | ---: |
| PC test disk | 1,079 | 670 | 1,052 | 659 |
| Copy of HP filesystem | 1,038 | 728 | 1,188 | 718 |

The numbers count demand loads. All eight exits returned zero. Both disks produced identical files at each stage. I checked the contents after each reopen and compared both final screens with the [reference](images/p4edit.png).

## Rehearsing the hardware tests in QEMU

I used my original retail executable in both guests. I entered `test`, Tab, `tt`, Enter in the first dialog, typed one line, then pressed Alt+F, released both keys and pressed A for Save As. I entered the filename, pressed Enter and accepted the summary with Enter. I exited with Alt+F then X. On a second boot I pressed Alt+F then O, entered the same filename and pressed Enter.

### PPC disk copy

I ran G27 under its staged name `w27` in the [modified 735 KiB guest](phase5.md#can-networking-stay-up-at-735-kib) with isolated networking. I typed `ppc test` and saved `ppc.doc`. W16 counted 448 demand loads on the first boot and 423 on the second.

![QEMU showing the reopened PPC.DOC with the line ppc test](images/p6ppcemu.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU with a copy of the PPC disk.*

### Separate offline HP disk

I made a private 3 MiB copy of the HP filesystem. In this copy alone I kept the original shell as `/bin/ash` and used the smaller shell as process 1. I tested the keyboard probes, sync and reboot in a PC guest. I ran G28 at 620 KiB, typed `hp test` and saved `hp.doc`. W16 counted 811 demand loads on the first boot and 923 on the second.

![QEMU showing the reopened HP.DOC with the line hp test](images/p6hpemu.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU with the offline HP filesystem and PC kernel. The [physical keyboard test](#keyboard-on-the-physical-hp-200lx) used a separate probe.*

Each file was 1,713 bytes and matched its own first save byte for byte after reopening. I checked the visible text, heap guards and all four exit codes. The two images above are 640 × 400 emulator captures. The physical HP console capture at the top is 640 × 200.

## Reopening a new file without rebooting

I started each guest with a fresh disk, saved a new document and exited Word. At the prompt I kept the first log, copied the saved file and ran sync. Then I launched Word again in the same boot, opened the document and exited a second time.

| QEMU guest | First launch | Second launch | File after reopening |
| --- | --- | --- | --- |
| PPC disk, G27, 735 KiB, network services running | 454 loads, exit 0 | 443 loads, exit 0 | PPC.DOC, 1,713 bytes, identical |
| Offline HP disk, G28, 626 KiB, reduced shell | 725 loads, exit 0 | 606 loads, exit 0 | HP.DOC, 1,713 bytes, identical |

The reopened screens matched the two captures above pixel for pixel. I compared each file against its own saved copy. Both contained the typed text at byte offset 384. On the HP disk the largest free block measured 470,416 bytes before the test and after each exit, with meminfo running.

![QEMU console after the second Word exit showing 470416 contiguous free bytes](images/p6warm.png)

*QEMU, PC kernel, offline HP disk after the second exit. I used the individual main-memory regions. The reported 255 KiB of XMS is spurious in this 1 MiB guest, as in the [earlier memory checks](phase4.md#removing-extended-ram-from-the-test).*

## Repeating Save As at 612 KiB

Only **one of three** G28 trials completed all four boots. I verified the same four input files and boot settings in all three. The screen after typing four lines matched pixel for pixel. In both repeats Word returned to the shell before I could confirm the document summary. Neither disk contained FOUR.DOC.

One repeat left no usable exit log. On the other disk W16 reported that it could not load a 7,712-byte section of its own code. It then failed to load Word segment 193 (7,306 bytes) at call depth nine. Three pages were still resident. That run stopped after 1,140 loads with exit 14. I cannot assign the same cause to the run with no log.

## How closely does a PC guest model the HP?

The real HP reported 498 KiB of total main memory in ELKS. In QEMU, setting the PC BIOS memory count to 634 KiB produced the same total, but the layout differed. The PC guest fit the smaller shell's 7,952 bytes of code in a secondary memory region. The HP's corresponding region was only 5,680 bytes. The HP also had 8 KiB of buffers where the guest had 4 KiB.

I estimated a best case of 476,848 contiguous bytes on an offline HP with the smaller shell, assuming the same region boundaries and no networking processes. I lowered the PC guest to 626 KiB. Its main free block measured 470,416 bytes with meminfo running. The adjacent 6,192 bytes used by meminfo bring that to 476,608 bytes after it exits. I still need to measure the offline HP directly.

![QEMU meminfo with a 470416-byte free block and a 16720-byte shell as process 1](images/p6mem626.png)

*QEMU, PC kernel, 626 KiB BIOS setting, separate HP filesystem. The screen shows the guest's 490 KiB total and 877 KiB free on disk.*

### Save, reopen, edit and reopen on the offline disk

I started each trial with a fresh copy of the 3 MiB disk and verified all eight input files. I kept G28, the 16,720-byte shell, the 20 KiB kernel heap and the 14-page limit the same. I changed the PC BIOS memory setting. Each of the last four columns counts demand loads on a separate boot.

| BIOS setting | ELKS total | Largest block during meminfo | Save | Reopen | Edit and save | Reopen edit |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 626 KiB | 490 KiB | 470,416 bytes | 970 | 589 | 895 | 586 |
| 630 KiB | 494 KiB | 474,512 bytes | 846 | 521 | 692 | 552 |
| 634 KiB | 498 KiB | 478,608 bytes | 751 | 482 | 635 | 487 |

All 12 sessions returned zero. I checked the heap guards and compared both saves with their respective reopens. The original file was 1,713 bytes and the edited one was 2,048 bytes. The [edited screen](images/p4edit.png) matched on all three final boots. These are individual trials under a PC kernel. The closest match for the estimated free block was 626 KiB, while 634 KiB matched the HP's total.

### Two repeats and a second edit

I repeated all four boots twice at 626 KiB. Both runs passed. The first counted 955, 586, 903 and 651 loads. The second counted 982, 584, 881 and 584. Including the original trial, that makes 12 clean exits at this setting.

I extended the original 626 and 634 KiB trials by two boots each. I typed `revision 3`, pressed Backspace and entered `2` before starting a new line. Both saved the change and reopened it. At 626 KiB those steps took 1,160 and 589 loads. At 634 KiB they took 717 and 476. All four exits returned zero. The two edited files had the same 2,048 bytes and the [reopened view](images/p5rev.png) matched the earlier reference.

### Can a reservation replace the smaller shell?

I tried reserving 16,448 contiguous bytes for the largest movable startup segment, including alignment. With the full shell on the HP filesystem in the 634 KiB PC guest, G31 used the block once and failed on a later request for segment 6 after 34 loads. G32 kept the same block available after eviction. It used the block seven times, gave it up under memory pressure and failed on segment 6 after 49 loads. Neither reached the first dialog.

The smaller shell costs 16,720 bytes instead of 66,560. I kept G28 and that shell together on the separate offline disk. I made no changes to the installed HP shell.

## Isolating the clipboard calls

One failure at 612 KiB involved both W16 and Word. I tried moving 12 clipboard functions out of the 7,712-byte W16 code section that had failed to load. G33 puts them in a separate 1,584-byte section. The runtime grew by 80 bytes to 269,658 bytes. The existing seven loader controls and four launch and keyboard checks passed.

I wrote an [8086 test](probe/clip.asm) that makes 15 calls through those 12 USER entries. It checks the stack after each call. It opens and empties the test clipboard, checks the empty results, registers a format named ELKS and reads the name back after closing. It also checks that a second open, an extra close and setting data with a null handle fail. It does not test transferring document content.

With Python 3 and NASM installed, run `python3 /path/to/probe/clip.py` in an empty directory. The [builder](probe/clip.py) creates a 1,647-byte clip.exe without Word. Both G28 and G33 resolved all 15 references in QEMU, freed both segments and returned zero.

At 612 KiB, G33 saved the same 1,713-byte file on all three fresh disks. None completed the four boots.

| Trial | Save | Reopen | Edit |
| --- | --- | --- | --- |
| 1 | 1,955 loads, exit 0 | 891 loads, exit 0 | Stopped at segment 5 after 536 loads, before typing |
| 2 | 1,926 loads, exit 0 | Displayed the file, stopped at segment 193 on exit after 859 loads | Skipped |
| 3 | 1,939 loads, exit 0 | Stopped at segment 5 after 536 loads | Skipped |

All three failures returned 14. I checked the file after each one. The saved bytes were intact. I kept G28 on the separate HP disk.

## A stale line during scrolling

I typed a heading, twelve numbered lines and a final line in a new document. After the first screenful, the heading stayed at the top while other lines scrolled past. Opening Save As made the correct top line appear. I checked both saved files. All 14 lines were present in order. Each NOTES.DOC was 2,225 bytes and survived a second boot unchanged. The earlier one-line document on each disk also stayed intact.

**Before** · The heading appears above line 11. Line 10 should be there.

![QEMU with the stale research notes heading above lines 11 and 12](images/p6stale.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU, 626 KiB PC guest with the offline HP filesystem, G28. G27 on the 735 KiB PPC disk copy produced the same screen.*

**After** · Line 10 now scrolls into place above lines 11 and 12.

![QEMU with line 10 at the top, followed by 11, 12 and end of notes](images/p6scroll.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU, 626 KiB PC guest with the offline HP filesystem, G37. The 735 KiB guest matched pixel for pixel.*

### What W16 copied

I reduced the case to six short lines. Word requested a 13-pixel upward shift through USER.221, ScrollDC. The source covered client rows 14 through 52. The clip allowed drawing from row 1. W16 was clipping the destination to the source again, so it only copied rows 27–52 to 14–39. That left the first line untouched.

I changed W16 to move the clipped source, then limit the result to the drawable and its clip. The same call now moves all 39 rows to 1–39. The six-line test changed from `one, four, five, six` to `three, four, five, six`. I used the [ScrollDC parameter descriptions](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-scrolldc) as a reference. My tests cover a one-to-one display context and rectangular clipping. I have not compared every case with historical Windows.

The optional [W16 scrolling patch](w16/scroll.patch) applies after [revision 107](w16/README.md). It changes only the clipping code and its host test. The test follows individual pixels, checking both their destinations and the exposed region over 4,096 combinations. The old implementation failed the destination check. The patched build passed under address and undefined-behavior sanitizers. This small patch does not include the private Word loader.

### Reproducing the difference without Word

I rebuilt the published W16 revision 107 with the [optional patch](w16/README.md#optional-scrolldc-experiment). My first test tried to read the pixels through GetPixel, which this small build omits. I switched to comparing QEMU captures of an [independent 8086 test](probe/scroll.asm). Both builds returned the expected exposed rectangle and exited zero. Only the patched build drew the 40 × 12 black strip in the expected location. The probe and the patch work independently of Word.


## Scrolling down and back up

I reopened NOTES.DOC and pressed Down 13 times, followed by Up 13 times. Before the patch the heading stayed visible at the bottom of the file, and broken pieces of the last lines survived the return to the top. With G37 the two disk copies produced identical screens at all three checkpoints.

![Reopened NOTES.DOC back at the heading and lines 01 to 03 after scrolling down and back up](images/p6return.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU with the PPC disk after scrolling back to the top. The 626 KiB PC guest with the offline HP filesystem matched this capture.*

| QEMU guest with G37 | Create and save | Reopen | Navigate on another boot |
| --- | ---: | ---: | ---: |
| Offline HP disk, 626 KiB | 1,890 loads | 583 | 1,602 |
| PPC disk, 735 KiB | 673 loads | 376 | 734 |

All six sessions returned zero. I compared each 2,225-byte file with its own first save. All 14 lines were present in order. I also checked that each earlier one-line document was intact.

### Why I discarded one run

My first PPC-disk navigation test sent the next keys while Word was still catching up. The last frame showed a dialog. A zero exit in the log belonged to an earlier session. I excluded this run. For the new navigation tests I removed the inherited log from each disposable input, waited for the expected text at each checkpoint and verified the return to the text console before issuing any shell commands. The PPC-disk guest needed two additional five-second waits in each direction.

### Preparing the offline HP test

The G37 runtime measured 269,954 bytes. Two independent builds matched. My seven loader checks and four launch and keyboard controls passed. I also repeated the four-boot edit test at 626 KiB with 963, 579, 850 and 561 loads. The private 3 MiB image with the keyboard launchers left 877 KiB free. I saved and reopened the short document on a copy in QEMU.

The optional timed screen capture runs only on request for a keyboard check. The HP utility refused the PC kernel as expected. Both keyboard probes still displayed the expected characters and exited zero. The physical HP still needs a complete keyboard pass. I left the capture process out of the Word launcher.
