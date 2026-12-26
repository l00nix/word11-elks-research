# Reproducing the W16 research build

[Research log](../native.md) · [Source patch](research.patch) · [W16 MIT notice](LICENSE)

This experimental patch changes **W16 only**. Apply it in a fresh checkout for a disposable ELKS guest. It narrows the API table and native overlays even if the small-profile flag is subsequently disabled. Start from another clean checkout for a general-purpose build. Keep installed EPT files and hardware boot settings separate.

[Experiment 55](../native.md#experiment-55-releasing-idle-startup-code) uses revision 107. [Revision 103](https://github.com/l00nix/word11-elks-research/tree/4846e1c/w16) covers experiments 50–53. [Revision 101](https://github.com/l00nix/word11-elks-research/tree/dd4b248/w16) covers experiment 49. [Revision 97](https://github.com/l00nix/word11-elks-research/tree/6b76a9d/w16) covers experiment 48. [Revision 95](https://github.com/l00nix/word11-elks-research/tree/af22cf8/w16) covers experiments 41–46. [Revision 92](https://github.com/l00nix/word11-elks-research/tree/da756c7/w16) covers experiment 39. [Revision 89](https://github.com/l00nix/word11-elks-research/tree/8f03cd6/w16) covers experiments 37 and 38. [Revision 80](https://github.com/l00nix/word11-elks-research/tree/e173271/w16) reproduces experiment 36. The small profile reports most NE validation errors by source line. [Revision 79](https://github.com/l00nix/word11-elks-research/tree/00ab7f5/w16) remains available for experiment 35. The five demand-loaded W16 banks hold general APIs, graphics assets, document APIs, the multiline control and modal dialogs. [Revision 77](https://github.com/l00nix/word11-elks-research/tree/cddfd1b/w16) reproduces experiments 33 and 34. The [experiment 30 reference](https://github.com/l00nix/word11-elks-research/tree/b1a9db2/w16) preserves revision 71. The old [experiment 27–28 patch](https://github.com/l00nix/word11-elks-research/tree/64d848d/w16), [experiment 23–24 patch](https://github.com/l00nix/word11-elks-research/tree/9ecc983/w16) and [experiment 18 patch](https://github.com/l00nix/word11-elks-research/tree/015be72/w16) remain available.

## Host build

Use [the upstream build guide at dbb64cf](https://github.com/astrobleem/elks-w16/blob/dbb64cf4895885e20ee8c25616e02fdee000164c/docs/build.md) for an ELKS 0.9.2 tree with medium-model and OS/2 NE support, IA-16 GCC and the pinned Microwindows source. The test compiler was IA-16 GCC 6.3.0. Start inside this directory with TOPDIR and MWDIR set to the absolute ELKS and clean Microwindows source paths.

```sh
PATCH="$PWD/research.patch"
git clone https://github.com/astrobleem/elks-w16.git w16-lab
cd w16-lab
git checkout --detach dbb64cf4895885e20ee8c25616e02fdee000164c
git apply --check "$PATCH"
git apply "$PATCH"
export W16DIR="$PWD"
git -C "$MWDIR" checkout --detach ac1063aec73d341db04d5f08aa8eb601215a69bc
patch -d "$MWDIR" -p1 < dependencies/microwindows-tandy-pcjr.patch
patch -d "$MWDIR" -p1 < nanox-w16.patch
patch -d "$MWDIR" -p1 < nanox-tandyfast.patch
. "$TOPDIR/env.sh"
cd "$W16DIR"
export CGA_OUT="$W16DIR/build/nanox-cga"
# Use the region configuration from the same revision's VGA build.
mkdir -p build
sed -n '105,111p' scripts/build-nanox-vga.sh > build/regions.inc
sed '123r build/regions.inc' scripts/build-nanox-cga.sh > scripts/build-lab.sh
# Optimize only the disposable server build for size.
sed -i '/^# Baseline hardcodes/i sed -i "s/^CFLAGS += -O2$/CFLAGS += -Os -fdata-sections/" "$WORK/src/Makefile.elks"' scripts/build-lab.sh
NANOX_REGIONS=1 NANOX_HEAP=0x3000 ELKS_KBD=scancode sh scripts/build-lab.sh
make -C src clean
make -C src TOPDIR="$TOPDIR" MWDIR="$CGA_OUT" W16_STABLE_ENTRIES=1 \
  W16_RM_CLIP=1 W16_NATIVE_OVL=4 W16_RM_PATTERN_BRUSH=1 W16_NE_HEAP=0x4c00 W16_SMALL_API=2
```

The tested combination uses `src/w16` as the runtime and `$CGA_OUT/nano-x` as its matching server. In the test image I retained the stable 0.1.2 launcher and w16run, and installed the two experimental files under `/lib/w16`. Build the server and client with matching region support. For the translated-input runs set `ELKS_KBD=tty` instead of `scancode` when building the server. Use a separate output directory for each server. The main runs keep both fonts. For the separate one-font comparison only, insert the following line in `scripts/build-lab.sh` just before the comment beginning `# Baseline hardcodes`. This changes the fixed font to a proportional one, including the Terminal alias.

```sh
sed -i 's/font_X6x13/font_winFreeSansSerif11x13/g' "$WORK/src/drivers/genfont.c"
```

From the W16 root, verify the packaged banks and run the host loader tests with `python3 tests/nativeovltest.py src/w16-ro.elf src/w16 5` and `python3 tests/nativebanktest.py`. Run the menu checks with `python3 tests/menustringtest.py` on a Linux host with AddressSanitizer and UndefinedBehaviorSanitizer. Failure stages 0 through 5 mean metadata, open or seek, allocation, read, checksum and relocation respectively.

The offline VM used CGA, a 486 CPU, 8 MiB RAM and a single console login. The BIOS reported 639 KiB conventional memory by default. For the 636 KiB runs I changed the word at physical address `0x413` to 636 (`7c 02` in memory) in QEMU before boot-sector execution. The independent checks used four buffers, `dmesg=0` and `xms=off`. This does not measure an 8086's speed.

## Private document test

Use only a locally licensed build and synthetic input. Start from a clean copy of a writable guest disk with networking off.

| QEMU profile | ELKS boot options, one per line | Nano-X heap for save → reopen |
| --- | --- | --- |
| Experiments 27, 28 and 30 (high memory) | `buf=4 cache=4 task=12 file=48 inode=64 heap=32000 dmesg=0 hma=kernel xms=on` | 8 → 12 KiB in 27, 12 → 12 KiB in 28 and 30 |
| Experiments 30, 36, 38 and 60 (larger tables, 636 KiB) | `buf=4 cache=4 task=12 file=48 inode=64 heap=32000 dmesg=0 xms=off` | 12 KiB, save failed in experiment 30 |
| Experiments 29–36, 38, 40, 42, 43, 48–51, 55 and 57–59 (reduced kernel settings) | `buf=4 cache=4 task=8 file=32 inode=32 heap=24576 dmesg=0 xms=off` | 12 → 12 KiB |

1. In `/root`, with the private application present, run `export MODE=CGA` and `exec w16 -e -t -P 10 -X winword.exe 2>log`. The shell is replaced to free memory. The smaller profile omits most call tracing. Use `-e` only in the emulator with a debug port.
2. Enter synthetic name and initials using Tab and Enter. Wait for Document1, type `test` and press F12. If a low-memory warning appears, dismiss it and retry once. Enter `page`, press Enter and accept the summary. Check the title and text. Confirm that the text appears before pressing F12 as well. A blank document can have exactly the same size as a successful short save.
3. Press Alt+F then X with translated input, or Alt+F4 with scancodes. Log in again, check the exit code in the log, run `sync` and verify `ls -l /root/*.DOC`. Stop QEMU and copy the private disk while it is offline.
4. Boot the copy. Launch Word from `/root` again. Press Alt+F then O with translated input, or Ctrl+F12 with scancodes. Enter `page.doc` and press Enter. Wait for the title and text to finish painting. Exit and verify the log again.

To repeat [experiment 38](../native.md#experiment-38-save-on-both-keyboards), boot another copy of the saved disk. Open PAGE.DOC again. At column 1 type `elks w16 research`, press Enter, then type `qemu document` followed by one space. The existing word `test` completes the second line. Press Alt+F then S with translated input or Shift+F12 with scancodes. Repeat the exit, sync, copy and reopen checks.

### Mouse-free QEMU launch

For [experiment 50](../native.md#experiment-50-edit-and-reopen-without-a-mouse) use the translated-input server, `ELKS_KBD=tty`. In a clean, private QEMU disk put the runtime, server, locally licensed application and a script named `go` together in `/root/wlab`. Keep this directory separate from any installed W16 files.

```sh
cd /root/wlab || exit 1
export NXPERSIST=0
export NXSERVER=/root/wlab/nx
export MOUSE_PORT=none
export MOUSE_TYPE=ms
exec ./w16 -e -t -P 10 -X winword.exe 2>log
```

From a guest login shell under init, run `exec sh /root/wlab/go`. Follow the translated-keyboard steps above, checking the file in `/root/wlab`. Only QEMU uses the debug port option `-e`. Never replace a shell that is itself PID 1 with the launcher.

## Independent checks

From an empty directory on the host, run `python3 /path/to/probe/native.py` then `python3 /path/to/probe/extra.py` with NASM available. Copy the test executables to a writable directory in the disposable guest. Set `export MODE=CGA`. Redirect stderr with `2>log` on each invocation and use `cat log` after the graphics server exits.

| Guest command | Expected outcome |
| --- | --- |
| `w16 -t apis.exe` | Exit 0 after the API and DOS drive checks |
| `w16 -t -P 1 cycle.exe` | A, B, A and exit 0 |
| `w16 -t -P 2 reloc.exe` | A moves, then exit 0 |
| `w16 -t -P 2 deep.exe` | Controlled stop 14 |
| `w16 -t -P 3 deep.exe` | Exit 0 |
| `w16 -t -P 1 direct.exe` | Reject the direct relocation |
| `w16 -t -P 1 raw.exe` | Refuse to evict a caller, stop 14 |
| `w16 -t -P 2 raw.exe` | Return through the caller, exit 0 |
| `w16 -t -P 2 -X compact.exe` | Keep locked code, discard idle code, reload and exit 0 |


### Preloaded code tests

Run `python3 /path/to/probe/preload.py` in the same directory after both generators above. Copy the six new test programs into the disposable guest. They contain only independent test code. Use [experiment 55](../native.md#experiment-55-releasing-idle-startup-code) to interpret the results.

| Guest command | Expected outcome |
| --- | --- |
| `w16 -t -P 2 -X prelock.exe` | Exit 0, lock and reload preserved |
| `w16 -t -P 1 -X prelock.exe` | Stop 14, the locked page cannot be reclaimed |
| `w16 -t -P 1 -X precycle.exe` | Exit 0 |
| `w16 -t -P 2 -X predeep.exe` | Stop 14. Repeat with three pages for exit 0. |
| `w16 -t -P 1 -X preraw.exe` | Stop 14. Repeat with two pages for exit 0. |
| `w16 -t -P 2 -X preabi.exe` | Exit 0 |
| `w16 -t -P 1 -X predir.exe` | Reject a direct reference to discardable code |
| `w16 -t -P 1 predir.exe` | Exit 0, preloaded code stays resident |

### Window and keyboard tests

For the [focus test](../native.md#experiment-49-when-a-status-window-takes-the-keyboard), run `python3 /path/to/probe/keys.py focus` in a fresh directory with NASM. Copy only the generated focus.exe into the disposable guest. Run `MOUSE_PORT=none w16 -q 90 -t -P 2 -X focus.exe` with the translated-input server. Expect exit 0. Code 10 indicates a setup failure, 11 a missing focus match, 12 an unexpected notification count, 13 lost focus on raising a sibling and 14 lost focus on hiding it. Run `python3 tests/childtest.py` and `python3 tests/windowfindtest.py` from the patched W16 tree to check the guards.

The [keyboard test](../native.md#experiment-24-isolating-the-keyboard) uses a third generator. Run `python3 /path/to/probe/keys.py` from an empty directory. In the guest, run `w16 -t -P 2 -X keys.exe 2>log`, type `ab3` and press `q`. Expect the text on screen and exit 0 in the log.

For the [multiline control test](../native.md#independent-checks), run `python3 /path/to/probe/keys.py edit` on the host. Copy the resulting independent probe to the guest, run `w16 -t -P 2 -X edit.exe 2>log`, check for A and B on separate lines and press `q`. Check that the confirmation appears and press Enter. Expect exit 0.

For the [graphics probe](../native.md#testing-gdi-without-word), run `python3 /path/to/probe/keys.py draw` on the host. In the guest run `w16 -t -P 2 -X draw.exe 2>log`. Expect exit 0 in the log.

For the [pattern test](../native.md#how-to-see-the-difference), run `python3 /path/to/probe/keys.py pattern` with `pattern.inc` beside `keys.asm`. Run `w16 -t -P 2 -X pattern.exe 2>log` on CGA, compare the rectangles, then press `q`. Check for code 0. The corresponding host tests are `python3 tests/brushorgtest.py` and `python3 tests/framerecttest.py`.

## Limits

Use trusted test programs only. The loader has no isolation from real-mode guest memory. `-P N` accepts 1 through 254, with a separate 32-frame limit. The single-application experiment excludes protected mode, task sharing, external DLLs and the check-only path. The more permissive `-X` requires `-P`. It installs diagnostic stops for selected missing imports and enables legacy heap and resource experiments. A missing hook returns failure. Wiring and swap behavior are partial. Code called through untracked saved addresses, nonlocal returns and arbitrary memory moves remain unsafe.

The reduced build drops groups of handlers including several dialog, graphics, MDI, accelerator and clipboard operations. See the API table and overlay manifest deletions in the patch for the exact changes. A supported import can still fail for lack of a contiguous bank. The diagnostic allocator clears new global allocations even when the application did not request zeroing. Traces can include keystrokes and dialog text. Use synthetic inputs and keep the traces private. No application files or SDK are required for the independent checks.

## Optional ScrollDC experiment

The [scrolling patch](scroll.patch) is a separate, two-file change for [the stale top line](../phase6.md#a-stale-line-during-scrolling). To reproduce my comparison, keep an unmodified revision 107 build as the control. In a fresh checkout apply `research.patch` as above, then run the following from the W16 source directory before building. Substitute the path to this research repository.

```sh
PATCH2=/path/to/word11-elks-research/w16/scroll.patch
git apply --check "$PATCH2"
git apply "$PATCH2"
python3 tests/regionpolytest.py
```

The host test requires a C compiler with AddressSanitizer and UndefinedBehaviorSanitizer. I ran it on macOS with the two Linux non-PIE flags omitted. The original test file from revision 107 and the modified file use the same mock 40 × 30 drawable. The new test also checks selected regions that extend beyond it.

To try the 8086 test, use Python 3 and NASM in an empty directory. Run `python3 /path/to/word11-elks-research/probe/keys.py scroll`. This assembles [scroll.asm](../probe/scroll.asm) into scroll.exe. In a disposable CGA guest with the matching Nano-X server, run `./w16 -t -P 14 -X scroll.exe` with each build. Watch the screen for about 24 seconds. The test draws across the desktop.

The test moves a 40 × 12 black strip upward by 12 pixels into a white area. My control showed a blank area. With the patch, the strip appeared at x = 120, y = 60. Both versions reported the correct exposed rectangle and exited zero. Check the pixels as well as the exit code. In my 640 × 400 captures the only differences were the 960 displayed pixels of that strip, corresponding to 480 pixels in the 640 × 200 CGA buffer.

## Optional entry and bank loading experiment

Apply [speed.patch](speed.patch) after revision 107 of [research.patch](research.patch), from the root of a clean patched W16 tree. The [ScrollDC patch](scroll.patch) is independent. I checked that the two apply together. Use the host build above to rebuild the experimental W16 executable. The patch does not add support for retail Word.

```sh
git apply --check /path/to/speed.patch
git apply /path/to/speed.patch
python3 tests/fastentrytest.py
```

The host test uses a C compiler. It compares lookup results with the full walk across two 255-entry bundles, fixed entries, gaps and movable data. It also checks invalid record rejection, all 256 CRC table values and a standard CRC-32 check value. My public-profile build grew from 257,762 to 258,962 bytes. The [performance measurements](../phase7.md#fifteen-matched-trials) use a separate private build.

## Optional menu repaint experiment

[Menu patch](menu.patch) · [Measurements and screenshots](../phase7.md#one-menu-bar-draw-instead-of-sixteen)

I applied this patch to revision 107 of the W16 research tree. It only changes W16 and its keyboard test. It can also be combined with the scrolling and speed patches. From the patched W16 checkout, with `MWDIR` set as in the [host build](#host-build), run the following commands.

```sh
git apply --check /path/to/menu.patch
git apply /path/to/menu.patch
cc -DW16_HOST -I"$MWDIR/src/include" -Isrc -fsanitize=address,undefined \
  tests/menukey_test.c src/dlgtmpl.c -o /tmp/menukey-test
ASAN_OPTIONS=detect_leaks=0 /tmp/menukey-test
```

The host test exercises the real W16 menu code with simulated drawing and window functions. It checks that changing a command in a closed submenu updates its state and label measurements without painting the bar. It also checks that disabling a visible item repaints it and that the bar repaints if a change in the list of document windows closes a popup. That last check covers repainting only. Keyboard focus after this particular closure remains unverified.

I saw 208 passes. Running the expanded test against the unmodified revision 107 menu code gave 202 passes and six failures. The patch increased the public executable by 96 bytes, from 257,762 to 257,858. The build with all three optional patches measured 259,450 bytes. These builds still reject retail Word. The host test needs no Microsoft software.
