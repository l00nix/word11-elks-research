# Which missing APIs affect startup?

[Research log](README.md) · [Demand loading](loading.md)

## Experiment 8. Stop at the first missing call

Stock W16 rejects the private build before execution. To examine what lies beyond that check, I used a private 16-bit Unicorn 2.1.4 model. It loaded the seven preload segments and the entry segment, applied NE fixups, patched exported prologues and initialized registers from [W16's launch code](https://github.com/astrobleem/elks-w16/blob/v0.1.2/src/main.c#L385-L394). I used an empty command line, one task and a normal show setting. Calls to other segments and imported APIs went through diagnostic slots.

The model supplied the startup behavior of [InitTask and WaitEvent](https://github.com/astrobleem/elks-w16/blob/v0.1.2/src/kernel.c) and [InitApp](https://github.com/astrobleem/elks-w16/blob/v0.1.2/src/user.c#L1073). I repeated the trace with the first segment at 2000, 4000 and 6800 hex. All three runs reached the same first missing function.

| Order | Call | Observation |
| --- | --- | --- |
| 1–3 | InitTask, WaitEvent, InitApp | All are present in W16. |
| 4 | **KERNEL.94 DefineHandleTable** | A simulated failure led to DOS termination with exit code 1. A simulated success reached GetModuleFileName and OpenFile. |
| 5–6 | GetModuleFileName, OpenFile | The application requests a read-only open of its own executable. The period file structure and W16 disagree on size. |
| Later | DefineHandleTable again, GetNumTasks, GetVersion, GetCurPID | With the period structure size and successful registrations modeled, the next unsupported behavior was KERNEL.157 with selector 0. |

A successful diagnostic return from DefineHandleTable only tests control flow. A real implementation needs to maintain the application's table when memory moves or is discarded, as described in the [Windows 3.0 Programmer's Reference, pp. 4-83–84](https://www.bitsavers.org/pdf/microsoft/windows_3.0/Windows_Programmers_Reference_1990.pdf#page=252). The trace reached no document window. No inferred behavior after the file-structure mismatch was used from that run.

### Check two calls that already bind

I wrote two standalone 8086 programs, each importing one function. Both ran in ELKS with stock W16 0.1.2. The screenshots show the programs' own W16 trace logs from the local CGA console. To see the trace after graphics closes, redirect standard error to a file with `w16 -t ofs.exe 2>log` and then use `cat log`.

**OpenFile.** The first program requested a path parse for its own filename, supplied ample space and returned the reported structure length as its exit code. W16 returned 136. The [period reference, section 7-54](https://www.bitsavers.org/pdf/microsoft/windows_3.0/Windows_Programmers_Reference_1990.pdf#:~:text=Open-File%20Structure) and the period build headers specify eight header bytes plus a 120-byte pathname. The [stock implementation](https://github.com/astrobleem/elks-w16/blob/v0.1.2/src/files.c#L358-L394) fills 136 bytes. A compatible implementation needs to respect the 128-byte layout and its pathname limit.

![W16 trace showing OpenFile and the test program returning the structure length of 136](images/openfile.png)

**GetCurPID.** The second program called KERNEL.157 with both arguments zero. The [assembly entry](https://github.com/astrobleem/elks-w16/blob/v0.1.2/src/thunk.S#L420-L435) handles selector 5. The [fallback](https://github.com/astrobleem/elks-w16/blob/v0.1.2/src/kernel.c#L269-L278) stopped selector 0 with exit code 13. The loader had accepted the import.

![W16 accepts the GetCurPID import, reports unsupported selector zero and exits with code 13](images/selector.png)

## Experiment 9. Check every import separately

I generated a tiny original NE file for each of 267 unique module and ordinal pairs. Each file had a single import relocation. I used offset relocations for the two constants and far addresses for functions. Each file went through the W16 host loader in four configurations, for **1,068 individual binding checks**. This isolates ordinal resolution from Word's total allocation size.

| Loader | Missing by default | Missing with W16_RM_CLIP |
| --- | ---: | ---: |
| [0.1.2](https://github.com/astrobleem/elks-w16/tree/v0.1.2) | 64 | 58 |
| [Development at dbb64cf](https://github.com/astrobleem/elks-w16/tree/dbb64cf4895885e20ee8c25616e02fdee000164c) | 59 | 54 |

The clipping option requires a matching graphics build for real use. The host tests measure binding only. OpenFile and GetCurPID illustrate why those numbers alone cannot predict whether Word will work.

### All 64 entries absent from stock W16 0.1.2

The names below come from the period import library, with SYSTEM.1 identified from the build's module definition and cross-checked against [Wine's SYSTEM specification](https://github.com/wine-mirror/wine/blob/master/dlls/system.drv16/system.drv16.spec#L1). Names can vary by Windows version. The loader matches these imports by module and ordinal. A dash means unresolved in the tested configuration.

| Module | Ordinal | Period name | 0.1.2 with clipping | Development | Development with clipping |
| --- | ---: | --- | --- | --- | --- |
| GDI | 21 | EXCLUDECLIPRECT | Binds | — | Binds |
| GDI | 22 | INTERSECTCLIPRECT | Binds | — | Binds |
| GDI | 40 | FILLRGN | — | — | — |
| GDI | 42 | INVERTRGN | — | — | — |
| GDI | 47 | COMBINERGN | Binds | — | Binds |
| GDI | 62 | CREATEPENINDIRECT | — | — | — |
| GDI | 64 | CREATERECTRGN | Binds | — | Binds |
| GDI | 77 | GETCLIPBOX | Binds | — | Binds |
| GDI | 94 | GETVIEWPORTEXT | — | — | — |
| GDI | 104 | RECTVISIBLE | Binds | Binds | Binds |
| GDI | 125 | CREATEMETAFILE | — | — | — |
| GDI | 126 | CLOSEMETAFILE | — | — | — |
| GDI | 127 | DELETEMETAFILE | — | — | — |
| GDI | 133 | GETENVIRONMENT | — | — | — |
| GDI | 172 | SETRECTRGN | — | — | — |
| GDI | 175 | ENUMMETAFILE | — | — | — |
| GDI | 176 | PLAYMETAFILERECORD | — | — | — |
| GDI | 349 | SETMAPPERFLAGS | — | — | — |
| GDI | 352 | GETPHYSICALFONTHANDLE | — | — | — |
| KERNEL | 21 | GLOBALHANDLE | — | — | — |
| KERNEL | 22 | GLOBALFLAGS | — | — | — |
| KERNEL | 29 | YIELD | — | — | — |
| KERNEL | 36 | GETCURRENTTASK | — | Binds | Binds |
| KERNEL | 77 | ANSINEXT | — | — | — |
| KERNEL | 78 | ANSIPREV | — | — | — |
| KERNEL | 79 | ANSIUPPER | — | — | — |
| KERNEL | 80 | ANSILOWER | — | — | — |
| KERNEL | 93 | GETCODEHANDLE | — | — | — |
| KERNEL | 94 | DEFINEHANDLETABLE | — | — | — |
| KERNEL | 106 | SETSWAPAREASIZE | — | — | — |
| KERNEL | 110 | PATCHCODEHANDLE | — | — | — |
| KERNEL | 111 | GLOBALWIRE | — | — | — |
| KERNEL | 163 | GLOBALLRUOLDEST | — | — | — |
| KEYBOARD | 4 | ToAscii | — | — | — |
| SYSTEM | 1 | InquireSystem | — | — | — |
| USER | 2 | EXITWINDOWS | — | — | — |
| USER | 11 | SETSYSTEMTIMER | — | — | — |
| USER | 30 | WINDOWFROMPOINT | — | — | — |
| USER | 102 | ADJUSTWINDOWRECT | — | — | — |
| USER | 112 | WAITMESSAGE | — | — | — |
| USER | 121 | SETWINDOWSHOOK | — | — | — |
| USER | 123 | CALLMSGFILTER | — | — | — |
| USER | 126 | INVALIDATERGN | — | — | — |
| USER | 145 | REGISTERCLIPBOARDFORMAT | — | Binds | Binds |
| USER | 146 | GETCLIPBOARDFORMATNAME | — | Binds | Binds |
| USER | 151 | CREATEMENU | — | — | — |
| USER | 152 | DESTROYMENU | — | — | — |
| USER | 182 | KILLSYSTEMTIMER | — | — | — |
| USER | 185 | GRAYSTRING | — | — | — |
| USER | 187 | ENDMENU | — | — | — |
| USER | 221 | SCROLLDC | — | — | — |
| USER | 223 | SETKEYBOARDSTATE | — | — | — |
| USER | 227 | GETNEXTDLGGROUPITEM | — | — | — |
| USER | 229 | GETTOPWINDOW | — | — | — |
| USER | 230 | GETNEXTWINDOW | — | — | — |
| USER | 233 | SETPARENT | — | — | — |
| USER | 234 | UNHOOKWINDOWSHOOK | — | — | — |
| USER | 235 | DEFHOOKPROC | — | — | — |
| USER | 263 | GETMENUITEMCOUNT | — | Binds | Binds |
| USER | 264 | GETMENUITEMID | — | — | — |
| USER | 271 | GLOBALGETATOMNAME | — | — | — |
| USER | 306 | MENUWNDPROC | — | — | — |
| USER | 335 | GETINPUTSTATE | — | — | — |
| USER | 336 | LOADCURSORICONHANDLER | — | — | — |
