# Can W16 keep only the code it needs?

[Research log](README.md) · [Import checks and startup trace](imports.md)

The [first overlay experiment](README.md#experiment-5-reloading-code-at-a-different-address) showed that an application can do its own paging on stock W16. Word expects Windows to manage it. Two questions follow. Does the initial allocation fit alongside a graphics server? Can a caller hold on to the same pointer when its target moves?

## Experiment 6. How much fits with Nano-X running?

I made a new NE file containing a five-byte exit program, zero padding and **no Word code or data**. Its minimum allocations match the sizes of six preload code segments, automatic data and the entry segment. It has no imports or fixups. This is an optimistic memory test.

| Component | Allocated bytes |
| --- | ---: |
| Six preload code segments | 2,416 + 9,232 + 5,520 + 5,520 + 5,776 + 16,416 |
| Automatic data including stack and heap | 48,608 |
| Entry code outside the preload set | 224 |
| Program prefix and environment | 320 |
| **Total** | **94,032** |

The file declares the entry segment first, then the six code allocations in the order above, then automatic data. The data segment requests 20,276 bytes before adding stack and heap, giving the same paragraph-rounded allocation as the private build. This tests sizes and allocation order only.

![ELKS showing 639K conventional RAM and a no-execution check reporting 94,032 bytes for eight segments and startup overhead](images/fit-check.png)

I ran the commands below in sequence on one boot of the offline 639 KiB guest using the local CGA console. W16 starts Nano-X [before it loads the program](https://github.com/astrobleem/elks-w16/blob/v0.1.2/src/main.c#L318-L366) on the graphical path.

| Command | Outcome |
| --- | --- |
| `w16 -n fit.exe` | All eight segments fit without the graphics server. |
| `w16 fit.exe` | With the shell and graphics server present, W16 ran out of memory. |
| `exec w16 fit.exe` | Replacing the shell allowed the program to execute and exit with code 0. |

| With shell | After replacing shell |
| --- | --- |
| ![W16 rejects the sizing program for lack of memory](images/fit-shell.png) | ![W16 returns 0, releases 94,032 bytes and goes back to login](images/fit-exec.png) |

A smaller run with only entry code, data and startup overhead (49,152 bytes) showed the same split. This makes the size of the largest available block worth tracking, as well as total free space. These runs did not isolate the allocator's exact failure point. The successful test excludes the Word relocation tables, extra code called during initialization, the application working set and the proposed loader machinery.

## Experiment 7. A stable address for movable code

The [development loader at dbb64cf](https://github.com/astrobleem/elks-w16/blob/dbb64cf4895885e20ee8c25616e02fdee000164c/src/ne.c#L559-L650) has an optional `W16_STABLE_ENTRIES` feature. A far call can go through a fixed five-byte jump instruction whose destination can be updated. The upstream loader [still allocates every segment](https://github.com/astrobleem/elks-w16/blob/dbb64cf4895885e20ee8c25616e02fdee000164c/src/ne.c#L1153-L1183).

I ran the development loader's entry-counting routine on the private file. It accepted **656 movable code entries**, costing **3,280 bytes** for the jump table. I separately expanded the NE relocation chains and classified internal references by source, target and addressing method.

* All 1,341 direct cross-segment references target one of three fixed preload code segments.
* All 844 cross-segment references into code outside the preload set use the entry table. This count includes separate segment and offset fixups.
* Of those 844 references, 361 are in automatic data and cover 190 different non-preload segments.

Following every stored pointer at load time would bring almost the entire program back into memory. An entry address that remains valid while the destination is absent offers a way around this. These counts cover static relocations. A program can also construct pointers while running.

### Testing a reload through the same pointer

I connected a private C test harness to the development loader's segment reader, entry lookup and relocation routines. Unicorn 2.1.4 executed an original four-segment 16-bit test program. The host handled a test interrupt for vacant entries. This experiment ran on the host, separately from the ELKS screenshots above.

1. Load resident code and data. Leave two movable routines on disk. Point the resident calls at fixed entry slots.
2. Call A, then B, then A. At each miss, invalidate the old slot, free its block, load the new one, apply its internal far-pointer fixup and update its jump slot.
3. Each routine calls a local helper through the relocated far pointer. The helper returns the routine ID and actual code segment. Check the stack on each return, compare the resident call sites byte for byte, then free all allocations.

| Call | Entry address | Actual code segment | Result |
| --- | --- | --- | --- |
| A | `1000:0000` | `1028` | ID 2 |
| B | `1000:0005` | `102A` | ID 3 |
| A again | `1000:0000` | `102C` | ID 2 |

All three calls returned with the expected segment and stack position. The resident call sites stayed unchanged. The harness also refused an eviction while flagged active, left a missing entry unresolved after a forced allocation failure, and finished with zero live W16 host allocations.

## Experiment 10. What if the caller is also movable?

I changed the host test to call A from resident code, B from A, and C from B. Each routine depends on its callee's return value. The harness records the actual far return address and stack position on each miss, and keeps every pending caller resident. An instruction hook observes returns in the emulator.

| Movable segments allowed at once | Observed behavior |
| ---: | --- |
| 1 | Refused to load B while A was suspended. |
| 2 | Refused to load C while A and B were suspended. Both retained their original addresses. |
| 3 | C returned to B, B to A and A to the resident caller. The final value was `0x0111` and the stack pointer returned to its initial value. |

All three runs released every W16 host allocation. The capacity limit was imposed by the harness. It counts segments, irrespective of their byte sizes. This tests the eviction decision separately from memory fragmentation.

**What this means for Word.** A single code buffer is enough for the sequential test. A nested call chain needs space for every suspended caller unless the loader also knows how to restore return addresses. The next useful measurement is the peak number of *bytes* held by active callers during initialization. The host hook only covers this controlled call sequence. A native design must also handle calls to already loaded code, nested callbacks, and exits that skip a normal return.
