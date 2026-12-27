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
