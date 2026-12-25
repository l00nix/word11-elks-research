# Experimental W16 on real-mode ELKS

[Research log](README.md) · [Earlier host experiments](loading.md) · [Import matrix](imports.md)

Experiments 11–20, 22–44 and 46–60 ran inside ELKS under QEMU. The loader and assembly routines run as 8086-targeted machine code. The virtual CPU is a 486. Physical PPC512 tests cover [the loader](#experiment-21-amstrad-ppc512) and [graphical keyboard input](#experiment-45-keyboard-input-on-the-physical-ppc512). The HP network adapter answered a reachability check. W16 has yet to run there in this study.

The original private build in these notes is the reference executable linked from the museum source. It is separate from the modified preferences trial and from any commercial release. See the [Phase 3 comparison](compatibility.md).

## Experiment 11. Three Windows compatibility changes

I used [W16 development commit dbb64cf](https://github.com/astrobleem/elks-w16/tree/dbb64cf4895885e20ee8c25616e02fdee000164c) in a separate build directory with IA-16 GCC 6.3.0, medium model, `-march=i8086`, `W16_STABLE_ENTRIES=1`, default clipping and a matching CGA Nano-X server with scancode input. The ELKS guest reported 639 KiB of conventional RAM. I ran the tests from a login shell with `MODE=CGA`. These changes are experimental and do not affect the stable EPT package.

| Interface | Stock 0.1.2 | Experimental build |
| --- | --- | --- |
| KERNEL.94 DefineHandleTable | Missing | Register or remove a per-application table. Recheck its bounds before updates. Track movement, discard and release. |
| KERNEL.74 OpenFile | [136 bytes](images/openfile.png) | 128 bytes, including 120 bytes for the path. Bound the reopen read and reject names that cannot fit before changing a file. |
| KERNEL.157 GetCurPID | [Selector zero stops the task](images/selector.png) | A zero DWORD argument returns zero in DX:AX. Selector 5 retains its previous behavior. Other unsupported requests still stop. |

The zero result is a compatibility hypothesis informed by [Wine's implementation](https://github.com/wine-mirror/wine/blob/master/dlls/krnl386.exe16/task.c#L1132-L1137). The [period programmer's reference](https://www.bitsavers.org/pdf/microsoft/windows_3.0/Windows_Programmers_Reference_1990.pdf#page=252) describes the handle table and its role when memory moves. The experimental handler works with W16's explicit allocation and resizing operations. It does not introduce automatic heap compaction.

![ELKS trace of handle registration, memory movement, discard, free and removal followed by exit code 0](images/api-combined.png)

*The combined 8086 test checked return registers and stack balance, a sentinel after the file structure, reopen, invalid registration, a changed table length, LRU clearing, movement, discard and cleanup. A code review caught a stale handle on release after discard. The revised test checked that the entry was cleared before unregistering the table. The file, global-memory, clipboard and child-window host test suites also passed.*

| OpenFile length test | GetCurPID zero-argument test |
| --- | --- |
| ![The file probe returns the reported length of 128](images/api-ofs.png) | ![The selector probe returns normally with exit code zero](images/api-pid.png) |

*The first program deliberately returns the reported length as its exit code. The second checks that control returned. The combined test checks the actual zero result and selector 5.*

## Experiment 12. Load, release and reload in the native runtime

In this early experiment the loader kept the start segment, preload code, fixed segments and data resident. [Experiment 55](#experiment-55-releasing-idle-startup-code) revisits the preload policy. A movable, discardable code segment without a preload flag can wait on disk. Calls go through five-byte entries. The loader saves the original far return address, loads the destination if necessary, reapplies its fixups and arranges to regain control on return. Each unfinished call keeps its destination resident.

The prototype handles a single real-mode application, with a maximum of 32 pending calls through these entries. The `-P` limit counts deferred segments allowed in memory at once. When the limit is reached, the loader looks for an inactive segment. It stops if every candidate is in use.

Generate the independent test files with `python3 /path/to/probe/native.py` in an empty directory on a host. [Read the generator](probe/native.py). The following options require the experimental runtime. Redirecting the trace to a file lets the console display it after graphics closes.

```sh
export MODE=CGA
w16 -t -P 1 cycle.exe 2>log
cat log
w16 -t -P 2 deep.exe 2>log
cat log
w16 -t -P 3 deep.exe 2>log
cat log
w16 -t -P 1 direct.exe 2>log
cat log
```

![Native ELKS trace shows segment 2, release, segment 3, release and segment 2 again, then exit zero](images/native-cycle.png)

*One available slot. The caller ran A, B and A again. Each routine used a relocated far pointer to a helper. The program checked the results and stack position. ELKS reused address 00A9 each time. The segment count in the original W16 summary describes the file, while the byte count reflects what was resident.*

| Two available slots | Three available slots |
| --- | --- |
| ![Two pending returns prevent further eviction and W16 stops at depth two](images/native-limit.png) | ![All three calls run and the program exits successfully](images/native-nested.png) |

*The nested test calls A, then B, then C before returning. Two slots produced a controlled out-of-memory stop (14). Three slots allowed the full chain to return the expected combined value and restore the original stack pointer.*

![ELKS rejects the test with a direct reference into movable code](images/native-direct.png)

*The negative control supplies a direct cross-segment relocation into deferred code. The loader refused it before execution because the pointer could become stale on eviction.*

## Experiment 13. Force a different address on reload

The first A/B/A test reused the same address. To test whether a caller could survive actual movement, I used two slots and three different callees. The second visit to A used a different address. The caller checked the returned values, carry, preserved registers and stack balance, including a far return with argument cleanup.

![A moves from 00ac to 2b2a after two evictions, then the program exits with code zero](images/native-reloc.png)

Run `native.py` and then [extra.py](https://github.com/l00nix/word11-elks-research/tree/015be72/probe) in an empty host directory using Python 3 and NASM. Copy the generated test programs to a writable guest directory and run the following with the experimental runtime.

```sh
w16 -t apis.exe 2>log
cat log
w16 -t -P 2 reloc.exe 2>log
cat log
```

The [direct reference test](probe/native.py) targets offset zero in the destination segment. Even though this is the start of a routine, the fixup bypasses the stable entry and the loader rejects it.

## Experiment 14. Reach application code

A diagnostic option, `-X`, postpones a limited class of import failures. An unresolved, non-additive far address imported by ordinal can point to a stop handler that reports the module and ordinal on first call. It supplies no implementation. Up to 64 such targets are available. This is only suitable for controlled experiments with known inputs. Named imports, data accesses and arbitrary pointer uses are outside its scope.

A 48,608-byte contiguous allocation failed on the first attempt. Allocating the largest segments first moved the failure to a smaller request. On a disposable image I reduced the buffer setting from 8 to 4, omitted the serial login and replaced the login shell with the launcher. No physical boot settings changed.

```sh
export MODE=CGA
exec w16 -e -t -P 10 -X winword.exe 2>log
```

![ELKS reports 199 segments, begins running the private build and stops at KERNEL.21](images/word-start.png)

*The initial 97,616 bytes comprised 93,712 bytes of resident application segments, 320 bytes for the PSP and environment, 3,280 bytes of entries and 304 bytes for diagnostic stops. This excludes W16 itself, the display server and the OS. The trace reached GlobalHandle.*

![A real application segment loads on demand before a stop at KERNEL.29](images/word-page.png)

*With additional global memory handling and 4 KiB reserved for growth of the application data segment, the loader brought in segment 20. The next unsupported call was Yield. These are successive builds, so the initial allocation and unresolved counts differ.*

I also tried a separate Nano-X build with translated keyboard input for the palmtop. The selector opened and Esc returned control to the shell in QEMU. The selector looks identical to the original CGA control. The display alone does not distinguish keyboard drivers.

[Compare the identical selector display in the CGA control](images/cga-browser.png).

The editor has yet to open. All application runs use a private local build. The experimental runtime changes are under review. Stock W16 lacks these options.

## Experiment 15. From a low-memory dialog to CreateMenu

The application requested a low-memory dialog after an icon lookup failed. The legacy monochrome icon and cursor experiment and a larger window-class table let startup proceed through 15 class registrations. Icon rendering fidelity still needs verification.

A second low-memory dialog followed a successful 4 KiB allocation. The trace showed that GlobalHandle was handed the movable handle itself. Looking up the handle as well as its current segment got past that check. The next runs varied with the addresses chosen by ELKS.

A [1990 account of Windows segment tables](https://jacobfilipp.com/DrDobbs/articles/DDJ/1990/9002/9002a/9002a.htm) explains why parity matters. The runtime now reserves one extra 16-byte paragraph for each diagnostic image or heap allocation and exposes an odd segment address, retaining the original allocation for release. This allows the guest to distinguish a resident segment from an even movable handle. The loader also clears stale code addresses in the registered table. This is an experimental approximation of [the Windows 3.0 table contract](https://www.bitsavers.org/pdf/microsoft/windows_3.0/Windows_Programmers_Reference_1990.pdf#page=252).

![ELKS trace reaches CreateCompatibleDC, releases three guest code segments and stops with error 14](images/display.png)

*With two native API banks, a guest code allocation still failed after the display capability queries. This run used the same 639 KiB guest and the 10-segment limit. The limit is a ceiling, with no guarantee that ten segments fit.*

I enabled the third native W16 bank with `W16_NATIVE_OVL=4`. It moved 32,544 bytes of document and profile code out of the permanent set. The first trial repeatedly failed to bring the bank back. Releasing idle code before large data allocations helped avoid fragmentation. A further test caught a raw return address into code that was about to be released. The loader now checks the caller's segment before selecting a victim.

![ELKS trace shows a successful 8,554-byte request, segment locks and a stop on USER.151](images/menu-stop.png)

*In this run 26 guest loads covered eight distinct segments, with 26 subsequent releases. No native bank load failed. The next unsupported import was CreateMenu. The reported exit 13 is the diagnostic stop. There is still no editor window.*

Several limitations matter for interpreting this result. The diagnostic profile declines a message-filter hook, provides no separate swap area and treats wiring as locking. It mirrors the locked segment in DX as an ABI experiment. DOS set-DTA and find-first requests still returned errors in this run. The guest continued, so locating and opening a document remain separate tests.

## Experiment 16. Protect a caller entered by address

An interpreter can ask a routine for its address and later call into the segment using that address. At that point the loader's list of unfinished calls can be empty. If the routine then calls another segment, the return address on the stack is the evidence that its code must stay resident.

The [independent generator](probe/native.py) now emits `raw.exe`. The first call to A returns its segment. The test uses the address to enter A a second time. A calls B and increments its result. With only one slot the loader should stop. With two, the test expects 0x1234 and exits with zero.

```sh
w16 -t -P 1 raw.exe 2>log
cat log
w16 -t -P 2 raw.exe 2>log
cat log
```

![One-slot test refuses a four-byte load because the return address refers to segment 00ac](images/raw-pin.png)

*Both outcomes matched. Even a four-byte routine had to wait when the only slot held a live caller. This covers an immediate return address. It cannot establish the lifetime of arbitrary pointers saved by an application.*

## Experiment 17. Build menus and request windows

I added empty menu handles, ownership transfer for empty popups and lookup through their original handles. The test covers appending a popup and then adding commands to it. Pre-populated and nested dynamic popups remain outside this subset. A simple monochrome bar drawn by W16 provides the old system close bitmap. The application progressed through 77 successful ChangeMenu calls before the first WindowFromPoint stop.

![The trace shows a native bank allocation failure, CreateWindow, ShowWindow and the USER.30 stop](images/create.png)

*This run used a 22 KiB W16 heap and a reduced API table. Some handlers still could not fit. With hit testing added and the heap retuned to 19 KiB, the program made five CreateWindow calls and exited with status zero before accepting document input. A clean exit is insufficient evidence of an editor.*

The smaller builds trade coverage for RAM. They omit selected graphics, dialog, MDI and other handlers. The application can look up procedures at run time, so the static import list cannot prove that any omission is safe. The stock W16 package remains unchanged.

## Experiment 18. First-run preferences and the window frame

[Download the W16-only patch and read the build instructions](https://github.com/l00nix/word11-elks-research/tree/015be72/w16). The patch applies to dbb64cf and was checked against a clean tree. The eight independent runs in that guide matched their expected results on the 19 KiB heap build. The four original host suites, scrollbar and window lookup tests also passed during development.

The application requested the keyboard conversion procedure VkKeyScan and looked up CreateWindowEx by name. I restored VkKeyScan in the reduced profile and added a limited CreateWindowEx handler. It uses the [Win16 USER signature](https://github.com/wine-mirror/wine/blob/master/dlls/user.exe16/user.exe16.spec#L414), and supports only the dialog-frame and no-parent-notify flags. The first-run path also needed system checkbox and button-corner images. W16 now draws simple monochrome versions. The checkbox sheet uses the [four-column, three-row layout described by Microsoft](https://learn.microsoft.com/en-us/windows/win32/menurc/using-menus).

**Original private build.** The application frame, menu labels and part of the status line became visible. The trace reached message dispatch and painting. Two bank requests failed in the same run, and execution stalled with the busy cursor still present. There is no verified typing, save or reopen result.

[View the full QEMU capture](images/frame.png). I compared the executable staged in this run with the original locally compiled file, byte for byte. The busy cursor is [W16’s own drawing](https://github.com/astrobleem/elks-w16/blob/dbb64cf4895885e20ee8c25616e02fdee000164c/src/cursor.c#L32-L38). The trace recorded a successful CreateWindowEx return and a later paint sequence. The guest stopped progressing with an invalid code segment. A successful paint alone does not establish that the main editing loop is running.

**Separate modified research build.** I compiled one first-run initialization unit with synthetic name and initials in place of the user prompt and relinked the private copy. The purpose was to isolate the preference dialog. The original executable remained intact. The modified trial reached USER.102, AdjustWindowRect. The patch now calculates the rectangle using the W16 border, caption and menu dimensions. Subsequent testing also stalled, so skipping the name prompt alone did not resolve startup.

![Modified-build ELKS trace with screen coordinate calls and stop on AdjustWindowRect](images/adjust.png)

*Earlier modified-build run, before the rectangle handler was added. Only W16 diagnostics are shown.*

The patch is a research snapshot for the documented profile. It does not include either application, their source, or any compiler, image or resource from the museum archive. Neither test has run on physical hardware.

## Experiment 19. Two paths through window creation

These are follow-up trials **after** the published [Experiment 18 patch](https://github.com/l00nix/word11-elks-research/tree/015be72/w16). The test environment and invocation stayed the same. I changed the eviction order to rotate through eligible segments, invalidated the individual evicted entry in the handle table and kept more frequently used calls resident. Some memory layouts still stalled. In one run, sending keys to the original build left the screen unchanged while message dispatch repeated.

**Original private build.** W16 checked the visibility of a window's ancestors for IsWindowVisible, but its message queue could select a child for painting even while its parent was hidden. I applied the ancestor check when selecting pending paints, leaving the invalid area available for a later redraw. With this change and a resident GetKeyState handler, the trace reached CreateCaret and stopped at GDI ordinal 64. Several changes went into this trial, so the trace does not isolate a single cause of the earlier stall.

![ELKS trace showing CreateCaret, the diagnostic stop on GDI.64 and exit code 13](images/caret.png)

*GDI.64 is CreateRectRgn. [W16 already implements it](https://github.com/astrobleem/elks-w16/blob/dbb64cf4895885e20ee8c25616e02fdee000164c/src/clip.c#L222), but the small CGA configuration omitted clipping regions. A call to CreateCaret does not establish that text input works.*

**Modified private build with synthetic preferences.** This run displayed a warning about too many windows. The trace showed that W16 rejected a 636 × 129 child with a caption and system menu. The child had a valid parent and the window table had space.

![QEMU CGA showing a window creation warning in the modified research build](images/child.png)

*In a second trial I allowed that combination of decorations under the diagnostic flag. CreateWindow returned handle 011C. The same warning appeared after GetSystemMenu could not load its native bank and the child was destroyed. The warning alone cannot identify which operation failed.*

## Experiment 20. Clipping and nested code loads

The CGA build required changes on both sides of the Nano-X connection. Enabling clipping in W16 alone left unresolved region calls at link time. I used the [VGA script's region build settings](https://github.com/astrobleem/elks-w16/blob/dbb64cf4895885e20ee8c25616e02fdee000164c/scripts/build-nanox-vga.sh#L105-L111) on the disposable CGA source tree after applying the patches. I rebuilt the server and medium-model client together, set `W16_RM_CLIP=1` and restored SelectClipRgn in the reduced profile. The server file grew from 69,440 to 75,648 bytes. File size and RAM use are different measurements.

The original application next called GDI.172, [SetRectRgn](https://github.com/wine-mirror/wine/blob/master/dlls/gdi.exe16/gdi.exe16.spec#L172). I added a handler to replace an existing region's rectangle, allocating the replacement before releasing the old region. A later trace recorded two SetRectRgn calls followed by further drawing. Several native API bank requests still failed during this run. This verifies progress through those calls. Clipping accuracy still needs an independent test.

![QEMU trace showing alternating segments 193 and 197, text drawing, then a failed 6862-byte load at depth four](images/region.png)

*The two code segments reused the same address, 9927. Then segment 193 called segment 197 while 193 was still active. The loader could not place the 6,862-byte callee and stopped with code 14. Reusing the active caller's address would invalidate its return path.*

In the separate modified build, making GetSystemMenu resident revealed missing system commands on the child menu. Adding entries for commands such as Restore let several ChangeMenu calls proceed. Another menu change still failed. Other experiments with the buffer count, heap size and resident functions stalled earlier. This remains an unstable development branch.

## Experiment 21. Amstrad PPC512

The physical PPC ran ELKS 0.9.2 with its existing network services and upper memory configuration. During the remote session, `meminfo -mf` reported 412 KiB free in main memory. The largest listed free block was 321,664 bytes (314 KiB plus 128 bytes). The kernel reported XMS disabled. These observations describe one boot with a shell active. The target has no installed W16 in the standard package paths.

**Load-only check.** I staged the 270,190-byte W16 runtime from Experiment 18 and a freshly built [API probe](https://github.com/l00nix/word11-elks-research/blob/015be72/probe/apis.asm) in a separate temporary directory. I read the files back and compared them byte for byte. Running `./w16 -n apis.exe` loaded two segments, resolved 16 fixups and freed both segments.

**Execution checks.** I compiled a separate 272,482-byte test version of the later W16 branch. It bypasses Nano-X startup and USER initialization and shutdown for a short list of independent probes. The name check is a convenience, and provides no isolation. The normal program entry, API dispatcher, page gates and return path remained active. I checked the same binary and probes under QEMU before executing them on the PPC.

| PPC command | Observed result |
| --- | --- |
| `./probe -t apis.exe` | The combined GetCurPID, OpenFile and DefineHandleTable checks exited 0. |
| `./probe -t -P 1 cycle.exe` | Segments 2, 3 and 2 reused 00AD. Exit 0. |
| `./probe -t -P 2 reloc.exe` | Segment 2 moved from 00AC to CFF1. Exit 0. |
| `./probe -t -P 2 deep.exe` | Controlled stop 14 at depth three. Both slots held active callers. |
| `./probe -t -P 3 deep.exe` | All three nested calls completed. Exit 0. |

The PPC produced this trace during the relocation check. The addresses differ from QEMU.

```text
page: load 2 at 00ac depth 1
page: load 3 at cff1 depth 1
page: release 2 at 00ac
page: load 4 at 00ac depth 1
page: release 3 at cff1
page: load 2 at cff1 depth 1
```

The five runs verify the independent probes on a physical machine. No Word files were copied to it. See [experiment 45](#experiment-45-keyboard-input-on-the-physical-ppc512) for the subsequent local-console test. HP keyboard, display and memory tests remain open. The [published build guide](w16/README.md) now covers the subsequent graphics work.

After testing, I removed the six staged files and the temporary directory. The PPC again reported 412 KiB free and a largest block of 321,664 bytes. Boot settings, network services and installed packages stayed unchanged.

## Experiment 22. What changes when the kernel moves?

Two QEMU boots used the same 486, 8 MiB of guest RAM, 639 KiB conventional RAM, four requested buffers, a single console and no network adapter. I used a disposable disk for each. The second profile makes more room for the application by moving the kernel and using extended memory. This is a diagnostic option on the emulated 486. The PPC and HP cannot be assumed to support it.

| ELKS boot options | Free main memory during the shell check | Largest block | Capture |
| --- | ---: | ---: | --- |
| `xms=off` | 390 KiB | 372,976 bytes | [Conventional memory](images/mem-low.png) |
| `hma=kernel xms=on` | 447 KiB | 432,128 bytes | [Kernel in high memory](images/mem-high.png) |

Run `meminfo -mf` before starting W16. These are snapshots with the shell and meminfo present. Replacing the shell with W16 changes the map. The high-memory boot also changed ELKS's buffer allocation, so the 57 KiB difference measures the combined effect of this profile.

**First-run controls.** In an earlier failing run the edit controls lacked their private window data. W16 sent WM_CREATE directly. I added WM_NCCREATE first, used the same creation structure for both calls and checked whether the callback destroyed the window. The trace now shows SetWindowWord during creation and nonzero values read back for both controls. I also added a WaitMessage path that waits for work without consuming the pending message.

**Original private build.** Under the high-memory profile, the first-run dialog appeared. I sent synthetic letters to the first field, Tab, letters to the second field and Enter. W16 dispatched WM_CHAR to two distinct control handles. Enter closed the dialog and the application continued drawing. Both fields still looked blank in the capture. This verifies event delivery, leaving visible text and document editing unconfirmed. In the corresponding conventional-memory run, the original build still stopped trying to load segment 197.

**Modified private build.** Bypassing the prompt reached the same missing call as submitting it. The following screen shows the earlier diagnostic stop in the modified build.

![ELKS reports the first unsupported GDI.349 call after creating a child window](images/mapper.png)

The next trial implemented GDI.349, SetMapperFlags. The display context now stores the requested aspect-ratio preference, rejects unknown bits and returns the previous value. W16 still offers one raster aspect. See the [Win16 calling convention](https://github.com/wine-mirror/wine/blob/master/dlls/gdi.exe16/gdi.exe16.spec) and [Microsoft's description of the flags](https://learn.microsoft.com/en-us/windows/win32/api/wingdi/nf-wingdi-setmapperflags). Both builds went on to draw text and rectangles before returning to the ELKS login screen unexpectedly. The last traced PatBlt call returned success. The cause of the subsequent exit remains under investigation.

## Experiment 23. Typing in Document1

The exit after PatBlt came from a divide exception. W16 painted a ruler child while its parent was hidden. Checking the visibility of the full parent chain before immediate painting in MoveWindow and UpdateWindow got past that fault.

The next failure came while a scrollbar was being created. A request for a system bitmap returned a null handle. The experimental runtime now generates monochrome arrow and button bitmaps on demand and has room for 28 bitmap handles, up from 16. I also added input polling through GetInputState.

**Original private build.** I used the high-memory profile from experiment 22, a 19 KiB W16 heap, a region-enabled scancode Nano-X server and the experimental options `-P 10 -X`. After entering synthetic first-run details with Tab and Enter, I waited for Document1 and sent four individual keys. The [result](images/typing.png) shows `test` and column 5. I checked the executable in the test directory byte for byte against the original local build.

**Modified private build.** A separate run bypassed the first-run prompt using private test preferences. The same graphics and memory profile produced the following result.

![Modified private build under QEMU showing elks in Document1 at column 5](images/modified.png)

Both runs show text entry. Parts of the toolbar and first-run fields still draw incorrectly. The trace also records failures to load W16's own code banks. With conventional memory alone, the modified build stopped trying to load segment 193 (7,306 bytes). A visible document on a 486 with high memory leaves the main hardware question open.

## Experiment 24. Isolating the keyboard

The [keyboard probe](probe/keys.asm) creates one window and checks that WM_NCCREATE precedes WM_CREATE. From an empty host directory, run `python3 /path/to/probe/keys.py` with NASM installed. Copy the resulting keys.exe to the disposable guest and run `w16 -t -P 2 -X keys.exe 2>log` with the experiment 23 runtime. Type `ab3`, check the display and press `q`. Inspect the exit status in the log.

![QEMU with translated terminal input showing ab3 in the independent W16 test](images/keys.png)

Both scancode and translated terminal input produced `ab3` and exit 0 under QEMU. The latter is useful for kernels without scancode support. This small program uses one resident code segment. It tests window creation and keyboard input independently of Word and does not exercise page eviction.

## Experiment 25. Typing without high memory

I reduced kernel allocations in **disposable QEMU guests only**. The ELKS boot settings were `buf=4 cache=4 task=12 file=48 inode=64 heap=32000 dmesg=0 xms=off`, one option per line. W16 kept its 19 KiB heap. The newer build kept font creation resident. I used `-P 6 -X` with the original private executable in both tests.

| BIOS conventional memory | Nano-X keyboard | Free during meminfo | Largest block | Failed native bank loads |
| --- | --- | ---: | ---: | ---: |
| 639 KiB | Scancode | [404 KiB](images/tuned.png) | 387,312 bytes | 27 |
| 636 KiB | Translated terminal | [401 KiB](images/ttymem.png) | 384,240 bytes | 103 |

Both reached Document1, displayed `test` and advanced to column 5. The [639 KiB screen](images/lowtype.png) and the following 636 KiB screen show differences in the toolbar.

![Original build under QEMU at 636 KiB with translated input. Document1 shows test at column 5.](images/ttytype.png)

For the second test I changed the BIOS conventional-memory count before the boot sector ran. This approximates one constraint of the HP 200LX. The CPU is still a 486, and the display, keyboard controller, kernel and memory layout differ from the palmtop. Repeated failures to obtain W16 code banks can hide other errors. Neither run establishes a safe hardware configuration.

## Experiment 26. Saving to a private disk

The next runtime distinguishes F12 from F13 and recovers Ctrl-letter virtual keys from control characters on the scancode path. F12 entered Save As. I implemented the C-drive query through [SYSTEM.1](https://github.com/wine-mirror/wine/blob/master/dlls/system.drv16/system.drv16.spec), plus DOS transfer-area selection and [file searches](https://fd.lod.bz/rbil/interrup/dos_kernel/214e.html). Only one 8.3 search can be active, and each FindNext scans the directory again. This is suitable for a small, static test directory.

I used the original private build, scancode input, `-P 10 -X` and the kernel settings from experiment 25 with `hma=kernel xms=on` replacing `xms=off`. Each VM used its own writable disk copy with networking disabled. After typing `test`, I pressed F12, entered `page`, pressed Enter and accepted the document summary.

![Save File Name dialog before typing the filename](images/saveas.png)

The title changed to PAGE.DOC. The trace showed two DOS writes and a close. Alt+F4 reached USER.2, the older [zero-argument exit API](https://github.com/wine-mirror/wine/blob/master/dlls/user.exe16/user.exe16.spec), and the diagnostic runtime stopped with code 13.

![PAGE.DOC with test at column 5 after saving](images/saved.png)

After logging back into ELKS I ran `sync` and listed the uppercase filename. The guest clock was unset.

![ELKS listing of PAGE.DOC at 1711 bytes](images/docsize.png)

Other runs with fewer code slots returned to login after the save dialog. The last traced call was PeekMessage. It does not establish the cause. A file on disk still needs to be reopened in a fresh session.

## Experiment 27. Reopening after a fresh boot

I added USER.2 as a separate zero-argument entry that shares the session query and veto logic with ExitWindows. The host tests now exercise consent and veto for both calling conventions. All six host suites passed. The eight independent loader checks and the scancode keyboard test also matched expectations with the [experiment 27 W16 patch and 12 KiB Nano-X recipe](https://github.com/l00nix/word11-elks-research/tree/64d848d/w16).

**Save session.** The original private application and a smaller W16 trace profile ran with the high-memory settings from experiment 26 and an 8 KiB Nano-X heap. The first F12 attempt produced a low-memory warning. A retry opened Save As. Word displayed PAGE.DOC with `test` at column 5. Alt+F4 now returned code 0 and the exit log listed 199 image segments. I ran `sync` and [listed the 1,711-byte file](images/file62.png).

![Original application showing the saved PAGE.DOC before exit](images/saved62.png)

**Reopen session.** I booted a separate copy of that disk, keeping the same Word and W16 executables. I changed the Nano-X heap to 12 KiB. From a new Document1 I pressed Ctrl+F12, entered `page.doc` and pressed Enter. The title and the four letters returned, with the insertion point back at column 1. Alt+F4 again returned code 0.

![The saved text reappears at column 1 after a fresh boot](images/reopen.png)

**Why the change?** On copies of the earlier experiment 26 disk, the 8 KiB server reported an invalid graphics context (1000) during GrSetGCForeground. W16 then returned to login. With 12 and 16 KiB, the same runtime reopened PAGE.DOC and exited with code 0. The 8 and 12 KiB server binaries differed only in their executable heap header. This comparison isolates a memory-sensitive failure. It does not identify how the drawing context was lost.

This verifies persistence for a short synthetic document. The warning, partial toolbar repaints, and W16's demand for contiguous memory remain open. One 404 KiB conventional-memory run with the larger server stopped at depth five while loading an 8,638-byte segment.

## Experiment 28. One configuration across both boots

I repeated the [private document test](https://github.com/l00nix/word11-elks-research/blob/64d848d/w16/README.md#private-document-test) with the 12 KiB server throughout. I copied the first disk after a clean Word exit and `sync`, then booted the copy without replacing any files. From the new Document1 I opened PAGE.DOC through Ctrl+F12. [The text returned at column 1](images/reopen.png).

I compared the application, W16 and Nano-X from inside both disk images against their local build outputs. Each comparison matched byte for byte. The two copies of PAGE.DOC also matched, at 1,711 bytes. Both sessions ended with code 0. The first session needed a retry after a low-memory warning and logged one failed W16 bank load. The second logged none.

### What happens closer to the hardware limit?

For the next runs I disabled XMS, omitted the high-memory kernel option and reduced the guest to `buf=4 cache=4 task=8 file=32 inode=32 heap=24576 dmesg=0`. The [shell measurement](images/leanmem.png) showed 411 KiB free and a largest block of 394,480 bytes. These settings were tested only on disposable QEMU disks.

| W16 page limit | Failed bank loads during first session | Save and exit | Next boot |
| --- | ---: | --- | --- |
| 10 | 13 | 1,711 bytes, exit 0 | Stopped at segment 196 |
| 8 | 35 | 1,711 bytes, exit 0 | Stopped at segment 196 |

![Conventional-memory save showing PAGE.DOC and test under QEMU](images/leansave.png)

In both cases the next launch needed 7,652 bytes for segment 196. The failure occurred before I could select the saved file. Reducing the page limit alone did not solve it.

## Experiment 29. A 636 KiB guest with translated input

The previous conventional-memory failure occurred during a second launch. I tried a smaller runtime with a 12 KiB Nano-X server, the reduced kernel settings from experiment 28, a 636 KiB BIOS limit, and the translated keyboard driver. A [separate shell check](images/tty408.png) showed 408 KiB free and a largest block of 391,408 bytes. This isolates two constraints of the HP 200LX. It still uses a QEMU 486 and the guest kernel.

### Changes to W16

The linker kept entire W16 code banks even when the reduced API table had no entry for some routines. Removing those unused objects reduced the general bank from 17,392 to 14,416 bytes and the document bank from 23,088 to 19,120 bytes. W16 also accepts the translated driver's F12 value. The scancode driver supplies a different value.

The new [ScrollDC](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-scrolldc) implementation handles one-to-one display coordinates with a simple rectangular clip. It copies the overlapping pixels and reports the uncovered area. A host test checks the requested copy coordinates and exposed pixels for 25 shifts against an in-memory grid. The display driver still needs separate verification.

### Save, restart and reopen

With revision 67 I typed `test` in the original private build. I dismissed a low-memory warning and retried F12. The resulting PAGE.DOC was 1,711 bytes. I used Alt+F followed by X to exit. The File menu below comes from a separate high-memory control with the same translated driver.

![Word File menu in the translated keyboard control showing Open, Save As and Exit](images/filemenu.png)

I ran `sync`, stopped QEMU, copied the disk and booted the copy without replacing any files. Alt+F followed by O opened the file list.

![PAGE.DOC listed under Files in the 636 KiB guest](images/doclist.png)

I entered `page.doc` and pressed Enter. The [final screen](images/reopen.png) showed the title PAGE.DOC, `test` and column 1. The final frame and [guest file listing](images/file62.png) matched earlier screenshots byte for byte, so the links reuse those images. I also compared the two disks directly. Both held the same original application, W16, Nano-X and identical document bytes. Both sessions exited with code 0.

There were 20 unsuccessful W16 bank loads in the first session and 15 in the second. A successful short document test can coexist with missing graphics and unreliable operations. This result does not establish readiness on the PPC512 or HP 200LX.

### Reference patch

The [build instructions](https://github.com/l00nix/word11-elks-research/tree/b1a9db2/w16) use revision 71. After the persistence test I added a check that rejects an unexpectedly empty ScrollDC update for a nonzero shift of a nonempty rectangle. Its regression simulates a dropped region update and checks that the old region and output coordinates survive. Seven host suites, eight independent loader checks and the translated keyboard fixture passed on the reference revision.

## Experiment 30. Retesting the published patch

I tested the [published revision 71](https://github.com/l00nix/word11-elks-research/tree/b1a9db2/w16) with the original private application and a 12 KiB Nano-X heap. Each profile began on a separate writable QEMU disk with networking disabled. I used ten demand-loaded application pages. W16 also loads parts of its own Windows API implementation in banks. The failure counts below refer to those W16 banks.

| BIOS memory | Input | Kernel profile | Save | Fresh boot |
| --- | --- | --- | --- | --- |
| 636 KiB | Translated | Reduced | 1,711 bytes on retry | Listed the file twice, failed to reopen it both times |
| 639 KiB | Scancodes | Reduced | Could not create the file | No document to reopen |
| 636 KiB | Translated | Larger tables, XMS off | Stopped at segment 80 | No document to reopen |
| 639 KiB | Scancodes | Kernel in high memory | 1,711 bytes on first attempt | Displayed the saved text |

### Conventional memory

With the 636 KiB limit and translated input from experiment 29, the first F12 brought up a low-memory warning. A retry let me save PAGE.DOC. The title and text appeared, though the ruler was only partly drawn. Word exited with code 0 after 16 failed attempts to load bank 6. I ran `sync` and verified the 1,711-byte file on disk.

![Word showing PAGE.DOC, the four typed letters and a partially drawn ruler at 636 KiB](images/save71.png)

At 639 KiB with scancodes and the same reduced kernel settings, Word failed to create the file twice. I declined to save on exit. The log ended with code 0 and recorded 25 failures for bank 8 and one for bank 6. No PAGE.DOC appeared on disk. An exit code alone would have missed the failure.

![Word reports that it cannot create the file, with the save indicator at zero percent](images/nocreate.png)

I also tried the larger kernel tables and heap from experiment 25 at 636 KiB with translated input. Accepting the document summary led to a stop with code 14. The loader could not bring in the 8,638-byte application segment 80. This run logged 69 failed W16 bank loads. The settings change the memory layout as well as the free space, so the comparison cannot isolate the keyboard driver as a cause.

### File list versus document contents

I booted two separate copies of the 636 KiB save disk. On the first, typing the name did not visibly update the field. A retry after navigating the controls produced the error below. On the second, I used Alt+F, O, typed `page.doc` and pressed Enter. The same error appeared immediately. Both captures match byte for byte.

![Open dialog listing page.doc on the left, with a blank filename field and a Document does not exist message](images/openerr.png)

The first run logged 19 failed bank loads across the retries. The second logged only one, for bank 8. Both exited with code 0 after I dismissed the error. I compared the application, runtime and display server with the local builds. All matched. PAGE.DOC on both disks was still identical to the saved file. A file in the directory proves persistence on disk. To pass the application test, the editor must display the saved text again.

Reducing the page limit to eight on another copy did not recover the text. That attempt ended with code 14 at segment 80 after I tried to leave the dialog and exit.

I also appended `page.doc` after `winword.exe` on the launch command line on a fresh copy with ten pages. Word displayed an empty Document1 and exited with code 0. There were no failed bank loads. I have not verified how far the filename traveled through the launcher and W16.

### High-memory control

With the [experiment 28 settings](https://github.com/l00nix/word11-elks-research/blob/64d848d/w16/README.md#private-document-test) and scancodes, F12 opened Save As on the first attempt. I saved, exited, ran `sync` and booted a copy of the disk. Ctrl+F12, `page.doc` and Enter brought back [the four letters at column 1](images/reopen.png). The frame matches the earlier capture byte for byte. Both sessions returned code 0 with zero failed W16 bank loads. The application, W16 and Nano-X matched their local builds on both disks, and the two 1,711-byte documents were identical.

This control uses high memory unavailable on the target machines. The next diagnostic needs to distinguish a failed memory allocation from a file or relocation error when a W16 bank cannot load. The current log combines all three.

## Experiment 31. Which step failed?

I added a stage number to W16’s bank loader in diagnostic revision 72. I kept the 12 KiB Nano-X heap and the reduced kernel settings from experiment 30. Every bank failure in these two runs occurred at the step that requests a contiguous allocation, after the loader had tried to release idle code.

| Test | Failed requests for bank 6 | Failed requests for bank 8 | Outcome |
| --- | ---: | ---: | --- |
| 636 KiB, translated input, fresh copy of the experiment 30 save | 3 | 1 | [File listed, open failed](images/openerr.png), exit 0 |
| 639 KiB, scancodes, new document | 21 | 7 | Stopped at segment 80 during save, exit 14 |

Each bank consists of code followed by four-byte relocation records. The original loader reserved one block for both. Revision 73 reads the records in batches of 32 using the existing 128-byte buffer. It checks each destination and applies the relocation to a private allocation. The bank becomes callable only after the entire payload passes validation.

| Bank | Previous allocation, rounded to 16 bytes | Code only | Saved |
| --- | ---: | ---: | ---: |
| General APIs | 15,520 | 14,416 | 1,104 bytes |
| Graphics assets | 13,152 | 12,400 | 752 bytes |
| Document APIs | 20,896 | 19,120 | 1,776 bytes |

These are separate requests. Adding the savings would overstate the benefit when only one bank is live. A host test exercised 75 cases including short reads, invalid relocation sites, corrupt checksums and cleanup. An independent comparison of the linked image with the packaged banks confirmed all 904 relocation records.

Repeating the two QEMU tests with revision 73 still produced the same [Open dialog error](images/openerr.png) and another stop at segment 80 after a failed file creation. The first session logged three failed allocations and the second logged 17. Smaller requests helped in these runs, but the saved text still had to survive a complete restart.

## Experiment 32. Separating file operations from text controls

Can Word reopen a saved document without high memory if the W16 file handlers take up less space? I kept the reduced ELKS settings, ten application pages and a 12 KiB display server heap throughout. The BIOS reported 636 KiB for translated input and 639 KiB for scancodes.

Revision 74 reduced W16’s table of assembly entry points from 451 slots to 312 in the small profile. Its 311 API entries still fit, and the build checks the limit. The five resident segments shrank by 1,120 bytes including alignment. For a second comparison I built Nano-X with `-Os -fdata-sections` in place of `-O2`. This reduced the translated server from 74,608 to 71,120 bytes on disk and the scancode server from 75,648 to 72,000. The medium-model client object contents stayed identical.

![Word displays PAGE.DOC and a four-character count after saving under the smaller translated server. The ruler is only partially painted.](images/fourchar.png)

The full document bank also carried W16’s built-in multiline EDIT control. Revision 75 temporarily disabled that control. It cut the bank from 19,120 to 11,360 bytes. Word still edited the test document. This does not tell us which other dialogs need multiline EDIT.

| Revision | Nano-X | Input | Failed bank loads, save / reopen | Text after fresh boot |
| --- | --- | --- | ---: | --- |
| 74 | Original | Translated | 0 / 58 | Open failed |
| 74 | Smaller | Translated | 2 / 2 | Open failed |
| 74 | Smaller | Scancodes | 0 / 1 | Open failed |
| 75 | Smaller | Translated | 10 / 0 | `test` at column 1 |
| 75 | Smaller | Scancodes | 0 / 0 | `test` at column 1 |

Every row produced a 1,711-byte file and two exits with code 0. I compared the executable files with their build outputs and the saved documents between each pair of disks. The copies matched. The first row also produced this warning on exit after the unsuccessful open.

![Word reports that it could not write WINWORD.INI, the preferences file](images/inierror.png)

In the 639 KiB revision 75 run, the [saved document at column 5](images/saved.png) returned at column 1. Both successful reopen frames were identical to this earlier capture.

![Word showing PAGE.DOC and test after the fresh boot](images/reopen.png)

The two test builds differ in resident layout as well as bank size. To keep the control available, the next experiment puts it in a separate bank that W16 can load on demand.

## Experiment 33. A separate multiline EDIT bank

[Revision 77](https://github.com/l00nix/word11-elks-research/tree/cddfd1b/w16) restores the control removed in experiment 32. W16 loads it in a separate 7,776-byte bank. Opening a document can now request the 11,360-byte file bank without bringing in the multiline control. The four W16 banks are independent of the demand-loaded application segments.

### Can the control survive a callback?

I wrote an [independent 8086 probe](https://github.com/l00nix/word11-elks-research/tree/cddfd1b/probe). It creates a multiline EDIT control and sends a character. The parent destroys the control from inside the change notification. The probe creates another control, sends A, Enter and B, then reads back A, carriage return, line feed, B and a terminating zero. It checks all four change notifications, including the first one. Pressing `q` in the parent finishes the test.

![Independent W16 multiline probe showing A and B on separate lines in the second control](images/editctrl.png)

Both keyboard builds produced the same image and returned code 0. I also checked all four linked code banks against the packaged W16 executable, ran 87 synthetic bank-loader cases, nine other host suites and eight QEMU loader checks. The checks include expected refusals and controlled stops.

### What happened to Word?

I repeated the four-letter test under the reduced kernel settings with the smaller Nano-X servers. The last two rows are a separate experiment that redirects the fixed-font requests to the existing proportional font. This saves space but changes font behavior.

| BIOS memory and keyboard | Fonts | Failed bank loads, save / reopen | Document size | Reopened text |
| --- | --- | ---: | ---: | --- |
| 636 KiB translated | Both | 4 / 0 | 1,711 bytes | [test](images/reopen.png) |
| 639 KiB scancodes | Both | 86 / 1 | 1,711 bytes | [Open failed](images/openerr.png) |
| 636 KiB translated | One | 4 / 0 | 1,711 bytes | test |
| 639 KiB scancodes | One | 1 / 0 | 1,713 bytes | test |

Each session returned 0. For each pair I checked the application, W16 and Nano-X against their original build outputs and compared the saved file before and after reboot. All four files contained the expected text followed by a carriage return and line feed. The two extra bytes in the last row remain unexplained. Cross-run binary identity is not a condition of this test.

The 636 KiB run with both fonts needed extra time to repaint. The final screen matched the earlier capture exactly. These are single trials. The scancode failure and the remaining pressure on the general API bank make it premature to claim reliable operation on physical hardware.

## Experiment 34. Editing the saved document

The previous experiments used Save As to create a file. Can Word open that file, change its contents and use Save on the same name?

I started with a fresh copy of the successful 636 KiB translated-input disk from experiment 33. I kept revision 77, both fonts, the 12 KiB Nano-X heap and the original private Word build. I opened PAGE.DOC and left the cursor before the first letter of `test`.

I typed `elks w16 research`, pressed Enter and inserted `qemu document ` with a trailing space. The original four letters became the last word of the second line. Alt+F followed by S saved the document.

![The two edited lines in PAGE.DOC with the insertion point at column 15](images/twolines.png)

After exiting, I ran `sync`, stopped QEMU and booted a copy of the disk. I opened PAGE.DOC again. Word displayed both lines and reported 33 characters.

![Reopened PAGE.DOC with elks w16 research on the first line and qemu document test on the second](images/revised.png)

The file grew from 1,711 to 2,048 bytes. The copies after Save and after the final exit were identical. I checked the three executable files on both disks against their original local builds. Both sessions exited with code 0. W16 logged no failed bank loads during the edit and 23 during the reopen.

The edit exposed an unimplemented [DOS drive-locality query, INT 21h AX=4409h](https://fd.lod.bz/rbil/interrup/dos_kernel/214409.html). Word continued after W16 returned an error. The round trip therefore demonstrates one usable Save path even though this DOS call still failed in revision 77.

## Experiment 35. A smaller bank for dialog boxes

Revision 78 split the 14,416-byte general bank into 7,696 bytes of general APIs and 6,736 bytes for message boxes and help. This slightly increased the total. The advantage is that W16 can allocate either piece separately. [Revision 79](https://github.com/l00nix/word11-elks-research/tree/00ab7f5/w16) also implements the [DOS drive query](https://fd.lod.bz/rbil/interrup/dos_kernel/214409.html) from experiment 34. W16 reports the default drive and its virtual C drive as local, with direct block access unavailable. It returns error 15 for an absent drive.

### Independent checks

The [extended API test](probe/apis.asm) stopped at check 32 on revision 77 and passed on 79. It checks the drive number in BL, the result flags, the error for an absent drive and the older handle query. The [multiline test](probe/edit.asm) now opens a message box after destroying the controls. Pressing Enter returned OK and the test exited with code 0 on both keyboards.

![The independent W16 test displays Two lines verified. Press Enter.](images/modal.png)

I compared the five packaged W16 banks with the linked image. All matched. The host ran 99 bank-loader cases and nine other suites. All eight QEMU loader and API tests gave their expected results, including the deliberately refused cases.

### Short document

With both fonts, the smaller servers and reduced ELKS tables, I repeated the four-letter save, exit, reboot, open and exit sequence. Each row is one pair of sessions.

| Revision | BIOS memory and input | Failed bank loads, save / reopen | File size | Exit codes |
| --- | --- | ---: | ---: | --- |
| 78 | 636 KiB translated | 0 / 0 | 1,711 bytes | 0 / 0 |
| 78 | 639 KiB scancodes | 0 / 0 | 1,711 bytes | 0 / 0 |
| 79 | 636 KiB translated | 0 / 0 | 1,711 bytes | 0 / 0 |
| 79 | 639 KiB scancodes | 0 / 0 | 1,711 bytes | 0 / 0 |

The first F12 still raised a low-memory warning. After dismissal and a retry, the saves completed. The saved file stayed identical across each reboot and all three executable files matched their build outputs. Both revision 79 reopen screens matched the [earlier capture](images/reopen.png) pixel for pixel.

### Longer edit

I copied the same 636 KiB disk used to start experiment 34 and changed just W16 to revision 79. Word reopened the short document. After I typed the two lines and tried to save, the screen stayed here through repeated attempts to dismiss the warning.

![Word displays the two lines behind a low-memory warning on the 636 KiB QEMU guest](images/lowedit.png)

I stopped the guest without a clean exit. The file on disk was byte for byte the original 1,711-byte file. W16 had logged zero failed bank loads. That counter alone cannot predict whether Word will save. This run did not establish that Word reached the new DOS handler.

## Experiment 36. Recovering 4,288 resident bytes

At 636 KiB with translated input, both fonts and the reduced ELKS settings, [revision 80](https://github.com/l00nix/word11-elks-research/tree/e173271/w16) completed the two-line edit with **zero failed W16 bank loads** in both sessions. I started from a copy of the saved four-letter document from experiment 33, replaced only W16, then opened PAGE.DOC and repeated the edit from experiment 34.

![The File menu open over the edited two-line document. Save is available and some rows are blank.](images/update.png)

I pressed S, exited, ran `sync` and booted a copy of the disk. Here is the result of opening the saved file.

![Word shows PAGE.DOC at column 1 with both lines after a new boot. Parts of the ruler and status bar are missing.](images/again.png)

Both sessions returned code 0. The file grew from 1,711 to 2,048 bytes and stayed byte-identical through the second exit. The application, W16 and Nano-X on both disks matched their original builds. The unsupported drive-query message disappeared. In a separate instrumented build I confirmed that Save actually called the handler.

### What changed?

The size profile now reports a source line for most NE validation failures. It keeps the checks and the detailed file I/O errors. I also moved the arrow bitmap helper into the same bank as its caller.

| W16 measurement | Revision 79 | Revision 80 |
| --- | ---: | ---: |
| Resident segments | 219,632 bytes | 215,344 bytes |
| Graphics bank loaded on demand | 12,400 bytes | 14,032 bytes |
| File on disk | 259,418 bytes | 256,410 bytes |

The extra 1,632 bytes in the graphics bank matter while it is loaded. The five banks matched the linked image. I repeated the 99 loader cases, nine other host suites and eight guest checks. They gave the expected results.

### Larger ELKS tables

I also ran the shorter save and reopen sequence from a fresh disk at 636 KiB, with the larger kernel tables from experiment 30. The three runs below used translated input, a 12 KiB Nano-X heap and conventional memory. Each produced a 1,711-byte file.

| Revision and fonts | Failed bank loads, save / reopen | Reopen result |
| --- | ---: | --- |
| 79, both | 0 / 2 | [Open failed](images/openerr.png). Retrying stopped at application segment 20. |
| 79, one | 0 / 0 | [Four letters returned](images/reopen.png). Both sessions exited 0. |
| 80, both | 0 / 0 | Loading application segment 193 failed. Exit 14. |

The W16 bank counter does not include failures to load the application's own segments. Revision 80 still needed a contiguous 7,306 bytes for segment 193. A clean run with smaller tables does not establish how the same program will behave on either physical machine.

## Experiment 37. Which code can W16 release?

During one session Word asked for the largest available block. W16 reported 1,424 bytes. The allocation routine could release idle code to satisfy a request, but `GlobalCompact(0)` measured space with that code still in RAM.

In [revision 89](https://github.com/l00nix/word11-elks-research/tree/8f03cd6/w16), the experimental `-P` plus `-X` path first releases idle code and then asks the allocator how large a block it can actually supply. It leaves locked code, active callers and data in place. It does not rearrange live segments.

### An independent check

The new [8086 test](probe/compact.asm) loads two movable procedures, A and B. The resident caller locks A and calls B. B asks W16 to reclaim space while B itself is still executing. The caller checks that A remains locked, unlocks it and calls B again. This time A should have been discarded. A final call reloads A and checks the original handle and stack pointer.

| Revision 80 | Revision 89 |
| --- | --- |
| ![The old W16 returns code 33 because A was still present after the second compaction](images/compact0.png) | ![The new W16 completes the full lock, release and reload test with code 0](images/compact.png) |

Both runs used the same test executable with two application pages. The eight earlier guest checks also returned their expected results on revision 89. I compared all five banks with the linked image and repeated the 99 bank-loader cases and ten other host suites.

### The menu had separate problems

A low-memory warning does not identify the operation that failed. In one run the 1,424-byte result was followed by a working Save As dialog. Tracing menu calls exposed three other failures.

* A 28-byte caption needed one more byte for the terminator. The revised buffer accepts it and rejects a 29-byte caption without changing the old item.
* W16 lost nonzero IDs attached to menu separators. It now keeps them for changes by ID. Commands take precedence, generated rows remain protected, and a separator cannot trigger a command.
* An append request with the position flag set was rejected. The compatibility handler now ignores that redundant flag when appending.

The menu tests exercise the string bounds, tagged separators, ID collisions and a synthetic row owned by the window manager. They do not cover live regeneration of window lists. Bitmap menu entries and populated system-menu attachment remain incomplete. The cause of the earlier warning is still uncertain.

## Experiment 38. Save on both keyboards

I tested [revision 89](https://github.com/l00nix/word11-elks-research/tree/8f03cd6/w16) with both fonts, a 19 KiB W16 heap and a 12 KiB Nano-X heap. Each short test began on a fresh disk. The first F12 opened Save As on all three runs.

![The first F12 brings up Word’s Save As dialog in the 636 KiB guest. The filename box is empty.](images/firstf12.png)

For each two-line test I booted a copy of the corresponding saved disk, opened PAGE.DOC, typed the [same two lines as before](#experiment-34-editing-the-saved-document) and saved over the existing file. I used Alt+F then S with translated input and Shift+F12 with scancodes. Each pair of counts below covers the save session and a fresh boot to reopen the file.

| BIOS memory and input | ELKS tables | Four letters, 1,711 bytes | Two lines, 2,048 bytes |
| --- | --- | --- | --- |
| 636 KiB translated | Reduced | Reopened, 0 / 0 failed loads | [Reopened](images/again.png), 0 / 0 |
| 639 KiB scancodes | Reduced | Reopened, 0 / 4 | Reopened, 4 / 4 |
| 636 KiB translated | Larger | Reopened, 0 / 0 | Stopped opening the short file before editing |

For each successful pair, both exits returned 0, the document was unchanged by reopening it and the three executables matched their original builds. Each of the four failures in the scancode reopen was an allocation failure for the 14,032-byte graphics bank. The text survived, but the buttons above it were blank.

![Word with both lines present and several blank toolbar buttons on the 639 KiB guest](images/scankeys.png)

### The larger configuration is sensitive to small changes

The second attempt to open the same short document stopped at segment 193. I had copied the disk and reinstalled the identical W16 executable before that run. I then repeated the ten-page test with two more copies, without reinstalling W16. One reopened the file and one reported a missing document after the file bank failed to load. This rules out the reinstall as a necessary condition for failure.

I also tried two smaller limits on the number of application code pages using plain copies of the saved disk. With six and eight pages I got [Document does not exist](images/openerr.png). The 1,711-byte file was present and unchanged in both cases. The two sessions logged one and five failed W16 bank loads respectively.

Shrinking the W16 heap also had a cost. At 17 KiB, the first save succeeded, but W16 could not create every control while reopening. At 15 KiB it failed to grow a menu to 57 items and Word stopped before editing.

![Word reports insufficient memory during startup with the 15 KiB W16 heap](images/heap15.png)

The 15 KiB run returned code 0. That is why the test checks the title, visible text and saved file in addition to the return code.

## Experiment 39. Two graphics calls and the remaining imports

[Revision 92](https://github.com/l00nix/word11-elks-research/tree/da756c7/w16) binds **242 of 267** distinct imports from the private Word build. In a diagnostic copy of revision 89 I printed the module and ordinal of each unresolved import as the loader set up its stop entries. I matched the 27 pairs against the [original import survey](imports.md). Two now bind. The new loader reports 25 remaining stops.

### Testing GDI without Word

* **GDI.62 CreatePenIndirect** reads a ten-byte Win16 pen description and uses W16's existing pen allocator. It rejects a null address, an offset that would wrap and a range ending beyond 1 MiB. Pen style support is still limited.
* **GDI.94 GetViewportExt** returns the viewport width and height in AX and DX. W16 supports a fixed 1 by 1 mapping on memory device contexts. The test sets a display context to 37 by −19 to exercise both halves of the return value.

I checked the [Win16 calling conventions](https://github.com/wine-mirror/wine/blob/master/dlls/gdi.exe16/gdi.exe16.spec), [pen structure](https://github.com/wine-mirror/wine/blob/master/include/wine/wingdi16.h) and [viewport return format](https://github.com/wine-mirror/wine/blob/master/dlls/gdi.exe16/gdi.c#L1663-L1670) against Wine. The [independent 8086 probe](probe/draw.asm) also selects the new pen, restores the previous one, deletes the new object and checks the stack pointer. This checks object handling. It does not measure the rendered line width or colour.

| Revision 89 | Revision 92 |
| --- | --- |
| ![The W16 stop entry reports GDI.94 and exit 13](images/gdi89.png) | ![The same graphics probe binds and returns 0 on revision 92](images/gdi92.png) |

I compared the probe files on the test disks. The same executable passed with both keyboard drivers on revision 92. The five W16 code banks matched the linked image, and all 99 loader cases, ten other host suites and nine previous guest checks gave their expected results.

### Which calls still stop?

The loader in this configuration can start Word with unresolved imports. It stops on a call through one of these entries. A resolved entry can also be incomplete. The binding count is not a percentage of Word features supported.

| Module | Remaining ordinals and names |
| --- | --- |
| GDI | 40 FillRgn, 42 InvertRgn, 125 CreateMetaFile, 126 CloseMetaFile, 127 DeleteMetaFile, 133 GetEnvironment, 175 EnumMetaFile, 176 PlayMetaFileRecord, 352 GetPhysicalFontHandle |
| KERNEL | 110 PatchCodeHandle |
| KEYBOARD | 4 ToAscii |
| USER | 11 SetSystemTimer, 123 CallMsgFilter, 126 InvalidateRgn, 182 KillSystemTimer, 185 GrayString, 187 EndMenu, 223 SetKeyboardState, 227 GetNextDlgGroupItem, 233 SetParent, 234 UnhookWindowsHook, 235 DefHookProc, 271 GlobalGetAtomName, 306 MenuWndProc, 336 LoadCursorIconHandler |

## Experiment 40. A second edit after reboot

Can Word update the same document again after rebooting? I kept [revision 89](https://github.com/l00nix/word11-elks-research/tree/8f03cd6/w16) and the 636 KiB translated-input profile from [experiment 38](#experiment-38-save-on-both-keyboards), with both fonts and the reduced ELKS tables.

1. Boot a copy of the disk containing the two-line document and open PAGE.DOC.
2. At column 1 type `field notes from qemu` and press Enter. Type `saved twice in word` and press Enter again. Both original lines move down the page.
3. Press Alt+F then S, exit, log in and run `sync`. Stop QEMU and copy the disk.
4. Boot the copy and open PAGE.DOC. Check all four lines, including the old text below the new paragraphs.

![Word displays four lines after a second update of PAGE.DOC and a fresh boot. The fourth line reads qemu document test.](images/fourline.png)

The document stayed at 2,048 bytes. Its contents changed on Save and stayed byte-identical through the subsequent reopen and exit. I compared all three executables with their original builds on both disks. Both sessions returned code 0 with zero failed W16 bank loads.

### Separating keyboard and memory settings

In the earlier trials I changed the BIOS memory setting and the keyboard together. I filled in the two missing combinations with the same short document test on revision 89. Each cell shows failed W16 bank loads during Save As and reopening. All four pairs returned the four letters, preserved the 1,711-byte file and exited cleanly.

| Input | 636 KiB | 639 KiB |
| --- | --- | --- |
| Translated | 0 / 0 | 0 / 0 |
| Scancodes | 0 / 0 | 0 / 4 |

The diagonal results come from experiment 38. Each combination has only one trial. Both drivers worked at 636 KiB, and translated input also worked at 639 KiB. These guests cannot reproduce a physical machine's memory layout, keyboard timing or display.

## Experiment 41. A pattern that should disappear on the second pass

While opening the two-line document, Word requested eight narrow patterned rectangles. The trace showed widths of 19 or 20 pixels at height 1 and heights of 14 or 15 pixels at width 1. W16 logged a fallback to a flat fill for raster operation `00A50065`.

[Microsoft’s raster operation table](https://learn.microsoft.com/en-us/windows/win32/gdi/ternary-raster-operations) identifies that operation as `PDxn`. On a one-bit display a zero pattern pixel should toggle the destination. A one should leave it alone. Applying the same pattern twice should restore the original image.

[Revision 95](https://github.com/l00nix/word11-elks-research/tree/af22cf8/w16) uses the CGA driver's XOR drawing path. W16 looks up the device pixels for the two brush colours and builds a transparent mask using the brush origin. It also handles a solid brush. The change covers the monochrome display path. It does not implement this operation on memory bitmaps or colour displays.

### How to see the difference

I wrote a [small pattern probe](probe/pattern.inc) using a 16 by 8 monochrome bitmap. It starts with two opposite backgrounds. The first column is untouched, the middle receives one pass and the right receives two. The two middle patterns should be opposites. Press `q` to close the test.

| Revision 92 | Revision 95 |
| --- | --- |
| ![The older build shows only one light rectangle. Both patterns and the light rectangle on the right are missing.](images/pattern0.png) | ![Two opposite checkerboards appear in the middle column. The right column matches the left.](images/pattern.png) |

Both revisions returned code 0. To check the drawing, I compared all six 81 by 16 rectangles in the original QEMU screen dumps. QEMU doubles each scanline. That gives 15,552 displayed pixels. Revision 92 differed from the expected output at 5,184 pixels. Revision 95 had zero mismatches with either keyboard driver.

The host brush test decoded 86,450,962 pattern pixels across the original copy tests and the new cases. It also checks reversed colours, equal colours, bad dimensions and failure to resolve a colour. The frame and menu tests, ten other host suites including the bank loader, and nine previous guest loader checks passed. The five packaged banks matched the linked image. Resident size was 216,256 bytes, 560 bytes above revision 92.

## Experiment 42. Correcting text after a reboot

[Experiment 40](#experiment-40-a-second-edit-after-reboot) left four lines in PAGE.DOC. I booted another copy of that disk with the same 636 KiB settings, translated input and W16 revision 89. I opened the file and typed `w17` at the start of the first line. Backspace had to remove the 7 while keeping the next letter in place. I then typed `6` and a space, saved with Alt+F then S, exited and ran `sync`.

| Before Backspace | Reopened from disk after a fresh boot |
| --- | --- |
| ![The first line starts with w17field.](images/typo.png) | ![The first line now reads w16 field notes from qemu. All three other lines are intact.](images/correct.png) |

The corrected screen before Save and the reopened screen matched pixel for pixel. The document changed from the previous version and stayed at 2,048 bytes. Its contents matched byte for byte across the last reboot and exit. Both runs returned code 0 with no failed bank loads. The screenshots here are from QEMU.

## Experiment 43. Four document tests on revision 95

I applied the [public W16 patch](https://github.com/l00nix/word11-elks-research/tree/af22cf8/w16) to a clean checkout of the pinned upstream revision and rebuilt with the same compiler and dependencies. The resulting W16 executable matched the tested 257,490-byte file byte for byte. Its SHA-256 was `809df9f01f72c31c9631ff5f2d342ce0e9b75537f9ccefa4a09c0614c1c28702`.

I used the [private document test](https://github.com/l00nix/word11-elks-research/blob/af22cf8/w16/README.md#private-document-test) with the stable launcher, both fonts, reduced kernel tables and high memory disabled. Each row below represents a separate test with a fresh QEMU boot between Save and Open. The two-line edits began on copies of the short documents saved under revision 89, with W16 replaced by revision 95.

| Conventional memory and keyboard | Task | Reopened text | Bytes | Failed bank loads across both sessions |
| --- | --- | --- | ---: | ---: |
| 636 KiB translated | New document, F12 | [test](images/reopen.png) | 1,711 | 0 |
| 639 KiB scancodes | New document, F12 | [test](images/reopen.png) | 1,711 | 0 |
| 636 KiB translated | Insert two lines, Alt+F then S | [Both lines](images/again.png) | 2,048 | 0 |
| 639 KiB scancodes | Insert two lines, Shift+F12 | [Both lines](images/again.png) | 2,048 | 0 |

I compared the full reopened screens to the linked captures. Each matched exactly, so the links reuse the existing images. Each saved file contained the expected test strings and remained byte-identical through reopen and exit. I checked the W16, display server and application files on all eight disks. All eight sessions returned 0. These are single trials with the reduced kernel settings.

### Keyboard check before hardware trials

I also launched the [independent keyboard test](#experiment-24-isolating-the-keyboard) from a separate directory in QEMU with its own W16, translated-input server and short shell script. With both the earlier PPC test files and revision 95, typing `ab3` produced the [same screen](images/keys.png) and `q` closed the window with code 0. When I left the earlier test idle, the 90-second close request produced exit code 13. These results describe the emulator. The next [physical PPC test](#experiment-45-keyboard-input-on-the-physical-ppc512) checks the same sequence.

## Experiment 44. Two files of the same size

I tried to keep the experimental runtime entirely separate from the normal W16 installation. In a fresh 636 KiB QEMU guest I put revision 95, the translated-input server, the private application and a short launch script in one directory. The script changed to that directory, set `NXSERVER` to the local server, disabled persistence and the mouse, then replaced the shell with W16. I kept the reduced kernel settings, both fonts and the same W16 arguments as in experiment 43.

| Standard launcher after Save | Separate directory after Save and again after reopening |
| --- | --- |
| ![The first line reads test and the status bar reports column 5.](images/saved.png) | ![The same PAGE.DOC title above a blank page. The status bar reports column 1.](images/blank.png) |

Both files measured **1,711 bytes**. The first contained `test`. The other did not. The second screen was already blank after sending the four keys, before F12. The filename dialog accepted `page`. On a new boot Word asked for the user name again. After dismissing that prompt and opening PAGE.DOC, I got the same blank screen. There is no evidence here that Save discarded visible text.

### Follow-up checks

- Enabling the serial mouse still produced a blank 1,711-byte file.
- Using an absolute path for W16 or increasing the wait after the name prompt from 26 to 42 seconds still left the first line blank.
- Sourcing the script in the existing login shell instead of launching it with `exec sh` gave the same result. In all five trials the QEMU frames immediately before and after sending `test` matched byte for byte.
- Opening the File menu in follow-up runs produced 25 dropped `WM_SYSCHAR` messages per run. The missing text preceded the warnings. The original blank save produced no such warnings. There was no normal W16 exit marker on that save run.

The [next comparison](#experiment-46-where-does-typing-go) held the working directory and launch environment fixed while changing the runtime path. Before testing installation, require visible text before Save, then check the contents on disk and again on screen after reboot.

## Experiment 45. Keyboard input on the physical PPC512

The Amstrad PPC512 displayed `ab3` in a W16 window. The operator typed the three characters at the local keyboard and pressed `q`. The display returned to the ELKS 0.9.2 login prompt. The runtime log recorded **exit code 0**. The [probe](probe/keys.asm) checks that it created one window and received exactly those three characters in order.

![A W16 input check window on the physical PPC display shows ab3 below the Input label.](images/ppckeys.png)

*Screen crop from the operator’s video at 10.97 seconds. The dark text and light background are visible in the original recording. No contrast adjustment was applied.*

The recording shows `a` by 3.75 seconds, `ab` by 6.25, `ab3` by 10 and the login prompt by 12.5. These times include the operator’s pauses. The instructions visibly redraw between keystrokes. The log records three invalidations. The probe invalidates the whole client area after each character.

Compare the [same test in QEMU](images/keys.png). The emulator’s original graphics capture contains two shades, RGB 168/168/168 and 255/255/255. The physical display shows much stronger contrast with the opposite polarity. The video cannot establish which part of the display path accounts for the difference.

### Reproducing the test

Use the [keyboard probe generator](probe/keys.py) and the translated-input CGA server. The PPC used the revision 55 test set from experiment 43 in a temporary directory, with a 276,786-byte W16 runtime, 74,608-byte Nano-X server, 1,648-byte probe and a short launcher. The launcher selected the local server, disabled the mouse and server persistence, and ran `./w16 -q 90 -t -P 2 -X keys.exe 2>log`. The operator replaced a normal login shell to free memory, so quitting logged out. Keep a system’s initial shell running if it is process 1.

This test exercised graphics, keyboard input and shutdown. The PPC has yet to run Word. No application files from the museum archive were needed.

## Experiment 46. Where does typing go?

In experiment 44, the same file size concealed two different outcomes. I repeated the test on revision 95 with three commands, each from the same directory. I used the standard launcher, called the installed runtime directly, then called an identical copy in a private directory. With the serial mouse set to an unused port all three pages stayed blank. With QEMU’s mouse on the second serial port, even the isolated script accepted `test`. The default QEMU mouse settings also worked. I saved, exited, synced, copied the disk, rebooted and reopened the default-settings file. It contained the four letters. Both runs returned 0 with no failed bank loads.

### One session, two pointer positions

I started a separate 636 KiB guest using the private script with the mouse connected to the second serial port. I typed `test`, moved the pointer straight up by 18 native pixels and typed `abc`. Then I moved it back down by 18 pixels and typed the same letters again. I never clicked.

| Pointer over the ruler | Pointer over the page |
| --- | --- |
| ![The page still says test and the status bar shows column 5.](images/ruler.png) | ![After moving the pointer back down and typing abc again, the page says testabc at column 8.](images/paper.png) |

The first movement and keystrokes changed just 64 displayed pixels, all in the two pointer positions. The second movement returned the pointer to its starting point. All 106 differences from the original frame were now in the document and status area.

### Following a keystroke

In two additional diagnostic runs I recorded both W16’s keyboard focus and the Nano-X event recipient. Both had the same Win16 focus and Nano-X reported native focus on the root. The difference was which child received the letters.

| Pointer location in 640 × 200 coordinates | Win16 focus | Win16 recipient | Visible text |
| --- | --- | --- | --- |
| Over page at (395, 116) | 0x120 | 0x120 | test |
| Mouse disabled, default position (320, 100) | 0x120 | 0x130 | Blank |

[GsDeliverKeyboardEvent in Nano-X](https://github.com/ghaerr/microwindows/blob/ac1063aec73d341db04d5f08aa8eb601215a69bc/src/nanox/srvevent.c#L550-L601) starts from the window under the pointer when it is a descendant of the native focus window. W16 used that event recipient. This explains how a keyboard-only machine can send the letters to the wrong child even with the correct Win16 focus recorded.

## Experiment 47. Why the screen looked washed out

The [PPC video](#experiment-45-keyboard-input-on-the-physical-ppc512) showed dark letters on a light background. The original QEMU screen dumps showed white letters on grey. The corresponding PNGs preserved those colours.

| Original QEMU display | Same guest with one BIOS call omitted |
| --- | --- |
| ![The keyboard probe displays ab3 in white on grey.](images/keys.png) | ![The same ab3 input appears in black on white.](images/keymono.png) |
| ![The corrected four-line document has low contrast.](images/correct.png) | ![The same four lines appear as black letters on a white page.](images/contrast.png) |

The CGA server selected BIOS mode 6, then requested colour 15 with INT 10h, AX 0B00h. [SeaVGABIOS dispatches that request](https://github.com/coreboot/seabios/blob/master/vgasrc/vgabios.c#L432-L436) to [code that changes background palette entry zero](https://github.com/coreboot/seabios/blob/master/vgasrc/stdvga.c#L17-L31). In a disposable QEMU build I kept the mode switch and omitted the subsequent colour request. The translated-input server shrank from 71,120 to 71,104 bytes. The PPC configuration stayed unchanged.

I compared all 256,000 pixels of each pair of QEMU dumps. Every grey pixel (168 per channel) became white and every white pixel became black. No shapes moved in either pair. The four-line page had 40,714 dark pixels. I verified the same 2,048-byte document, application and revision 89 runtime on the disk after reopening. W16 returned 0 with no failed bank loads.

### Repeating the comparison

Use a separate checkout for the [QEMU server build](w16/README.md#host-build). In `drivers/scr_cga.c` omit the `int10(0x0b00,0x000f)` line in the monochrome branch. Rebuild the translated-input server with the same two fonts, regions and 12 KiB heap. Change only that server on a copy of the test disk. The captures above came from QEMU 11.1.0 with standard VGA emulating CGA. The original captures remain in the earlier experiments. Both new pictures are unadjusted guest captures. No change to a physical CGA BIOS is implied.

## Experiment 48. Focus before the window appears

[Experiment 46](#experiment-46-where-does-typing-go) showed that the pointer could decide where letters went. An independent [8086 test](https://github.com/l00nix/word11-elks-research/blob/6b76a9d/probe/focus.asm) now reproduces the cause without a document or a keyboard. It creates a hidden child, asks for focus, shows the child, queries the focused window and counts focus notifications.

| Guest test | Revision 95 | Revision 97 |
| --- | --- | --- |
| Focus after the first show | Exit 11, wrong window | Exit 0, expected child and one notification |
| W16 file size | 257,490 bytes | 257,618 bytes |
| Resident W16 segments | 216,256 bytes | 216,352 bytes |

W16 remembered the request while the child was hidden. Nano-X still reported the root window. The [patch](https://github.com/l00nix/word11-elks-research/blob/6b76a9d/w16/README.md#independent-checks) retries native focus when W16 first shows that child, provided its client has area, its window chain is visible, input is allowed and the root still owns focus. Sending a second Win16 focus message would notify the application twice. The retry only calls Nano-X.

I verified the five bank layouts and ran 16 host suites. Two keyboard harnesses needed to use the current event helper and key constants. With the mouse disabled in a 636 KiB guest, the four letters of `test` now reached the editor. I saved PAGE.DOC, restarted from a copy of the disk and read the four letters back. The two 1,711-byte documents matched byte for byte.

![The document shows test with the caret at column five and the pointer still at its starting position.](images/firstfocus.png)

*Separate revision 97 run with the [black-on-white QEMU server](#experiment-47-why-the-screen-looked-washed-out), no mouse and the same input.*

**Exit remains a separate failure.** After saving, Alt-F went to the ruler. One keypress produced 23 dispatches of the system key in a traced run. A separate kernel diagnostic reported stack overflow. With an 8 KiB stack in place of 6 KiB the test reached exit 0, but the message queue overflowed. I kept the 6 KiB stack. With the serial mouse driver enabled, the same revision completed both sessions with exit 0 and no failed bank loads.

## Experiment 49. When a status window takes the keyboard

Tracing window lifetimes changed the diagnosis. Both Save As dialogs gave focus back to the editor. A newly created status window then reused a dialog's numeric handle. Looking only at that number made it appear the old dialog still held focus.

The temporary window came to the front twice. On the first call to BringWindowToTop, W16 both raised the child and gave it the keyboard. When the program hid it, Nano-X returned focus to the root. Alt-F went to the ruler again.

Revision 101 still raises the child. It preserves keyboard focus for ordinary child raises and retains the previous activation path for top-level windows and direct MDI children. This covers the tested same-window case. It does not implement activation across inactive top-levels. Microsoft's [current BringWindowToTop description](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-bringwindowtotop) distinguishes the raised child from the top-level window that is activated. Historical conformance remains untested.

I extended the [independent probe](probe/focus.asm) to raise and then hide a sibling. It checks that the original child still has focus and received exactly one focus notification. The 1,537-byte program runs without keyboard input or a mouse.

| W16 revision | Result from the same probe |
| --- | --- |
| 95 | 11, missing focus on first show |
| 97 | 13, focus lost when the sibling came forward |
| 101 | 0, still focused after raising and hiding the sibling |

![PAGE.DOC displays test after Save As with the mouse disabled.](images/raisefix.png)

*QEMU, revision 101, 636 KiB, translated keyboard and the high-contrast server. This is the first session, immediately after Save As.*

Both palette variants now saved and exited with code 0. The second boot still failed. The saved profile skipped the name dialog, leaving the pointer over a different child when the editor appeared. The first Alt-F filled the queue and W16 dropped 25 system character messages in each run. Both displayed the saved text. Neither completed a normal second exit.

## Experiment 50. Edit and reopen without a mouse

**The saved profile changed which window received the first key.** On a first launch the name prompt appeared and then closed. On the next launch Word went straight to an empty document. The two document windows looked identical, yet the second time Nano-X reported a sibling of the editor under the pointer. The root-only retry from experiment 48 therefore did nothing.

Revision 103 completes a pending focus request when the child first appears and the native focus belongs to the root or another window within that same top-level window. A foreign client, a different top-level window and a blocked or hidden child are excluded. W16 sends no duplicate focus notification. I ran 16 host test suites, verified all five native bank layouts and repeated the independent [focus test](#experiment-49-when-a-status-window-takes-the-keyboard) with exit 0. W16 measured 257,698 bytes on disk and 216,400 bytes in resident segments.

### Two complete document tests

I started from clean disks with 636 KiB conventional memory, reduced kernel tables, translated keyboard input, a private application directory and the mouse disabled. In each first session I entered `test`, saved PAGE.DOC, closed Word and ran sync. I booted a copy, opened the document with Alt-F then O and closed Word again with Alt-F then X.

| QEMU display server | First exit | Exit after reboot | File before and after reboot | Dropped messages | Failed bank loads |
| --- | --- | --- | --- | --- | --- |
| Original CGA palette | 0 | 0 | Identical, 1,711 bytes | 0 | 0 |
| [Black on white](#experiment-47-why-the-screen-looked-washed-out) | 0 | 0 | Identical, 1,711 bytes | 0 | 0 |

### Can the reopened document still take input?

For a separate edit test I used a copy of the high-contrast disk saved under revision 101. I replaced just W16 with revision 103. The reopened screen matched the clean revision 103 run pixel for pixel. With the insertion point at column 1, I typed `ab3` and a space, used Alt-F then S, exited and synced the disk. Both sessions below used revision 103.

| Before editing | After another boot |
| --- | --- |
| ![PAGE.DOC reopens with test and the caret in column 1.](images/beforeab.png) | ![After a second save and another boot the first line reads ab3 test.](images/afterab.png) |

The edited file grew to 2,048 bytes. Its contents matched byte for byte across the last reboot and exit. Both sessions returned 0 with no dropped messages or failed bank loads. I also compared the application, W16 and Nano-X files on both disks with the local inputs. The [PPC keyboard test](#experiment-45-keyboard-input-on-the-physical-ppc512) inspired the three characters. These two Word screenshots came from QEMU.

## Experiment 51. Save without F12

The [PPC test](#experiment-45-keyboard-input-on-the-physical-ppc512) verified letters and a digit. To use the File menu we also need Alt and Enter. I tested the keyboard sequence in QEMU with the translated-input server, mouse disabled and no function keys.

![The open File menu in Word shows Save, Save As, Open and Exit.](images/filekeys.png)

*QEMU at 636 KiB with W16 revision 103. The menu opened after Alt-F. The two trials below had identical menu screens.*

| First save in Document1 | Parent process | Reopen | Result |
| --- | --- | --- | --- |
| Alt-F, then A for Save As | Standard init with the login shell replaced by the launcher | Alt-F, then O | `test` in PAGE.DOC |
| Alt-F, then S for Save | Reduced shell retained as PID 1 | Alt-F, then O | `test` in PAGE.DOC |

I entered `page`, pressed Enter, accepted the summary with Enter and used Alt-F then X. I ran sync and booted a copy of each disk, opened `page.doc` and exited again. All four sessions returned 0 with no dropped messages or failed bank loads. Each 1,711-byte file matched its own copy across reboot. The two rows also differ in how Word was launched, so they demonstrate two working combinations without isolating the effect of either key.

### A separate check for Alt

The [new 8086 test](probe/keys.asm) requires no copy of Word. In a fresh host directory run `python3 /path/to/probe/keys.py alt` with NASM installed. In a disposable guest use the [translated keyboard setup](https://github.com/l00nix/word11-elks-research/blob/4846e1c/w16/README.md#mouse-free-qemu-launch) and replace the application launch line with `exec ./w16 -q 90 -t -P 2 -X alt.exe 2>log`.

![The independent W16 test shows Ffs+ after Alt-F, s and Enter.](images/altkeys.png)

1. Hold Alt while pressing F, then release both. The first `F` records a system key down. The lower-case `f` records the translated system character. Both require the Alt context bit.
2. Press lower-case S, then Enter. The probe adds `s` and `+`.
3. Look for `Ffs+` and press Q in lower case to exit. In QEMU the log reported code 0. Without Alt the control run displayed `?s+` and returned 13. Ordinary letters cannot imitate the two system messages.

This probe checks keyboard messages. The File menu itself was tested in Word in QEMU. The physical PPC test so far covers `ab3` and Q.

## Experiment 52. Can the console shell stay running?

The PPC has a login process that can restart its shell. In the HP configuration the shell itself runs as process 1. If we replace that shell and the application exits, there may be no prompt to return to. I tested this constraint on disposable QEMU disks, keeping a parent shell alive during the entire run.

All three guests used revision 103, 636 KiB, the reduced kernel settings, translated input and the high-contrast server. I ran `meminfo -mf` before launching. The middle column adds the shell's code and data segments. The third column measures the largest free block while meminfo was running.

| Parent shell | Resident bytes | Largest free block in bytes | Result |
| --- | ---: | ---: | --- |
| Standard ash | 66,560 | 424,960 | Bank allocation failed during startup, exit 14 |
| Full sash | 50,016 | 441,504 | A code segment would not fit, exit 14 |
| Reduced sash | 16,720 | 476,560 | Saved, returned to the shell, rebooted, reopened and exited again |

The smaller shell freed 49,840 bytes compared with ash. Its data segment also fit in a different memory arena. I verified the prompt after the first exit by running sync and ps. The second session reopened the 1,711-byte file unchanged. Both returned 0 with no failed bank loads or dropped messages.

![After exiting Word, ps shows the 16,720-byte shell still running as process 1.](images/shell.png)

### Repeat only on a disposable guest

I built the 8,544-byte shell from a separate copy of ELKS 0.9.2's `elkscmd/sash`. I disabled `BUILTINS` and `WILDCARDS` in config.h and set `-maout-heap=2048 -maout-stack=2048` in its Makefile. I kept ash available for interpreting the launcher. The reduced shell has no job here beyond taking commands, starting a child and waiting for it.

My guest requested `init=/bin/sash`, but the boot console reported a fallback to `/bin/sh`. I verified the binary in that slot on each disk. On the disposable sash images ash was available separately as `/bin/ash`. From the resident shell I ran `/bin/ash /root/wlab/go` as a child. Keeping regular init in memory as well as the small shell in another test still led to exit 14.

This result applies to the test disks. **No shell or boot configuration was replaced on either physical machine.** The PPC has a second independent keyboard check staged in a separate directory. The [original PPC result](#experiment-45-keyboard-input-on-the-physical-ppc512) remains the confirmed hardware keyboard test.

## Experiment 53. Is 630 KiB enough?

I removed the QEMU debug and trace options from the [private launcher](https://github.com/l00nix/word11-elks-research/blob/4846e1c/w16/README.md#mouse-free-qemu-launch), used the original translated CGA server and kept mouse input off. The four local files together occupied 1,235,240 bytes before filesystem overhead, configuration, logs or documents. At 636 KiB, both sessions exited normally. I read all four files back from each image and compared them to the local inputs.

At 620 and 628 KiB the first save and exit also succeeded, but the next launch could not complete Open. To isolate the second boot I copied the same 636 KiB saved disk for every repeat and for the first 630, 632 and 634 KiB trials. The first 628 KiB attempt used its own original disk. The BIOS memory value changed before the boot sector ran.

| Conventional memory | First attempt | Repeat from the 636 KiB disk |
| --- | --- | --- |
| 628 KiB | Failed to load 7,306 bytes on a disk originally saved at 628 KiB | Failed to load 7,306 bytes |
| 630 KiB | Reopened and exited | Reopened and exited |
| 632 KiB | Failed to load 8,638 bytes | Failed to load 8,638 bytes |
| 634 KiB | Reopened and exited | Reopened and exited |
| 636 KiB | Reopened and exited | Reopened and exited |

The repeat files all matched the original 1,711 bytes, including after the controlled stops. These outcomes rule out a simple minimum-memory claim. They suggest that the placement of live allocations matters. The runs alone cannot identify which allocation split a free block. A screen that displays the saved text also needs a verified exit to count as a pass.

## Experiment 54. Which change helped at 632 KiB?

I repeated the second boot from the same saved disk, changing one thing at a time. A pass requires the correct title and text, exit 0, no failed bank loads or dropped messages and a byte-identical document. Each cell represents one run.

| Change from revision 103 | 628 KiB | 630 KiB | 632 KiB | 634 KiB | 636 KiB |
| --- | --- | --- | --- | --- | --- |
| None | Stop | Pass | Stop | Pass | Pass |
| Nano-X null mouse driver | Stop on exit | Pass | Pass | Pass | Pass |
| Reclaim idle code before allocations of 256 bytes or more | Stop | Pass | Pass | Pass | Pass |
| Reclaim idle code before every nonempty allocation in the same path | Stop | Pass | Pass | Pass | Pass |

The first variant substituted `drivers/mou_null.o` for `drivers/mou_ser.o` in the server build. The server shrank from 71,120 bytes to 69,648. At 628 KiB this version displayed the title and text, failed two bank allocations and stopped on exit. The other two variants lowered the 64-paragraph threshold in W16's `allocate_storage` to 16 or 1. All 20 copies of PAGE.DOC matched the original, even when the application stopped.

The results reinforce the need to check exit as well as the screen. These alternatives all helped at 632 KiB, but none completed the smaller test. More frequent reclamation can also add disk reads. I kept both the serial mouse driver and the existing 64-paragraph threshold for the next change.

## Experiment 55. Releasing idle startup code

The NE format lets a segment request loading at startup and also allow later discard. [Revision 103](https://github.com/l00nix/word11-elks-research/tree/d4f1f92/w16) kept all preloaded code resident. With the experimental `-P` and `-X` options together, revision 107 treats a preloaded segment as a candidate for later release when it is both movable and discardable. The loader still excludes data, the entry segment, fixed code and libraries. Existing rules protect locks, callers and active return paths.

The first prototype counted the startup pages but loaded more than the requested limit. An independent three-level call succeeded even with a two-page budget. The [revised loader](w16/README.md#preloaded-code-tests) limits eligible startup pages to the budget and uses the same stable entry points before and after a reload. The budget counts segments of different sizes. It cannot guarantee that enough bytes are available.

### Checking the boundary independently

The [new generator](probe/preload.py) changes just the PRELOAD flags of movable code in the existing 8086 probes. The original tests and their generated binaries stay separate. I also ran all 16 host suites and checked all five native bank layouts. The revised W16 measured 257,762 bytes on disk and 216,464 resident bytes, an increase of 64 bytes in each case.

| Independent test with revision 107 | Result |
| --- | --- |
| Lock one page, compact, unlock, compact and reload it | Exit 0 with two pages. The same preloaded test on revision 103 returned 33 because unlocked code stayed resident. |
| A, B, A with a one-page budget | Exit 0 |
| Three nested calls | Controlled stop 14 with two pages, exit 0 with three |
| Raw return address in the caller | Controlled stop 14 with one page, exit 0 with two |
| Far-call register, relocation and stack checks | Exit 0 with two pages |
| Direct reference to movable preload code | Rejected during relocation with `-X`. Without it, the old resident behavior returned 0. |

### A second boot at lower memory settings

For each row I copied the same disk used for [experiment 53](#experiment-53-is-630-kib-enough), installed the new W16 in the private directory and confirmed its bytes. The server still used the original palette. Each session attempted to open PAGE.DOC without a mouse. I checked the title, text, exit status, logs and file after shutdown.

| BIOS conventional memory in KiB | Result with revision 107 |
| --- | --- |
| 604 | The loader could not allocate a code segment and stopped with 14. |
| 608 | Word reported that the document did not exist while it appeared in the file list. I stopped the guest at the alert. |
| 612, 616, 618, 620, 624, 628, 630, 632, 634, 636 | Each opened the document and returned 0. No failed bank loads or dropped messages. |

All twelve copies of PAGE.DOC were byte-identical to the original. The 608 KiB alert alone does not identify the reason for the failed Open. A pass at 612 KiB applies to reopening this file on this disk. It sets no lower bound for a fresh document, a full save or a physical computer.

In a separate instrumented QEMU launch at 636 KiB, I counted releases and reloads of eligible preloaded code during Open and Exit. There were 44 releases and 42 reloads. At the peak, 1,387 paragraphs (22,192 bytes) of this code were out of memory at once. These are repeated operations on a small set of segments. The counter build and its disk layout differ from the uninstrumented runs. The cost on an 8086 with slower storage still needs to be measured.

### The same disk, four more KiB

I repeated the 608 and 612 KiB tests with the high-contrast QEMU server for these screenshots. The 608 KiB run reproduced the alert. The 612 KiB session returned 0 with no failed bank loads or dropped messages. I verified the file contents in both copies.

| 608 KiB | 612 KiB |
| --- | --- |
| ![Word says Document does not exist while page.doc is listed behind the alert.](images/alert608.png) | ![Word opens PAGE.DOC with test at the start of the first line.](images/open612.png) |

I also repeated the full [mouse-free test](#experiment-50-edit-and-reopen-without-a-mouse) on a fresh 636 KiB disk with revision 107, using the high-contrast server. Both sessions returned 0 and the 1,711-byte document matched after reboot. There were no failed bank loads.

## Experiment 56. Can we save disk reads?

The compact W16 build releases idle code before allocating global blocks of 1,024 bytes or more. I tried removing just this early release from revision 107. The normal retries on allocation failure and the application's explicit compaction requests remained in place.

In two instrumented runs with the same saved disk at 636 KiB, Open and Exit reloaded preloaded code 42 times with the current policy and 37 times without early release. Both reached the same peak of 22,192 bytes released. I also repeated the memory checks with separate builds without counters.

| BIOS memory | Revision 107 | Without early release |
| --- | --- | --- |
| 612 KiB | Pass | Could not allocate 16,409 bytes, stop 14 |
| 620 KiB | Pass | Returned 0 with two failed bank loads |
| 628 KiB | Pass | Returned 0 with eight failed bank loads |
| 632 KiB | Pass | Returned 0 with eight failed bank loads |
| 636 KiB | Pass | Pass |

The five fewer reloads in the instrumented run do not establish a speedup. Reload sizes vary, and this count excludes other reads. I kept the existing policy because it completed the test without failed bank loads at all five settings.

### Rebuild check

I applied the [published revision 107 patch](https://github.com/l00nix/word11-elks-research/blob/2952f27/w16/research.patch) to an empty work tree populated from W16 commit `dbb64cf4895885e20ee8c25616e02fdee000164c`. I compared the source, scripts and tests with the tested checkout. Using the same toolchain and Nano-X headers, the rebuilt runtime matched byte for byte. Both W16 executables had SHA-256 `47ea739adebfdf692913297ea1cc3bc3fa0ed81abb41b5cf83a0c2d04c6cc736`. The rebuilt tree passed the 16 host suites and the native bank checks.

## Experiment 57. Four lines at 620 KiB

I started from two copies of the same disk. Each held the one-word document saved at 636 KiB in [experiment 55](#experiment-55-releasing-idle-startup-code). I set one virtual machine to 620 KiB and the other to 636 KiB. Both used W16 revision 107, a translated keyboard, the high-contrast server and no mouse.

I opened PAGE.DOC and left the caret before the original word `test`. I typed `word on elks`, `qemu with no mouse` and `save and reopen`, pressing Enter after each line, then typed `keyboard` and a space. For each disk I saved with Alt-F then S, exited, ran sync and booted a copy with the same memory setting.

![The four lines in Word after a second boot at 620 KiB.](images/notes620.png)

The last line combines newly typed text with the original word. Both reopened screens matched pixel for pixel. I also compared the 290 × 99 pixel text area before exit with the same area after reboot in each run.

| QEMU memory | Before edit | After Save | After reboot | Edit and reopen exits |
| --- | ---: | ---: | --- | --- |
| 620 KiB | 1,711 bytes | 2,048 bytes | Identical to its saved copy | 0 and 0 |
| 636 KiB | 1,711 bytes | 2,048 bytes | Identical to its saved copy | 0 and 0 |

All four sessions completed without dropped messages or failed bank loads. I compared the runtime, server and application on each disk with the local inputs. The initial document was created at 636 KiB. The result at 620 KiB covers opening, editing, saving and reopening that existing document.

## Experiment 58. Undo and Undo Undo

I booted a fresh copy of the 620 KiB four-line disk with revision 107. After Open I added `xyz` and a space before the first word. Alt-E opened the Edit menu. The same menu choice changed meaning after executing it.

| Before the first U | Before the second U |
| --- | --- |
| ![The Edit menu offers Undo Typing.](images/undo.png) | ![The Edit menu now offers Undo Undo.](images/undotwo.png) |

| Step | Visible result |
| --- | --- |
| Type the prefix | [The first line starts with xyz](images/xyz.png). |
| Alt-E, U | The entire screen matched the original [four-line screen](images/notes620.png). |
| Alt-E, U again | The prefix returned. The text area matched the typed version. |
| Alt-E, U once more | The entire screen matched the original again. |

I exited without saving. Word returned 0 without failed bank loads or dropped messages. After sync, the 2,048-byte document matched the file from before this experiment byte for byte.

The menu screenshots also show a rendering limitation. Several rows are blank, and the menu reaches into the title bar. These checks cover the visible Undo command and its effect on this particular edit. They do not establish that every Edit menu item is usable.

## Experiment 59. What does the missing-file alert mean?

[Experiment 55](#experiment-55-releasing-idle-startup-code) varied memory on the second boot of a shared disk. This time I started from **fresh disks**, using the same memory setting on both boots of each trial. I ran revision 107 from the private directory with the original CGA palette, translated input, no mouse and no debug or trace options. W16, the display server, the locally built application and the launcher occupied 1,235,304 bytes before filesystem overhead or saved files.

| BIOS memory | Create, save and close | First Open after reboot | Second exit | Failed bank loads |
| --- | --- | --- | --- | --- |
| 636 KiB | Exit 0 | Opened | 0 | 0 |
| 620 KiB | Exit 0 | Opened | 0 | 0 |
| 612 KiB | Exit 0 | Opened | 0 | 0 |
| 608 KiB | Exit 0 | Alert, then opened on retry | 0 | 1 |

At 608 KiB I dismissed the alert with Enter, typed `page.doc` again in the same dialog and pressed Enter. The title and text appeared. I repeated this recovery on two more disk copies from experiment 53, once with each palette. The alert and recovered page in the high-contrast run matched the two [screens above](#the-same-disk-four-more-kib) pixel for pixel.

All three 608 KiB retries produced a normal exit and a byte-identical 1,711-byte document. All three logs also reported one failed allocation for the 11,360-byte W16 document bank. The alert cannot be taken as evidence that the file was deleted. The logs establish a memory failure during those sessions, although they do not prove the exact call that generated the alert. The 608 KiB runs remain partial results.

### Direct launch checks

On disposable QEMU disks only, I used the [private launch setup](w16/README.md#mouse-free-qemu-launch) with this final line in the script. Appending preserves both sessions for inspection.

```sh
exec ./w16 -P 10 -X winword.exe 2>>log
```

I compared the four inputs with their copies on both disks of each test. Before calling a run successful, check that both exit records are present, that the log has no unavailable banks or dropped messages and that the reopened document contains the expected text. These runs used no package manager. They do not certify a hardware installation.

## Experiment 60. Buffers and kernel tables

Can Word still save on the larger ELKS configuration from [experiment 38](#experiment-38-save-on-both-keyboards)? At 636 KiB with four buffers, **yes for the short document**. Revision 107 saved `test` as PAGE.DOC, exited, then opened the file after a fresh boot and exited again. Both exits returned 0. Neither log showed a failed bank load or a dropped message. The 1,711 bytes on disk were unchanged after Open.

I used fresh QEMU disks, translated input, the high-contrast server, no mouse and the emulator launcher with `-e -t -P 10 -X`. The kernel always had `dmesg=0 xms=off`. The four program and launcher files were identical across the trials.

| Other kernel options | Result | Extent of test |
| --- | --- | --- |
| `buf=4 cache=4 task=12 file=48 inode=64 heap=32000` | [PAGE.DOC reopened](images/open612.png) | Two clean exits |
| `buf=16 cache=4 task=12 file=48 inode=64 heap=32000` | [Typed test in Document1](images/firstfocus.png) | Stopped before Save |
| `buf=16 cache=4 task=8 file=32 inode=32 heap=24576` | Same typing screen | Stopped before Save |
| `buf=4` | Same typing screen | Stopped before Save |
| `buf=16` | Could not load application segment 80 (8,638 bytes) | Exit 14 on the first run |

The linked images match the new captures byte for byte. With the other options left at their defaults, changing only the buffer count from 16 to 4 let Word reach the editor. Both explicit configurations also reached the editor with 16 buffers. This comparison does not isolate which of the other settings mattered or establish that those three typing tests could save. No physical machine's boot settings were changed.

### Another failure with the same boot options

![Word shows “Cannot open window: too many open” before the first document appears.](images/window16.png)

A second disk with the same `buf=16 dmesg=0 xms=off` options produced this alert instead of exit 14 during startup. The W16 diagnostic recorded a failed allocation for the 14,032-byte graphics bank. The alert alone does not establish that the system ran out of window handles. A further control with `dmesg=0` specified twice repeated the segment 80 failure. None of the three runs gave a clean typing result.
