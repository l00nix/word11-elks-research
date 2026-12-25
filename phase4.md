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
