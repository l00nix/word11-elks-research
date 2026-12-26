# Phase 5 · From a saved PPC disk to the physical machine

[Research log](README.md) · [Phase 4 memory and keyboard tests](phase4.md)

**What ran where** · I ran independent loader probes on the physical PPC512. All Word sessions here ran in QEMU, including those using the PPC disk or the HP filesystem. I have yet to run Word on either physical computer.

G-numbers identify my private experimental W16 builds. The [public W16 revision 107](w16/README.md) cannot load the retail executable. My probe sources are independent of Word.

**G27 results at a glance** · I verified 32 clean exits across eight completed four-boot trials with the same four input files. Each trial covered save, reopen, edit and reopen. The [first five trials](#repeating-the-four-boots-with-g27), a 616 KiB run and [two normal-login trials](#keeping-the-hp-filesystems-original-shell) make up that count. I also saw failures outside those runs. Save As stopped at 612 KiB, and a [longer edit at 620 KiB](#does-a-second-edit-survive-backspace-and-another-save) failed on exit.

## Physical Amstrad PPC512

I tried the private 269,278-byte W16 build on the PPC512 running ELKS 0.9.2. In a load-only test with my small Alt-key program, W16 resolved 17 import references and freed both segments. This checks the ordinary loader. It leaves keyboard events, graphics and Word's custom loading path untested in this run. [Earlier physical keyboard test](native.md#experiment-45-keyboard-input-on-the-physical-ppc512).

With a remote shell and network services running, I measured 412 KiB free. The largest contiguous block was 321,664 bytes. The conventional region reached 735 KiB and the machine had two 32 KiB upper-memory blocks. These numbers describe one process layout. They change when the remote shell exits.

I later transferred G27 and the [bitmap probe](#moving-bitmap-copies-out-of-resident-memory) to the PPC scratch directory. I checked both files byte for byte after transfer. With the load-only option, G27 resolved 17 import references for the keyboard program and 47 for the bitmap program. It freed both segments in each case. I measured 412 KiB free again afterward. The bitmap picture below comes from QEMU. This check did not draw anything on the PPC.

### Physical PPC512 menu-key check

I compared the recorded run with the [QEMU control](native.md#a-separate-check-for-alt). I rebuilt the [independent probe](probe/keys.asm) and verified that the executable on the PPC matched it byte for byte. This run used the earlier keyboard test kit, separate from the G27 load-only check.

The input line stayed blank during two reported Alt-F attempts. By 12.7 seconds I could see a single `+`, the marker for Enter. The program then returned to the login prompt. W16 recorded exit **13** and freed both segments. That code means the probe did not collect exactly four markers. It does not identify where the missing events were lost.

**The repeat passed.** I saw `Ff` at about 6 seconds, `Ffs` at 12 seconds and `Ffs+` at 15 seconds. I checked the second log separately. W16 reported exit **0** and freed both segments. The probe only returns zero for exactly those four markers, in order.

The first two markers verify Alt-F keydown and the translated system character, both with the Alt context bit set. The last two verify ordinary lowercase `s` and Enter. Lowercase `q` closes the probe. This confirms the physical keyboard path in the test program. I still need to try Word's File menu on the PPC. The reason for the earlier missed input remains open.

### A demand load on the physical PPC512

I ran the [independent five-segment program](phase4.md#build-the-five-segment-test-without-word) with a separate 269,454-byte diagnostic build. I skipped the graphics connection and window setup so the test could run over a remote shell without taking over the display. I verified the test files by reading them back before launch.

The PPC allocated five handles with four resident segments, released the movable preload and loaded the deferred entry segment. The callback used 46 bytes of stack. The heap guards held, the program returned zero, and W16 freed all five segments, the program segment prefix and the environment. I measured 412 KiB free again afterward.

That covers one demand load. The test made zero lookups and exercised neither nested loading nor the graphical path. The console capture below is the QEMU control for this experiment.

### QEMU control

![QEMU text console showing one demand load and a clean exit from the five-segment probe](images/p5probe.png)

*Separate QEMU control with networking running. I used a diagnostic build that skips graphics for this test. It loaded one deferred segment, touched 46 bytes on the callback stack and freed all five segments.*

In this run W16 skipped Nano-X. I kept this test separate from the graphical control below, which also needed room for a display server.

### A larger read on the physical PPC512

The first program was only 1,296 bytes long. I wanted to check whether a callback could seek past the first 64 KiB of a file and read a full segment on the physical machine. I used a larger version of the same independent test. The program contains no Word code or data.

The PPC loaded a 16 KiB entry segment beginning at byte 69,632. The program verified the last word before exiting. W16 reported a 48 KiB data group, 16 and 28 KiB preload groups, intact heap guards and a clean exit. It freed 89,072 bytes at teardown. The remote shell again showed 412 KiB free. I ran the same headless diagnostic build as before. This test covers one large read. The next one exercises repeated loading.

![QEMU control log with 16 and 28 KiB preloads, one load and a 48 KiB data group](images/p5wide.png)

*QEMU control, modified 735 KiB guest. I also changed one byte of the expected final word on a separate QEMU disk. That copy returned 35 as designed. The physical run used the unmodified test.*

To build the 86,144-byte test, run the following from the repository root with Python 3 and NASM. Use an empty directory for output.

```sh
src="$PWD/probe"
mkdir wide-test && cd wide-test
python3 "$src/mini.py" --wide
```

The [generator](probe/mini.py) and [8086 assembly](probe/mini.asm) produce `wide.exe` with SHA-256 `b134551e81b158e56ddbea8822e3d56ccdc130ce0edfebe5f1d602c37fdb03fc`. I verified the transferred bytes and used the name `mini.exe` in a separate directory because the diagnostic build only accepts that name. Executing it requires the private loader. The [original seven fixtures](phase4.md#build-the-five-segment-test-without-word) still build byte for byte.

### Nested calls and repeated loads on the PPC512

I gave the loader three movable routines and room for only two at a time. One routine stays active while calling the other two in turn. The test checks their return values and the last word in each routine. I repeated the sequence five times. This tests whether the loader can discard code, read it again and still return to the right caller.

| Page limit | Physical PPC512, headless | Modified QEMU guest, headless | QEMU with graphics, G26 |
| --- | --- | --- | --- |
| 1 | Untested | 2 loads, stopped at first nested call | Same stop |
| 2 | 13 loads, 39 lookups, exit 0 | Same counts, exit 0 | Same counts, exit 0 |
| 3 | 4 loads, 12 lookups, exit 0 | Same counts, exit 0 | Same counts, exit 0 |

With three pages, one entry load and three routine loads suffice. With two pages the caller has to stay in memory while the two callees share the remaining space. I counted nine extra loads. The one-page control stopped with exit 14 at depth two when the loader could not load the first callee. I ran this deliberately undersized control only in QEMU.

On the PPC I measured 412 KiB free after both tests. The two-page run touched 50 bytes of callback stack and the three-page run touched 48. The diagnostic skipped graphics. I still need a physical Word session.

![Emulated seven-segment test with two pages, 13 loads and 39 entry lookups](images/p5cycle.png)

*QEMU control with two pages. Its callback stack reached 48 bytes. The physical run used two more bytes.*

Use `python3 "$src/mini.py" --cycle` in the same scratch directory to build the independent 102,528-byte exercise. Its SHA-256 is `8be9fbc05f029cc7a02b5050ff4abff4ba40730192685ef0de24570916be10ee`. I verified each transfer, used a separate directory with the diagnostic's required filename and ran the private loader with `-P 2 -X -J` and `-P 3 -X -J`. The assembly registers the movable preload during startup. The callback reads its code when called.

## Opening a saved document on a copy of the PPC disk

I made disposable copies of a verified PPC system image. In QEMU I started Word from a local login, entered four lines, saved FOUR.DOC and exited. I booted each copy again and used File → Open. In both runs the reopened screen matched my earlier reference and the document stayed byte-for-byte identical at 1,713 bytes. All four exits returned zero.

![Four lines typed into the first document on the emulated PPC disk](images/p5type.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU, first session, before saving. The physical PPC and HP 200LX still need direct Word trials.*

I used the original 899,408-byte executable unchanged with [the private 269,278-byte build](phase4.md#four-boots-at-620-kib), which I call G16. The private launcher ran W16 with `-t -P 14 -X -J` and no emulator debug port. I checked the files on disk after shutdown, including the exit log and the four input files. The [public W16 patch](w16/README.md) predates this loader.

### What the emulator can tell me

The guest uses a 486 CPU, 1 MiB of RAM and a 636 KiB conventional limit. QEMU maps video firmware over part of the first PPC upper-memory window. I moved that window from C8000 to CC000 in the **copies only**, kept the second at D8000 and checked writes at both ends of each window before ELKS booted. I left the real boot configuration alone.

With the isolated adapter and network services running, I measured 323 KiB free. Even the [five-segment test](phase4.md#build-the-five-segment-test-without-word) could not connect to Nano-X. With the adapter absent I measured 438 KiB free and the test passed. The PPC has a different memory map. I still need a local trial to determine whether it can keep networking active.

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

## Can networking stay up at 735 KiB?

I could leave the network services running in a **modified QEMU guest**. I used the same PPC disk backup and private W16 build as above. I kept the virtual Ethernet adapter on an isolated hub with no host or external network connection. This measures the cost of resident services. It says little about network traffic during a save.

| Guest with networking running | Result | Segment loads |
| --- | --- | ---: |
| Create and save | 1,713 bytes | 542 |
| Reopen after boot | Same bytes | 431 |
| Insert five characters and save | 2,048 bytes | 572 |
| Reopen edit after boot | Same bytes, [matching screen](images/p4edit.png) | 436 |

All four sessions exited zero. As a control I repeated the same four boots with guest networking stopped. I counted 529, 414, 584 and 409 loads. The two saved files again measured 1,713 and 2,048 bytes and remained unchanged across their respective reopens.

The fourth screen with networking active was identical to the linked Phase 4 capture. I measured 423 KiB free at the guest console before launching the small graphical control. The largest contiguous block was 321,584 bytes. That's 80 bytes smaller than the largest block I measured remotely on the PPC. The processes and the location of the first upper-memory block differ.

![QEMU memory map with a 321584 byte free block ending at B7C00](images/p5map.png)

*QEMU test console, before launching the independent probe. The main memory total is 638 KiB. The top of the conventional region is at 735 KiB.*

### Why I discarded the first simulation above 640 KiB

I wanted writable memory below the CGA buffer at B8000. I mapped two virtual PCI test devices over A0000–AFFFF and B0000–B7FFF. A small test completed, but switching back to text mode changed **2,040 of 4,096 test words** at A0000. Ordinary VGA firmware can use that area for font data. The same test found zero changes on the switch to graphics.

I repeated the experiment with an emulator-only video BIOS wrapper that preserves the first 8 KiB of that region across mode sets. Both mode switches then left all test words intact. I moved the 1 KiB extended BIOS data area from 9FC00 to B7C00 in the guest and updated the BIOS pointers before boot. With the BIOS count set to 736 KiB, ELKS used memory through B7BFF. The guest still used the relocated upper-memory window described above.

I recorded two mode sets on each of the four boots and checked that snapshots of the relocated BIOS data stayed identical within each boot. The wrapper assumes non-nested mode sets. These changes apply only to the virtual 486. They are not instructions for configuring the PPC.

## Trying the HP filesystem in QEMU

I mounted a scratch copy of the 3 MiB HP test filesystem as the root of a 620 KiB PC guest. The kernel and display were the PC test versions. I used the filesystem's own shell as process 1 and started each test in a child. The original HP image stayed unchanged.

The independent loader probe passed. The two graphical keyboard checks displayed `ab3` and [`Ffs+`](images/altkeys.png). Both returned zero. I checked that the parent shell survived the exits.

![Two successful keyboard tests followed by the original shell still running as process 1](images/p5keys.png)

*QEMU with the HP filesystem. This does not exercise the HP kernel, its keyboard controller or the physical LCD.*

The four retail trial files used 1,216 of the 2,110 free 1 KiB blocks on a separate scratch copy, including directory and filesystem overhead. I had 894 blocks left before launch. With the standard shell resident, Word returned to the prompt before its first dialog. The loader reported an invalid executable, but its earlier code 42 came from a failed request for one of the two preload regions. I verified the executable against the working copy.


### Separating startup memory from file validation

I repeated the failure with an experimental W16 build, G26. Both builds logged code 42. I changed how W16 reports this failure so that a request for memory after a validated layout produces an out-of-memory message.

![W16 in QEMU reporting a failed preload allocation as out of memory](images/p5memory.png)

*G26, PC kernel, original shell from the HP image. The diagnostic changed. The allocation still failed.*

I went back to G16 and tried a smaller parent shell on a **disposable copy**. I kept the original interpreter for the launcher. The largest free block rose from 412,688 to 464,272 bytes at the prompt. Word opened, saved four lines and reopened them after a fresh boot. I verified both exits, both input sets and the unchanged 1,713-byte document. The two sessions recorded 1,372 and 779 loads. I have not changed the installed shell on either computer.

## Two launches during one boot

I used a copy of a saved four-line document in each run. I opened it, exited Word, saved the first log and started Word again without rebooting. I verified both logs and compared the document before and after. All eight sessions returned zero and preserved the file.

| QEMU system with G16 | First open | Second open |
| --- | ---: | ---: |
| 636 KiB PPC disk, no adapter | 373 | 373 |
| 636 KiB PPC disk, networking stopped | 413 | 373 |
| 735 KiB modified guest, isolated networking active | 446 | 429 |
| 620 KiB small test system, reduced shell | 772 | 808 |

These are demand-load counts. The launcher omitted the emulator debug port, so I saved the guest logs separately. The earlier [second-launch failure at 620 KiB](phase4.md#removing-extended-ram-from-the-test) is still open. A subsequent success does not establish a fix.

## A saved file can survive a failed exit

I continued the reduced-shell experiment on the HP filesystem in QEMU. On the third boot I added `edit ` and saved. On the fourth I reopened the edited page. **Both G16 sessions failed on exit** with code 14 while loading segment 193 (7,306 bytes). The two 2,048-byte files were identical. I then changed W16 to G26 on another copy, opened that same file, matched the [edited page](images/p4edit.png) and exited cleanly after 837 loads. I checked that the file stayed unchanged.

I also tried to recover the [ordinary loader failure](phase4.md#checking-both-loading-paths-again) with the private reference build. G16 needed a contiguous 13,024 bytes to bring back startup code. I separated the ordinary and custom startup routines. G24 could reopen the failing snapshot. G24 and G25 still failed one 620 KiB retail reopen each, on segments 185 and 193 respectively. Moving the entry allocation into each startup path in G26 took 304 bytes out of resident memory compared with G24. The startup sections now measured 7,536 and 5,680 bytes. G26 passed the old ordinary test and a fresh ordinary save and reopen.

### Original executable with G26

Each row is a fresh QEMU trial. The numbers count demand loads per boot. I verified the 1,713-byte file before editing and the 2,048-byte file after editing, including a byte comparison across each reopen. Every session in this table returned zero.

| Guest | Save | Open | Edit and save | Reopen |
| --- | ---: | ---: | ---: | ---: |
| 636 KiB, normal login, emulator trace | 650 | 484 | 650 | 480 |
| 620 KiB, reduced shell, emulator trace | 1,832 | 832 | 1,329 | 834 |
| 620 KiB, reduced shell, guest log only | 1,833 | 835 | 1,319 | 809 |
| 620 KiB, HP filesystem, reduced shell, guest log only | 1,844 | 840 | 1,348 | 847 |
| 735 KiB, modified PC guest, isolated networking, guest log only | 512 | 426 | 546 | 407 |

A second fresh 620 KiB trial with just the guest log failed on its first exit. The saved bytes matched the successful first boot exactly. W16 again reported segment 193 and exit 14. Two other opens in a single boot passed. I count a successful exit separately from a successful save.

## Moving bitmap copies out of resident memory

In G27 I put W16's `BitBlt` implementation in a separate 4,176-byte section. This frees 4,080 resident bytes when the code is absent and costs 96 additional bytes while loaded. Three builds produced the same 269,514-byte W16 file. The ordinary snapshot and a fresh two-boot ordinary document test passed again.

I wrote a [small bitmap test](probe/blit.inc). With Python 3 and NASM, run `python3 /path/to/probe/keys.py blit` in an empty directory to make `blit.exe`. Run it in graphical W16 and press `q` to close. The test asks Windows to compact memory before each of twelve copies from a monochrome bitmap. The two narrow strips should reconstruct the wider one exactly.

![W16 bitmap test in QEMU showing diagonal lines and squares beside the two matching halves](images/p5blit.png)

*My independent test on G27 in QEMU. I checked the full strip and both halves against the generated bit pattern, including the doubled scan lines.*

All 8,192 displayed target pixels matched on G26 and G27, with and without the compaction requests. I also removed the last byte of a disposable **W16** copy and inverted the test's success check. The loader reported the missing bank data, each copy returned failure and the entire target area stayed white.

I tested the bank loader separately on the host with simulated file and memory operations. All 300 cases passed, including short reads, allocation failures and invalid segment references. I used the QEMU runs to test the actual 16-bit calls and display.

## Repeating the four boots with G27

I kept the retail executable and launcher unchanged and used only the guest log. I ran the first three trials from fresh disks on the same 620 KiB PC configuration with a reduced shell. Trial C used a second build of G27. All 12 sessions returned zero. I also tested the HP filesystem with a reduced shell and the [modified networked guest](#can-networking-stay-up-at-735-kib) with its PPC disk copy.

| QEMU trial | Save | Open | Edit and save | Reopen |
| --- | ---: | ---: | ---: | ---: |
| 620 KiB A | 1,142 | 756 | 1,176 | 762 |
| 620 KiB B | 1,106 | 738 | 1,201 | 752 |
| 620 KiB C | 1,140 | 744 | 1,193 | 733 |
| 620 KiB, HP filesystem | 1,237 | 743 | 1,196 | 765 |
| 735 KiB, PPC disk, isolated networking | 522 | 424 | 573 | 422 |

The table counts segment loads. I verified both file comparisons, heap guards, exit status and input hashes on all five sets of disks. All five final screenshots matched [this capture](images/p4edit.png) byte for byte. The networked guest produced different document bytes from the small PC, although each file stayed identical across its own reopen. On the HP filesystem run my host script reported a shell syntax error after verifying the final pair. I rechecked all four closed images and their guest logs independently.

I also opened the unedited four-line file twice without rebooting. The 620 KiB guest recorded 727 and 734 loads. The networked guest recorded 447 and 421. All four exits were clean. These are encouraging repeats, but they do not rule out another allocation failure.

At **612 KiB** the same reduced-shell PC displayed all four typed lines. Save As stopped at segment 80 (8,638 bytes) with only three pages resident and returned 14. I found no FOUR.DOC in the test directory. On the HP filesystem with the full shell as process 1, G27 still stopped before the dialog with code 42.

I tried **616 KiB** between those configurations. A fresh reduced-shell PC trial completed all four boots with 1,273, 785, 1,274 and 791 loads. I verified both files and the final screenshot. One passing run at 616 KiB does not establish a minimum.

I also checked the proposed PPC test filename in QEMU. I launched G27 as `w27` alongside `w16` on a copy of the modified 735 KiB guest disk. The runtime found its own reloadable sections, reopened the 2,048-byte file and exited with code 0 after 437 loads. The file stayed unchanged. This allows a separate test executable in the scratch directory.

## Does a second edit survive Backspace and another save?

I continued trial A and the modified PPC disk trial with G27. On boot five I opened the edited document, typed `revision 3` at the beginning, pressed Backspace, typed `2`, pressed Enter and saved. On boot six I reopened the file. Both screens matched the page I had saved, down to the last pixel. Each 2,048-byte file was unchanged across its own reopen. I found the corrected text and all four original lines in both files.

![Word in QEMU after the sixth boot, with revision 2 on its own line above the earlier edit](images/p5rev.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU, modified 735 KiB guest, isolated network, PPC disk copy. The fifth line is below the visible area.*

| QEMU guest | Boot five | Boot six |
| --- | --- | --- |
| 735 KiB | 611 loads, exit 0 | 415 loads, exit 0 |
| 620 KiB | 1,466 loads, exit 14 | 817 loads, exit 0 |

The 620 KiB guest saved successfully and failed while closing. It needed 7,306 bytes for segment 193 at a call depth of ten, with four pages still resident. I kept that disk and verified the reopen on a copy. The [earlier four-boot result](#repeating-the-four-boots-with-g27) holds for the shorter test. **G27 still has an exit failure under memory pressure.**

## Keeping the HP filesystem's original shell

I tried three launch arrangements on separate copies of the 3 MiB filesystem. All used G27, a 620 KiB PC guest, a 20 KiB kernel heap, CGA and no network adapter. None used the HP kernel or the physical LCD.

1. **Full shell as process 1.** I left the original shell running and launched Word in a child. The preload allocation failed with code 42.
2. **Normal PC login.** I let the guest run the filesystem's existing init and login programs. The launcher took the place of the interactive shell. Word could then return to a fresh login prompt. This left the installed shell unchanged.
3. **Smaller shell in memory.** I booted with the full shell as process 1. On the disposable guest I replaced that running process with a reduced shell from a test directory, leaving the original executable on disk. I launched Word in a child. The smaller shell occupied 16,720 bytes instead of 66,544. I kept the original shell to interpret the launcher.

The distinction matters for the 200LX. I checked the HP 4.0 local boot kit. The local boot options in `HPLDLOC.ASM` select `/bin/sh` as process 1. The PC login test changes that assumption. Two attempts to select a separate shell by boot path on the PC fell back to the original shell. I checked the running process list before counting any test with the smaller shell.

I would keep the third arrangement confined to disposable images until the HP's keyboard and console recovery have been tested. A failed replacement of process 1 could leave the machine without a usable prompt.

![QEMU console after Word exited, showing the smaller shell still running as process 1](images/p5shell.png)

*QEMU with the HP filesystem. After saving the first document and exiting Word I ran sync and ps. The smaller shell was still running. I checked the hash of the original shell on disk.*

| QEMU launch arrangement | Save | Open | Edit and save | Reopen |
| --- | ---: | ---: | ---: | ---: |
| Normal login A | 822 | 606 | 910 | 586 |
| Normal login B | 809 | 609 | 840 | 583 |
| Smaller shell in memory | 992 | 677 | Pending | Pending |

These are demand loads. All ten sessions returned zero. I checked the input files, the heap guards and the original shell on each disk. In all three trials the first save produced a 1,715-byte file that reopened byte for byte. The two normal-login trials produced 2,048-byte edited files that also survived their respective reopens.

![A QEMU capture of FOUR.DOC with the corrected four lines, partially drawn toolbar and file length in the status bar](images/p5paint.png)

*Microsoft Word for Windows 1.1a. Used with permission from Microsoft. QEMU, PC kernel with the HP filesystem, normal login A, fourth boot.*

The automation took these fourth-boot captures when the edited text first matched. I compared all 640 columns across the 110 rows of the document area with the [reference page](images/p4edit.png). All 70,400 pixels matched in each trial. Outside that area, 2,086 pixels differed in A and 3,230 in B. The toolbar and status bar are visibly different. I closed Word before finding out whether they would finish repainting.
