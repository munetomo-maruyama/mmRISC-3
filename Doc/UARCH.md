# mmRISC-3 micro-architecture specification

- **Revised 2026-12-04: section A's table and A.10 brought to the board's state** (the FPU, debug, the PMU, the wait table's sweep, the chip's figures, the official CoreMark).
- **Revised 2026-11-15: section A is `OOO_CPU` as built (4-wide, 6 issues, out of order, the caches), the specification of today. Sections 0 to 9 are the G0 specification of 2026-10-24 for the 2-wide core and its revisions, kept as history: the Plan documents cite them.**
- **Revised 2026-11-05: 100 MHz is given up, and section 0 and 4.5 below are history; the configuration is `Doc/STRATEGY.md` 4.** Revised 2026-11-02: read section 0 first. The target is now the XC7A200T
- Date: 2026-10-24
- Status: the G0 specification of `Plan/STRATEGY_A100T.md` section 7 (step 5 of `Plan/ISSUES.md` section 5): the
  micro-architecture of Phase 1 frozen, the predicted CoreMark/MHz and the LUT budget in numbers. **Passed with a
  condition on 2026-10-24** (the author's decisions in section 9; the budget is decided at G0b).
- Basis: the cycle model (`Plan/MODEL.md`, `Plan/model/g0.sh` → `Plan/model/results/g0.txt`), the RTL blocks and
  their Vivado runs (`Plan/OOC.md`), mmRISC-2 Rev.02 measured by hierarchy (`Plan/ISSUES.md` section 2), the reduction
  options (`Plan/REDUCE.md`).

---

## A. OOO_CPU as built (2026-11-15, revised 2026-12-04)

What the RTL is since step 1.8 and on the board (`Doc/STRATEGY.md` 5, every step done): `OOO_CPU` (`RTL/CPU/OOO/OOO_CPU`), the
core with its caches, in lock-step with Spike, and in the LiteX SoC on the Nexys Video at 50 MHz (`RTL/CPU/TOP`'s
`CPU_TOP`), where it runs Linux (BusyBox, Debian 13) from power-on (`LitexSystem/docs/BRINGUP.md`). Section A was first
written at the end of step 1.7c (2026-11-15); its table and A.10 are brought to 2026-12-04. The blocks are listed in
[`RTL/CPU/OOO/README.md`](../RTL/CPU/OOO/README.md); how each was reached is in `Plan/OOC.md` 29.

### A.1 In one table

| Item | As built |
|---|---|
| ISA | RV64GC (IMAFDC) + Zba / Zbb / Zbc / Zbs / Zicond / Zicboz / Zicsr / Zifencei / Zicntr / Zihpm (Zaamo, Zalrsc), Sscofpmf / Sstc / Smcntrpmf; M / S / U modes (mmRISC-2's `CORE_CSR`) |
| Clock | **50 MHz** (20 ns), one clock for the whole CPU |
| Width | fetch 32 bytes, decode 4, rename / dispatch / commit **4**, **6 issues** (4 ALU ports + 2 memory ports) |
| Pipeline | F0 F1 F2, D1a D1b D2, DS, IS, RR, EX (M for memory), WB, commit (A.2) |
| Branch prediction | uBTB 32 sets × 3 ways (F0), TAGE-M 6 tables × 2,048 rows with histories 4 to 200 per 32-byte block (F1, F2), BTB of 256 rows for indirect jumps, RAS 16, the override at F2; FTQ 32 blocks |
| Renaming | 80 physical registers, RAT in flip-flops, **12 checkpoints** (at most 2 a group), busy bits beside it |
| Window | **ROB 48**, unified issue queue **24** (4 banks, oldest first by an age matrix, wakeup and select in one cycle), LQ 16, SQ 16 |
| Register file | 80 × 64 bits, **6 writes, 10 reads**, LUT RAM banks with a live value table |
| ALUs | ALU0 full (and branches, jumps, the pc; CSR, system, multiply, divide behind it); ALU1..3 `OOO_ALU` `MID` (add / sub, compare, logic, shifts, Zba, andn / orn / xnor, sext / zext.h, czero) |
| Latencies | ALU 1, **load-use 2**, multiply 2 (pipelined, DSP), mulh* / div / clmul from `CORE_MDU` (one at a time) |
| Stores | **split**: the address on memory port 0, the data on ALU port 1 into the SQ; a wait table of 256 bits by pc for loads that met a store without its data; a bit set at the commit of a load that waited for a store's data, and one entry cleared every 1,024 cycles (`WT_SWEEP` 10: the whole table every 5.2 ms, since `LitexSystem/docs/BRINGUP.md` 66; never cleared before, it filled with every program's loads) |
| L1 I$ | **128 KB**, 256 sets × 8 ways × 64 bytes, 32 bytes a cycle, one miss at a time; set by the virtual address 13:6, physical tags (the ITLB's page at F0, step 1.8 V2) |
| L1 D$ | **128 KB**, 256 sets × 8 ways × 64 bytes, set by the virtual address 13:6, physical tags (synonyms resolved at the miss), **write back**, 2 load ports (load-use 2), FENCE.I writes every dirty line out |
| L2 | **512 KB**, 2,048 sets × 4 ways × 64 bytes, write back, pseudo LRU, non-inclusive (mmRISC-2's `CPU_L2`) |
| Buses | the L2's AXI4 memory bus; the D$'s AXI4-Lite peripheral bus for what is not cacheable (outside [0x8000_0000, 0x1_0000_0000)) |
| Interrupts | mmRISC-2's CLINT (0x0200_0000) and PLIC (0x0C00_0000, 31 sources, M and S contexts) on the peripheral bus in `OOO_CPU` (`CPU_MMIO`, step 1.8 I1, `Plan/OOC.md` 29.78); mtime at 500 kHz; the PLIC's choice a tree, the lines into the core through registers (I2, 29.79) |
| Translation | Sv39 for loads and stores since step 1.8 V1 (`Plan/OOC.md` 29.87), for fetch since V2 (29.88: an ITLB, `OOO_DTLB3` in `OOO_FRONT`, read at F0; one walker for both sides): `OOO_PTW` (mmRISC-2's walker, the tables read through the D$'s miss handler, Svade), `OOO_DTLB3` a load port (32 sets × 2 ways, the permissions checked at the lookup, no ASID: flushed by SFENCE.VMA or a change of satp) |
| PMP | 8 entries (TOR, NA4, NAPOT, a 4-byte grain) checked since step 1.8 P1 (`Plan/OOC.md` 29.89): each LSU port at M, the fetch's block at F0 word by word, the walker's entries (sharing the fetch's checker) |
| FPU | **renamed** (step 1.8 U, `Plan/OOC.md` 29.80 to 29.86): mmRISC-2's `FPU_PIPE` (every operation 9 cycles, one a cycle) behind an FP map of 64 physical registers (`OOO_FREN`), an FP queue of 12 with 2 issues (`OOO_FIQ`), FP in every slot |
| Debug, PMU | mmRISC-2's JTAG / cJTAG, DTM and Debug Module (`RTL/CPU/DBG`), the hart's side at the ROB head (`OOO_TRAP`, `OOO_DBG`), triggers (step 1.8 J1); the PMU's events with Sscofpmf (K1); a stall recorder read through the DM (`OOO_REC`, BRINGUP 50; `CPU_TOP`'s `REC` leaves it out of the board's build since BRINGUP 66) |
| CoreMark/MHz | **8.409** (`-O2`) and **9.131** (`-O3` + optimization) on the board under Linux, the official figures (`LitexSystem/docs/BRINGUP.md` 67, 69); in simulation **8.261** (`-O2`, GCC 14, Zba / Zbb / Zbs / Zicond, the timed part of 10 iterations on `OOO_CPU` with the board's memory latency as measured at step 2.5), 7.829 with GCC 13 (`SIM/CORE/results/coremark.txt`) |
| Resources | in the chip (the eighth run, BRINGUP 67): `OOO_CPU` **108,316 LUTs** (16,550 of them LUT RAM), 28,582 flip-flops, **284.5 block RAM tiles**, 42 DSP; the whole SoC 115,819 LUTs (86.6 % of 133,800), 95.2 % of the slices |
| Timing | the CPU clock (50 MHz) with **WNS +0.624 ns** in the chip, LiteX at 100 MHz (the eighth run); `OOO_CPU` out of context +0.035 ns at the end of step 1.8 |

### A.2 Pipeline

```mermaid
flowchart LR
  subgraph FE[front end]
    F0[F0 uBTB] --> F1[F1 I$, TAGE, BTB] --> F2[F2 predecode, override] --> D1a[D1a fetch buffer] --> D1b[D1b decode] --> D2[D2 rotate, rename R1]
  end
  D2 --> DS[DS rename R2, busy, dispatch]
  DS --> ROB[(ROB 48)]
  DS --> IQ[(IQ 24)]
  DS --> LSQ[(LQ / SQ 16)]
  IQ --> P0[port 0: ALU0, CSR, SYS, MUL, MDU]
  IQ --> P13[ports 1..3: ALU1..3, store data on 1]
  IQ --> P4[port 4: loads, stores, atomics]
  IQ --> P5[port 5: loads]
  P0 & P13 --> PRF[(PRF 80, 6W 10R)]
  P4 & P5 --> DC[(D$ 128 KB)]
  DC --> PRF
  ROB --> CM[commit 4]
```

| Stage | Work |
|---|---|
| F0 | next fetch address from the uBTB (32 × 3) |
| F1 | the I$, TAGE and the BTB read; tags compared, the way chosen; the request's fetch fault written into its queue (step 1.8 V3d) |
| F2 | from registers: predecode of 16 parcels, TAGE's decision, the override of the uBTB, the RAS; the block into the fetch buffer (8 blocks) and the FTQ (32) |
| D1a | `OOO_FBUF3`: up to 4 instructions from up to 2 blocks, raw |
| D1b | `OOO_DEC`: 4 decoders (`CORE_DECOMP` + `CORE_DEC`); the rare classes (FP, AMO, MISC-MEM, SYSTEM) in slot 0 only |
| D2 | the group rotated to its oldest slot; `OOO_RENAME2`'s first stage; the control's go (a checkpoint free) |
| DS | `OOO_RENAME2`'s second stage, `OOO_BUSY`; the ROB, the issue queue, its payload (`OOO_IQPL2`) and the LQ / SQ written |
| IS | wakeup and select in one cycle, 6 ports; a load's dependents woken 2 cycles after it |
| RR | the register file and the payload read; the bypass's tags compared (step 1.8 V3c) |
| EX | the bypass from the write-back registers (selected by RR's compare), the ALU, a branch resolved against its prediction, the oldest misprediction chosen for the kill (step 1.8 V3d); a memory µop's address, the D$'s arrays read, the SQ's offsets and bytes compared (step 1.8 V3b) |
| M | (memory) tags, way, the SQ's youngest older match chosen, aligned: the result |
| WB | the bypass source of the next cycle; the register file written as the result enters it |
| commit | 4 a cycle: the committed rename state, the free list, the LQ / SQ, the FTQ pops (one TAGE update a cycle), traps |

A mispredicted branch restores, kills and redirects a cycle after its EX; `OOO_FERS` restarts fetch the cycle after
that, with the history and the RAS put back.

### A.3 Front end

- **Blocks of 32 bytes** (`OOO_FETCH2`): the uBTB gives the next block in one cycle; at F2 the predecode (`OOO_FDEC2`)
  finds the instructions and transfers of the block, and TAGE (`OOO_TAGE2`, per block, the history lagging 2 blocks)
  decides up to 3 conditional branches of it, the rest by their base counters; jal and the targets of branches are
  right at F2; an indirect jump's target from the BTB, a return's from the RAS.
- **The FTQ** keeps each block's address, next address and 573 bits of predictor state (TAGE's 531, the RAS
  snapshot's 42), for the pc of each instruction, the restore and TAGE's update at commit.
- **The fetch buffer** (`OOO_FBUF3`, 8 blocks) gives up to 4 instructions a cycle from 2 blocks (RVC and 32-bit,
  across blocks). Fetch asks only while the buffer and the FTQ have room. 6 decoded and a decoded queue were dropped:
  worth nothing in the model (`Plan/OOC.md` 29.37).

### A.4 Rename, dispatch, issue

- **4 µops a cycle, one instruction each** (no fusion: off since `Plan/CORE.md` 5.21, `Plan/OOC.md` 27.5). A
  conditional branch and a jalr take a checkpoint, at most 2 a group.
- **The issue queue** (`OOO_IQ3`) is unified: 24 entries in 4 banks, 4 written a cycle, 6 ports: port 0 ALU0 and the
  units behind it; ports 1 to 3 ALU1..3, port 1 also a store's data; port 4 loads, stores' addresses, atomics; port 5
  loads. Non-speculative µops issue only at the ROB head. A load issues only after every older store's address (a
  cycle before at least), and, if the wait table marks it, after their data too (the table swept clean slowly, A.1).
- **No cancel**: a load's dependents are woken at its issue + 2 whatever it finds; if it misses (or meets a store
  without its data), it completes late, marked, and the ROB replays from it after its commit.

### A.5 Execution

- **ALU0** (`OOO_ALU2` full): every integer operation, conditional branches, jal / jalr (the link from the pc array),
  auipc. Beside it on port 0: `OOO_CSRU` (CSR µops at the ROB head), `OOO_SYS` (FENCE, FENCE.I, SFENCE.VMA, MRET / SRET,
  WFI), `OOO_PMUL` (mul / mulw, latency 2, one a cycle), `OOO_MDUP` (`CORE_MDU`: mulh*, clmul*, divides; its result
  written when port 0's write slot is free, with an external wakeup).
- **ALU1..3** (`OOO_ALU` `MID`): what CoreMark executes but branches and the rarest operations.
- **The bypass** from the write-back registers of the ALU ports and the memory ports; the register file is written
  at the edge a result enters its write-back register.

### A.6 Load / store unit and D$

- **`OOO_LSU4`**: 2 ports, load-use 2 (E: the address, the arrays read at the end; M: tags of 8 ways compared, each way
  aligned with the SQ's word as a ninth, the result). Each port has its copy of the arrays (`OOO_DCH2`) and a DTLB
  (`OOO_DTLB3` since step 1.8 V1, 32 sets; `OOO_PTW` refills both, asked by port 0). Only port 0 asks for a line: a port-1 load that misses goes to
  port 0.
- **Waiting and tries**: a µop that cannot finish (a miss, a store without its data, a device) waits in its LQ / SQ
  entry and is tried again at the event that may have changed it (a fill, a store's data, the head).
- **Stores** complete when they have both address and data; after commit they drain on their own pipeline with their
  own copy of the tags: a hit is written, a miss filled first (write allocate). Forwarding from the youngest older
  store, its page offset searched (compared at EX since step 1.8 V3b, chosen at M), the rest checked for the store chosen.
- **The D$** is virtually indexed and physically tagged: 256 sets by the virtual 13:6, so the 2 bits above the page
  (vx) go with each miss and SQ entry; `OOO_DMISS2` searches the line's 3 other sets and makes a synonym invalid (writing
  it out if dirty) before the fill. Dirty lines are written out as one line write; FENCE.I walks the 2,048 lines.
- **What is not cacheable** (outside [CBASE, CTOP) = [0x8000_0000, 0x1_0000_0000)): loads at the ROB head with the SQ
  drained, through the AXI4-Lite port, one access at a time; stores as they drain.
- **Atomics** (step 1.4 E1c, `Plan/OOC.md` 29.74): at the ROB head, one at a time, on port 0. LR a load that sets the
  reservation (the physical address); SC a store decided at its W (Spike's rule: only SC clears the reservation); an
  AMO a load and a store, its new value written over rs2 in its SQ entry, drained as a store. An atomic outside the
  cacheable memory is an access fault.

### A.7 Memory system

```mermaid
flowchart LR
  CORE[OOO_CORE: LSU4 with the D$ arrays] -- misses, line writes --> DMISS[OOO_DMISS2]
  FRONT[OOO_FRONT] -- 32 B a cycle --> IC[OOO_ICACHE 128 KB]
  IC -- fills --> MARB[OOO_MARB]
  DMISS -- fills, line writes --> MARB
  MARB -- AXI4 --> L2[CPU_L2 512 KB] -- AXI4 --> MEM[(memory)]
  DMISS -- AXI4-Lite --> MMIO[CPU_MMIO: CLINT, PLIC] -- AXI4-Lite --> DEV[(devices)]
```

- **`OOO_ICACHE`**: 256 sets × 8 ways, {valid, tag} in LUT RAM, the data in block RAM (32 data tiles), the answer at
  F2 from flip-flops; one miss at a time on AXI4; FENCE.I and reset by a sweep of 64 cycles.
- **`OOO_DMISS2`**: the D$'s miss handler: line fills by AXI4 bursts, a dirty victim read from the arrays' victim copy
  and written out (the next fill waits for its answer), the dirty bits and tags (4 banks by vx) in LUT RAM.
- **`OOO_MARB`**: the I$'s and the D$'s requests on one AXI4, reads in turn, R back by ID.
- **`CPU_L2`**: one transaction at a time, a one-line evict buffer, its data array's write port registered (step 1.7c
  C3). Since step 1.7b W the D$ sends it only line reads and line writes.

### A.8 Commit, exceptions, what runs at the head

- **The ROB** (`OOO_ROB`): 48 entries in 4 banks, 4 in and 4 committed a cycle, 12 completion ports; the oldest
  misprediction of a cycle restores; traps at the head; a marked load replays after its commit.
- **`OOO_TRAP`**: exceptions at the head (mepc / mcause / mtval of the oldest), the vector, MRET's replay; interrupts
  at a µop boundary, not under an issued non-speculative µop; the CLINT's and the PLIC's lines since step 1.8 I1.
- **At the ROB head only** (non-speculative): CSR µops, FENCE, FENCE.I, SFENCE.VMA, MRET / SRET, WFI, loads from
  devices, AMO / LR / SC. ECALL, EBREAK and illegal instructions trap at decode. No interrupt is taken from such a µop's
  issue to its commit (`ns_busy`); a load from a device, found only as it runs, holds them off from its device access
  to its commit (`OOO_LSU4`'s `uc_hold`, since 2026-11-30: before, an interrupt could flush it with its access out,
  `LitexSystem/docs/BRINGUP.md` 45).

### A.9 Verification

- **Lock-step with Spike** at every instruction (`SIM/CORE/tb_core`, `SIM/LOCKSTEP`): B2 (ALU, branches, loads /
  stores), B3 (riscv-tests, the console), B4 (riscv-arch-test, 209 tests, and the directed `illegal.S`, `dcrace.S`,
  `atomic.S`), riscv-tests' -p- (146), CoreMark (3 builds), on `OOO_CORE` with a D$ model and on `OOO_CPU` with the real
  caches (`run_core.sh`, 12 runs; `run_coremark.sh`).
- **Unit benches** (`SIM/OOO_UNIT`): each block against a reference; `SIM/L2` for the L2 and `OOO_MARB`.
- **Since step 1.8**: Linux boots in lock-step (`SIM/LINUX`); OpenOCD through `OOO_CPU` and `CPU_TOP` (`SIM/OCD`);
  `CPU_TOP` under memory traffic, interrupts and DMA (`SIM/STRESS`); `run_core.sh` 14 sets, 3,277 runs (2026-12-03).
  On the board: Linux from the card and by TFTP, the 120-minute stress test (gate S3), Debian 13 building with gcc.
- **Bug injection**: the unit benches (`SIM/OOO_UNIT/mutate.py`: 1,318 mutations over the blocks; each campaign's lines
  read, the last, on the blocks E1c changed, 194 of 194), the core (`SIM/CORE/mutate_core.py`: 166 of 174, the 8 undetected listed and argued in `Plan/OOC.md`), the
  front end (52 of 52), the L2 (51 of 51).

### A.10 Where it stands (2026-12-04)

Every step of `Doc/STRATEGY.md` 5 is done: step 1.8 (interrupts, Sv39, PMP, the FPU, debug, the PMU, Linux in
simulation), step 2 (the LiteX SoC on the board) and step 3 (Linux, Debian 13, CoreMark, the stress test). The eighth
bitstream is in the board's flash. What was left open is in `Doc/STRATEGY.md` 7 (fusion R6, a larger ROB R7, other
clocks R9 and R10).

---

## 0. The revision for the XC7A200T and 100 MHz (2026-11-02)

**The target changed** (`Doc/STRATEGY.md`, `Doc/BOARD.md`): XC7A200T, 4-issue, 100 MHz. Sections 1 to 9 below describe the
2-wide 50 MHz core the RTL is today, and how the Arty's budget shaped it: the levers of section 6 and the gap of section
4.4 are history. The **proposal**, to be frozen at gate S1-A (`Doc/STRATEGY.md` 4 has the pipeline and the reasons):

| Item | Today | Proposal |
|---|---|---|
| Clock | 50 MHz | **100 MHz**; slow blocks in 50 MHz islands |
| Fetch, decode | 16 B, 4 | **32 B, 6**, with a decoded-instruction queue |
| Rename, dispatch, commit | 2 | **4** |
| ALUs | ALU0 full, ALU1 limited | **3 full ALUs** |
| Schedulers | unified 10, 3 issues | **3 ALU queues of 8, a memory queue of 12: 4 issues** |
| ROB / LQ, SQ / checkpoints | 24 / 8 / 6 | **48 / 16 / 12** |
| Registers | 64, 3 writes, 6 reads | **80, 4 writes, 8 reads** |
| Load-use / multiply | 2 / 2 | **3 / 4** |
| Stores | with their data | **split** |
| Predictor | TAGE S, uBTB 8 | **TAGE M, uBTB 16** |
| Fusion | off | off |
| Model: `-O2` / most optimization / g13 | 5.805 / 6.322 / 5.668 | **6.901 / 7.426 / 6.680** per MHz (`Plan/model/results/g100.txt`) |

Sections 3.x and the block READMEs are updated as each change lands. The budget of the proposal is in section 4.5.

---

## 1. Summary

1. **Performance: the goals are met with margin.** The G0 configuration gives **6.56 CoreMark/MHz with `-O2` and 6.80
   with the most optimization** (goals 5.0 and above 6.0). With a pessimistic pipeline (one more stage in each part
   and 3-cycle load-use, all at once) it still gives 5.85 / 6.14.
2. **The micro-architecture is frozen** (section 3): 2-wide out-of-order, 4-wide decode with fusion (at most 2 sources
   and 1 write per pair), uBTB 16 + TAGE-S, ROB 24, issue queue 12, 64 physical registers (3 writes / 6 reads), 2 ALU
   ports of two chained stages, 1 LSU with LQ / SQ 12, 6 checkpoints. Against the configuration before G0 the
   changes (ROB 32 → 24, issue queue 16 → 12, checkpoints 8 → 6) cost −0.4 % / −0.6 % and save about 1k LUTs.
3. **The budget does not close yet.** The blocks measured in Vivado (15.3k LUTs; about 14.0k with the G0 changes) and
   the blocks not yet written (front end, decode, ROB, LSU and the rest: estimated 9.3k to 14.5k) need **23.3k to
   28.5k**. The room for them is **16.4k to 17.9k** (52k ceiling, mmRISC-2's other blocks, group A of `REDUCE.md`).
   **The gap is 5.4k to 12.1k, about 8.8k in the middle.**
4. **D3 (FPU): the premise was wrong.** In mmRISC-2 the multi-cycle FPU (`CORE_FPU`, 9,757 LUTs) was larger than the
   pipelined one (`FPU_PIPE`, 9,060), because it also produced every partial product at once. "Back to multi-cycle
   frees several k LUTs" has no basis. The FPU levers are its breakdown (C1) and then sharing the multiplier (C2) and
   moving the rare operations to a small iterative unit (C3): 1.5k to 3k, to be measured.
5. **Closing the gap** (section 6): without touching fusion, Ethernet or the ceiling, the listed levers give about
   3.6k to 4.8k (the FPU part measured by C1 on 2026-10-25) (Linux-side options, the FPU, three small structures at −0.3 to −0.7 % each, an asymmetric ALU). That
   closes the low end of the estimate, not the middle. The remaining choices are fusion level 2 (−3.4 % / −0.7 %,
   about −1.2k), a 54k ceiling (+2k, a timing risk) and, last, no fusion (−7.8 % / −4.3 %) or no Ethernet.
6. **G0 verdict (proposed): a conditional pass.** The performance and the micro-architecture are fixed; the budget is
   checked again at **G0b**, once the front end, decode, ROB and LSU are written and measured, which is the first
   step of Phase 1 anyway. The FPU breakdown (C1) is measured in parallel by the author. The levers are applied in
   the order of section 6.
7. **G0b (2026-10-26, decided as recommended, 6.3)**: with every block but the control measured, the gap is 10.1k / 11.5k / 12.8k.
   New levers were found (checkpoints back to 6, the replay trap at commit making a 10-entry issue queue free, rare
   classes decoded in one slot) and every lever was modelled. Recommended: the levers that lose nothing (3.1k), the
   trap with 10 entries (1.9k, +0.2 %), L4 to L6 (1.2k), L7 if it models well, fusion level 2, and the 54k ceiling with
   no PMP / HPM as a reserve decided at G1: about +0.25k of margin in the middle, CoreMark 6.25 / 6.70.

---

## 2. Goals and predicted performance

The goals (`Plan/STRATEGY_A100T.md` D1): 5.0 CoreMark/MHz with `-O2` (Zba / Zbb / Zbs / Zicond, GCC 14.2), above 6.0 with the
most optimization (sf + `-flto`). From `Plan/model/results/g0.txt`:

| Configuration | `-O2` | Most optimization | mmRISC-2's condition (g13 -O2 zb) |
|---|---|---|---|
| Before G0 (ROB 32, issue queue 16, 8 checkpoints) | 6.59 | 6.84 | 6.36 |
| **G0** | **6.56** | **6.80** | 6.35 |
| G0, pessimistic pipeline | 5.85 | 6.14 | 5.69 |
| G0 + the three small-loss levers (6.2) | 6.45 | 6.75 | 6.28 |
| G0 + the three, pessimistic | 5.65 | 5.97 | 5.53 |
| G0 without ALU + ALU (fusion 2) | 6.34 | 6.75 | 6.16 |
| G0 without fusion (2-wide decode) | 6.05 | 6.51 | 5.90 |
| G0 without fusion, pessimistic | 5.51 | 5.97 | 5.40 |
| G0 + 2 writes per pair (W5, the first to buy back) | 6.87 | 7.40 | 6.64 |

- Every row meets the `-O2` goal. The most-optimization goal (above 6.0) is missed only by the pessimistic rows
  without ALU + ALU margin (5.97). **So fusion is what keeps the "above 6.0" goal safe against a slower pipeline.**
- What must hold (each alone, from G0): 2-cycle load-use (3 cycles: −7.9 %), TAGE-S (gshare: −14.5 %), forwarding
  from the SQ (−4.3 %, `MODEL.md`), one stage from issue to EX (one more: −1.1 %).
- The model's limits (`MODEL.md` 6.5) apply: no wrong-path effects, an idealized LSU replay. G1 checks the RTL against
  the model within ±5 %.

---

## 3. The frozen micro-architecture

### 3.1 Pipeline

| Stage | Work |
|---|---|
| F0 | Next fetch address: uBTB (8 entries since G0b L5, partial tags) in one cycle; redirects from F2 and from the back end win |
| F1 | I$ read (block RAM), TAGE-S and BTB read (block RAM) |
| F2 | I$ way select, predecode (RVC boundaries, the targets of branches and jal), override by TAGE-S / BTB / RAS (a disagreement redirects F0, 2 cycles lost); 16 bytes into the fetch buffer (`OOO_FETCH`, `Plan/OOC.md` 14) |
| D1 | Up to 4 instructions out of the fetch buffer (a window of 8 parcels), RVC expansion, decode |
| D2 | Fusion (4 instructions → 2 µops), renaming (RAT, free list, busy bits, checkpoints) |
| DS | Dispatch: issue queue, ROB, LQ / SQ, payload |
| IS | Wakeup-select (one cycle with the wakeup of latency 1) |
| RR | Register-file read (6 ports) |
| EX | Bypass and the ALU with the branch comparison after it (fusion level 2, 6.7) / address calculation / branch resolution |
| (M) | Loads: D$ access, result 2 cycles after issue to the dependents (hit speculated) |
| WB, CM | Register-file write (3 ports); commit 2 µops a cycle from the ROB head |

A misprediction costs 10 cycles from EX to EX (D-15: fetch restarts a cycle after the resolution, with the history and
the RAS from the FTQ, `Plan/OOC.md` 21; 9 with the redirect straight from EX). The model is the reference for the
timing (`fe_depth` 3, `dec_depth` 2, `iss_to_ex` 2, `redirect` 2 since D-15, `override_at` 2).

### 3.2 Front end

| Item | Specification |
|---|---|
| Fetch | 16 bytes a cycle (aligned), the next block after a taken transfer |
| Fetch buffer | `OOO_FBUF`: 4 whole 16-byte blocks in LUTRAM (decided at step 2 instead of a ring of 16 parcels, `Plan/OOC.md` 13.1; G0b's L6, 2 blocks, was measured no smaller and taken back, 6.10); a window of 8 parcels over the head block and the next; up to 4 instructions a cycle out to decode; 32-bit instructions across blocks handled in the window |
| uBTB | `OOO_UBTB`: **8 entries** (G0b L5; 16 before), fully associative, 12-bit partial tags, the first taken hit of the block in parallel, round-robin replacement, returns from the RAS top |
| TAGE-S | `OOO_TAGE`: per fetch block, as it can be built in block RAM (decided at step 2, `Plan/OOC.md` 14.1): 4 tagged tables of 1024 rows indexed by the fetch address and the history, each row with 3 direction counters for the 1st, 2nd and 3rd conditional branch of the block; base table of 2-bit counters per parcel; one history bit per slot branch. A 4th branch in a block is predicted not taken (none in CoreMark). Updated at commit through the FTQ. Against the model's TAGE per branch: about −0.2 % / −0.5 % |
| BTB, RAS | `OOO_BTB`: for indirect jumps only (256 rows in block RAM, read with the fetch address); the targets of branches and jal come from predecode (`OOO_PREDEC`), those of returns from the RAS. `OOO_RAS`: 16 entries in LUTRAM; each block keeps the pointer and the entry a push would overwrite, for recovery |
| FTQ | `OOO_FTQ`: **32 entries** (D-18; 16 from 2026-10-29, 32 from 2026-11-09, `Plan/OOC.md` 29.45; 8 before), one per fetch block: PC, next address and prediction state for the update and the recovery (LUTRAM). The front end needs 312 bits of state a block (TAGE 270, RAS 42; 314 / 272 since D-17), and the outcomes of the slot branches for the update at commit: the FTQ grows at the core's assembly (`Plan/OOC.md` 14.2). Its third read is the restore's (`OOO_FERS`, `Plan/OOC.md` 21). **Assembled (B1, `Plan/CORE.md` 5.2)**: 312 bits a block, a fourth read (the head's) for the TAGE update at the pop, one pop a cycle; the outcomes by block and parcel in `OOO_FRONT` |

### 3.3 Decode and fusion

| Item | Specification |
|---|---|
| Width | 4 instructions decoded, 2 µops out per cycle |
| Decoder | `OOO_DEC`: per slot mmRISC-2's `CORE_DECOMP` + `CORE_DEC` taken without change (`RTL/CPU/CORE`), and the fields fusion, the issue queue and the ROB need (`Plan/OOC.md` 16) |
| Fusion | `OOO_FUSE` **LEVEL 2** (G0b D-14, 6.7; ALU + ALU given up): lui + addi, auipc + x, slli + srli, ALU + load (address), load / store pairs, ALU + branch. Greedy from the oldest slot, adjacent instructions in program order |
| Limits | A pair reads at most 2 registers (`SRC2`) and writes at most 1 (`W1`); so the other operand of a fused branch is one of the two (or x0) |
| Off | `no_fuse`: single-step, armed triggers, the refetch after an exception in a pair (3.8) |

### 3.4 Renaming

`OOO_RENAME`: 2 µops a cycle, 2 sources and 1 destination each, 64 physical registers (6-bit tags), RAT in
flip-flops, a free list of 32, busy bits cleared by the issue queue's 6 wakeup tags (`Plan/OOC.md` 20: cleared at
the write-back, a µop renamed in between would miss its wakeup), in-group dependences, 6 checkpoints
(copied a cycle late from the RAT, `Plan/OOC.md` 10.1). A checkpoint is taken for a µop with a conditional branch or
a jalr (a jal cannot mispredict in the back end). Restoring a checkpoint needs at least 2 cycles after its renaming,
which the pipeline gives.

**Added 2026-10-25 (`Plan/OOC.md` 11.4)**: a full flush (exceptions, interrupts, serialization) goes back to the
committed state, which needs the RAT of the committed state (32 × 6 bits, written at commit) and the committed head of
the free list; renaming gets them (about 0.3k LUTs).

### 3.5 Dispatch, ROB and issue queue

| Item | Specification |
|---|---|
| DS register | Between renaming and dispatch: both µops go together or none (`OOO_CTRL`); the payload (`OOO_DSREG`) keeps the source ready bits up to date from the issue queue's wakeup tags of the cycle before, so a µop held there misses no wakeup (`Plan/OOC.md` 20) |
| ROB | 24 µops; payload in LUTRAM banked by the parity of the index (one write port each; with the µop's length and fetch block), done, exception and replay bits in flip-flops; commit 2 a cycle |
| Issue queue | `OOO_IQ`: unified, **10 entries** (G0b D-12, 6.5), 2 sources and 1 destination, oldest first (age matrix), 3 issues a cycle, 6 wakeup buses, entries freed at issue (a load that misses is replayed after commit, 3.7), a branch mask per entry (6 bits: a restore kills the µops younger than the branch, `Plan/OOC.md` 18); payload in LUTRAM (`OOO_IQPL`: two banks with one write port each and a live value table, written at DS to `disp_entry`, read in RR, `Plan/OOC.md` 17.1) |
| Ports | P0: ALU0 + MUL / DIV and the complex ALU operations; P1: ALU1 (add / sub, slt / sltu, logic, branches; it selects first, 6.12); P2: LSU |
| **Dispatch rules** (the wakeup relies on them) | A latency-2 µop (multiply) is "ALU0 only"; an any-ALU µop has latency 1; an LSU µop writes a register only as a load |
| Physical registers | `OOO_PRF`: 64 × 64, 3 writes / 6 reads, LUTRAM per write bank + LVT |

### 3.6 Execution

| Item | Specification |
|---|---|
| ALU ports | `OOO_ALU2` on P0 and P1: on P0 a full `OOO_ALU` (RV64I, Zba, Zbb, Zbs, Zicond; one adder and one shifter shared), on P1 a limited one (add / sub, slt / sltu, logic; G0b L7, 6.12), each with the branch comparison (alone, or fused on the ALU result against s1, s2 or zero); 2 sources, 2 bypassed (6.7) |
| Sources | 2 per µop (the third source input of `OOO_ALU2` goes in Phase 1: the second stage takes res1, s1, s2 or imm2) |
| Bypass | In front of the ALUs in EX: the register file, the own result, the other ALU port, the load |
| MUL / DIV | mul / mulw: a pipelined multiplier on P0 (`OOO_PMUL`, D-16 variant A, `Plan/OOC.md` 24): latency 2, one a cycle, 10 DSP blocks. mulh*, clmul* and the divides: mmRISC-2's CORE_MDU behind P0 without change (`OOO_MDUP`, `Plan/OOC.md` 23), one at a time, answered from outside (woken on `ext_*` when written) |
| Branches | Target adders beside the ALUs; a misprediction restores a checkpoint and redirects F0 |
| FPU | mmRISC-2's FPU_PIPE (D3: pipelined at first), behind its own port, flushed by ROB tag (`REDUCE.md` E4) |

### 3.7 LSU and memory

| Item | Specification |
|---|---|
| LSU | 1 load or store a cycle; load-use 2 cycles with hit speculation, a replay on a miss |
| Ordering | Conservative memory dependence: a load issues only when the addresses of all older stores are known (no loss in the model) |
| LQ / SQ | **8 / 8** (G0b L4; 12 / 12 before); forwarding from the SQ (same address and size); stores write the D$ after commit |
| D$ | mmRISC-2's (non-blocking, 2 MSHRs) behind an adapter with tagged requests and responses (`OOO_DCAD`, `Plan/OOC.md` 17.2): the D$ gives a load hit in its stage 1 (`d_hit_now`, the one output added, also under a miss) for the LSU's M; other answers come in order and are given as fills by LQ entry; a newer request of an LQ entry drops its older answers (no stale value for a load tried again) |
| Misaligned | Trap, as in mmRISC-2 |
| Block | `OOO_LSU` (2026-10-25, `Plan/OOC.md` 11): LQ / SQ, forwarding, `lsu_st_known` for the issue queue, `ld_cancel` for a load that misses its expected cycle, late results, `dc_kill` for the D$ adapter (not needed by `OOO_DCAD`) |
| **Holding back dependents** (decided 2026-10-26, D-12, 6.5; the selective replay of `Plan/OOC.md` 15 before) | **Replay after commit**: a load that raises `ld_cancel` (a miss, a wait) completes later marked (`cmp_ld_rp`); the ROB commits it and empties, and the front end fetches from the next instruction (`replay`, `replay_pc`). What ran on the guess in between is thrown away; the load itself runs once. No masks, no kept entries; the units need not drop anything for it (they drop by branch mask on a misprediction, `Plan/OOC.md` 20). +0.2 % / +0.2 % in the model; every load that misses pays a refetch and the work under the miss (code that misses: Linux) |

### 3.8 Commit, exceptions and fused pairs

- Exceptions and interrupts are taken at the ROB head, between µops. A pair commits as one µop and counts 2 in
  `minstret` and the PMU.
- **The PMU's events** (step 1.8 K1, `Plan/OOC.md` 29.97 / 29.98): 30 events, each a count per cycle (0 to 8) added to
  mhpmcounter3 / 4; the 4 slots at renaming go each cycle to used, recovery, back end or front end (Top-Down's first
  level with µops retired), with dispatch's and renaming's reasons and the ROB head's waits beside them.
- **An exception inside a fused pair** (for example a page fault of the load of ALU + load): the pair is thrown away
  and fetched again with fusion off for that group, so the two instructions run one at a time and `mepc` / `mtval`
  and the registers are exact (with one write per pair, the first half's result may never have been written).
- Debug halts and single steps are taken at commit; no fusion while single-stepping or with triggers armed.
  **Built** (step 1.8 J1, `Plan/OOC.md` 29.101 / 29.102): mmRISC-2's Debug Module unchanged (`RTL/CPU/DBG`, no
  program buffer); a halt taken at the head as an interrupt, EBREAK into debug mode by dcsr, the step one commit with
  no interrupt; registers accessed through short sequences the core runs in debug mode (fetched from 0x800, the I$
  answering from `OOO_DBG`'s words), memory through the D$'s miss handler (coherent with the write-back D$); the
  4 triggers (type 2) at D2 (execute) and the LSU's M (loads, stores), resolved at the head (a breakpoint or a halt).
- **Built** (`OOO_TRAP`, `Plan/OOC.md` 22): an interrupt is not taken while the head is a non-speculative µop that has
  issued (its effect has happened) and wins over the head's exception; the refetch of a pair keeps fusion off until two
  instructions have committed; mtval is the tval of the oldest exception reported; MRET's replay fetches from mepc.

### 3.9 What runs only at the ROB head (non-speculative list)

| Kind | Handling |
|---|---|
| CSR instructions (including `fcsr`, `satp`, counters) | Serialized at the head: issued only there (`OOO_IQ` with `ns_ok`, `Plan/OOC.md` 19); a write completes marked for replay after commit, so younger µops are fetched again |
| ECALL, EBREAK, MRET, SRET, WFI | At the head (ECALL / EBREAK exceptions at decode; MRET and WFI in `OOO_SYS`: MRET completes marked for replay to mepc, WFI when an interrupt is pending in mie) |
| FENCE, FENCE.I, SFENCE.VMA | At the head (`OOO_SYS`, `Plan/OOC.md` 22): all wait for the committed stores to be in the D$; FENCE.I then FLUSHes the D$ and invalidates the I$, SFENCE.VMA flushes the TLBs; both complete marked for replay (the front end fetches again) |
| AMO, LR, SC | At the head, with the store queue drained |
| Loads from non-cacheable memory (MMIO) | Known after translation; held until the head, then performed |
| Stores | To the D$ (or MMIO) only after commit |
| Page-table walks | May run speculatively: A / D bits are not written by hardware (Svade, as in mmRISC-2) |
| `fflags` | Accumulated at commit |
| Interrupts, debug requests | At a µop boundary at the head |

### 3.10 Reused from mmRISC-2

L1 / L2 caches (D$ with the adapter), MMU (TLBs, PTW, PMP), CSR, debug (Sdtrig, debug module), MDU, FPU_PIPE, LiteX
integration, SIM_BIOS, the bug-injection method. Group A of `REDUCE.md` is applied as these blocks are brought over.

---

## 4. Resource budget

### 4.1 How it is counted

Physical LUTs (the "Total LUTs" of Vivado's hierarchical report, LUT RAM included), the unit of mmRISC-2's
measurement. "Measured" is Vivado out of context (`Plan/OOC.md`) or mmRISC-2's placed design; "estimate" is from the
structure, with the basis given. The ceiling is about 52k LUTs (80 to 82 % of 63,400; mmRISC-2 was at 79 % with 93 %
of the slices).

**Calibration (2026-10-29, `Plan/OOC.md` 24.5, 25.3)**: block by block the same RTL looked up to 1.74 × larger in
mmRISC-2's chip than out of context (CORE_CSR), but mmRISC-2's whole CPU_CORE out of context is 33,014 LUTs against
32,929 in its chip: **the ratio for a whole core is 1.00**. The block differences are where Vivado puts logic across
the hierarchy (the PMP checks went into CORE_CSR), so the out-of-context numbers of the out-of-order engine stand;
sums over whole units are what to compare.

### 4.2 The whole chip

| Part | LUT | Basis |
|---|---|---|
| LiteX SoC (with Ethernet) | 4,826 | mmRISC-2 measured |
| Outside the core: L1 caches 8,217, L2 1,256, debug 1,234, MMIO 1,096, DMA 620, arbiter 144 | 12,567 | mmRISC-2 measured |
| Core blocks kept: CSR 4,750, MMU 4,190, MDU 3,423, FPU 8,815, FP registers 544 | 21,722 | mmRISC-2 measured |
| **Room for the out-of-order engine** under 52k | **12.9k** | 52k − 39.1k |
| + group A of `REDUCE.md` (triggers, PMP, D$ buffers, TLBs, CSRs in LUTRAM) | **16.4k to 17.9k** | 3.5k to 5k, partly measured |

### 4.3 The out-of-order engine

| Block | LUT | Basis |
|---|---|---|
| ALUs, 2 ports (`OOC_ALU2` × 2) | 6,266 → **about 5.9k** | Measured; about −0.2k a port without the third source. **2026-10-26: fusion level 2 (D-14), one ALU and 2 sources a port: 1,926 a port, 3,852 for two, +1.753 ns (6.8)** |
| Issue queue (`OOO_IQ`) | 3,143 → **about 2.45k** | Measured at 16 entries; about 0.78 × at 12. **2026-10-25: with the selective replay measured in Vivado, 4,974 LUTs at 16 entries (+1,831), +3.309 ns; about 3.9k at 12 (+1.4k) (`Plan/OOC.md` 15.5); after the reductions of 15.6, 4,977 LUTs, +2.857 ns (15.7): no change. 2026-10-26: 10 entries with replay after commit (D-12), 1,621 LUTs, +7.843 ns (6.6)** |
| Renaming (`OOC_RENAME`) | 2,267 → **about 2.0k** | Measured with 8 checkpoints; 6 checkpoints |
| Register file (`OOC_PRF`, 64, 3 / 6) | 2,503 | Measured |
| uBTB (`OOO_UBTB`) | 910 | Measured |
| Fusion (`OOC_FUSE`) | 215 | Measured |
| **Measured blocks** | 15,304 → **about 14.0k** | |
| Fetch: PC generation, FTQ, I$ interface, predecode, fetch buffer, 4 instructions out | 2.0k to 2.8k | mmRISC-2's IFU without its BTB is 2,893 for a narrower fetch; the buffer (8 parcels in at any place, 4 instructions out at variable places) about 1.3k to 1.8k. **2026-10-25: measured in Vivado, `OOO_FBUF` 940 LUTs (+3.541 ns after its loop was shortened) and `OOO_FTQ` 148, about 1.09k together (`Plan/OOC.md` 13.6, 13.7); PC generation, the I$ interface and predecode in `OOC_FRONT` (next rows)** |
| TAGE-S logic (tables in block RAM) | 0.8k to 1.5k | Folded histories, tag compares, provider / alternate choice, update and allocation through the FTQ. **2026-10-25: the whole front end with the uBTB (`OOC_FRONT`: uBTB, predecode, TAGE-S, BTB, RAS, fetch control) measured in Vivado, 3,076 LUTs, 5.5 BRAM tiles, +0.959 ns (`Plan/OOC.md` 14.6), at the bottom of its estimate of 3.0k to 4.8k** |
| BTB (block RAM) and RAS 16 | 0.4k to 0.7k | Tag compare and target; RAS in LUTRAM. **2026-10-25: `OOO_BTB` (indirect jumps only) and `OOO_RAS` written; the direct targets are predecode's 8 adders, in the fetch row** |
| Decode × 4 and RVC × 4 | 1.0k to 1.6k | mmRISC-2's CORE_DEC 278 and CORE_DECOMP 78 each; `REDUCE.md` E2. **2026-10-25: `OOO_DEC` measured in Vivado, 1,980 LUTs with every field (the FP and CSR ones too), +8.048 ns (`Plan/OOC.md` 16.4)** |
| ROB 24 | 0.7k to 1.2k | Payload in LUTRAM (two banks), status in flip-flops, commit 2 a cycle, flush. **2026-10-25: `OOO_ROB` written; Vivado first gave 5,173 LUTs with the payload in flip-flops (two write statements per bank), fixed to one write per bank: 1,073 LUTs (160 LUTRAM), +11.060 ns (`Plan/OOC.md` 12.7)** |
| Issue-queue payload | 0.4k to 0.7k | LUTRAM, 2 writes / 3 reads (two banks + LVT). **2026-10-26: `OOO_IQPL` (16 × 96 bits) measured in Vivado, 711 LUTs (384 LUT RAM), +12.237 ns (`Plan/OOC.md` 17.6)** |
| LSU: address calculation, alignment, LQ 12, SQ 12 with forwarding, D$ adapter, hit speculation and replay | 2.5k to 3.5k | mmRISC-2's CORE_LSU is 946 (alignment); the SQ's address compares and data select; the adapter. **2026-10-25: `OOO_LSU` without the adapter measured in Vivado, 2,969 LUTs, +6.265 ns (`Plan/OOC.md` 11.8); 2026-10-26: the adapter `OOO_DCAD` measured with the LSU and the D$ (`OOC_LSUDC`), 227 LUTs (70 LUT RAM); the three together close at +1.254 ns (`Plan/OOC.md` 17.6)** |
| Dispatch, branch resolution, redirects, commit and exceptions, the ports to CSR / MDU / FPU / MMU | 1.5k to 2.5k | mmRISC-2's pipeline itself is 2,511. **2026-10-27: first part `OOO_CTRL` (branch masks, go at renaming and dispatch, the checkpoint table, recovery and redirect) measured in Vivado, 340 LUTs, +13.564 ns; the issue queue's masks +178 (1,775) (`Plan/OOC.md` 18.6). Second part (non-speculative µops, commit fan-out, FTQ pops, the back end flushed a cycle late) written, Yosys +4 / +153 (issue queue) / +47 (ROB) (19)** |
| **Not yet written** | **9.3k to 14.5k** | Estimates |
| **The out-of-order engine** | **23.3k to 28.5k** | |

### 4.4 The gap

| | Low | Middle | High |
|---|---|---|---|
| Needed | 23.3k | 25.9k | 28.5k |
| Room (with group A) | 17.9k | 17.1k | 16.4k |
| **Over** | **5.4k** | **8.8k** | **12.1k** |
| Needed, 2026-10-25 (LSU measured 2,969 + adapter 0.3k to 0.6k; committed-state RAT 0.3k, 3.4) | 24.4k | 26.6k | 28.9k |
| **Over, 2026-10-25** | **6.5k** | **9.5k** | **12.5k** |
| Needed, 2026-10-25 later (ROB measured 1,073; renaming with its committed state measured 2,624, 8 checkpoints) | 25.1k | 27.1k | 29.1k |
| **Over, 2026-10-25 later** | **7.2k** | **9.9k** | **12.7k** |
| Needed, 2026-10-25 evening (the front end measured: fetch buffer 940, FTQ 148, OOC_FRONT 3,076 less the uBTB already counted, + FTQ widened 0.15k to 0.25k, + I$ to 16 bytes 0.05k to 0.2k, in place of the fetch, TAGE-S, BTB and RAS rows) | 25.4k | 26.6k | 27.8k |
| **Over, 2026-10-25 evening** | **7.5k** | **9.5k** | **11.4k** |
| Needed, 2026-10-25 night (the issue queue with selective replay measured: 4,974 LUTs at 16 entries, about 3.9k at 12, +1.4k) | 26.8k | 28.0k | 29.2k |
| **Over, 2026-10-25 night** | **8.9k** | **10.9k** | **12.8k** |
| Needed, 2026-10-25 late (decode measured: 1,980 LUTs with every field, in place of 1.0k to 1.6k) | 27.8k | 28.7k | 29.6k |
| **Over, 2026-10-25 late** | **9.9k** | **11.6k** | **13.2k** |
| Needed, 2026-10-26 (the issue-queue payload measured 711 and the D$ adapter 227, in place of 0.4k to 0.7k and 0.3k to 0.6k) | 28.0k | 28.6k | 29.2k |
| **Over, 2026-10-26** | **10.1k** | **11.5k** | **12.8k** |
| Needed, 2026-10-26 later (G0b tier 1 in the RTL and D-12 measured, 6.6: issue queue 1,621 in place of about 3.9k, ROB 1,232, LSU 2,981, renaming 2,464, decode 1,808, payload 585) | 25.4k | 26.0k | 26.6k |
| **Over, 2026-10-26 later** | **7.5k** | **8.9k** | **10.2k** |
| Needed, 2026-10-26 night (D-14 measured, 6.8: two ALU ports 3,852 in place of about 5.9k, fusion 208, decode 1,791) | 23.3k | 23.9k | 24.5k |
| **Over, 2026-10-26 night** | **5.4k** | **6.8k** | **8.1k** |
| Needed, 2026-10-26 late night (L4 to L6 measured, 6.10: LSU 2,290, front end 2,588, fetch buffer 924, adapter 199) | 22.1k | 22.7k | 23.3k |
| **Over, 2026-10-26 late night** | **4.2k** | **5.6k** | **6.9k** |
| Needed, 2026-10-27 (L7 measured, 6.13: ALU1's port 684 in place of 1,926; fusion 215, issue queue 1,597, decode 1,823) | 20.9k | 21.5k | 22.1k |
| **Over, 2026-10-27** | **3.0k** | **4.4k** | **5.7k** |
| Needed, 2026-10-27 later (the issue queue's branch masks measured, +178, `Plan/OOC.md` 18.6; the control's first part, 340, inside the control's estimate) | 21.1k | 21.7k | 22.3k |
| **Over, 2026-10-27 later** | **3.2k** | **4.6k** | **5.9k** |
| Needed, 2026-10-27 night (the control's second part measured, `Plan/OOC.md` 19.4: issue queue 1,885 with the non-speculative hold, ROB 1,235; the control's 355 inside its estimate; 2026-10-28 with `ns_ok` registered: issue queue 1,866, control 350, the same at 0.1k) | 21.2k | 21.8k | 22.4k |
| **Over, 2026-10-27 night** | **3.3k** | **4.7k** | **6.0k** |
| Needed, 2026-10-28 (the control's third part measured, `Plan/OOC.md` 20.4: renaming 2,702 with 6 wakeup buses clearing the busy bits, +238; the LSU with the masks 1,942, −348; issue queue 1,874, +8; the DS register's 69 inside the control's estimate) | 21.1k | 21.7k | 22.3k |
| **Over, 2026-10-28** | **3.2k** | **4.6k** | **5.9k** |
| Needed, 2026-10-28 late (`Plan/OOC.md` 24.4: CORE_CSR and CORE_MDU brought in; they stay at mmRISC-2's in-chip sizes, with L1 at its estimate until the run with 4 HPM counters; D-16's pipelined multiplier `OOO_PMUL` 164 and its write-back input about 64, 10 DSP blocks; issue queue +20) | 21.4k | 22.0k | 22.6k |
| **Over, 2026-10-28 late** | **3.5k** | **4.9k** | **6.2k** |
| Needed, 2026-10-29 (the front end put together, `Plan/OOC.md` 26.6: OOC_FE 6,162 with decode, in place of OOC_FRONT 2,588, fetch buffer 940, FTQ 148, decode 1,808 and the FTQ widened 0.15k to 0.25k: +0.4k to +0.5k, the FTQ's four reads and the glue) | 21.9k | 22.5k | 23.0k |
| **Over, 2026-10-29** | **4.0k** | **5.4k** | **6.6k** |
| Needed, 2026-10-29 later (`Plan/OOC.md` 26.10: OOC_FE 6,171 with D1a / D1b and the FTQ of 16 (D-18), +9) | 21.9k | 22.5k | 23.0k |
| **Over, 2026-10-29 later** | **4.0k** | **5.4k** | **6.6k** |
| Needed, 2026-10-29 night (`Plan/OOC.md` 26.13: OOC_FE 6,231 with the rare classes from the fetch buffer's window, +60) | 22.0k | 22.6k | 23.1k |
| **Over, 2026-10-29 night** | **4.1k** | **5.5k** | **6.7k** |
| Needed, 2026-10-30 (`Plan/OOC.md` 26.16: OOC_FE 6,184 with the TAGE update and the uBTB's training registered, −47) | 21.9k | 22.5k | 23.0k |
| **Over, 2026-10-30** | **4.0k** | **5.4k** | **6.6k** |
| Needed, 2026-10-31 (`Plan/OOC.md` 26.17: OOC_FE 6,254 with the pc array and the second target-array read, +70) | 22.0k | 22.6k | 23.1k |
| **Over, 2026-10-31** | **4.1k** | **5.5k** | **6.7k** |
| Needed, 2026-11-01 (`Plan/OOC.md` 26.18: the blocks changed for CoreMark: OOC_FE 6,622 with D-17, +368; issue queue 1,951, +57; the CSR unit 2,695, +158; LSU +2) | 22.6k | 23.2k | 23.7k |
| **Over, 2026-11-01** | **4.7k** | **6.1k** | **7.3k** |
| Needed, 2026-11-01 later (`Plan/OOC.md` 26.20: the CSR unit 2,496 without the mcountinhibit hold, −199; issue queue 1,997 with the load's wait a register, +46) | 22.4k | 23.0k | 23.5k |
| **Over, 2026-11-01 later** | **4.5k** | **5.9k** | **7.1k** |
| Measured, 2026-11-01 night (`Plan/OOC.md` 27.2: the whole core out of context, B7, timing not yet met: the engine 26,178 in OOO_CPU, the sum of its blocks about 21.5k; the core's own logic, D2, the DS payload, the ports' RR / EX and branch resolution, was in no block run) | 26.2k | 26.2k | 26.2k |
| **Over, 2026-11-01 night** | **8.3k** | **9.1k** | **9.8k** |
| Measured, 2026-11-01 late night (`Plan/OOC.md` 27.5: B7's second run with B5a and the registered resolution, timing not met: the engine 28,152, of which ALU + branch fusion about 0.5k) | 28.2k | 28.2k | 28.2k |
| **Over, 2026-11-01 late night** | **10.3k** | **11.1k** | **11.8k** |
| Measured, 2026-11-02 (`Plan/OOC.md` 27.7: B7's third run, fusion off; the fused compare still in EX through the payload's LUT RAM; timing not met: the engine 27,485) | 27.5k | 27.5k | 27.5k |
| **Over, 2026-11-02** | **9.6k** | **10.4k** | **11.1k** |
| Measured, 2026-11-02 later (`Plan/OOC.md` 27.9: B7's fourth run, **50 MHz met**, WNS +0.159 ns: the engine 27,042) | 27.0k | 27.0k | 27.0k |
| **Over, 2026-11-02 later** | **9.1k** | **9.9k** | **10.6k** |

The whole design would be about 61k LUTs in the middle (96 % of the device). The uncertainty of the blocks not yet
written (±2.6k) is as large as most levers, so it is measured first (section 8). With the front end measured, what is
left unwritten is decode, the issue-queue payload, the D$ adapter and the control (about ±1.4k). 2026-10-26: only the
control is left (1.5k to 2.5k, ±0.5k).

Block RAM and DSP are not the limit: 26.5 tiles are free, TAGE-S and the BTB need about 4 to 6, so the L2 stays at
256 KB (D-2); 32 of 240 DSPs are used.

---

### 4.5 The budget on the XC7A200T (2026-11-02)

The ceiling at 100 MHz is taken as 75 % of 134,600 LUTs, **101k**. With everything else at mmRISC-2's full size (39.6k,
`Doc/STRATEGY.md` 3), **the engine has 61k**. The engine as measured, and an estimate of the proposal:

| Part | Today, in `OOO_CPU` (`Plan/OOC.md` 27.9) | Proposal, estimated | Basis |
|---|---|---|---|
| Front end with decode | 7.8k | 15k | 32 B, 6 decoded, the queue, TAGE M, uBTB 16, more stages |
| Renaming, control, DS register | 2.4k | 7.5k | 4 µops in 2 stages, 12 checkpoints |
| Schedulers and payload | 2.0k | 6.5k | 4 small queues; a unified 16 measured 3.1k to 5.0k (`Plan/OOC.md`) |
| ROB | 3.7k | 8k | 48 entries, 4 a cycle |
| Register file | 2.2k | 4.6k | 80 registers; measured alone: 3 / 8 3,223, 5 / 8 4,268 |
| ALU ports with RR, EX, bypass, resolution | 4.8k | 10k | 3 full ports, more stages; one full ALU measured 1.9k |
| LSU with its stages | 3.4k | 6k | 16 / 16, split stores, M1 and M2 |
| Multiplier, MDU wrapper, system unit, adapter | 0.7k | 1k | |
| **Total** | **27.0k** (measured) | **about 59k** (52k to 66k) | Rough: nothing of it is measured yet |

Timing pressure raises the LUTs against these (duplication, replication). Measured at each step of `Doc/STRATEGY.md` 5.
Block RAM: mmRISC-2 used 108.5 of 135 tiles on the Arty; 365 are here. DSP: 26 of 740 so far.

---

## 5. D3: the FPU

- The author's decision (2026-10-24): start with the pipelined FPU (mmRISC-2's FPU_PIPE, 8,815 LUTs in the SoC),
  reconsidered depending on the logic size.
- **What the reconsideration found**: mmRISC-2 measured both FPUs alone (`CPU_FPU/README.md` section 4, 2026-10-09):
  the multi-cycle `CORE_FPU` 9,757 LUTs, the pipelined `FPU_PIPE` 9,060. The multi-cycle one produced every partial
  product in one cycle as well, and its state machine's multiplexers disappeared when it was pipelined. **Going back
  to the multi-cycle FPU frees nothing; it costs 0.7k.** The "several k" of the earlier recommendation assumed a narrow
  iterative FPU that does not exist.
- What remains (group C of `REDUCE.md`), measured before deciding:

| # | Option | LUT | Content |
|---|---|---|---|
| C1 | The FPU's breakdown | — | OOC synthesis of FPU_PIPE split into multiply, add, alignment, normalization, rounding (963 measured), conversion, divide / square root. **The author's Vivado run, now** |
| C2 | One multiplier for the MDU and the FPU | 0.5k to 1k (and 16 DSPs); **measured by C1: about 0.3k** (the multiply is mostly DSPs) | MUL / DIV and the FPU on the same issue port; multiply throughput drops (30 multiplies per 1000 instructions in CoreMark) |
| C3 | FMA / add / multiply pipelined; conversions, compares, sign operations, classification in a small iterative unit | 1k to 2k; **measured by C1: about 0.7k to 0.9k** (P2 862 and the conversion's second half 340 replaced) | Depends on C1; slower rare floating-point operations, no effect on CoreMark |
| C4 | A new narrow iterative FPU | several k | A new design and new verification; floating-point performance drops a lot. Not recommended |

- **Recommendation**: keep FPU_PIPE as the base (it is verified and Linux runs on it); do C1 now; take C2 and C3 at
  G0b if the gap is still there.

---

## 6. Closing the gap

### 6.1 Already in the G0 configuration (in the 14.0k)

| Change | LUT | `-O2` | Most optimization |
|---|---|---|---|
| Issue queue 16 → 12 | about −0.7k | −0.0 % | −0.2 % |
| ROB 32 → 24 | about −0.1k to −0.2k | −0.0 % | −0.2 % |
| Checkpoints 8 → 6 | about −0.25k | −0.3 % | −0.5 % |
| No third source in `OOO_ALU2` and its bypass | about −0.4k | 0 | 0 |

### 6.2 Levers, in the recommended order

| # | Lever | LUT | `-O2` | Most optimization | What is lost |
|---|---|---|---|---|---|
| L1 | HPM counters 4 → 2 (`REDUCE.md` B1) | −0.65k | 0 | 0 | `perf` counts 2 events at once |
| ~~L2~~ | ~~No Zbc (B2)~~ | — | | | **Not taken (author, 2026-10-24): the instruction set is kept** |
| L3 | FPU C2 + C3 (after C1) | −1.0k to −1.3k (C1 measured 2026-10-25: C2 about 0.3k, C3 about 0.7k to 0.9k; `Plan/OOC.md` 11.6) | 0 | 0 | Rare floating-point operations slower |
| L4 | LQ / SQ 12 → 8 | −0.4k to −0.6k | −0.7 % | −0.5 % | |
| L5 | uBTB 16 → 8 | about −0.4k | −0.6 % | −0.1 % | |
| L6 | Fetch buffer 16 → 8 | about −0.3k | −0.3 % | −0.1 % | |
| L7 | Asymmetric ALUs (`REDUCE.md` E3: ALU1 with a simple first stage) | −0.7k to −1.0k | to be modelled | | The model needs the operation class per instruction first |
| L8 | Unneeded LiteX peripherals (D1) | −0.2k to −0.5k | 0 | 0 | |
| | **L1, L3 to L8** | **−3.6k to −4.8k** | about −1.8 % | about −0.7 % | (L7 not included in the performance; L3 from C1) |
| L9 | Fusion level 2 (no ALU + ALU; ALU + branch and 4-wide decode stay) | about −1.2k | −3.4 % | −0.7 % | The second ALU stages go |
| L10 | Ceiling 52k → 54k | +2k of room | 0 | 0 | Timing and slice congestion; needs an early whole-chip trial |
| L11 | No fusion (2-wide decode) | −2.5k to −3k | −7.8 % | −4.3 % | Pessimistic most optimization 5.97, below 6.0 |
| L12 | No Ethernet | to be measured | 0 | 0 | Against the author's decision D5 |
| (buy back) | 2 writes per pair (W5) | +3.4k | +4.6 % | +8.8 % | Only if room is left |

- Per 1k LUTs, fusion (L11) is worth about 3 % with `-O2`, more than most of the small levers; that is why it comes
  last.
- **Middle of the estimate (8.8k over)**: L1 and L3 to L8 (about 4.2k) + L9 (1.2k) leave about 3.4k, which needs
  L10 and more. **Low end (5.4k)**: L1 and L3 to L8 with L9 nearly close it. **High end (12.1k)**: even L1 to L11 fall short, and the FPU or
  Ethernet has to be reconsidered.

### 6.3 G0b: the levers against the measured gap (2026-10-26, decided as recommended)

The gap is **10.1k / 11.5k / 12.8k** (4.4) with every block but the control measured (1.5k to 2.5k left). The levers
of 6.2 no longer close the middle (L1, L3 to L8 about 4.2k, L9 1.2k, L10 2k), so the measured blocks were searched for
new ones, and every lever with an effect on performance was run in the model (`Plan/model/g0b.sh` →
`results/g0b.txt`; the base is the design as written, G0 with the entries kept until c + 3: **6.550 / 6.786**).

**Found while measuring**:
1. Renaming was measured with **8 checkpoints** (`OOC_RENAME`); G0 has 6. About −0.25k, already in G0's performance.
2. **With the replay trap at commit, the issue queue can have 10 entries at no cost.** The entries kept for open loads
   are what needs 12: 12 → 10 costs −1.9 % with them, nothing without them (6.566 against 6.564). Together about
   −1.9k: the selective replay measured +1.4k at 12 entries (`Plan/OOC.md` 15.5), and two entries fewer of the plain
   queue about −0.5k.
3. **Decode** is 495 LUTs a slot with every field (`Plan/OOC.md` 16.4). The rare classes (FP, CSR, system, AMO / LR /
   SC) decoded in slot 0 only (a group ends before such an instruction in another slot): about −0.4k to −0.7k. None
   of them is in CoreMark's loop.
4. **The payload** is 7.4 LUTs a bit and port 2 needs about half of the fields: −0.1k to −0.2k narrowed per port.

| # | Lever | LUT | `-O2` | Most optimization | What is lost | Decision |
|---|---|---|---|---|---|---|
| | **Tier 1: nothing lost** | | | | | |
| G1 | Checkpoints 8 → 6, as in G0 | −0.25k | 0 | 0 | | G0 |
| L1 | HPM counters 4 → 2 | −0.65k | 0 | 0 | `perf` counts 2 events at once | Taken (D-8) |
| L3 | FPU C2 + C3 | −1.0k to −1.3k | 0 | 0 | Rare floating-point operations slower | D-9: at G0b if needed |
| L8 | Unneeded LiteX peripherals | −0.2k to −0.5k | 0 | 0 | | |
| G2 | Rare classes decoded in slot 0 only | −0.4k to −0.7k | about 0 (none in the loop; not modelled) | about 0 | FP- and CSR-heavy code decodes fewer a cycle | |
| G3 | Payload narrowed per port | −0.1k to −0.2k | 0 | 0 | | |
| | Tier 1 together | **−2.6k to −3.6k (3.1k)** | 0 | 0 | | |
| | **Tier 2: small losses** | | | | | |
| G4 | Replay trap at commit + issue queue 10 | −1.7k to −2.1k (1.9k) | +0.2 % | +0.2 % | Every load that misses refetches what follows it (not in the model: CoreMark has 26 cold misses; code that misses pays) | The author (it reverses 15.1 of `Plan/OOC.md`) |
| L4–L6 | LQ / SQ 8, uBTB 8, fetch buffer 8 | −1.2k | −1.7 % | −0.5 % | | D-10 |
| L7 | Asymmetric ALUs | −0.7k to −1.0k | to be modelled | | | |
| | **Tier 3: choices** | | | | | |
| L9 | Fusion level 2 (no ALU + ALU) | −1.2k | −3.1 % (on tier 2) | −0.8 % | | |
| L10 | Ceiling 52k → 54k | +2k of room | 0 | 0 | Timing and slice congestion | |
| B4 + B5 | No PMP, no HPM counters (beyond A2 and L1) | −1.5k | 0 | 0 | M-mode protection; Linux `perf` | |
| L11 | No fusion, in place of L9 | −2.7k | −7.0 % (on tier 2) | −4.2 % | | |
| L12 | No Ethernet | to be measured | 0 | 0 | Against D5 | |

- **Measured and not recommended**: checkpoints 6 → 4 (−0.25k for −3.2 %), issue queue 8 (−2.2 % even with the
  trap), ROB 24 → 20 (−0.15k for −0.4 %).
- **Tiers 1 and 2 together: about 7.0k** (with L7). That leaves about **4.5k in the middle** (3.0k low, 5.8k high).

Two ways to close the rest (the levers at their middle values):

| End state | Adds | Levers in all | Margin (low / middle / high) | CoreMark/MHz `-O2` / most opt. (pessimistic) |
|---|---|---|---|---|
| **A: fusion level 2** | L9 + L10 + B4 + B5 | 11.75k | +1.65k / **+0.25k** / −1.05k | **6.25 / 6.70** (5.50 / 5.93) |
| B: no fusion | L11 + L10 | 11.75k | +1.65k / +0.25k / −1.05k | 5.99 / 6.47 (5.36 / 5.83) |

- Without L10, both are about 2k short in the middle. The high end is not closed by either.
- The `-O2` goal (5.0) is met with margin by both, even pessimistic. The "above 6.0" goal holds in the nominal pipeline
  and is missed in the pessimistic one (it already was with L4 to L6 alone, 5.97).

**Recommendation**:
1. **Take tier 1 now** (3.1k): G1 is the G0 number, L1 was decided, L3 was planned for G0b, the rest loses nothing.
2. **Take G4** (1.9k at +0.2 %): the author chose selective replay (`Plan/OOC.md` 15.1) when it was estimated at
   +0.7k to 1.2k; it measured +1.4k, and the issue queue it needs is 2 entries larger. The cost moves to code that
   misses in the D$ (Linux), which the model cannot show; the selective replay RTL stays in the repository if it is
   wanted back.
3. **Take L4 to L6** (1.2k, −1.7 %), as D-10 ordered.
4. **Model L7** (the operation class per instruction, C1 of the work plan) and take it if it costs about 1 % or less.
5. **End state A**: L9 now (it shapes the ALU ports the core is built with); **L10 and B4 / B5 as the reserve
   (3.5k), decided at G1** with the whole core in Vivado. The control (±0.5k) and the whole-chip result (packing,
   optimization across modules) move the total by more than the margin. A rather than B: the same LUTs for 4 %
   more CoreMark; B keeps PMP and `perf`.

The decisions are D-11 to D-14 (section 9).

### 6.4 Tier 1 applied (2026-10-26)

| # | Where | What was done | Yosys (a hint only) | State |
|---|---|---|---|---|
| G1 | `OOO_RENAME` | `NCKPT` 8 → 6. The checkpoints are given out in a ring of 6 (an add modulo NCKPT; 6 is not a power of two). The control must keep at most 6 transfers unresolved | `OOC_RENAME` 3,769 → 3,456 LUTs | `tb_rename` PASS on 4 seeds, with the ring full about 32,000 times each |
| G2 | `OOO_DEC` | The rare classes (illegal, FP, CSR and system, SFENCE.VMA, AMO / LR / SC, cbo.zero) are decoded in slot 0 only: their fields are 0 in slots 1 to 3, and a new output `cut` ends the group before one in slot 1 to 3 (it comes to slot 0 next cycle). `CORE_DEC` is kept as it is. **Since 2026-10-29 (`Plan/OOC.md` 26)**: `cut` comes from `OOO_RARE` (the first parcel's opcode, a few gates), as the fetch buffer's count taken needs it; illegal is no longer a cut class, it is reported in every slot | `OOC_DEC` 2,246 → 2,078 LUTs (the estimate was −0.4k to −0.7k: the logic that recognizes them stays) | `tb_dec` PASS; each RVC encoding is now also tried in slot 0. CoreMark has 2 such instructions in 3 million (the timer reads) |
| G3 | `OOO_IQPL` | Port 2 reads the low `W2` = 48 bits of a record (the LSU's fields go there when the record is laid out) | `OOC_IQPL` 1,202 → 1,008 LUTs; the LUT RAM stays 384 (a RAM32M has 3 read ports in any case: only the bank choice goes) | `tb_iqpl` PASS on 4 seeds |
| L1 | `CORE_CSR` | **Applied 2026-10-28** (`Plan/OOC.md` 23): `RTL/CPU/CORE/CORE_CSR` brought in, `HPM_COUNTERS` = 2 in `OOO_CSRU` | | Out of context −233 LUTs / −148 FFs (`Plan/OOC.md` 24.5); the budget keeps mmRISC-2's in-chip −0.65k, like its base |
| L3 | FPU | A design task (C2 shared multiplier, C3 a small iterative unit): in Phase 2, with the FPU | | Counted at its estimate |
| L8 | LiteX | At the LiteX build | | Counted at its estimate |

- **For the assembly**: the fetch buffer and fusion take `valid & ~cut` from decode; dispatch stalls at 6 unresolved
  transfers; the payload's record keeps the LSU's fields in its low 48 bits.
- Bug injection: 5 added (183 + 5 = 188), and 5 retargeted after the decode change; all 188 detected.
- `OOC_DEC` now also registers `cut` (568 output bits).
- **Vivado asked**: `synth_ooo.bat OOC_RENAME`, `OOC_DEC`, `OOC_IQPL`.

### 6.5 D-12 applied: replay after commit, issue queue 10 (2026-10-26)

| Block | What was done | Yosys (a hint only) | Test |
|---|---|---|---|
| `OOO_IQ` | Back to the queue before the selective replay (git f4af1b8: entries freed at issue, no masks, no kept entries, no `ld_cancel` / `iss_ldm` / `ld_kill`), with `disp_entry` kept, **N = 10** | 6,172 → 2,513 LUTs (Vivado before: 3,143 at 16 without the replay, 4,977 with it) | `tb_iq` (its version before the replay, with a seed, `disp_ready` and the entry checks) PASS on 4 seeds |
| `OOO_LSU` | `lcan` per LQ entry: set by `ld_cancel`, cleared at allocation; the load's completion carries it (`cmp_ld_rp`) | 4,779 → 4,662 (noise) | `tb_lsu`, `tb_dcad`: a load that raised `ld_cancel`, and only such a load, completes marked |
| `OOO_ROB` | A replay bit per entry (`cmp_rp`) and the µop's length in the payload (`disp_len`, 3 bits). A marked µop commits, nothing younger with it, and the ROB empties: `replay` with `replay_pc` = its pc + its length. Order: trap, replay, restore | 1,544 → 1,621 | `tb_rob`: marked load completions, the replay and its pc checked; about 5,700 replays a run, PASS on 4 seeds |
| `OOO_IQPL` | 10 entries (the cost is the same up to 32) | | `tb_iqpl` PASS |

- **For the assembly**: `replay` is a `flush_all` for the rest of the core (renaming to the committed state, the LSU,
  the issue queue) with fetch from `replay_pc`; dispatch in that cycle does not go in (as for a trap). Renaming's
  busy bits keep following the wakeup buses. A load that runs only at the head (MMIO, 3.9) must not wake its dependents
  on a guess (it issues as one answered from outside), so it never raises `ld_cancel` for them.
- The selective replay's RTL and its test stay in git (5935e45, 7d93d41) if it is wanted back.
- Bug injection: the 21 mutations of the selective replay (M132 to M152) went with it, 8 were added (M195 to M202),
  4 retargeted: 175 in all, all detected.
- **Vivado asked** (with 6.4's three): `synth_ooo.bat OOO_IQ`, `OOC_ROB`, `OOC_LSU` (and `OOC_IQPL` again, now 10
  entries).

### 6.6 The Vivado results of tier 1 and D-12 (2026-10-26)

| Run | Before | **Now** | Change | Register-to-register slack | Estimate of the lever |
|---|---|---|---|---|---|
| OOO_IQ (10 entries, no selective replay) | 4,977 (16, replay); about 3.9k counted at 12 | **1,621** | **−2,279** against what was counted | +7.843 ns (was +2.857) | G4: −1.9k with the ROB and LSU parts |
| OOC_ROB (replay after commit) | 1,073 | **1,232** (176 LUT RAM) | +159 | +11.233 ns | (in G4) |
| OOC_LSU (the replay mark) | 2,969 | **2,981** | +12 | +5.698 ns | (in G4) |
| OOC_RENAME (6 checkpoints) | 2,624 | **2,464** | −160 | +8.179 ns | G1: −0.25k |
| OOC_DEC (rare classes in slot 0) | 1,980 | **1,808** | −172 | +7.803 ns | G2: −0.4k to −0.7k |
| OOC_IQPL (10 entries, port 2 at 48 bits) | 711 | **585** (320 LUT RAM) | −126 | +12.620 ns | G3: −0.1k to −0.2k |
| **Together** | | | **−2,566** | | **−2.85k** (G1 to G4 at their middle values) |

- **All close at 50 MHz**; the issue queue gained 5 ns of slack.
- **G4 (replay after commit + 10 entries) did better than estimated**: −2.11k with the ROB and LSU parts, against −1.9k.
- **G2 did worse**: −172 against −0.4k to −0.7k, as Yosys said; the logic that recognizes the rare classes stays in
  slots 1 to 3 while `CORE_DEC` is used whole. A light integer-only decoder for slots 1 to 3 (option 1b of the
  decision list) is the way to the rest, about −0.3k to −0.5k more, with new verification.
- **The budget** (4.4): the gap goes to **7.5k / 8.9k / 10.2k**.
- **Against the plan of 6.3**: the measured part of tier 1 and G4 gave 2.57k for 2.85k planned (−0.28k). The levers
  still to come (L1, L3, L8 of tier 1 at 2.15k; L4 to L6 1.2k; L7 0.85k; L9 1.2k; the reserve L10 + B4 / B5 3.5k)
  add up to 8.9k: **the middle margin is now about 0** (−0.03k), +1.4k at the low end, −1.3k at the high end.

### 6.7 D-14 applied: fusion level 2 (2026-10-26)

| Block | What was done | Yosys (a hint only) | Test |
|---|---|---|---|
| `OOO_FUSE` | `LEVEL` 2: the ALU + ALU rule and the `alu2ok` input are gone | `OOC_FUSE` 285 → 269 | `tb_fuse` random PASS; on the CoreMark stream (`FUSE_TRACE`, `mkfuse.py` now at level 2) the RTL forms the model's pairs exactly (156,004 = 156,004) |
| `OOO_ALU2` | One full ALU and the branch comparison. The narrowed second ALU went with ALU + ALU, and **the third source `s3` too**: a fused branch compares the ALU result with s1, s2 or zero (`br_o_sel`), since a pair reads at most 2 registers (SRC2). G0 counted "no third source" (6.1, about −0.4k) but the RTL still had it | `OOC_ALU2` 4,617 → 3,235 (the harness now bypasses 2 sources) | `tb_alu2` PASS (the fused branch with each choice of the other operand, and equal operands on a port the ALU does not read) |
| `OOO_DEC` | `alu2ok` removed | 2,078 → 2,112 (noise) | `tb_dec` PASS |
| `OOO_ALU` | `FULL = 0` (the narrowed form) no longer used; the parameter is kept | | |

- **For the assembly**: decode / fusion give a fused branch `br_o_sel` (which of the µop's two source ports holds the
  branch's other register, or zero for x0); the payload loses the second operation's fields.
- Bug injection: M3, M6, M29, M157, M158 (the second stage, ALU + ALU, `alu2ok`) went with them, M203 to M205 were
  added: 173 in all, all detected.
- **Vivado asked**: `synth_ooo.bat OOC_ALU2`, `OOC_FUSE`, `OOC_DEC`. The budget counts the two ALU ports at about 5.9k
  (6.1); L9 was −1.2k.

### 6.8 The Vivado results of D-14 (2026-10-26)

| Run | Before | **Now** | Change | Register-to-register slack |
|---|---|---|---|---|
| OOC_ALU2 (one port: one ALU, the branch comparison, 2 bypassed sources) | 3,133 | **1,926** (`OOO_ALU` 801 of it) | −1,207 a port | +1.753 ns (was +0.512), 46 levels (33 CARRY4) |
| Two ALU ports | about 5.9k counted (6,266 less the third source of 6.1) | **3,852** | **−2,048** against what was counted | |
| OOC_FUSE (level 2) | 215 | **208** | −7 | +10.591 ns |
| OOC_DEC (no `alu2ok`) | 1,808 | **1,791** | −17 | +8.034 ns |
| **Together** | | | **−2,072** | |

- **All close at 50 MHz**, the ALU port with 1.2 ns more slack than before (its worst path: the bypass → the ALU's
  adder → the fused branch's comparison → `take_branch`, two carry chains in a row).
- **L9 gave −2.07k, against −1.2k planned**: the second ALU and its bypass, and the third source, which G0 had already
  subtracted (−0.4k) but the RTL still had.
- **The budget** (4.4): the gap goes to **5.4k / 6.8k / 8.1k**.
- **L7 (asymmetric ALUs) is worth less now**: its −0.7k to −1.0k was estimated against ports of two chained ALUs. With
  one ALU of 801 LUTs a port, an ALU1 with only add / sub, logic, compares and branches saves about −0.3k to −0.5k
  (to be modelled before it is taken).
- **Against the plan**: still to come L1, L3, L8 (2.15k), L4 to L6 (1.2k), L7 (about 0.4k) and the reserve L10 + B4 /
  B5 (3.5k): 7.25k. **Middle margin about +0.4k** (+1.8k low, −0.9k high). Without the reserve, the middle is about
  3.1k short.

### 6.9 L4 to L6 applied: LQ / SQ 8, uBTB 8, fetch buffer 2 blocks (2026-10-26)

| Lever | Where | Yosys (a hint only) | Test |
|---|---|---|---|
| L4 | `OOO_LSU` `NLQ` / `NSQ` 12 → 8, `OOO_DCAD` `NLQ` 8; the LSU harnesses rewritten for 3-bit entries and 4-bit tails | `OOC_LSU` 4,662 → 3,055; `OOC_LSUDC` 13,843 → 12,455 | `tb_lsu`, `tb_dcad` (widths derived from the sizes) PASS on 4 seeds |
| L5 | `OOO_UBTB` `NE` 16 → 8 (and in `OOO_FETCH`) | `OOO_UBTB` 2,207 → 1,037; `OOC_FRONT` 5,797 → 5,148 | `tb_ubtb`, `tb_fetch` PASS |
| L6 | `OOO_FBUF` `NB` 4 → 2 | `OOC_FBUF` **1,381 → 1,829**, LUT RAM 176 → 0 | `tb_fbuf` PASS on 4 seeds |

- **L6 may save nothing.** The blocks were in LUTRAM, whose cost does not depend on the depth below 32, so 2 blocks
  save no RAM; and a 2-deep memory is built of flip-flops and selects instead (Yosys). The −0.3k estimate counted the
  model's buffer in instructions, not this structure. If Vivado confirms it, L6 goes back to 4 blocks (it costs −0.3 %
  for nothing).
- The model's "L4 to L6" row is −1.7 % / −0.5 % (`results/g0b.txt`).
- Bug injection: 171 of 173 detected. M77 and M86 (the start of the block after B when two blocks are popped) are
  equivalent with 2 blocks: there is never a third block. They are detected with 4 blocks; the RTL stays general,
  since L6 may go back to 4.
- **Vivado asked**: `synth_ooo.bat OOC_LSU`, `OOO_UBTB`, `OOC_FBUF`, `OOC_FRONT` (and `OOC_LSUDC` for the timing with
  the D$).

### 6.10 The Vivado results of L4 to L6 (2026-10-26)

| Run | Before | **Now** | Change | Register-to-register slack | Estimate |
|---|---|---|---|---|---|
| OOC_LSU (LQ / SQ 8) | 2,981 | **2,290** | −691 | +6.866 ns | L4: −0.4k to −0.6k |
| OOO_UBTB alone (8 entries) | 910 | **492** | −418 | +7.078 ns | L5: about −0.4k |
| OOC_FRONT (the uBTB inside) | 3,076 | **2,588** | **−488** (what the budget sees: it counts the front end as OOC_FRONT) | +0.574 ns (was +0.959) | |
| OOC_FBUF (2 blocks) | 940 | **924** (192 LUT RAM, as before) | **−16** | +4.076 ns | L6: about −0.3k |
| OOC_LSUDC (LSU + adapter + D$) | 8,439 | 7,562 (adapter 199, was 227) | −877 | +1.552 ns | |
| **Together, as the budget counts** | | | **−1,223** (LSU, front end, fetch buffer, adapter) | | **−1.2k** |

- **All close at 50 MHz** (the front end with 0.57 ns, the uBTB's loop at 7.1 ns).
- **L4 and L5 did better than estimated; L6 did nothing.** Vivado kept the 2 blocks in LUTRAM (Yosys had not), whose
  cost is the same at any depth below 32: −16 LUTs for −0.5 % / −0.2 % in the model (fb 8 against 16 with the decided
  set: 6.250 / 6.698 against 6.279 / 6.710; pessimistic 5.504 / 5.928 against 5.548 / 5.971). **Recommended: L6 back
  to 4 blocks.** **Done (the author, 2026-10-26)**: `NB` is 4 again; that RTL is the one measured before (940 LUTs,
  13.7), the reports are those again, and M77 / M86 are detected again (173 of 173). The decided set in the model is
  now **6.28 / 6.71** (pessimistic 5.55 / 5.97).
- **The budget** (4.4): the gap goes to **4.2k / 5.6k / 6.9k** (with the fetch buffer back at 940: +16, no change in
  the rounding).
- **Against the plan**: still to come L1, L3, L8 (2.15k), L7 (about 0.4k) and the reserve L10 + B4 / B5 (3.5k):
  6.05k. Middle margin about +0.4k (+1.8k low, −0.9k high), as before: L4 to L6 gave what was planned.

### 6.11 L7 modelled: asymmetric ALUs (2026-10-27)

**The model** (`Plan/model/ooo.h`, option `alu_split`; `g0b.sh` → `results/g0b.txt`): the two ALU ports were pooled
(either took any ALU µop, MUL / DIV too). Now `alu_split` 1 keeps ALU0 and ALU1 apart with MUL / DIV and system on
ALU0 only, as the RTL is; 2 also puts the complex ALU operations on ALU0 only (L7: shifts, Zba, Zbb, Zbs, Zicond, by
the trace's `sub` field), a simple µop taking ALU1 first; 3 is the same with a simple µop taking ALU0 first. A fused
pair is complex when its ALU part is.

| Configuration | `-O2` | Most optimization | Pessimistic |
|---|---|---|---|
| The decided set (trap at commit, issue queue 10, L4, L5, fusion level 2) | 6.279 | 6.710 | 5.548 / 5.971 |
| The same, ALU0 / ALU1 apart (`alu_split` 1) | 6.279 | 6.710 | |
| **+ L7, a simple µop takes ALU1 first** (2) | **6.260 (−0.3 %)** | **6.695 (−0.2 %)** | 5.521 / 5.949 (−0.5 % / −0.4 %) |
| + L7, a simple µop takes ALU0 first (3) | 5.882 (−6.3 %) | 6.264 (−6.6 %) | |

- **The ALU ports apart cost nothing**: MUL / DIV on ALU0 only (as the RTL) gives the same numbers as the pooled model.
- **L7 costs −0.3 % / −0.2 % if a simple µop goes to ALU1 first**, and **−6 % if it goes to ALU0 first**: the complex
  operations are 30 % of the ALU instructions (16.5 % of all in g14 -O2: shifts 5.2 %, Zba 5.2 %, Zbb 3.0 %, Zbs 1.6 %,
  Zicond 1.5 %) and wait behind simple ones on ALU0. So with L7 the issue queue selects **port 1 first** (the oldest
  ready simple µop), then port 0 (the oldest ready of the rest); today it is port 0 first. The depth of the select
  stays the same (one after the other).
- **The size**: the ALU of a port is 801 LUTs in Vivado (6.8). An ALU with only add / sub (with their word forms),
  logic and compares is 165 LUTs in Yosys against 2,174 for the full one (the ratio Vivado / Yosys of the full one is
  0.37): **about −0.5k to −0.65k** for ALU1, if Vivado agrees. More than the −0.3k to −0.5k of 6.8.
- **In the RTL** it would be: decode marks the complex ALU operations "ALU0 only" (port 1, as MUL / DIV already are;
  a fused pair with a complex ALU part too); the issue queue's select order turned round; `OOO_ALU2` of ALU1 with an
  `OOO_ALU` limited to add / sub, logic, compares (the parameter `FULL` is free since D-14).
- **By D-13** (L7 if it costs about 1 % or less) it is to be taken.

### 6.12 L7 applied: asymmetric ALUs (2026-10-27)

| Block | What was done | Yosys (a hint only) | Test |
|---|---|---|---|
| `OOO_ALU` | `FULL = 0` is now ALU1's set: add / sub (and their word forms), slt / sltu, xor / or / and; no shifter, counts, Zba change, Zbb, Zbs or Zicond | | `tb_alu1` (new: `OOO_ALU2` with `FULL = 0`, ALU1's operations) PASS |
| `OOO_ALU2` | Parameter `FULL` passed to its `OOO_ALU`: ALU1 is `OOO_ALU2 #(.FULL(0))` | `OOC_ALU2` 3,088; `OOC_ALU2 FULL=0` **1,263** (−1,825 a port) | `tb_alu2` PASS |
| `OOO_DEC` | Every ALU operation but add / sub (no `.uw`, no sh*add), slt / sltu, xor / or / and is "ALU0 only" (port 1, as MUL / DIV) | 2,139 (noise) | `tb_dec` PASS (the reference marks them too) |
| `OOO_FUSE` | Inputs `port`, outputs `u0_port` / `u1_port`: a pair is LSU if a half is, else ALU0 only if a half is, else any ALU | 279 | `tb_fuse` PASS (the ports checked; the CoreMark stream still gives the model's pairs exactly) |
| `OOO_IQ` | **Port 1 selects first** (the oldest ready any-ALU µop), then port 0 (the oldest ready ALU µop of the rest) | 2,571 (noise) | `tb_iq` PASS on 4 seeds (the reference turned round too; ALU0-only µops now of latency 1 or 2) |

- **Size**: Yosys gives −1.8k a port for ALU1; with the Vivado / Yosys ratio of the port (about 0.6) that would be about
  −1.1k, more than the −0.5k to −0.65k of 6.11 (which looked at the ALU alone, not the operand and bypass logic the
  limited operations no longer need). Vivado decides.
- **Performance**: −0.3 % / −0.2 % in the model (6.11): decided set with L7 6.260 / 6.695 (pessimistic 5.521 /
  5.949).
- **For the assembly**: the payload of a port-1 µop needs no shift / Zba / Zbb fields; ALU1's bypass and wakeup are
  unchanged (latency 1).
- Bug injection: 7 added (M206 to M212), 2 retargeted (M2, M14): 180 in all.
- **Vivado asked**: `synth_ooo.bat OOC_ALU2 20.0 1 FULL=0` (ALU1), and `OOC_ALU2`, `OOC_FUSE`, `OOO_IQ`, `OOC_DEC` again.

### 6.13 The Vivado results of L7 (2026-10-27)

| Run | Before | **Now** | Change | Register-to-register slack |
|---|---|---|---|---|
| OOC_ALU2 FULL=0 (ALU1: its `OOO_ALU` 226 of it) | 1,926 | **684** | **−1,242** | +5.735 ns (40 levels) |
| OOC_ALU2 (ALU0, unchanged) | 1,926 | 1,928 | +2 | +1.480 ns |
| OOC_FUSE (with the ports) | 208 | 215 | +7 | +9.565 ns |
| OOO_IQ (port 1 first) | 1,621 | 1,597 | −24 | +7.438 ns |
| OOC_DEC (ALU0-only marks) | 1,791 | 1,823 | +32 | +7.813 ns |
| **Together** | | | **−1,225** | |

- **All close at 50 MHz.** L7 gave −1.23k against about −0.4k planned (6.8) and −1.1k by the Yosys ratio (6.12): the
  limited ALU is 226 against 799, and the port's operand selection shrinks with it.
- **The budget** (4.4): the gap goes to **3.0k / 4.4k / 5.7k**.
- **Against the plan**: still to come L1, L3, L8 (2.15k) and the reserve L10 + B4 / B5 (3.5k): 5.65k. **Middle margin
  about +1.3k** (+2.7k low, about 0 high). Without the reserve the middle is about 2.2k short; with only one of its two
  parts, about 0.2k short (L10) or 0.7k short (B4 / B5).
- The run: cmd.exe split the unquoted `FULL=0` of the command given (my instruction), so Vivado got `-generic FULL`;
  it bound FULL to 0 (the log says so), and the result is ALU1's. `synth_ooo.tcl` now puts `NAME value` pairs back
  together; the run's output is in `output/OOC_ALU2_FULL0`.

---

## 7. Verification

| Item | Specification |
|---|---|
| Lock-step | Every commit compared with Spike (1.1.1-dev, installed): PC, register written and value, CSR effects, exceptions. A commit-trace port in the style of RVFI (simulation only) |
| Fused pairs | Reported as 2 instructions; when the first half's result is not written (one write per pair), only its PC is compared and the register is compared after the second half |
| Unit level | The Phase 0 unit tests and bug injection (`SIM/OOO_UNIT`, 39 mutations) carry over and grow with each block |
| Core level | **riscv-arch-test** (the author's instruction, 2026-10-25: the instruction tests from now on), random instruction streams, exception injection, bug injection into renaming and the LSQ. The riscv-tests of mmRISC-2 served only the self-test of the lock-step checker |
| Performance | CoreMark in simulation against the cycle model (G1: within ±5 %); Konata pipeline views |
| Spike's support | Sstc, Zicboz, Smcntrpmf, Sdtrig, PMP checked before Phase 2 |

---

## 8. G0 verdict and the next steps

**Proposed verdict: conditional pass.**

- Passed: the predicted performance (6.56 / 6.80, every lever row above the `-O2` goal), the micro-architecture
  (section 3), the loops that must close in one cycle (two ALU stages +0.51 ns, wakeup-select +5.07 ns, uBTB +5.10 ns,
  renaming +8.91 ns, all in Vivado).
- Open: the budget (5.4k to 12.1k over). **G0b**, a budget gate inside Phase 1, decides it once the blocks not yet
  written have Vivado numbers.

| Step | Work | Who |
|---|---|---|
| 1 | The lock-step framework (Spike at commit, commit-trace port) | Claude Code. **Done 2026-10-25: `SIM/LOCKSTEP`** (175 riscv-tests and CoreMark; all 3,520 injected mismatches caught) |
| 2 | RTL of the front end, decode, ROB, LSU (with their unit tests and bug injection), each out of context in Vivado | Claude Code, Vivado by the author |
| 2' | FPU breakdown (C1), in parallel | The author's Vivado |
| 2'' | The model gets the operation class per instruction, for L7 (asymmetric ALUs) | Claude Code |
| 3 | **G0b**: the budget table with measured blocks; the levers of section 6 applied in order | Claude Code proposes, the author decides. **Decided 2026-10-26 as recommended (6.3, D-11 to D-14)** |
| 4 | Integration of the core (M-mode, bare metal), riscv-arch-test, CoreMark against the model. **The plan: `Plan/CORE.md` (2026-10-29)**; B0, the test bench: `SIM/CORE`; B1, the front end alone: `OOO_FRONT` (2026-10-29); B2, the core with ALU µops only: `OOO_CORE` (2026-10-30); B3, loads and stores: `OOO_CORE` with port 2, `OOO_CPU` with the D$ (2026-10-31); B4, riscv-arch-test (185 tests) and the CSRs, traps, the MDU in lock-step (2026-10-31); CoreMark in lock-step, fusion off, 26 % behind the model (`Plan/CORE.md` 5.8), 10 % to 13 % with loads waiting for the older stores (5.9), 7.7 % to 9.4 % after D-17 and the multiply on port 1's write (5.11, 5.13), 6.5 % to 8.1 % with loads completing in M (5.14) | Claude Code |
| 5 | **G1**: CoreMark in simulation within ±5 % of the model; the core alone in Vivado for LUTs and 50 MHz | |

---

## 9. Decisions for the author

Decided by the author on 2026-10-24 (`Doc/PROMPT.md` entry 23): **Zbc stays, and as a principle the instruction set
is kept** (that of mmRISC-2 Rev.02); everything else as recommended. **G0b (D-11 to D-14) decided by the author on
2026-10-26 (`Doc/PROMPT.md` entry 54): as recommended; tier 1 applied first (6.4). D-15 decided by the author on
2026-10-28 (entry 74): as recommended. D-16 decided by the author on 2026-10-28 (entry 81): the
pipelined mul / mulw beside CORE_MDU (variant A of `Plan/OOC.md` 23.4).**

| # | Item | Recommendation | **Decision (2026-10-24)** |
|---|---|---|---|
| D-7 | The G0 verdict | Conditional pass; the budget decided at G0b (section 8) | As recommended: **G0 passed with the condition; Phase 1 starts** |
| D-8 | Linux-side reductions L1 and L2 (2 HPM counters, no Zbc) | Take them (no effect on CoreMark) | **L1 taken; L2 not taken** (Zbc stays) |
| D-9 | FPU (D3 reconsidered) | Keep FPU_PIPE; C1 now; C2 and C3 at G0b if needed. Not the multi-cycle FPU (it is larger) | As recommended (C2 / C3 keep the instruction set) |
| D-10 | The order of the levers when the gap remains | L3 → L4 to L6 → L7 → L9 → L10 → L11 / L12 (section 6.2) | As recommended; no lever may remove instructions |
| D-2 | L2 size | Keep 256 KB (block RAM is not the limit) | As recommended |
| D-11 | G0b tier 1 (G1, L1, L3, L8, G2, G3; 6.3) | Take all (about 3.1k, nothing lost) | **As recommended (2026-10-26)** |
| D-12 | Replay policy again: the trap at commit with an issue queue of 10 (G4) | Take it (about 1.9k, +0.2 % CoreMark; code that misses pays a refetch) | **As recommended (2026-10-26)** |
| D-13 | L4 to L6, and L7 after it is modelled | Take L4 to L6 (1.2k, −1.7 %); L7 if about 1 % or less | **As recommended (2026-10-26)**; L6 taken back after Vivado (6.10) |
| D-14 | The end state | A: fusion level 2 now; the 54k ceiling and no PMP / HPM as the reserve, decided at G1 | **As recommended (2026-10-26)** |
| D-15 | The front end's restore (`Plan/OOC.md` 21) | Restart fetch a cycle after the resolution (`redirect` 2): −0.27 % / −0.22 % / −0.26 % in the model; keeps the resolution → ROB → control → FTQ → history → TAGE address chain out of one cycle | **As recommended (2026-10-28, `Doc/PROMPT.md` entry 74)** |
| D-16 | mmRISC-2's CORE_MDU behind port 0 (`Plan/OOC.md` 23) | Take it without change: mul / mulw latency 2 but one every 2 cycles, the other operations from outside: −0.8 % / 0 / 0 in the model (all from outside: −2.4 % / −0.9 % / −3.0 %; a pipelined multiplier beside it for mul / mulw, about 0.2k LUTs and 10 DSPs, would win back the 0.8 % on -O2: `Plan/OOC.md` 23.4, a candidate to buy back at G1) | **Decided by the author (2026-10-28, `Doc/PROMPT.md` entry 81): variant A, the pipelined mul / mulw beside CORE_MDU** (`OOO_PMUL`, `Plan/OOC.md` 24) |
| D-17 | TAGE's history lag (`Plan/CORE.md` 5.3) | Read with a constant lag of 2 blocks: the index without the bits of the 2 blocks before the one read, whichever are already in the history (now the lag is what F1 / F2 hold in that cycle, and changes after every fetch stall). About 0.15k LUTs (a 7:1 shift of the history before the fold, 2 bits more a block in the FTQ); B1 against the model: about −1.2k to −3.1k mispredictions, **+0.8 to +2.0 % CoreMark** | **Decided 2026-10-31** (`Plan/CORE.md` 5.11: CoreMark −2.5k mispredictions, +1.7 %; the history register 76 bits, TAGE's metadata 272 with the count of the block before) |
| D-18 | The FTQ's depth (`Plan/OOC.md` 26.8, 29.45) | **32 blocks since 2026-11-09** (with the ROB of 48 and short blocks 16 was nearly always full); **16 blocks** in place of 8 before. A block stays in the FTQ from its push to the pop after its last commit (fetch buffer, D1a / D1b, D2, the ROB); with 8 the front end delivers 1.44 / 1.49 instructions a cycle in B1 (`-full`, commit 4 to 10 cycles after D2), with 16 1.82 / 1.83, whatever the delay. The model has no FTQ. About +0.1k to 0.2k LUTs (the LUTRAM is the same; the outcome flip-flops 128 → 256, a bit more in every FTQ index) | **Decided by the author (2026-10-29, `Doc/PROMPT.md` entry 94): 16 blocks** (`Plan/OOC.md` 26.9) |
