# Experimental W16 on real-mode ELKS

[Research log](README.md) · [Earlier host experiments](loading.md) · [Import matrix](imports.md)

These tests run inside ELKS under QEMU. The loader and assembly routines run as 8086-targeted machine code. The virtual CPU is a 486. Hardware results for the Amstrad and HP remain open.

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

The experimental loader keeps the start segment, preload code, fixed segments and data resident. A movable, discardable code segment without a preload flag can wait on disk. Calls go through five-byte entries. The loader saves the original far return address, loads the destination if necessary, reapplies its fixups and arranges to regain control on return. Each unfinished call keeps its destination resident.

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
