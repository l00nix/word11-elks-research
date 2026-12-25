# Phase 4 · One W16 build for two loading paths

I want to run an unchanged, locally supplied Word for Windows 1.1a executable and keep W16 usable with ordinary Win16 programs. [Phase 3](compatibility.md) proved that a private runtime tailored to a single file could save and reopen a short document. That runtime knew the file name, length, segment numbers and allocation sizes in advance.

For the latest result, see [three fresh trials with the reduced shell](#three-fresh-trials-with-the-reduced-shell). These are private development builds. The [published revision 107](w16/README.md) still rejects self-loading programs. I have not changed the stable ELKS installations or made a Word package.

## Control run

I repeated the [four-line test](compatibility.md#four-lines-after-reboot) on the last 257,778-byte Phase 3 build. I used two separate QEMU boots with a 486 CPU, CGA, 636 KiB of conventional memory, a 24 KiB kernel heap and XMS off. I saved FOUR.DOC, exited Word, synced the disk and booted a copy of that disk. I opened the saved file and exited again.

* All four lines appeared in order. The entire reopened screen matched the earlier [capture](images/p3four.png) pixel for pixel.
* The 1,713-byte document stayed byte-identical. I checked the hashes of the application, W16, Nano-X and the launcher before and after each boot.
* The two sessions recorded 1,052 and 580 segment loads respectively. Both returned 0 and passed the memory guard checks.

## Keeping the ordinary path

I restored the ordinary executable loader and added a private opt-in switch for self-loading programs. It requires real-mode paging diagnostics and a single executable. When I left the switch off, W16 rejected retail Word before its entry point.

![ELKS console showing W16 rejecting the self-loading executable with the opt-in switch off](images/p4off.png)

The first link failed because resident code called a file-opening routine in an unloadable bank. I moved that routine into resident code and kept the linker's check. This first combined build occupies 266,530 bytes on disk. The 8,752-byte increase over the control includes restoring the ordinary loading path. Disk size alone does not tell me how much room remains for documents.

I also checked an existing Pinball executable. The compact research profile reported 11 unsupported imports and refused to start it. Revision 107 produced the same diagnostic log byte for byte. I count this as an existing limitation.

## What changed when I renamed the program?

I ran the same 266,530-byte W16 executable on each fresh test disk. The private test harness checked which program was on the disk by its SHA-256 digest, independently of the filename.

| Input | Filename | Result at 636 KiB |
| --- | --- | --- |
| Retail 1.1a, 899,408 bytes | WINWORD.EXE | Saved and reopened FOUR.DOC on separate boots |
| Same retail file | SAMPLE.EXE | Reached a blank document and exited with code 0 |
| Museum source build with its loader enabled, 899,472 bytes | Both names, separate tests | Reached first-run setup, then stopped at segment 80, 8,638 bytes, with code 14 |
| Museum source build with its loader disabled, 906,256 bytes | WINWORD.EXE | Reached a blank document through the ordinary path and exited with code 0 |

Renaming the file did not explain the different startup results. Both self-loading builds have the same number of segments and the same preload sizes. That makes them useful comparison inputs, but they cannot demonstrate that W16 can discover a different layout.

The two retail sessions recorded 1,158 and 738 loads. Both exited with code 0 and passed the guard checks. The 1,713-byte file stayed byte-identical after reopening, with all four lines in order. The reopened screen matched the [Phase 3 image](images/p3four.png) exactly.

## A keyboard check outside Word

I assembled the [keyboard probe](probe/keys.py) and ran it in QEMU. With paging diagnostics enabled and the self-loader switch off, the two-segment program displayed `ab3` and quit with code 0 when I pressed `q`.

![The independent keyboard test displaying ab3 in the QEMU guest](images/p4keys.png)

I also ran the probe without paging diagnostics on both revision 107 and the combined build. The screens looked identical, but both returned **12**. The [probe](probe/keys.asm) checks that WM_NCCREATE arrived before WM_CREATE. That notification is conditional on paging diagnostics in this profile. A screenshot alone would have missed the failed check.

## Reading the layout from the executable

I removed the checks for one specific file size, segment count, entry segment, data size and list of preload lengths. The private loader now checks the NE tables, computes allocation spans and builds its working copy of the module header in memory. It shares W16's code for adjusting exported entry points and keeps the original file read-only.

The supported layout is narrow. I expect a loader first, contiguous fixed preloads, a group of movable preloads, discardable code and a final automatic data segment. I check the spacing within a group, the total size before reducing it to 16 bits and the location of the entry point. A program with its own loader runs real-mode code. These checks do not isolate the guest from untrusted software. I only test known inputs in disposable offline VMs.

At 636 KiB the 268,626-byte W16 build calculated a fixed preload span of 14,768 bytes and a movable span of 27,760 bytes for both retail Word (899,408 bytes) and the self-loading museum build (899,472 bytes). These spans describe the layout of the two groups. They exclude the loader, data, stack and later allocations. The museum build that previously stopped on segment 80 now reached a blank document and exited with code 0. The ordinary museum build also reached a blank document and exited with code 0. Several parts of W16 changed between builds, so I cannot attribute the difference to a single fix.

Retail Word completed both boots with 983 and 657 loads. It saved a 1,717-byte file and reopened it unchanged. I found the exact 64 bytes of typed text and line endings, including the final CRLF. The whole file can differ between fresh saves. I compare a file with its own copy after reopening.

![Retail Word showing FOUR.DOC, four lines of test text and the 64-character count after a fresh boot](images/p4read.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU, CGA, 636 KiB, XMS off. I captured the character count before Word replaced it with the cursor position.*

## The next memory limit

The callback stack watermark showed 92 bytes touched during each of those retail sessions. I tried a 1,024-byte reserve in place of 4,096 bytes, keeping guard words and checking the return stack on every callback. I kept the separate data growth allowance because Word grew its data segment from 48,604 to 52,704 bytes.

At 620 KiB with a 24 KiB kernel heap, the smaller stack still left Word unable to load segment 197. I then put 4,960 bytes of startup code in a bank that W16 frees before handing over control. Word reached a blank document but stopped on segment 17 during typing. Both tests ended with code 14. I still need a full save and reopen at this setting.

## When a correct screen hides an exit failure

I tightened checks on stored lengths, handles, relocation types and the number of procedure callbacks per load. The 268,770-byte build saved FOUR.DOC at 636 KiB and reopened it on a second boot. The entire screen matched the successful control. When I closed Word, the loader could not supply segment 193. The application stopped at a call depth of ten.

![ELKS log reporting the 7306-byte segment request and exit code 14 after the document was visible](images/p4exit.png)

I booted another copy of the saved disk with the page limit raised from 10 to 14. Everything else in the launcher stayed the same. I verified the same Word, W16 and Nano-X hashes. This time Open and Exit both completed, with 657 loads and exit code 0. FOUR.DOC stayed byte-identical across the original save, failed exit and successful retry. Changing the limit can also change memory placement, so this comparison alone does not establish how many pages were pinned.

## Releasing startup code

I put the code used to start a self-loading application in a separate section of the W16 executable. W16 reads and relocates that section as needed, keeps it in memory during callbacks and releases it after the startup routine returns. A second build included the ordinary startup path in the same section. Neither experiment needed another installed file.

| Startup code released | W16 file size | Loads during save session | Loads during reopen session |
| --- | --- | --- | --- |
| 4,960 bytes | 268,834 bytes | 1,079 | 564 |
| 9,408 bytes | 268,746 bytes | 3,583 | 584 |

These runs used 636 KiB, the 24 KiB kernel heap and the original limit of 10. Both builds passed both boots. The higher load count matters for a slow disk. This count measures calls to load application code and does not measure elapsed time on a PPC or HP.

## A different executable layout

I wrote an independent 8086 test program with five segments. Its fixed and movable preload groups contain 48 and 80 bytes. Its entry point is in segment 4 and its data is in segment 5. I ran it on the same 268,890-byte W16 build used for a new retail test. I used a short filename and supplied no Word files in the test directory.

![The five-segment program completing one demand load and exiting with code zero on ELKS](images/p4mini.png)

W16 discovered both sizes, checked the handles, released the movable group and called the test program to read the entry segment. One demand load, intact guards and exit code 0 establish that this small example works. The example exercises the same restricted layout rules. Other self-loading Windows programs remain untested.

### Build the five-segment test without Word

Download [mini.py](probe/mini.py), [mini.asm](probe/mini.asm) and the optional [neinfo.py](probe/neinfo.py) into the same folder. Run the following in an empty work directory with Python 3 and NASM available. The generator creates a new file in the current directory and refuses to overwrite it.

```sh
python3 /path/to/probe/mini.py
python3 /path/to/probe/neinfo.py mini.exe
```

The second command uses the optional [header reader](probe/neinfo.py). I get 1,296 bytes, five segments, one module reference and the `custom loader` objection. Its exit status of 1 is expected for revision 107. The two host commands build and inspect the file. Running the loader checks requires experimental support beyond that revision.

I used the same generator with `--reject` followed by one name per run. Each output uses the name of its test with an `.exe` extension. Keep the tests in a disposable guest.

| Name | Single change |
| --- | --- |
| `mislen` | Request less space than the stored fixed code length |
| `skip` | Omit the call to adjust entry points after reading the demanded code |
| `kind` | Change the relocation type on an imported function |
| `pointer` | Set the fetch callback just beyond the loader |
| `overlap` | Give the two preload groups the same file start |
| `trailer` | Declare enough relocations to run into the next segment |

I compared all seven generated files byte for byte with the inputs from the [private loader checks](#checks-before-running-the-entry-point). No Word file is needed to build them.

### Inspect a local executable without running it

Use the [header reader](probe/neinfo.py) with the optional `--preloads` argument. I used it on the host, outside ELKS. No W16 build or network connection is needed.

```sh
python3 /path/to/probe/neinfo.py --preloads mini.exe
python3 /path/to/probe/neinfo.py --preloads /path/to/WINWORD.EXE
```

| Local input | Fixed segments | Fixed span | Movable segments | Movable span |
| --- | ---: | ---: | ---: | ---: |
| Five-segment exercise | 1 | 48 bytes | 1 | 80 bytes |
| Retail 1.1a | 2 | 14,768 bytes | 3 | 27,760 bytes |
| Self-loading museum build | 2 | 14,768 bytes | 3 | 27,760 bytes |

For a self-loading file the option asks for up to 254 eight-byte segment records in addition to the two headers. I count the space between rows within each group and exclude the loader and the data segment. A different layout may be outside this reader's scope. An ordinary executable reports `null` for the groups.

The [original exit codes](compatibility.md#check-a-local-executable-without-sharing-it) still describe the revision 107 header check. A self-loader can report both spans and still return 1. An unreadable or unsupported table returns 2. The summary cannot determine the product version, predict available memory or check callbacks and relocations. For example, the `skip` case produces the same spans as the control and fails at runtime. I ran the original 38 checks and 38 more for this option.

## Updating an existing document

I returned to the successful 636 KiB run with the 4,960-byte startup bank. I kept the original disk and continued on a copy. I used the same retail executable, W16 build, keyboard input and display server throughout. Each row begins with a new boot.

| Boot | Keyboard task | Result after closing Word and syncing the disk |
| --- | --- | --- |
| 1 | Type four lines, use Alt-F then A to save as FOUR.DOC | 1,713 bytes |
| 2 | Use Alt-F then O to open FOUR.DOC | Same 1,713 bytes |
| 3 | Open the file, type `edit` and one space before the first word, use Alt-F then S | 2,048 bytes |
| 4 | Open FOUR.DOC again | Same 2,048 bytes, with the prefix in place |

![Retail Word after the fourth boot with edit followed by a space before retail word on elks, and all three following lines intact](images/p4edit.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. This is the reopened document on the fourth boot, QEMU 486, CGA, 636 KiB, XMS off.*

The edited file contains the inserted text and the original four lines in separate regions. Searching for the complete new first line as a contiguous string would have failed. I checked the reopened text area pixel for pixel against the screen just after saving. I also compared the full document bytes across the last two boots. All four sessions returned 0 with the guard checks intact and no reported bank failures. The last two sessions took 777 and 557 loads.

## Reducing the size of individual allocations

A 620 KiB test could not allocate the 14,032-byte graphics bank. I moved image scaling and DIB creation into their own bank. When a later test could not allocate the 11,136-byte document bank, I separated settings work from document handling. I kept the bank code and its relocation records in the W16 file. The linker caught a dependency between the beep handler and the profile code, so I kept those together.

I checked the log even when Word saved a file and returned 0. One save left two failed bank requests and a subsequent build left one. I excluded both from the pass count.

I then tried the 269,226-byte build with a 14-page limit. The kernel heap is a separate setting from the W16 and Nano-X heaps.

| Conventional memory | Kernel heap | First boot | Second boot |
| --- | --- | --- | --- |
| 636 KiB | 24 KiB | Saved, 856 loads | Reopened, 510 loads, exit 0 |
| 620 KiB | 24 KiB | Saved, 2,174 loads | Stopped on segment 80 with three pages resident |
| 620 KiB | 20 KiB | Saved, 1,867 loads | Stopped on segment 80 with three pages resident |
| 620 KiB | 16 KiB | Word reported a window error | No saved disk to reopen |

![The retail program showing Cannot open window during a 620 KiB trial](images/p4window.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. This run used a 16 KiB kernel heap. The dialog alone does not identify the cause.*

I verified each saved file after the second boot, including both failures. Each file still contained the four lines and matched its first-boot copy byte for byte. Changing when W16 releases memory can affect which requests succeed. A smaller kernel heap alone is no guarantee.

## Checks before running the entry point

With a later 269,490-byte build I ran seven inputs from an independent test generator. The five-segment control completed its load and exited with code 0. Six single-change variants stopped before executing the application entry point. They covered inconsistent stored and allocated code lengths, a missing call to adjust entry points, the wrong relocation type, a callback past the end of the loader, overlapping segments and a relocation table that ran into the next segment.

Some checks happen during loader callbacks. The test checks the expected protocol. The loader can still execute arbitrary real-mode instructions. I use local, hash-checked programs in an offline guest.

## Retail save and reopen at 620 KiB

I completed both boots at **620 KiB of conventional memory with XMS off**. I used a 22 KiB kernel heap and a 14-page limit in the same private 269,490-byte runtime used for the seven loader checks. The page limit is a ceiling. W16 often had room for fewer pages.

![ELKS reporting 620K of RAM, 22528 bytes of kernel heap and extended memory disabled](images/p4boot620.png)

*QEMU 486, single console, no network adapter. ELKS reported an unchecked MINIX filesystem on the disposable test disk. I used a copy for the second boot and checked the files separately.*

I selected the following settings on a disposable disk. Each setting was on its own line in the ELKS boot options. These are test conditions. I have not applied them to a PPC512 or HP 200LX.

```text
buf=4
cache=4
task=8
file=32
inode=32
heap=22528
dmesg=0
xms=off
```

1. I checked the local retail executable and runtime hashes, booted ELKS and started the private real-mode W16 build with paging diagnostics and the self-loader enabled.
2. I entered the four test lines, selected Save As with Alt-F then A, entered FOUR.DOC and waited for the summary before pressing Enter.
3. I closed Word with Alt-F then X, checked exit code 0, ran sync and stopped the guest. I compared the document with the expected text, including spaces and CRLF pairs.
4. I booted a copy, chose Open with Alt-F then O, entered FOUR.DOC and waited for the full document. I closed Word, synced again and compared the files.

![Retail Word showing the FOUR.DOC summary dialog over four typed lines during the 620 KiB run](images/p4save620.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. The [reopened display](images/p3four.png) matched the earlier capture pixel for pixel.*

The 1,717-byte file survived unchanged. Both sessions exited with code 0. W16 reported intact guards, with no failed bank loads or dropped messages. I verified the same application, runtime, server and launcher hashes on both disks.

| Conventional memory | Kernel heap | Page limit | Save session | Reopen session |
| --- | --- | --- | --- | --- |
| 620 KiB | 18 KiB | 14 | 1,131 loads | Stopped on segment 193 |
| 620 KiB | 20 KiB | 10 | 1,905 loads | Showed all four lines, stopped on exit at segment 193 |
| 620 KiB | 22 KiB | 14 | 1,203 loads | 742 loads, exit 0 |
| 620 KiB | 24 KiB | 10 | Stopped on segment 80 | No save |
| 628 KiB | 24 KiB | 14 | 1,944 loads | 885 loads, exit 0 |
| 636 KiB | 24 KiB | 14 | 893 loads | 518 loads, exit 0 |

A clean rebuild produced the same W16 file byte for byte. Its SHA-256 is `2af7b3da805250efd1fab5f299b800555d9016cb6483d1bdd1b5df7b9711362a`. The four input files occupied 1,240,176 bytes before filesystem overhead, settings and documents. That includes the user's 899,408-byte retail executable. I have not distributed those files.

### Repeating the 269,490-byte build

I started three fresh trials at 620 KiB with a 22 KiB kernel heap and a 14-page limit, including the success above. Two passed both boots. In the other trial Word wrote the same 1,717 bytes and then stopped while closing on the first boot, at segment 193. I count that as a failure.

I continued both successful trials on copies. Both stopped during Open on boot 3, before I could edit. The 628 KiB run stopped there too. All three requested segment 196 (7,652 bytes) with only four of fourteen pages resident. In each case the document and both settings files were byte-identical across boots 1 and 2. At 636 KiB the same runtime completed all four boots with 893, 518, 690 and 508 segment loads. The final screen matched the [earlier four-boot result](#updating-an-existing-document) pixel for pixel.

## Four boots at 620 KiB

I moved the code that reads and relocates ordinary executable segments into the startup bank. When an ordinary program needs that code again, W16 can reload the bank while keeping the requested segment in memory. The self-loading path can now release 13,024 bytes of startup code, up from 9,904. I also changed the kernel heap to 20 KiB. I kept the 14-page ceiling, CGA, XMS off and the unchanged retail program. These changes together let me finish the [four-boot procedure](#updating-an-existing-document) at 620 KiB.

| Boot | Action | File after sync | Segment loads | Exit code |
| --- | --- | ---: | ---: | ---: |
| 1 | Save four lines as FOUR.DOC | 1,717 bytes | 971 | 0 |
| 2 | Open and read | Same 1,717 bytes | 699 | 0 |
| 3 | Insert `edit` and a space at the start, then save | 2,048 bytes | 950 | 0 |
| 4 | Open and read the edit | Same 2,048 bytes | 645 | 0 |

![Retail Word displaying FOUR.DOC after boot 4 at 620 KiB, with the added prefix and a 69-character count](images/p4edit620.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU 486, 620 KiB conventional memory, 20 KiB kernel heap.*

I compared the displayed text area with the saved view and checked the whole document byte for byte across boots 3 and 4. The four input hashes stayed fixed. The heap guards passed each time. The callback stack check reported 92 bytes touched in all four sessions.

**One of three fresh trials reached boot 4.** On both other trials the save succeeded but the first Open stopped at segment 80 (8,638 bytes) with three of fourteen pages resident. A clean run demonstrates that the edit can survive a reboot. I still need to make it repeatable.

Two independent builds produced the same 269,278-byte W16 executable with SHA-256 `92657df2bbc2bfd7bcd372a10bd0abaa4cc1b21cba7d94255260e31835d64483`. The four input files occupied 1,239,964 bytes before filesystem overhead. The rebuild passed the [seven loader checks](#checks-before-running-the-entry-point). The ordinary keyboard test displayed `ab3` and returned 0 with the self-loader switch both on and off. I also checked that leaving it off still rejects retail Word before entry.

### Does waiting help?

I took one saved disk from a failed reopen trial and checked that all six starting copies were byte-identical. These are six attempts to open an existing document. They are separate from the three trials that started with an empty work directory.

| When I sent Alt-F then O | Four lines displayed | Clean exits | Where the other run stopped |
| --- | ---: | ---: | --- |
| As soon as the blank window matched the reference | 2 of 3 | 2 of 3 | Segment 80 during Open |
| After another 20 seconds | 3 of 3 | 2 of 3 | Segment 193 while closing |

The 1,717-byte document remained identical on every disk. I then tried the extra delay on three fresh disks. All three saved. Two stopped at segment 196 during Open. One opened the file and closed cleanly. I continued that trial on a third boot. The edit reached disk but Word stopped at segment 193 on exit. I have no evidence that a fixed delay makes this reliable.

### How much memory is enough?

I kept the private 269,278-byte W16 executable, its 19 KiB heap and the 14-page ceiling. I changed the conventional memory limit and the **ELKS kernel heap**. These are individual trials with the normal test launcher. The separate parent shell trials follow below.

| Conventional RAM | Kernel heap | Furthest verified result |
| --- | --- | --- |
| 612 KiB | 20 KiB | Stopped at segment 80 before saving |
| 616 KiB | 20 KiB | Wrote 1,717 bytes, stopped at segment 193 on the first exit |
| 620 KiB | 16 KiB | First document window failed with a [window warning](images/p4window.png). I stopped the guest. |
| 620 KiB | 18 KiB | Four clean boots, 1,220 / 749 / 1,123 / 736 loads |
| 620 KiB | 20 KiB | [One complete cycle and two failed repeats](#four-boots-at-620-kib) |
| 620 KiB | 22 KiB | Saved and closed, stopped at segment 196 on boot 2 |
| 628 KiB | 24 KiB | Saved the edit, then stopped at segment 193 during exit on boot 3 |
| 636 KiB | 24 KiB | Four clean boots, 642 / 493 / 675 / 474 loads |

At both 620 KiB with the 18 KiB heap and 636 KiB with the 24 KiB heap I checked the 1,713-byte save and the 2,048-byte edit across reboots. More conventional memory did not consistently predict which requests would succeed. These trials do not establish a minimum RAM requirement.

## Can Word return to the console?

On the HP 200LX the console shell may be process 1. Replacing that shell to gain memory risks losing the prompt when the program exits. I repeated the [parent shell experiment](native.md#experiment-52-can-the-console-shell-stay-running) with retail Word in QEMU. I kept the shell running, launched a child with `/bin/ash /root/wlab/go` on a disposable test disk and measured the largest free block with `meminfo -mf` before launch. The memory command itself occupies space.

| Parent shell | Conventional RAM | Kernel heap | Shell bytes | Largest free block | First save and reopen |
| --- | --- | --- | ---: | ---: | --- |
| Standard ash | 636 KiB | 24 KiB | 66,560 | 424,960 | Stopped at segment 6 |
| Full sash | 636 KiB | 24 KiB | 50,016 | 441,504 | Failed to load a W16 bank, stopped at segment 80 |
| Reduced sash | 636 KiB | 24 KiB | 16,720 | 476,560 | Both exits 0, 937 and 561 loads |
| Reduced sash | 620 KiB | 20 KiB | 16,720 | 464,272 | Both exits 0, 1,477 and 737 loads |

![ELKS memory report in QEMU before starting Word with the reduced shell and 620 KiB of conventional RAM](images/p4shell620.png)

*The kernel reported an unchecked MINIX filesystem on the test image. I used copies and checked the files separately. This is an emulated console. The [PPC network session](native.md#experiment-21-amstrad-ppc512) had a largest free block of 321,664 bytes under different conditions.*

For these runs I requested `init=/bin/sh` and verified the shell occupying that slot. On the two reduced-shell disks I checked the 8,544-byte shell against my local build and kept ash separately for the launcher. I saw [the same process listing](images/shell.png) after the first save on each. The 1,713-byte document was unchanged after boot 2. I have left the shells and boot options on both physical machines alone.

### Reopening an edit with the shell still running

I continued each reduced-shell trial through boots 3 and 4. I added the five-character prefix, saved and closed, then rebooted a copy and opened the edited file. Each 2,048-byte document stayed byte-identical across these last two boots. Both fourth-boot screens matched the [636 KiB reference](images/p4edit.png) pixel for pixel. All eight sessions exited with code 0.

| Conventional RAM | Boot 3, edit and save | Boot 4, check the edit |
| --- | ---: | ---: |
| 620 KiB | 1,198 loads | 766 loads |
| 636 KiB | 776 loads | 531 loads |

### A second launch without rebooting

I went back to copies of the boot 2 disks. In each guest I started retail Word, opened FOUR.DOC, closed Word and ran `sync`, `ps` and `meminfo -mf`. I repeated the launch and the checks at the same prompt. The second program start is a fresh process within the same ELKS boot.

| Conventional RAM | First launch | Second launch | Largest free block before and after |
| --- | ---: | ---: | ---: |
| 620 KiB | 754 loads | 741 loads | 464,272 bytes |
| 636 KiB | 549 loads | 556 loads | 476,560 bytes |

All four opens displayed the expected document and returned 0. Each disk retained the original 1,713 bytes. The measured conventional block returned to its starting size on both machines. This short test would miss a slow leak.

![The 620 KiB guest after its second launch, with process 1 running and a free conventional block of 464272 bytes](images/p4warm.png)

*The XMS line changed from 7,168 KiB before the first launch to 227 KiB after it, even with XMS disabled. I am using the conventional memory rows for this comparison.*

A possible explanation is in the ELKS 0.9.2 source. [The setup header](https://github.com/ghaerr/elks/blob/e7a56a4334e0ef9a2261d1c2de54db31ba40fdf0/elks/include/linuxmt/config.h#L15-L29) says the kernel releases the setup area after initialization. [The memory accounting routine](https://github.com/ghaerr/elks/blob/e7a56a4334e0ef9a2261d1c2de54db31ba40fdf0/elks/arch/i86/mm/malloc.c#L351-L358) still uses a value from that area for the XMS total. I have not traced the exact write that changed this display.

### Removing extended RAM from the test

I repeated the reduced-shell setup with QEMU configured for **1 MiB of physical RAM** instead of 8 MiB. I kept the BIOS conventional memory limits and disabled XMS as before. This removes the extra RAM above 1 MiB while retaining the QEMU 486 CPU and the same CGA display.

![At 620 KiB the one MiB guest reports zero XMS and a largest conventional block of 464272 bytes before starting Word](images/p4noxms.png)

*I checked the guest memory setting in each launch script. The BIOS limit in this capture is 620 KiB.*

On new disks I saved and reopened all four lines at both 620 and 636 KiB. At 620 KiB I measured 1,563 and 735 loads and a 1,715-byte document. At 636 KiB I measured 920 and 558 loads and a 1,713-byte document. The four sessions exited with code 0. Each file stayed identical across its own two boots.

I separately took a copy of the earlier 620 KiB boot 2 disk and ran the two-launch test with 1 MiB. The XMS total started at zero. After Word closed, the screen matched the first exit in the 8 MiB guest pixel for pixel. Both reported the same 227 KiB XMS total seen after the [second exit in the 8 MiB guest](images/p4warm.png). The guest had no RAM above 1 MiB. I cannot use that field to measure memory available to Word.

On this disk the first launch took 735 loads and closed cleanly. The second displayed all four lines but stopped at segment 193 on exit after 758 loads. I compared the 1,713-byte file with the original and found no change. I have not established a cause for this failure.

## Checking both loading paths again

I repeated the four-line test at 636 KiB with a 24 KiB kernel heap, 14 pages and the normal test launcher. I used the same 269,278-byte W16 executable for all three programs. Each started on a fresh disk.

| Program | Size in bytes | Save and first reopen |
| --- | ---: | --- |
| Original retail executable | 899,408 | 647 and 491 loads. Both exits 0. The next two boots also passed with 680 and 455 loads. |
| Museum build with custom loader | 899,472 | 671 and 497 loads. Both exits 0. |
| Museum build with ordinary loader | 906,256 | Saved and exited 0. Open stopped at segment 17 with exit 14. |

The ordinary executable made W16 reload the code that reads and relocates pages. In two trials W16 could not allocate the 13,024-byte startup bank for that work. One stopped on segment 17, the other on segment 196. The same 1,717-byte file opened and closed cleanly on a copy with the earlier 269,490-byte runtime, which keeps those routines resident. This is a regression in an ordinary-program test. I am keeping the retail experiment separate from published W16.

I tried moving the ordinary relocation routines to another bank. The linker detected a direct reference between two banks that can be unloaded, so I discarded that arrangement. Instead, I moved the custom startup code alongside the settings routines. That left a 7,328-byte bank to reload for ordinary programs. The other bank grew from 3,696 to 9,072 bytes.

The resulting 269,334-byte W16 build opened the original failed disk's document on a copy, displayed the entire expected screen and exited 0. The file stayed byte-identical. A second build matched byte for byte. I verified the five-segment exercise, the six rejection tests, the keyboard checks and the default rejection of retail Word. This single successful recovery does not establish that the change works for both loaders under memory pressure.

On a fresh disk I ran the same 269,334-byte build with the ordinary museum executable at 636 KiB. I saved a new 1,715-byte document, closed Word, rebooted a copy and reopened it. Both sessions exited 0 and the document remained byte-identical.

The new bank arrangement still failed a retail regression test. With the 269,334-byte build at 636 KiB, Word saved and closed but stopped at segment 80 during the next launch. At 620 KiB with the reduced shell, the first save also succeeded. The next run reported a failed 7,712-byte W16 bank allocation and stopped at segment 193. Both documents still contained the original 1,713 bytes. I am keeping this build out of the hardware trial.

## Three fresh trials with the reduced shell

My best retail result uses the **private 269,278-byte W16 build**. Each row below starts with a new disk, including the [first reduced-shell trial](#reopening-an-edit-with-the-shell-still-running). All three used 8 MiB of QEMU guest RAM, a 620 KiB conventional limit, XMS off, a 20 KiB kernel heap and a 14-page limit. I kept a 16,720-byte shell as process 1 and ran the launcher as a child.

| Trial | Save | Reopen | Edit and save | Reopen edit | Clean exits |
| --- | ---: | ---: | ---: | ---: | ---: |
| 1 | 1,477 loads | 737 | 1,198 | 766 | 4/4 |
| 2 | 1,385 loads | 744 | 1,182 | 753 | 4/4 |
| 3 | 1,327 loads | 751 | 1,241 | 759 | 4/4 |

I checked all 12 disks against the same retail executable, W16, Nano-X and launcher. On each trial FOUR.DOC stayed at 1,713 bytes across boots 1 and 2. The edited file stayed at 2,048 bytes across boots 3 and 4. I compared bytes and the displayed text, checked the guards, and found no failed bank loads or dropped messages. Each final screen was identical to this earlier capture.

![The four-line document with the five-character prefix after reopening, matching all three trials](images/p4edit.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. The same 69 characters appeared after each fourth boot.*

The launch method matters when comparing the results. The normal test launcher with the same build and 620 KiB limit completed one of three cycles with a 20 KiB kernel heap and two of three with an 18 KiB kernel heap. I kept the [six single-open timing checks](#does-waiting-help) and [two launches in one boot](#a-second-launch-without-rebooting) separate from these counts. The trials do not establish which change in memory placement or timing caused the difference.

### All reduced-shell four-boot trials

I also completed boots 3 and 4 of the [1 MiB tests](#removing-extended-ram-from-the-test). The 620 KiB guest made 1,236 and 787 loads. The 636 KiB guest made 727 and 561. Each reopened its own edited 2,048-byte file unchanged.

| QEMU guest RAM | Conventional limit | Kernel heap | W16 bytes | Complete cycles / attempted | Clean exits |
| --- | ---: | ---: | ---: | ---: | ---: |
| 8 MiB | 620 KiB | 20 KiB | 269,278 | 3/3 | 12/12 |
| 8 MiB | 636 KiB | 24 KiB | 269,278 | 1/1 | 4/4 |
| 1 MiB | 620 KiB | 20 KiB | 269,278 | 1/1 | 4/4 |
| 1 MiB | 636 KiB | 24 KiB | 269,278 | 1/1 | 4/4 |

The first row is the three trials above. Every row used the same private W16 file, unchanged retail input, reduced parent shell and 14-page ceiling. These six successes apply to the four-boot test in QEMU. They do not include the separate 1 MiB second-launch failure or the 269,334-byte experimental build.

### What still needs a physical test?

I need to verify Alt-F on the PPC512, check the HP 200LX keyboard and display, and measure memory from each local console. The QEMU tests used a 486. They cannot establish the speed, keyboard handling or available memory on either target. I will keep the experimental runtime isolated from the standard W16 installation. The [private EPT test](README.md#hardware-and-installation-plan) comes after the hardware checks and uses a copy of Word supplied locally by its owner.
