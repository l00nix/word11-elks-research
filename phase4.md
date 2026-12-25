# Phase 4 · One W16 build for two loading paths

I want to run an unchanged, locally supplied Word for Windows 1.1a executable and keep W16 usable with ordinary Win16 programs. [Phase 3](compatibility.md) proved that a private runtime tailored to a single file could save and reopen a short document. That runtime knew the file name, length, segment numbers and allocation sizes in advance.

These are private development builds. The [published revision 107](w16/README.md) still rejects self-loading programs. I have not changed the stable ELKS installations or made a Word package.

## Control run

I repeated the [four-line test](compatibility.md#four-lines-after-reboot) on the last 257,778-byte Phase 3 build. I used two separate QEMU boots with a 486 CPU, CGA, 636 KiB of conventional memory, a 24 KiB kernel heap and XMS off. I saved FOUR.DOC, exited Word, synced the disk and booted a copy of that disk. I opened the saved file and exited again.

* All four lines appeared in order. The entire reopened screen matched the earlier [capture](images/p3four.png) pixel for pixel.
* The 1,713-byte document stayed byte-identical. I checked the hashes of the application, W16, Nano-X and the launcher before and after each boot.
* The two sessions recorded 1,052 and 580 segment loads respectively. Both returned 0 and passed the memory guard checks.

## Keeping the ordinary path

I restored the ordinary executable loader and added a private opt-in switch for self-loading programs. It requires real-mode paging diagnostics and a single executable. When I left the switch off, W16 rejected retail Word before its entry point.

![ELKS console showing W16 rejecting the self-loading executable with the opt-in switch off](images/p4off.png)

The first link failed because resident code called a file-opening routine in an unloadable bank. I moved that routine into resident code and kept the linker's check. This first combined build occupies 266,530 bytes on disk. The 8,752-byte increase over the control includes restoring the ordinary loading path. Disk size alone does not tell me how much room remains for documents.

I also checked an existing Pinball executable. The compact research profile reported 11 unsupported imports and refused to start it. Revision 107 produced the same diagnostic log byte for byte. I count this as an existing limitation.

## What changed when I renamed the program?

I ran the same 266,530-byte W16 executable on each fresh test disk. The private test harness checked which program was on the disk by its SHA-256 digest, independently of the filename.

| Input | Filename | Result at 636 KiB |
| --- | --- | --- |
| Retail 1.1a, 899,408 bytes | WINWORD.EXE | Saved and reopened FOUR.DOC on separate boots |
| Same retail file | SAMPLE.EXE | Reached a blank document and exited with code 0 |
| Museum source build with its loader enabled, 899,472 bytes | Both names, separate tests | Reached first-run setup, then stopped at segment 80, 8,638 bytes, with code 14 |
| Museum source build with its loader disabled, 906,256 bytes | WINWORD.EXE | Reached a blank document through the ordinary path and exited with code 0 |

Renaming the file did not explain the different startup results. Both self-loading builds have the same number of segments and the same preload sizes. That makes them useful comparison inputs, but they cannot demonstrate that W16 can discover a different layout.

The two retail sessions recorded 1,158 and 738 loads. Both exited with code 0 and passed the guard checks. The 1,713-byte file stayed byte-identical after reopening, with all four lines in order. The reopened screen matched the [Phase 3 image](images/p3four.png) exactly.

## A keyboard check outside Word

I assembled the [keyboard probe](probe/keys.py) and ran it in QEMU. With paging diagnostics enabled and the self-loader switch off, the two-segment program displayed `ab3` and quit with code 0 when I pressed `q`.

![The independent keyboard test displaying ab3 in the QEMU guest](images/p4keys.png)

I also ran the probe without paging diagnostics on both revision 107 and the combined build. The screens looked identical, but both returned **12**. The [probe](probe/keys.asm) checks that WM_NCCREATE arrived before WM_CREATE. That notification is conditional on paging diagnostics in this profile. A screenshot alone would have missed the failed check.
