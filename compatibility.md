# Phase 3. Can W16 run a user’s own copy of Word?

[Research log](README.md) · [W16 patch](w16/README.md) · [Hardware plan](README.md#hardware-and-installation-plan)

[Greg suggested](https://github.com/ghaerr/elks/discussions/2855#discussioncomment-20745592) testing a publisher-supplied executable. **No retail executable has been tested yet.** The two files below came from the same local link of the Computer History Museum source. Both tests used QEMU.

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

A future EPT installer could take input from the user's own media. No Word package is available here. Please do not post installation disks, product keys, executables or source files to GitHub.
