# Phase 6 · Physical loader and keyboard tests

[Research log](README.md) · [Phase 5](phase5.md)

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

On the PPC512 I verified the [Alt-F test](phase5.md#physical-ppc512-menu-key-check) before staging the retail trial in a scratch directory. The transfer timed out waiting for its final acknowledgement. I waited for the write to finish and read the complete file back. All 899,408 bytes matched my private original. I verified the private G27 runtime, Nano-X and launcher separately. Launch and document tests are pending.
