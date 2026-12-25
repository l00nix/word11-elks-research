# Reproducing the W16 research build

[Research log](../native.md) · [Source patch](research.patch) · [W16 MIT notice](LICENSE)

This experimental patch changes **W16 only**. Apply it in a fresh checkout for a disposable ELKS guest. It narrows the API table and native overlays even if the small-profile flag is subsequently disabled. Start from another clean checkout for a general-purpose build. Keep installed EPT files and hardware boot settings separate.

This snapshot corresponds to [experiments 23 and 24](../native.md#experiment-23-typing-in-document1). After testing I moved two forward declarations outside a conditional for non-paging builds. The tested configuration already included those declarations. The [earlier patch](https://github.com/l00nix/word11-elks-research/tree/015be72/w16) reproduces experiment 18.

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
NANOX_REGIONS=1 ELKS_KBD=scancode sh scripts/build-lab.sh
make -C src clean
make -C src TOPDIR="$TOPDIR" MWDIR="$CGA_OUT" W16_STABLE_ENTRIES=1 \
  W16_RM_CLIP=1 W16_NATIVE_OVL=4 W16_RM_PATTERN_BRUSH=1 W16_NE_HEAP=0x4c00 W16_SMALL_API=1
```

The tested combination uses `src/w16` as the runtime and `$CGA_OUT/nano-x` as its matching server. In the test image I retained the stable 0.1.2 launcher and w16run, and installed the two experimental files under `/lib/w16`. Build the server and client with matching region support. To test translated input, repeat the server build with a separate output directory and `ELKS_KBD=tty`.

The offline VM used CGA, a 486 CPU, 8 MiB RAM, 639 KiB conventional memory, four buffers, `dmesg=0` and a single console login. The independent checks used `xms=off`. Visible typing in Word required the [high-memory profile](../native.md#experiment-22-what-changes-when-the-kernel-moves) with `hma=kernel xms=on` in these tests. This does not measure an 8086's speed.

For experiment 23, start from the private application's directory on a disposable disk and set `export MODE=CGA`. The launch command was `exec w16 -e -t -P 10 -X winword.exe 2>log`. This replaces the shell to save memory. I typed synthetic first-run details in both fields, used Tab between fields, pressed Enter, waited for Document1 and typed `test`. Later experiments use a newer runtime.

## Independent checks

From an empty directory on the host, run `python3 /path/to/probe/native.py` then `python3 /path/to/probe/extra.py` with NASM available. Copy the test executables to a writable directory in the disposable guest. Set `export MODE=CGA`. Redirect stderr with `2>log` on each invocation and use `cat log` after the graphics server exits.

| Guest command | Expected outcome |
| --- | --- |
| `w16 -t apis.exe` | Exit 0 after the three API probes |
| `w16 -t -P 1 cycle.exe` | A, B, A and exit 0 |
| `w16 -t -P 2 reloc.exe` | A moves, then exit 0 |
| `w16 -t -P 2 deep.exe` | Controlled stop 14 |
| `w16 -t -P 3 deep.exe` | Exit 0 |
| `w16 -t -P 1 direct.exe` | Reject the direct relocation |
| `w16 -t -P 1 raw.exe` | Refuse to evict a caller, stop 14 |
| `w16 -t -P 2 raw.exe` | Return through the caller, exit 0 |

The [keyboard test](../native.md#experiment-24-isolating-the-keyboard) uses a third generator. Run `python3 /path/to/probe/keys.py` from an empty directory. In the guest, run `w16 -t -P 2 -X keys.exe 2>log`, type `ab3` and press `q`. Expect the text on screen and exit 0 in the log.

## Limits

Use trusted test programs only. The loader has no isolation from real-mode guest memory. `-P N` accepts 1 through 254, with a separate 32-frame limit. The single-application experiment excludes protected mode, task sharing, external DLLs and the check-only path. The more permissive `-X` requires `-P`. It installs diagnostic stops for selected missing imports and enables legacy heap and resource experiments. A missing hook returns failure. Wiring and swap behavior are partial. Code called through untracked saved addresses, nonlocal returns and arbitrary memory moves remain unsafe.

The reduced build drops groups of handlers including several dialog, graphics, MDI, accelerator and clipboard operations. See the API table and overlay manifest deletions in the patch for the exact changes. A supported import can still fail for lack of a contiguous bank. The diagnostic allocator clears new global allocations even when the application did not request zeroing. Traces can include keystrokes and dialog text. Use synthetic inputs and keep the traces private. No application files or SDK are required for the independent checks.
