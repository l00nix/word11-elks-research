# Phase 7 · Why does Word take so long on the PPC512?

[Research log](README.md) · [Physical test](phase6.md#word-on-the-physical-ppc512)

I want to shorten the wait for a usable document and make the File menu respond quickly enough to save one line. My [first run on the Amstrad](phase6.md#word-on-the-physical-ppc512) reached the menu and exited with code 0. The log recorded 213 demand loads and 2,445 entry lookups. It contained no timings.

## Matching the physical display

![Word on the Amstrad PPC512 with Document1 and the File menu open](images/p6ppcfile.jpg)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. Photograph of the PPC512 external display. I also photographed the [first dialog](images/p6ppcname.jpg).*

![Word in QEMU with the File menu open and New highlighted](images/p7menu.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU, G27, 640 × 400 capture. I used this frame as the reference for the File menu.*

## What I measured

I ran the same private G27 build, Nano-X server and original retail executable on a copy of the [modified 735 KiB PPC guest](phase5.md#can-networking-stay-up-at-735-kib). QEMU emulates a 486 here. The network adapter is isolated. Each run starts with a fresh disk copy.

1. Submit the launcher command and wait for the name and initials dialog.
2. Enter synthetic details and wait for the complete Document1 window.
3. Press Alt+F and wait for the File menu. Press X to exit. Verify the log after syncing the guest disk.

I used a host-side QEMU plugin to count executions of translated blocks below 1 MiB. I multiplied each count by the number of instructions in that block. This estimates guest CPU work. An interrupted block can count in full, and instructions have different costs on an 8086. I also read the virtual disk counters. Neither metric predicts elapsed seconds on the PPC.

In my first full G27 run, the interval through Document1 measured 308.45 million weighted instructions. Two W16 functions accounted for about 69% of that estimate. I identified them using the private build's symbols and the loaded addresses of its three resident code segments.

| W16 function | Estimated work through Document1 | What it does |
| --- | ---: | --- |
| `stable_entries` | 117.39 million | Maps an exported entry to a stable address as code moves in and out of memory |
| `load_bank` | 94.18 million | Reads, validates and relocates a group of W16 routines |

The first attempt sent input before Word was ready. I excluded it. A fixed wait after Alt+F also counted extra polling when the menu appeared early. For comparisons I wait for matching screen pixels at all three checkpoints.
