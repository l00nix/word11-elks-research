# Phase 10 · A loader inside W16 and what became pull request #5

[Research log](README.md) · [Final findings and PPC512 video](README.md#final-findings) · [Phase 9](phase9.md) · [Pull request #5](https://github.com/astrobleem/elks-w16/pull/5)

In [Phase 9](phase9.md#w16-chooses-the-startup-segments) Word’s own `LoadAppSeg` routine still read and relocated every segment. For the final version I tried the other approach. W16 reads Word’s tables itself and never runs that routine. The [PPC512 video](https://www.youtube.com/watch?v=INOiu3XwW8I) shows an early build of this version, and the cleaned-up code is in [#5](https://github.com/astrobleem/elks-w16/pull/5).

The executable is still the original, unmodified 899,408-byte file.

## Where are the relocation records?

Phase 9 showed that W16’s ordinary reader [finds no usable records](phase9.md#can-w16-load-the-retail-file-on-its-own) after the 115 deferred segments that need them. They are in the file, in a different place and a shorter format.

- Segment 1 starts with the letters `A0`, followed by the offset of a table for the code segments. In this file that is `096b`. The word at offset `20` points to a second table for the automatic data segment, at `4cb0` inside that segment.
- Each table starts with an index. One entry per segment gives the position of its record list.
- A record takes four bytes instead of eight. The first word holds the type and target, the second the offset to patch.

I counted **1,395 records in 121 segments**. That is the 115 deferred segments plus six others. All of them can be read without running any Word code. Segment data itself is stored uncompressed.

## How does W16 use them?

1. At startup W16 loads the data segment, the fixed code segments and the entry segment.
2. A far call to a segment that isn’t in memory lands in a small stub. W16 loads the segment, applies its records and repeats the call with the registers and flags restored.
3. When memory runs out, W16 discards a code segment that has no return address on the stack. If none is left, it releases one of its own idle code banks. As a last step it moves unlocked data blocks together.

There is no fixed page limit as in the G builds. Word gets whatever memory is free. The loader works in real mode only, because it uses W16’s native code banks and W16 refuses those on a protected-mode kernel.

I gave global blocks odd segment addresses, as in the earlier builds. Phase 9 found that [not every block needs one](phase9.md#is-there-a-rule-that-every-address-has-to-be-odd). I kept the arrangement because it works, not because I know the exact rule.

## What else did Word need at 640×200?

**Word ignored typing when its page area was too short.** In QEMU, letters did not appear with a page area about 54 pixels high. They did at about 74. W16 now gives the main window all 200 lines. Hiding the ribbon and ruler also helped.

I also changed the reported screen resolution for this mode to 96×48 dots per inch, as the Windows CGA driver does. Word sizes its lines from it.

**Upper memory needs a recent ELKS kernel.** With `umb=`, Word hung in QEMU on the 0.9.2 release kernel (`e7a56a4`). That kernel can reserve too little space for the disk cache, and programs then share memory with it. ELKS commit [`b60ef7770`](https://github.com/ghaerr/elks/commit/b60ef7770) fixes this. In my QEMU test, plain 640 KiB without upper memory was not enough for Word to start.

## How long did the steps in the video take?

These times come from the original recording of the PPC512, measured from the launch command. Networking was stopped.

| Step | Time |
| --- | ---: |
| Graphics server on screen | 0 min 35 s |
| Word’s window appears | 2 min 10 s |
| Document ready for typing, including entering my name | 4 min 42 s |
| Letters while typing | 1–2 per second |
| Save As dialog opens | about 27 s |
| Covered area repainted after a menu or dialog closes | 20–40 s |

Please don’t compare the 4:42 with [G60’s 2:36](phase9.md#g60-on-the-physical-ppc512). G60 started with saved settings and networking running. This was a first start with the name dialog. I haven’t timed both builds under the same conditions.

`TEST.DOC` was 1,731 bytes and Word exited with status 0. These drawing faults were visible:

- The OK button is blank until I type something.
- The File menu has a blank gap, probably where items are disabled.
- The page position (At) and line (Ln) values in the status bar are missing.
- The font and size boxes are empty.
- I saw no text cursor.
- The Summary dialog is taller than the screen.

## Why is it still slow?

In QEMU I counted **546 segment loads, about 2.8 MB, before the document was ready. Only 46 different segments were involved.** Opening and closing a dialog reloaded about another 1 MB. Word keeps discarding code it needs again shortly afterwards. This was a count of loads, so it doesn’t show how the time divides between the disk, the CPU and drawing.

I repeated the [extended memory test](phase8.md#what-extended-memory-changes) with this loader. The same short session, including the ELKS boot, read this much from the disk:

| ELKS disk buffers | Read from disk |
| --- | ---: |
| 16 KiB in conventional memory | 7.87 MB |
| 1,024 KiB in extended memory | 0.87 MB |

I only tried the 1,024 KiB setting. Phase 8 found that 256 KiB saved almost as many reads with much less searching by the kernel, so I’d start there. Neither test used a real 286 or later machine.

## Did the pull request version still work?

I rebuilt the changes on W16 master at `8ae6b95` and split them into [four pull requests](README.md#five-pull-requests-for-w16), #2 to #5.

- `make test` passes on #3, #4 and #5. #2 only changes a build script.
- Six of W16’s small test programs ran in QEMU with the #3 and #4 builds and exited with code 0.
- With #5, Word started, took a line of text and saved `TEST.DOC` in QEMU at 640×200 with 64 KiB of upper memory.

![Word at 640×200 in QEMU after saving TEST.DOC with the pull request build](images/p10saved.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU, build from #5.*

I haven’t run this exact version on the PPC512. An earlier build of the same loader reopened a saved file in QEMU.

### Building it

Build the ELKS tree and the CGA server as described in the [W16 build guide](https://github.com/astrobleem/elks-w16/blob/master/docs/build.md), with the script from #2. Then build W16 from #5.

```sh
export CGA_OUT="$PWD/build/nanox-cga"
NANOX_REGIONS=1 ELKS_KBD=scancode sh scripts/build-nanox-cga.sh
make -C src clean
make -C src TOPDIR="$TOPDIR" MWDIR="$CGA_OUT" W16_NATIVE_OVL=4 \
  W16_RM_CLIP=1 W16_SELFLOAD=1 W16_NE_HEAP=0x5800
```

Run it as `w16 -u winword.exe` with your own copy of Word. `-u` is needed because a few calls Word imports are missing, such as creating metafiles. Word stops if it reaches one of them. Replace the login shell with `exec`, or Word reports that there isn’t enough memory. On the PPC512 I also stopped networking first.

## What would I try next?

Development is paused. These are ideas for later.

1. Time #5 on the PPC512 together with the [menu repaint fix](phase9.md#can-i-reproduce-the-redraws-on-current-w16-without-word), which is now [pull request #6](https://github.com/astrobleem/elks-w16/pull/6). I have only run the two together in QEMU.
2. Keep a copy of the pixels under menus and dialogs, so Word doesn’t have to repaint them.
3. Keep Word’s segments in expanded memory on cards that have it, instead of reading them again.
4. Time #5 and G60 on the PPC512 with the same saved settings and network state.
