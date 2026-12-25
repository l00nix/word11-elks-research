# Word for Windows 1.1a on ELKS

Can a 1991 word processor open, edit and save a document on an Amstrad PPC512 or HP 200LX under [ELKS](https://github.com/ghaerr/elks) and [W16](https://github.com/astrobleem/elks-w16)? This independent, AI-assisted research log records the experiments, including failures. The project began with [toncho11's suggestion in the ELKS discussion](https://github.com/ghaerr/elks/discussions/2855#discussioncomment-20731612).

**25 December 2026** · The W16 control passed in QEMU. The private Word build is in progress. Neither physical computer has been tested.

## Experiment 1 · Establish a CGA control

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

## Experiment 2 · The cost of a waiting shell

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

## Experiment 3 · Reconstruct the DOS build

I used the museum archive with SHA-256 `b424c3c1c1d7083cc74c9b1b77823eb511739c4237cb7a2f1650b75391f43ff6`. Keep an untouched copy and work on a private duplicate. The archive contains the period tools, including the CSL compiler and the assembler. [Richard Lewis's DOS build notes](https://richardlewis.org/blog/2020/7/31/opus-compiling-word-for-windows-1-1a) provide useful context.

1. Boot [FreeDOS 1.4](https://www.ibiblio.org/pub/micro/pc-stuff/freedos/files/distributions/1.4/) in a separate network-disabled QEMU 486 guest with 32 MiB, JemmEx, 80 file handles and a 4 KiB shell environment. This is the development machine.
2. Put Opus in `C:\OPUS`. Create `C:\BUILD` for objects and `C:\TEMP` for both temporary-directory variables. Put the DOS tools and then the main tools directory on PATH.
3. Copy the supplied fast configuration to `FAST.INI` under the tools directory. Point the source and WordTech paths at the local tree, the build directory at `C:\BUILD` and the output at `C:\OPUS\PROGRAM`. Keep the non-debug full link.
4. The first attempt asked for the 386MAX driver. Remove the 386MAX option (digit 3) from the option string and omit the MMEM setting entirely. Add `NOAPPLOADER=` to skip custom-loader installation.
5. Run `MAKEOPUS @FAST.INI` from `C:\OPUS\TOOLS`. Check the generated command list in the build directory. In this run the custom-loader postprocessor was absent, the resource step ran, and the compiler produced its first objects.

For the local experiment I split independent compiler and assembler commands from the generated batch across private copies of the FreeDOS guest. The generated resources and compiler options are common to those copies. A serial build can use the original generated sequence.

![FreeDOS reporting compilation progress for one group of modules](images/compile.png)

*FreeDOS compiler progress, including the initialization module. This is a build log. It shows filenames only and contains no source listing.*

## How to check memory before launching

The file size alone cannot predict whether Word will fit. The [W16 segment allocation loop](https://github.com/astrobleem/elks-w16/blob/v0.1.2/src/ne.c#L911-L942) allocates every segment at load time. Windows programs can mark code for loading only when called, so this can cost much more RAM than the initial working set under Windows.

For each segment, take the larger of the expanded length and the minimum allocation. In the automatic data segment, add the stack, align to an even address, then add the local heap. Round each segment allocation up to a 16-byte paragraph. W16 adds [320 bytes for the program prefix and environment](https://github.com/astrobleem/elks-w16/blob/v0.1.2/src/kernel.c#L36-L42). On the Pinball control this predicts 27,584 + 320 = 27,904 bytes, exactly matching the guest. The runtime, graphics server, additional libraries and application allocations need extra memory.

## Why real mode comes first

The [PPC512](https://www.homecomputermuseum.nl/en/collectie/amstrad/amstrad-ppc-512/) and [HP 200LX](https://palmtops.net/DOSPALMTOP/hp200lx.html) are both pre-286 designs. A 286 protected-mode result would answer a different question. The intended path is a Win16 New Executable (NE) loaded in real mode.

The proposed `NOAPPLOADER=` build skips the custom loader installation step. That alone cannot establish compatibility. W16 0.1.2 [checks the NE header, segments and stack](https://github.com/astrobleem/elks-w16/blob/v0.1.2/src/ne.c#L251-L368) and [limits a module to 254 segments and eight imported modules](https://github.com/astrobleem/elks-w16/blob/v0.1.2/src/w16.h#L38-L39). We need to measure the resulting executable, including how much of it must stay resident, before trying the physical machines.

## Hardware and installation plan

| Target | First check | Success criterion |
| --- | --- | --- |
| Amstrad PPC512 with PicoMEM | Record actual free conventional RAM, largest block, keyboard and CGA output on the working setup. | Open, type, save, exit and reopen a short test document. |
| HP 200LX | Check the keyboard path before attempting Word. The [published kernel configuration](https://github.com/l00nix/elks-on-hp200lx/blob/175418de208c356711eae7e6e58aadea6e2b930c/configs/hp200lx_newton.config) enables the NE and medium-model loaders but lacks direct console and scancode input used in [W16's CGA build](https://github.com/astrobleem/elks-w16/blob/v0.1.2/docs/build.md). | Repeat the document test using the built-in keyboard and LCD. |
| Private EPT experiment | Only after direct hardware tests. Keep the Word build local and use independently written installation logic or a harmless fixture for any shared package test. | Verify install, launch and removal without disturbing existing W16 files or documents. |

## Research materials

Obtain the source independently from the [Computer History Museum](https://computerhistory.org/blog/microsoft-word-for-windows-1-1a-source-code/) and read the [Microsoft Research License](https://computerhistory.org/blog/microsoft-research-license-agreement-msword-v-1-1a/). It permits noncommercial experimentation and publication of research findings, and prohibits distribution of the software and derivative works. Restricting a server to an internal network does not grant redistribution rights.

This repository contains original notes and reviewed screenshots only. Please keep Word source, modified files, build tools, executables, archives and disk images out of issues and pull requests.
