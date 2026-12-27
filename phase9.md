# Phase 9 · PPC512 performance and segment arithmetic

[Research log](README.md) · [Physical timing and QEMU baseline](phase8.md)

## What happens if I add 8 to a segment?

[Greg suggested](https://github.com/ghaerr/elks/discussions/2855#discussioncomment-20787001) allocating each segment separately. I wrote a [small ELKS program](probe/segpair.c) to check how those allocations behave. I ran the same 2,944-byte program on three fresh QEMU boots per mode. All six passed. The program uses no W16 or Word code.

In real mode, adding eight paragraphs to the start of A addresses byte 128 of A. In protected mode, the value returned by `_fmemalloc()` selects a descriptor. In every pair I saw, **A + 8 was the selector for B**. The kernel need not assign adjacent selectors. The program only prints the sum. It never uses it to access memory.

| 512-byte allocations | A | B | A + 8 | Byte at A, offset 128 | Byte at B, offset 0 |
| --- | --- | --- | --- | --- | --- |
| Real mode | 18a4 | 18c4 | 18ac | 22 | 33 |
| Protected mode | 1150 | 1158 | 1158 | 22 | 33 |

Values above are hexadecimal. I can reach the same byte in both modes by keeping A unchanged and using offset 128.

![Real-mode ELKS console showing separate blocks and three successful pairs](images/p9real.png)

![Protected-mode ELKS console showing A plus eight equals B at every size](images/p9pm.png)

### Repeating the check

I used the [same ELKS revision](https://github.com/ghaerr/elks/tree/585da2068dddb78ec89507e8f0e781f0476ddb7b) with `CONFIG_286_PMODE` off and on, 8 MiB of guest RAM and QEMU’s 486 CPU. I checked the kernel files before booting and confirmed each mode in the serial boot log. The mode caption comes from the test launcher.

```sh
ia16-elf-gcc -mcmodel=small -melks-libc -march=i8086 -mtune=i8086 -Os \
  -Wall -Werror -maout-heap=1024 -maout-stack=2048 segpair.c -o segpair
```

The first version stopped twice during protected-mode cleanup after printing the first pair. I restored ES from DS after the last far access and before releasing either block. The revised version completed all three sizes and returned zero on each boot. I’ll check the lifetime of segment registers as well as the arithmetic in W16.

## Can W16 load the retail file on its own?

[Greg also asked](https://github.com/ghaerr/elks/discussions/2855#discussioncomment-20787078) whether W16 could take over loading. I checked what W16’s ordinary reader would find immediately after each stored segment. For every deferred code segment marked for relocation I bounded the search by the start of the next segment. A conventional table needs a two-byte count followed by eight bytes per record.

| Private input | Deferred segments | Marked for relocation | No room for count | Count zero | Nonempty tables | Records in those tables |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Retail 1.1a | 192 | 115 | 15 | 100 | 0 | 0 |
| Research build with self-loader | 192 | 115 | 14 | 101 | 0 | 0 |
| Research build with ordinary loader | 192 | 115 | 0 | 0 | 115 | 745 |

Simply ignoring the self-loading flag would leave W16 without those ordinary relocation records. The last row is a comparison build. I cannot assume that its tables apply to a user’s own executable.

The two questions are separate. W16 can give each segment it manages an independent allocation. In the current real-mode run, Word’s startup routine asks for two blocks for five preloaded code segments. Before changing their placement I need to account for how that routine locates the individual segments.

### Do the loaded bytes actually differ?

I compared the retail file with the two placements of every deferred segment from my earlier loader-only QEMU run. I applied W16’s ordinary adjustments to exported function entries before comparing. Both placements agreed on all 192 segments.

- All 77 segments without the relocation flag matched the ordinary read.
- All 115 marked for relocation differed. For example, segment 12 would have a zero count in the ordinary reader, yet 53 of its 3,010 bytes differed. Segment 7 matched across all 5,658 bytes. Neither example needed an exported entry adjustment.

This comparison establishes that a simple read misses work. It does not identify the meaning of each changed byte. The [earlier research build comparison](phase4.md) and the retail test use different inputs.

## How does the retail startup routine choose a path?

I repeated the first loader callback in a private 16-bit instruction model. I varied the value W16 supplies for the direct import of `__AHINCR` and changed the later lookup values for `__AHINCR` and `__AHSHIFT` independently. I used three memory layouts and recorded 36 runs in total. The CPU stayed in the same mode throughout. I left the file unchanged.

| Direct import | Runs | Instructions in the loader | Allocation requests | File reads | Resident segments on return |
| --- | ---: | ---: | ---: | ---: | ---: |
| 4096 | 12 | 39,405 | 197 | 3 | 7 |
| 8 | 24 | 42 | 0 | 0 | 1 |

At 8 the routine looked up KERNEL ordinal 170. [Wine’s Win16 export table](https://github.com/wine-mirror/wine/blob/master/dlls/krnl386.exe16/krnl386.exe16.spec#L171) identifies it as `AllocCStoDSAlias`. I tried both a simulated address and a failed lookup. In both cases the startup callback returned without calling the function. Only the original loader segment was marked resident. This would fail my current W16 startup checks.

Changing the direct import alone selected the short path. I saw no CPU mode query in the instructions traced during this callback. The result points to a Win16 selector service and gives me no evidence that this path requires 32-bit execution. The trace ends at the first callback return. It does not establish what happens in a complete protected-mode session.

## Where W16 still assumes real mode

| Area in my G60 build | What I found | What I need to test |
| --- | --- | --- |
| Deferred code | W16 already allocates each page separately. It can round the segment up to an odd value and undo the adjustment when freeing it. | Keep the exact returned selector and store bookkeeping separately. |
| Preloads | Two allocations cover five code segments. I release the three movable ones together after startup. The loader uses metadata immediately before the groups. | Separate the allocation model from the grouped layout before splitting these blocks. |
| Global memory | Handle calculations use odd and even segment values. | Resolve handles through a table and free by the original owner. |
| Executable code | The entry gates and W16’s reloadable code banks need executable memory. Some routines also write through CS. | Check how the protected-mode implementation supplies executable selectors and writable aliases. |
| System calls | The real-mode path installs interrupt handlers and reads the interrupt vector table. | Check the protected-mode routing separately. |

I’ll keep the existing protected-mode guard on this build. The independent allocation test ran under both ELKS kernels. Word on the PPC512 still runs in real mode.
