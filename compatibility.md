# Phase 3. Can W16 run a user’s own copy of Word?

[Research log](README.md) · [W16 patch](w16/README.md) · [Hardware plan](README.md#hardware-and-installation-plan)

[Greg suggested](https://github.com/ghaerr/elks/discussions/2855#discussioncomment-20745592) testing a publisher-supplied executable. I tested [retail Word 1.1a](#retail-word-for-windows-11a) and two builds from the Computer History Museum source in QEMU. Revision 107 rejected both self-loading executables. A [separate W16 experiment](#retail-word-reaches-the-editor) reached the retail editor.

## Two builds, one loader decision

I linked the same 224 objects in FreeDOS and kept two outputs from the resource step. For one I skipped custom-loader installation as in the [reference build](README.md#experiment-3-reconstruct-the-dos-build). For the other I ran the custom-loader step specified in the historical build recipe. Both went through the same final executable marking step. The first output matched my earlier reference byte for byte.

| Microsoft Word for Windows 1.1a research build | File bytes | NE flags | W16 revision 107 |
| --- | ---: | --- | --- |
| Reference | 906,256 | `0x0012` | Reached the editor and accepted `source build` |
| Custom loader | 899,472 | `0x0812` | Rejected by the NE reader before application startup |

![The reference build accepts the words source build in Document1.](images/p3source.png)

*The words in Document1 are synthetic input typed with the emulated keyboard.*

![ELKS console showing W16 rejecting the second local build at ne.c line 278.](images/p3loader.png)

*The compact W16 build reports a line number. In [revision 107](https://github.com/l00nix/word11-elks-research/blob/2952f27/w16/research.patch#L3352-L3354) this branch rejects a custom segment loader.*

### Why the difference matters

The two 64-byte New Executable (NE) headers differ only in the self-loading flag, `0x0800`. Both files have 199 segments, five module references and identical 3,956-byte entry tables. But the loader step changed 198 segment file offsets, 76 stored lengths and 5 minimum allocations. Changing a flag would leave those differences in place. Both executables were tested unchanged after the build.

The same [W16 runtime](native.md#rebuild-check), high-contrast Nano-X server and launch script were copied to separate fresh ELKS disks. I compared all four staged files, including the chosen executable, with the inputs before boot. Each QEMU 486 guest had 636 KiB conventional memory, no networking, translated keyboard input, no mouse and these boot settings.

```text
buf=4 cache=4 task=8 file=32 inode=32 heap=24576 dmesg=0 xms=off
```

The emulator launch command was `./w16 -e -t -P 10 -X winword.exe 2>log`. I checked the initial screen before sending application keys. The rejected run produced neither a successful load report nor an application start event.

### What would count as a retail result?

Record the release and media provenance separately for Word for Windows 1.1a and 1.0a. Check the original executable’s header before launching it and compare the guest copy with the supplied file. Keep registration information and media private. Record any companion files required. For a document test, type a visible marker, save, exit, sync and reopen after a fresh boot. Check the text, the saved bytes, both exits and the W16 diagnostics.

A future EPT installer could take input from media the user is licensed to use. No Word package is available here. Please do not post installation disks, product keys, executables or source files to GitHub.

## Reopening the control document

![Word displays SOURCE.DOC and the text source build after a fresh QEMU boot.](images/p3open.png)

I saved the reference document as SOURCE.DOC, exited Word and ran `sync`. With QEMU stopped I copied the guest disk, then started a new guest from the copy. I used Alt-F, O and the full filename. The 83 × 31 pixel area containing the typed text matched the first session. The 1,711-byte document also matched byte for byte. Both sessions exited with code 0. There were no failed bank loads or dropped messages. The selected executable, W16, server and launcher matched their input files on both disks after exit.

## Check a local executable without sharing it

Run the small [header reader](probe/neinfo.py) on a host with Python 3. Use an installed executable from media you are licensed to use. It opens the file read-only and requests the 64-byte DOS header and the 64-byte NE header. It prints no file path, code, serial number or registration string.

```sh
python3 probe/neinfo.py /path/to/WINWORD.EXE
```

| Exit | Meaning |
| --- | --- |
| 0 | No objection among the header fields checked. Segment data, relocations and imports still need testing. |
| 1 | One or more settings conflict with the revision 107 application loader. |
| 2 | Read error or unrecognized input. A disk image or a compressed installer file is not an installed executable. |

The script cannot authenticate a product or version. The two builds above give exits 0 and 1 respectively. I ran 38 local checks, including real executable headers, synthetic boundary cases and invalid inputs. The script never starts Word. There is no network step.

### What changes with a custom loader?

[Chapter 24 of the Windows 3.1 SDK](https://bitsavers.trailing-edge.com/pdf/microsoft/windows_3.1/Microsoft_Windows_3.1_SDK_1992/PC28915-0492_Programmers_Reference_Volume_1_199204.pdf#page=451) describes an agreement between Windows and an application's own segment loader. Windows invokes the application's startup, segment loading and exit procedures and supplies services such as allocation. A loader that assumes ordinary segment records would miss that agreement.

Both of these private builds declare Windows 2.03 in the NE header. Both have first-segment relocations for pointers at offsets 4, 8 and 24, corresponding to the three application callbacks in that later manual. These are structural observations. They do not prove that the earlier protocol is identical or that any particular retail release used it.

## An independent self-loader test

**A Win16 test program can run the three application callbacks under W16.** The driver supplies the missing services. Launching the self-loading file directly still fails in revision 107.

![W16 rejects SLAPP.EXE directly, then SLTEST.EXE reports a reload at a different address and exits with code 0.](images/sltest.png)

The [driver](probe/sltest.asm) opens one small [synthetic application](probe/sload.asm). It converts three eight-byte disk rows into ten-byte memory rows with room for handles, verifies its copy of the loader and binds the three known callback addresses. The loader requests memory and reads its own segments using the guest file handle. The driver checks the owner, resolves entry 1 at a nonzero offset and verifies that entry 2 and segment 4 fail. It executes a marker routine, discards the block and occupies the released space. The next load must run at a different address and return the same marker. A second check compares the stack pointer and a guard word after the calls.

The driver uses its existing stack and fixed memory blocks, with a zero size shift and a single movable entry. It puts the allocation, entry lookup and ownership callbacks at offsets 16, 20 and 36 in the first segment, following the SDK table. The owner field is local bookkeeping. Error cases end the task and rely on task cleanup. This test does not implement a general relocation reader, a separate startup stack or loading from commercial media.

### Reproduce the test

Use an empty host directory, Python 3, NASM and the [generator](probe/sltest.py) with both assembly sources beside it. Run `python3 /path/to/probe/sltest.py`. Copy only its two generated test files into a disposable ELKS guest with the experimental runtime. I used revision 107, translated input and the normal QEMU BIOS memory setting for this independent test.

```sh
export MODE=CGA
w16 -e -t -P 2 -X slapp.exe 2>first
w16 -e -t -P 2 -X sltest.exe 2>log
cat first
cat log
```

The first command tests the unmodified synthetic input directly. The second command runs the driver. The `-e` option is for QEMU's debug port. The driver must print PASS and exit 0.

For each negative control, use a fresh directory and add `--reject` and one case name to the generator command. **Run only sltest.exe on the negative cases.** The test file is a callback fixture and has no independent application startup routine. All seven negative cases stopped without a PASS line.

| Generator case | Change in the test file | Driver exit |
| --- | --- | ---: |
| `flags` | Missing self-loader flag | 13 |
| `size` | Wrong loader length | 17 |
| `loader` | Altered loader marker | 26 |
| `segment`, `offset` | Incorrect movable entry destination | 46 |
| `short` | Final code byte missing | 46 |
| `code` | Changed return marker | 51 |

## Direct callbacks in a test build of W16

I moved the driver’s role into a separate IA-16 test build. **The native test now calls the independent loader without SLTEST.EXE.** It accepts only the synthetic test layout and its known loader code. Revision 107 still rejects self-loading applications. This experiment does not run Word.

![A short input stops with code 32. In the same ELKS boot the intact fixture reloads code at two addresses and exits with code 0.](images/slretry.png)

In the first run I left out the final byte. I then replaced the short file with an intact test file and started a new process on the same guest. The marker ran in segments 00A7 and 00A9 and returned 7351 hex both times. I checked the stack segment, stack pointer and guard words after each callback. The test uses a 1,024-byte startup stack and a 160-byte information block. The displayed file handle belongs to the guest.

| Independent input | Native test exit |
| --- | ---: |
| Original fixture | 0 |
| Missing flag, wrong length, or altered entry destination | 11 |
| Changed loader | 12 |
| Short read | 32 |
| Changed marker code | 33 |

The test runtime grew from 257,762 to 260,530 bytes on disk. Its five NE segment allocations plus requested heap and stack grew from 216,464 to 218,944 bytes. Neither figure measures peak memory use. The test starts no graphics server.

### Rebuild the native test

Use a separate, disposable copy of the [revision 107 source tree](w16/README.md#host-build) after applying the research patch. Keep the normal build for Word. Generate the intact SLAPP.EXE with [sltest.py](probe/sltest.py) in an empty host directory. From this repository run the following command, substituting the two scratch paths.

```sh
python3 w16/selftest/stage.py /scratch/w16-revision107 /scratch/slapp.exe
```

The [staging script](w16/selftest/stage.py) checks the four source files it edits and the synthetic file against fixed SHA-256 digests. It installs the [test code](w16/selftest/slfixture.h) and generates a comparison table. It refused a short input and an already staged tree with Python assertions disabled. Repeat the same clean IA-16 build. My second build matched the tested file byte for byte.

In a disposable ELKS guest put the dedicated runtime and the generated slapp.exe in the current directory. Use the program name exactly as shown. The emulator command is `./w16 -e -t -P 2 -X slapp.exe 2>log`. Inspect `cat log`. This special build has no general application interface. It uses three private callbacks and fixed blocks. It tests a single movable entry and a controlled discard. It does not implement Windows' general movable handle table.

## The custom loader in a host simulator

I ran the startup and segment-loading procedures from the 899,472-byte research build in a private 16-bit Unicorn model. I did not enter the editor. This test ran on the host, outside W16 and QEMU.

The first request was for 923 units of 16 bytes. A read of 14,768 bytes supplied the next two segments. The first call I observed to an unresolved W16 import was **KERNEL.110, PatchCodeHandle**. The Windows [loader documentation](https://bitsavers.trailing-edge.com/pdf/microsoft/windows_3.1/Microsoft_Windows_3.1_SDK_1992/PC28915-0492_Programmers_Reference_Volume_1_199204.pdf#page=452) describes how this step adjusts procedure entry code after loading. I modeled that operation separately.

The startup callback returned to the simulator with a balanced stack. Seven rows were marked loaded, including the loader and automatic data segment. All 199 rows had distinct nonzero handles. The program starts in segment 186, one of the 192 rows still on disk.

| Per memory layout | Observed |
| --- | ---: |
| Allocation calls during startup | 197 |
| Requests for a handle with no storage | 194 |
| Deferred segments loaded twice | 192 |
| Completed load callbacks | 384 |
| Bytes compared with the reference build per pass, excluding padding | 812,856 |
| Relocation sites in those reference segments | 1,963 |
| Byte differences after relocation | 0 |

I repeated the test with three placements of the module, loader, heap and handle table. Each time I requested one deferred segment at a time, released its storage in the model and requested it again at another address. I compared the resulting memory with the corresponding reference segment after applying its ordinary NE fixups using the same target addresses. I checked each handle after both loads and compared all 199 handles again at the end.

The model supplies memory, guest file operations, a writable module header and a real-mode handle table. It supplies stand-in addresses for functions that are referenced but never run. Matching bytes tests the loading and relocation decisions. It does not test those functions or prove that all 192 segments can execute. I excluded shutdown from the pass criteria. A separate exit trial attempted to close handle zero, which had no modeled open file.

### A return from startup can hide a bad write

I added CPU memory access checks to the simulator. My first heap model had provided the requested data bytes without all the surrounding Windows heap records. The callback returned and the deferred bytes matched, yet I saw a write to low memory and another beyond the handle table. I discarded the first QEMU trial as evidence of success.

I reserved space for the heap records on both sides of the two grouped reads, supplied the first movable handle and linked the end of the movable group to a reserved record. I repeated all three layouts, checking the stack segment and pointer on return, the file read destinations and CPU data accesses against the modeled regions. No out-of-range access was observed in these runs. I also compared the five code segments brought in by the grouped reads. Their 42,416 stored bytes matched after 227 fixups, in addition to the 812,856 deferred bytes above. This check excludes the loader itself and the automatic data segment.

## Running the custom loader in ELKS

![ELKS reports seven resident segments, 384 returns and a clean exit from the loader test.](images/p3guard.png)

*QEMU 486 with 636 KiB conventional memory. Private experimental W16 based on revision 107. The executable in this test was the 899,472-byte local build. The test stopped before editor startup.*

The actual startup procedure returned to W16 with 197 allocations and 791 address lookups. I verified the heap links and guard words. I then asked the application's loader for each deferred segment twice, clearing its handle-table entry between calls and keeping the first allocation reserved to force a different address. I checked the stack on each return. The procedure-entry handler made 32 adjustments across the two passes.

I compared the guest memory with the reference build after applying ordinary relocations to the same target addresses. The five grouped and 192 deferred code segments accounted for **855,272 stored bytes and 2,190 relocation sites**. All matched. The two placements of each deferred segment gave identical contents. The 199 handles matched before and after the sweep. The staged executable also matched its input after shutdown.

There are still stand-in addresses for calls the test never makes. The comparison excludes padding from the reference, the loader itself and automatic data. It says nothing yet about calling those addresses, paging while the editor runs or application shutdown. The test harness is private and specific to this build. Revision 107 still rejects self-loading executables.

## Retail Word for Windows 1.1a

I tested Microsoft Word for Windows 1.1a privately under separate retail rights. The [museum agreement](https://computerhistory.org/blogs/microsoft-research-license-agreement-msword-v-1-1a/) covers the source release. This project supplies no Word software or right to redistribute it.

Microsoft Word for Windows 1.1a retail screenshots. Used with permission from Microsoft. [Screenshot guidelines](https://www.microsoft.com/en-us/legal/intellectualproperty/copyright/permissions)

![ELKS lists an 899408-byte WINWORD.EXE and reports an unsupported executable feature at ne.c line 278.](images/p3retail.png)

I used privately obtained English 3½-inch 1.44 MB media. The setup disk dated 7 February 1991 stores the program compressed. I expanded the program with the disk's own decompressor under FreeDOS in an isolated QEMU guest. It reported success in bytes written but returned a nonzero status. I independently expanded the same file with libmspack 0.11. Both outputs matched byte for byte. I did not run the product installer or add registration information.

| Extracted executable | Result |
| --- | --- |
| File length | 899,408 bytes |
| SHA-256 | `bf1fe2d76ba8856b365d8793e8c85e8276438373fe3fcabfc062ebc7de33da18` |
| NE flags | `0x0812` including the custom-loader bit |
| Layout | 199 segments, five module references, 3,956 entry-table bytes |
| W16 revision 107 | Rejected before startup at the self-loading check |

The retail file is 64 bytes smaller than the local custom-loader build. Of the 199 segment records, 105 have different file offsets and seven have different lengths. The entry tables have equal length but different contents. I compared each segment's declared stored bytes independently of its file offset. 186 of the 199 matched. The loader itself is among the 13 that differ.

I copied only the executable from the media to a fresh ELKS disk alongside W16, Nano-X and the launcher. I verified all four files before and after the run. No application keys were sent. This run stopped too early to determine which companion files an editor session might require. Word 1.0a remains untested.

### The retail loader returns in ELKS

![ELKS shows the retail file size, 199 handles, 384 segment returns and a loader-only exit of zero.](images/p3retload.png)

I repeated the guarded test with the actual retail executable. I changed the private test to require the retail input and to check the requested handle and buffer length before each transfer. Startup returned with seven segments resident and 192 on disk. All 192 loaded twice into separate memory ranges. Both copies of each segment matched, and all 199 handles kept their original values. The input executable was unchanged.

I ran the retail loader separately in the host simulator using the same addresses for the resident groups and the same stand-ins for uncalled functions. I compared 42,480 bytes from the five grouped code segments, 812,915 bytes from the deferred segments and 20,272 bytes of automatic data with the QEMU run. All compared bytes matched. These figures use the retail segment lengths, including padding. The comparison is between two runs of the retail loader. It does not assume the local build is identical.

**Scope** — The diagnostic stops before transferring control to the editor. The [next experiment](#retail-word-reaches-the-editor) connects the loader to W16 while the application is running.

## Retail Word reaches the editor

![The unchanged retail executable displays etail word on elks in Document1 on a monochrome CGA screen.](images/p3edit.png)

*QEMU 486, 636 KiB conventional memory, XMS off. I sent `retail word on elks` with the translated keyboard. The first character is missing. Checking the saved file confirmed it contains `etail word on elks`. This was a failed input test. The incomplete text persisted across a reboot. Both sessions returned 0, and the 1,713-byte file remained identical. This is the 899,408-byte retail program. The experimental W16 executable is private.*

I replaced the stand-ins with W16 API addresses and stable call targets for movable procedures. An unresolved import receives a handler that stops execution if called. The application loader runs on a reserved part of the data segment above the application’s growth allowance. I check its stack on return. This lets W16 request a missing code segment while the editor is running and resume the suspended caller.

### What failed first

![The conventional-memory trial reports two graphics bank allocation failures and stops at segment 197.](images/p3mem.png)

The first version entered Word, completed 261 loads including the entry segment and stopped with exit 14. W16 could not allocate its 14,032-byte graphics bank twice. It later failed to bring in a 6,862-byte Word segment. The ordinary W16 fixup counter in the screenshot reads zero because the custom loader performed those relocations.

With the kernel in high memory the same version reached the first-run dialog and accepted typing. I wanted to keep the conventional-memory test relevant to the two physical machines.

### Reclaiming the startup group

Three movable segments initially share a 27,760-byte allocation. In the simulator I moved the allocation and checked the other startup code and automatic data for changes. I also asked the loader to reload each of those three segments individually. All three matched their initial contents.

I changed W16 to release the group as a unit after startup, keeping the handles and paging each segment separately on demand. The reported startup allocation fell from 118,032 to 90,192 bytes including guard space. With the original conventional-memory settings this version reached the editor shown above. These are internal allocation counts, not whole-system memory requirements.

## First retail document after a reboot

![The retail program displays RETAIL.DOC containing retail build after reboot.](images/p3high.png)

*High-memory control. The ELKS kernel used `hma=kernel xms=on`. This QEMU result does not establish that the two physical machines have enough memory.*

I ran the version that kept the three grouped segments resident. I entered synthetic name and initials, typed `retail build`, selected File → Save As and accepted the document summary. I exited Word, ran `sync`, stopped QEMU and copied the disk. In a new QEMU process I opened RETAIL.DOC with Alt-F, O, checked its contents and exited again.

The 1,713-byte document contained the complete marker. It matched byte for byte before and after the second session. The 105 × 31 pixel text area also matched before saving, after saving and after reopening. Both exits returned 0. The loader reported 455 loads on the first boot and 422 on the second. I found no failed W16 bank loads or dropped messages. The application, W16, Nano-X and launcher matched the inputs on both disks. Only the retail executable came from the installation media.

## Retail save and reopen with XMS off

![Microsoft Word for Windows 1.1a showing RETAIL.DOC and the complete line retail word on elks after a fresh boot.](images/p3reopen.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU 486, translated keyboard, no mouse. All three successful reopen sessions produced the same full screen shown here.*

I repeated the failed input test on a fresh guest with additional checks on loader requests. This time I waited for the empty editor to finish drawing before sending the 19 characters `retail word on elks`. I saved RETAIL.DOC, accepted the summary, exited and synced. I then stopped QEMU and used a separate copy of that disk for each reopen test.

| Conventional memory | Operation | Segment loads including the entry segment | Exit |
| --- | --- | ---: | --- |
| 636 KiB | Type and save | 897 | 0 |
| 636 KiB | Reopen | 629 | 0 |
| 632 KiB | Reopen | 794 | 0 |
| 628 KiB | Reopen | 852 | 0 |
| 620 KiB | Startup stopped while loading a 5,776-byte segment | 247 | 14 |

The document was 1,717 bytes. I checked the full marker in the file and compared the file byte for byte on all five disks, including the failed boot. On the three successful reopens the 105 × 31 pixel text area matched the first session before and after saving. All four successful sessions returned 0 without failed bank loads or dropped messages. The executable, W16, Nano-X and launcher were unchanged.

I used the [same boot settings and launch command](#two-builds-one-loader-decision) as the initial comparison. The private W16 build for this series occupied 264,338 bytes on disk. With the high-contrast server, launcher and executable, the four files took 1,235,021 bytes before filesystem overhead. The first session also created win.ini and WINWORD.INI. An installer would have to keep user settings and documents separate from removable package files.

The smaller settings tested reopening an existing document and profile. They do not establish the minimum RAM for first use. A separate fresh 620 KiB boot failed before the name dialog. These tests cover one English executable and a short document. They do not establish compatibility with another release, a real 8086 CPU or the rest of the application.

## Four lines after reboot

![Microsoft Word for Windows 1.1a displays FOUR.DOC with the four test lines after restarting QEMU.](images/p3four.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. Unchanged English retail program, QEMU 486, 636 KiB conventional memory and XMS off.*

I removed the ordinary executable-loading path from a dedicated private test build. The lab checks the selected executable’s full SHA-256 before staging it. The private guest build also checks its name, length and selected header fields. It cannot replace a general W16 installation. I also fixed cleanup when startup fails before the shared allocation splits. W16 must release the owning allocation once, without freeing the three internal segment addresses individually.

I typed four lines separated by Enter, saved FOUR.DOC and reopened it in a fresh guest. The 105 × 105 pixel region containing the four lines matched before saving, after saving and after reboot. The file contained all four lines in order and remained byte-identical at 1,713 bytes. The two sessions exited with code 0 after 1,776 and 638 segment loads respectively. Neither reported a failed bank load or a dropped message.

## A smaller W16 build at 620 and 636 KiB

I added checks on the handle index, the expected segment and the destination before writing to the handle table. I also changed cleanup to report an error when a guard or file close check fails. I interrupted a separate diagnostic build immediately after startup while the three movable segments still shared one block. The cleanup path reported one release of that block and returned to ELKS before the editor started.

Two independent builds of this private W16 experiment matched byte for byte at 257,778 bytes. The executable, Nano-X, launcher and retail program together occupied 1,228,461 bytes before filesystem overhead. I kept using the same retail input. The smaller runtime omits the general executable-loading path.

I repeated the one-line document test with XMS off. A 620 KiB guest with a 20 KiB kernel heap saved the full marker, exited with code 0 and left a 1,713-byte document. The loader counted 2,336 loads in that first session. I used fresh copies of the saved disk for the following checks, changing only the kernel heap option for the controls.

| Conventional memory | Kernel heap | Reopen result |
| --- | --- | --- |
| 620 KiB | 24 KiB | Stopped during startup at segment 80, 8,638 bytes |
| 620 KiB | 20 KiB | Stopped during Open at segment 193, 7,306 bytes |
| 620 KiB | 16 KiB | Stopped during startup at segment 80, 8,638 bytes |

![The 16 KiB heap control stops at segment 80 and ELKS lists the original 1713-byte RETAIL.DOC.](images/p3stop.png)

*Console capture after the 16 KiB kernel heap test. The file listing confirms the size. I checked the contents independently after shutdown.*

All three returned 14. The saved document stayed byte-identical on all three disks. A successful save alone would have hidden the failed Open.

At 636 KiB with a 24 KiB kernel heap this build completed both boots. The first session took 804 segment loads and the second took 609. The full 19-character marker appeared in the 1,713-byte file and on screen after reopening. Both sessions returned 0 with the guard checks intact and no failed bank loads or dropped messages. I kept the earlier 628 and 632 KiB results separate because they used the 264,338-byte runtime.

### What a private installer would need

For this experiment I only needed WINWORD.EXE from the installation media. That is enough evidence for the document test above. I have not checked spelling, printing, help, converters or templates. A future private EPT test would install the runtime and launcher separately from a locally supplied executable. It should identify the user's file before launch, leave it unchanged and preserve settings and documents on removal. I have not packaged or installed Word on either physical machine.
