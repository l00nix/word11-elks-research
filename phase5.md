# Phase 5 · From a saved PPC disk to the physical machine

[Research log](README.md) · [Phase 4 memory and keyboard tests](phase4.md)

## Physical Amstrad PPC512

I tried the private 269,278-byte W16 build on the PPC512 running ELKS 0.9.2. In a load-only test with my small Alt-key program, W16 resolved 17 import references and freed both segments. This checks the ordinary loader. It leaves keyboard events, graphics and Word's custom loading path untested in this run. [Earlier physical keyboard test](native.md#experiment-45-keyboard-input-on-the-physical-ppc512).

With a remote shell and network services running, I measured 412 KiB free. The largest contiguous block was 321,664 bytes. The conventional region reached 735 KiB and the machine had two 32 KiB upper-memory blocks. These numbers describe one process layout. They change when the remote shell exits.

### A demand load on the physical PPC512

I ran the [independent five-segment program](phase4.md#build-the-five-segment-test-without-word) with a separate 269,454-byte diagnostic build. I skipped the graphics connection and window setup so the test could run over a remote shell without taking over the display. I verified the test files by reading them back before launch.

The PPC allocated five handles with four resident segments, released the movable preload and loaded the deferred entry segment. The callback used 46 bytes of stack. The heap guards held, the program returned zero, and W16 freed all five segments, the program segment prefix and the environment. I measured 412 KiB free again afterward.

That covers one demand load. The test made zero lookups and exercised neither nested loading nor the graphical path. The console capture below is the QEMU control for this experiment.

## Opening a saved document on a copy of the PPC disk

I made disposable copies of a verified PPC system image. In QEMU I started Word from a local login, entered four lines, saved FOUR.DOC and exited. I booted each copy again and used File → Open. In both runs the reopened screen matched my earlier reference and the document stayed byte-for-byte identical at 1,713 bytes. All four exits returned zero.

![Four lines typed into the first document on the emulated PPC disk](images/p5type.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU, first session, before saving. The physical PPC and HP 200LX still need direct Word trials.*

I used the original 899,408-byte executable unchanged. The private launcher ran W16 with `-t -P 14 -X -J` and no emulator debug port. I checked the files on disk after shutdown, including the exit log and the four input files. The [public W16 patch](w16/README.md) predates this loader.

### What the emulator can tell me

The guest uses a 486 CPU, 1 MiB of RAM and a 636 KiB conventional limit. QEMU maps video firmware over part of the first PPC upper-memory window. I moved that window from C8000 to CC000 in the **copies only**, kept the second at D8000 and checked writes at both ends of each window before ELKS booted. I left the real boot configuration alone.

With the isolated adapter and network services running, I measured 323 KiB free. Even the [five-segment test](phase4.md#build-the-five-segment-test-without-word) could not connect to Nano-X. With the adapter absent I measured 438 KiB free and the test passed. The PPC has a different memory map. I still need a local trial to determine whether it can keep networking active.

![QEMU text console showing one demand load and a clean exit from the five-segment probe](images/p5probe.png)

*Separate QEMU control with networking running. I used a diagnostic build that skips graphics for this test. It loaded one deferred segment, touched 46 bytes on the callback stack and freed all five segments.*


## Did the edit survive the fourth boot?

I opened FOUR.DOC again on boot three, inserted `edit ` at the start of the first line, saved it in place and exited. I booted from a copy of that disk and reopened the file on boot four. The screen showed the prefix and all four lines. The 2,048-byte file stayed byte-identical through the last reopen.

![FOUR.DOC on the fourth boot with edit at the start of the first line and 69 characters in the status bar](images/p5edit.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. Fourth QEMU boot of the PPC image without an adapter. Compare the [first session](images/p5type.png).*

| 1 MiB QEMU guest | Create | Reopen | Edit and save | Reopen edit |
| --- | ---: | ---: | ---: | ---: |
| PPC disk, 636 KiB, adapter absent | 448 | 373 | 462 | 354 |
| PPC disk, 636 KiB, isolated virtual adapter, guest networking stopped before each launch | 550 | 419 | 594 | 400 |
| Small test system, 636 KiB, normal login | 674 | 508 | 696 | 502 |
| Small test system, 620 KiB, reduced parent shell | 1,429 | 778 | 1,247 | 770 |

Each cell counts segment loads during a separate session. I checked the saved files, the visible text area and all 16 exit logs. The input files remained unchanged and all sessions returned zero. The small test systems used [the two shell arrangements from Phase 4](phase4.md#can-word-return-to-the-console). These reboots do not test a second launch from the same running system.
