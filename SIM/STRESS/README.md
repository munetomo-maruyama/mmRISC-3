# SIM/STRESS: CPU_TOP under the core's memory traffic and DMA at once (step 3.4)

[日本語](README_J.md)

`tb_STRESS.sv` runs `RTL/CPU/TOP`'s `CPU_TOP` with a program that checks its own memory traffic while the bench drives
DMA on the DMA port, and counts hangs and stalls (Verilator only, `--timing`). Made for the freeze of the stress test on
the board (`LitexSystem/docs/BRINGUP.md` 43 to 45).

| Part | What |
| --- | --- |
| `MEM_LAT.sv` | the memory bus: an AXI4 memory of 8 MB at 0x8000_0000 with random latency (12 to 40 cycles to the first beat, 0 to 2 between beats; the board's DDR3 answers in 16 to 21 and more), seeded |
| `AXIL_RAM` (`SIM/OCD`) | the peripheral bus at 0x1200_0000: the program's report (word 0 progress, 1 and 2 a failure, 3 its rounds, 4 its interrupts) and words 16 to 79 it reads uncached (word k holds k × 0x0101…01) |
| `stress_prog.c` | each round: every word of region A (384 KB, three times the D$) written in a strided order, then read back in another and checked (4 independent loads an iteration, every fourth an `fld`); every 16 words an uncached read, checked, and a store into a hot region; every iteration a load of region C (which DMA writes); every 16 words a context switch's FP save and restore between 64 task structures a page apart (`ctxsw`: 32 `fsd`, the `fcsr` by `sw` at 256, then the next one's `lw` at 256 and 32 `fld`, as Linux's `__fstate_save` / `__fstate_restore`); every 256 words atomics (`amoadd.d`, an `lr.d` / `sc.d` loop), `cbo.zero` of 16 lines read back as zeros, FP stores and loads; every 4 words two steps of a pointer chase (`chase`: a ring of 16,384 nodes over region P, 1 MB, 256 pages, a load of the next address then a load through it, `ld; beqz; ld` as the board's stuck loads, checked; region G keeps device, unmapped, other-page and poison addresses in the same D$ sets, the wrong addresses a load gets when it runs before the one giving its address has its data) and a call of one of 1,024 generated functions (`gen_code.py`, about 280 KB of code: twice the I$, so the fetch misses as a kernel's does) |
| `crt.S`, `trap.S` | M mode, the machine timer's interrupt every `TICKS` × 100 cycles (default 200: 20,000; the handler counts in word 4 with an uncached load and store). The handler enters as Linux's: every register and `mepc` saved into a frame (`pt_regs`), the next of 64 a page apart at the page offset 0xc10; the frame's address put in a slot (`irq_regs`), loaded back and `epc` loaded through it, checked (`add_interrupt_randomness`); everything restored from the frame |
| `gen_code.py` | the code footprint above (`obj/code.c`, generated at each build) |
| `vm.c`, `crt_vm.S` (`PROG=vm`) | the same in S mode with Sv39: 4 KB pages over 8 MB (the DTLB holds 64: page walks), and every other round region A read through an alias whose virtual index differs (synonyms in the D$) |
| `walk.c`, `walk.S` (`PROG=walk`) | `vm.c`'s S mode with only this: a load of a page not in the DTLB whose last-level entry is taken out of the D$ and the L2 (26 loads 128 KB apart), and a flush (a load's replay at its commit, a store's data waited for) timed across its walk by a chain of 0 to 63 multiplies: walks cancelled in their reads, and the load fetched again asking while the walker waits in `S_DROP` (`LitexSystem/docs/BRINGUP.md` 52) |
| the DMA (in `tb_STRESS.sv`) | blocks of 8 to 64 words (the SD card writes 512-byte blocks), a word every 0 to `dgap` cycles, a block every 0 to `bgap`: reads of region A (the core's lines), writes to region B (512 KB, kept in a shadow, some with partial strobes) and reads of it checked, writes to region C |

A run ends with **PASS** after `+cycles`, or **FAIL**: the program found a wrong word (its address and value), a DMA read
of B came back wrong, the interrupt count is impossible (an uncached load took another's answer), the progress stood
still for `+hang` cycles (a hang), or the ROB's head stood still for `+stall` cycles (3,000; a miss takes a few hundred
at most, and an interrupt would flush a stuck load, so a stall is seen before it is a hang), or a walk's ask was lost:
after an LSU ask dropped (the walker busy), the walker went back to idle with no answer and the LSU had no event in that
cycle or the next (counted at the end: "walks ended with no answer after an ask was dropped"; BRINGUP 52). The device loads are
followed: when a try takes the answer of an access that was not its own, the last 48 events (asks, answers, takes,
flushes, interrupts) are printed.

```bash
./run_stress.sh +cycles=4000000 +dma=0                       # the core alone
PROG=vm SEEDS="41 42 43 44 45 46 47 48" JOBS=8 ./run_stress.sh +cycles=20000000 +dgap=0 +bgap=50
TICKS=40 PROG=vm SEEDS="41 42 43 44 45 46 47 48" JOBS=8 ./run_stress.sh +cycles=20000000 +dgap=0 +bgap=50   # an interrupt every 4,000 cycles
PROG=walk SEEDS="1 2 3 4" JOBS=4 ./run_stress.sh +cycles=5000000                                              # walks cancelled, asks in S_DROP
REC_TH=8 ./run_stress.sh +cycles=3000000                    # the stall recorder frozen at 256 cycles, its first freeze dumped
python3 ../../LitexSystem/scripts/rec_decode.py obj/sim.log -n 40                                             # ... decoded
```

The build is hashed (`obj/hash`: the shared folder's file times are of one second). A seed takes about 25,000 cycles a
second (20M cycles: about 15 minutes); `SEEDS` runs them in parallel, a line each, logs in `obj/seed<n>.log`.

**Found with it (2026-11-30)**: an uncached load whose device access was out when an interrupt flushed it; the access's
late answer was taken by the next uncached load in the same LQ entry (the handler's), and the device was read again when
the load ran again. With the same bench and seeds, HEAD's RTL failed 7 of 8 seeds (`PROG=vm`, 20M cycles, `dgap=0
bgap=50`) and the fixed RTL (`OOO_LSU4`'s `uc_hold`) passed 8 of 8 (`LitexSystem/docs/BRINGUP.md` 45). No stall nor hang
has been seen in about 1.8 billion cycles of both programs (100 runs, HEAD's RTL and the fix).

**Made like the board's stuck loads (2026-11-30, `LitexSystem/docs/BRINGUP.md` 49)**: the pointer chase, the trap entry
as Linux's with an interrupt every 4,000 cycles, and the code footprint, added one at a time; 8 seeds of `PROG=vm` at
each step and 8 of the M-mode program at the last, 20M cycles each (640M cycles, about 134,000 interrupts checked through
their frames): all PASS, no stall (the ROB head's longest stand 1,176 cycles). The board freezes once in a few minutes
(billions of cycles), so the simulation covers a small part of one interval.

**The stall recorder (2026-11-30, `LitexSystem/docs/BRINGUP.md` 50)**: `REC_TH` (default 16, part of the hash) is
`OOO_CPU`'s `REC_TH`; the bench counts the recorder's freezes and dumps the first one as the debugger reads it (the "REC"
lines of `LitexSystem/scripts/hang_dpc.tcl`), so `rec_decode.py` reads the log. With `REC_TH=8` the M-mode program's
seed 1 froze it once in 3M cycles, a load's misses standing 257 cycles at the head.

**A walk's ask lost after a flush (2026-12-01, `LitexSystem/docs/BRINGUP.md` 52)**: the recorder on the board showed every
freeze to be a load whose walk was asked while `OOO_PTW` waited for a cancelled walk's read (`S_DROP`), dropped, and never
answered by an event. The bench never stalled on it, as another event (a fill, a store's data) always came soon after; it
now checks the event itself. HEAD's RTL failed that check in every seed tried within 830k cycles (`PROG=vm` 41, 42, 71;
`PROG=walk` 1, 2); with `OOO_PTW`'s `ended` (an event at a walk's end with no answer) none fails.

**The recorder off on the board (2026-12-03, `LitexSystem/docs/BRINGUP.md` 66)**: `CPU_TOP`'s `REC` defaults to 0 since then;
`tb_STRESS.sv` sets it to 1, so the bench keeps the recorder and `REC_TH`. With `OOO_CORE`'s wait-table sweep
(`WT_SWEEP` 10) vm seeds 41 to 48, m seeds 71 to 78, walk seeds 1 to 4 and `REC_TH=8` all PASS.
