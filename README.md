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
