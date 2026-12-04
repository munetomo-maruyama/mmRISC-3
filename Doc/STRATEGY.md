# mmRISC-3 Development Strategy (Nexys Video, XC7A200T, 4-wide, 50 MHz, CoreMark/MHz first)

[日本語](STRATEGY_J.md)

- Date: 2026-11-05 (the author's change of plan, `Doc/PROMPT.md` entries 163 and 164)
- Replaces: [`Plan/STRATEGY_100MHz.md`](../Plan/STRATEGY_100MHz.md), the plan for 100 MHz, and [`Plan/STRATEGY_A100T.md`](../Plan/STRATEGY_A100T.md), for the Arty A7-100T; both kept as history
- Status: updated 2026-12-04 (section 0 item 7: every step done, the official figures, power-on from the flash)
- Board details: [`Doc/BOARD.md`](BOARD.md). Micro-architecture: [`Doc/UARCH.md`](UARCH.md)

---

## 0. Summary

1. **The goal: the highest CoreMark/MHz, the clock not insisted on.** 100 MHz is given up (the author, 2026-11-05). Then, as
   before, BusyBox and Debian 13 from the microSD slot J3, Ethernet (RTL8211E), JTAG / cJTAG on Pmod JA.
2. **The CPU at 50 MHz, LiteX at 100 MHz** (the author, 2026-11-05; section 4.4). 50 MHz is the highest clock that keeps what
   CoreMark/MHz depends on, load-use 2 and an ALU of 1 cycle, within what is known to close.
3. **The configuration**: 4 renamed, dispatched and committed a cycle, 6 decoded from a 32-byte fetch, **4 ALUs + 2 LSUs, 6
   issues**, ROB 48, LQ / SQ 16, 12 checkpoints, TAGE M, uBTB 96, in **today's pipeline depth**: **8.63 in the model as built so far, about 8.1
   in RTL (× 0.94), about 406 CoreMark/s**. Today's core measures 5.50 and 275.
4. **The half-rate islands go**: the whole CPU is on one clock, and the L1 hit paths stay as they are in mmRISC-2.
5. **Not measured yet**: this width at 20 ns, and the LUTs, estimated at about 106k, 79 %, just under the ceiling. **Six loops are
   measured first** (section 4.5), as for 100 MHz; each has a fallback with its price.
6. **Where it stands (2026-11-15)**: the configuration is built and measured. `OOO_CPU`, the core with its caches (I$ and D$ 128 KB,
   L2 512 KB), is in lock-step with Spike, gives **8.244 CoreMark/MHz** (`-O2`, the timed part, the board's memory latency; 8.249 with the latency measured at step 2.5) and meets
   20 ns with +0.470 ns in **78,156 LUTs (58 %)** and 284.5 block RAM tiles: the six loops closed without a fallback. Its specification
   is `Doc/UARCH.md` section A; next is step 1.8 (section 5).
7. **Where it stands (2026-12-04): every step of section 5 is done; the board runs mmRISC-3 from power-on.**
   - **Gate S3 passed 2026-12-02** (`LitexSystem/docs/BRINGUP.md` 54): Linux from the card, and the 120-minute stress test
     (memory, Ethernet, SD at once) PASS with no freeze. **Step 3.3 done 2026-12-02** (BRINGUP 60): Debian 13 on the
     board, CoreMark built there with its gcc.
   - **The eighth bitstream** (BRINGUP 66, 67): the load wait table is swept clean every 5.2 ms (it had kept every
     program's loads, the boot's too, BRINGUP 65), and the stall recorder is off the board's build. The chip: 115,819
     LUTs (86.6 %), 95.2 % of the slices, CPU clock +0.624 ns, routed in 2 h 28 min.
   - **The official figures** (the best board runs, the author): CoreMark **8.409** (`-O2`) and **9.131** (`-O3` +
     optimization), Dhrystone **3.953** and **5.087** DMIPS/MHz (BRINGUP 67 to 69); the same under Debian after gcc.
     The working target of section 2 (7.8 on the board) is passed by 8 %.
   - **In the Quad-SPI flash** (BRINGUP 69): the board loads it at power-on, the BIOS boots the card (checked by the
     author with a power cycle).

---

## 1. Where the numbers come from

`Plan/model/g50.sh`, `results/g50.txt`, `g14 -O2`, the build the goal is measured on. "RTL" is the model × 0.94, what today's
RTL gives against it, **not checked for this width**. All rows have the same ports:

| CPU | Pipeline | Model /MHz | RTL /MHz | CoreMark/s | |
|---|---|---|---|---|---|
| 33.3 MHz | Load-use 1, block RAM on the falling edge | 9.66 | 9.1 | 302 | A new structure, not measured; Linux slower |
| 40 MHz | Decode and redirect a stage shorter | 8.72 | 8.2 | 328 | +0.5 %: nothing to gain below 50 MHz |
| **50 MHz** | **Today's depth: load-use 2, multiply 2** | **8.68** | **8.2** | **408** | **The choice** |
| 66.7 MHz | Load-use 2; fetch, decode, RR, multiply a stage more | 8.21 | 7.7 | 515 | −5.4 %; load-use 2 in 15 ns is not known. Later, if the margin is measured |
| 66.7 MHz | The same with load-use 3 | 7.27 | 6.8 | 456 | −16 % |
| 100 MHz | The 100 MHz pipeline | 7.00 | 6.6 | 658 | −19 %; given up (`OOO_CPU` at a 10 ns target: about 18.8 ns, `Plan/OOC.md` 28.26) |

Today's core: model 5.81, RTL 5.50 measured, 275 CoreMark/s. mmRISC-2 on the board: 2.794, 140.

What moves CoreMark/MHz from the chosen 8.677:

| Change | -O2 | | Change | -O2 | |
|---|---|---|---|---|---|
| ALU 2 cycles | 6.36 | −26.7 % | Stores split, a late data replays | 7.95 | −8.4 % |
| Load-use 3 | 7.58 | −12.7 % | Stores split, no replays: not to be had | 8.90 | +2.6 % |
| 4 decoded, 16-byte fetch | 7.92 | −8.7 % | The 100 MHz front end as built | 8.18 | −5.8 % |
| 1 LSU | 7.98 | −8.0 % | The override a stage later | 8.49 | −2.1 % |
| 3 ALUs | 8.37 | −3.5 % | One block a cycle in decode | 8.49 | −2.2 % |
| Distributed queues: 4 of 8, 1 of 12 | 8.47 | −2.4 % | Multiply 3 | 8.53 | −1.6 % |
| Unified 16, not 24 | 8.55 | −1.4 % | RR1: select to EX 3 cycles | 8.58 | −1.1 % |
| 64 registers, not 80 (as built) | 8.43 | −2.4 % | The queue as built (`OOO_IQ2`) | 8.63 | −0.5 % |
| ROB 64, LQ / SQ 24, 16 checkpoints | 8.81 | +1.5 % | Decode a stage more | 8.63 | −0.5 % |
| 5 renamed | 8.79 | +1.3 % | Fusion 2 | 8.73 | +0.7 % |

---

## 2. The goal and how it is measured

| Item | Rule |
|---|---|
| Goal | `-O2`: **as high a CoreMark/MHz as can be had**. Working target at 50 MHz: **8.0 in RTL, 7.8 on the board** (proposed by Claude Code, accepted at gate S1-A) |
| Where it counts | On the board, under Linux, with the bitstream that runs Linux |
| Compiler | GCC 14.2 (Debian 13); `-O2 -march=rv64imafdc_zicsr_zifencei_zba_zbb_zbs_zicond` |
| In simulation | `OOO_CPU` with the real caches and a latency model of the DDR3, in lock-step with Spike |
| Reported beside it | The clock reached and CoreMark/s |

---

## 3. Resources on the XC7A200T

| | XC7A100T (Arty A7-100T) | **XC7A200T (Nexys Video)** | Ratio |
|---|---|---|---|
| LUTs | 63,400 | **134,600** (33,650 slices) | 2.12 |
| Block RAM | 135 tiles | **365 tiles** | 2.70 |
| DSP | 240 | **740** | 3.08 |
| Speed grade | -1 | **-1 (the same)** | |
| DDR3 | 256 MiB, 16 bits | **512 MiB**, 16 bits, 800 MT/s | |

The whole chip (physical LUTs). **At 50 MHz the ceiling is taken as about 80 %, 107.7k**, what was usable at 50 MHz on the Arty.

| Part | LUT | Basis |
|---|---|---|
| LiteX SoC with Ethernet | 5.3k | mmRISC-2 4,826 (MII); RGMII estimated |
| Outside the core: L1 caches, L2, debug, MMIO, DMA, arbiter | 12.6k | mmRISC-2 measured |
| Core blocks kept: CSR, MMU, MDU, FPU, FP registers | 21.7k | mmRISC-2 measured |
| **The out-of-order engine** | **about 66k** (60k to 72k) | Below; today's measured 27.0k |
| **Total** | **about 106k, 79 %** | **Just under the ceiling of 80 %**, with little room: measured at gate S1-A; the fallbacks of 4.5 give LUTs back |

The engine, estimated from `Doc/UARCH.md` 4.5 (measured: the queue, the register file with the ALU ports, the LSU without its miss logic): front end with decode 14k, renaming and control 7k, a
queue of 24 with 6 selects **8.9k measured** and its payload 2.1k, ROB 8k, **register file of 6 writes and 11 reads 12.8k and 4 ALU ports with RR, EX, bypass
and resolution 7.5k, measured**, **2 LSU ports 3.3k measured** and their miss logic about 1.7k, multiplier and system unit 1k.

---

## 4. The micro-architecture for 50 MHz

### 4.1 What fits in a cycle

20 ns less clock-to-out, setup and uncertainty leaves about 19.3 ns. Today's 2-wide core closes there with little to spare:
**WNS +0.159 ns at a 20 ns target; about 18.8 ns at a 10 ns target**, limited by paths between blocks (`Plan/OOC.md` 28.26).
Vivado stops once a target is met, so the blocks' results at 20 ns are upper bounds: at a 10 ns target they reach 9 to 15 ns
(`Plan/OOC.md` 28.1).

**As built** (2026-11-15): the 4-wide `OOO_CPU` meets 20 ns with **+0.470 ns** (`Plan/OOC.md` 29.75).

### 4.2 The configuration

**Frozen at gate S1-A, 2026-11-06.**

| Item | Today (2026-11-05) | **Proposal** | **As built (2026-11-15)** | Why |
|---|---|---|---|---|
| Fetch | 16 B, 3 stages | **32 B, 3 stages** | 32 B, 3 stages | With 6 decoded +9.5 % |
| Decode | 4 | **6** | **4** (6 dropped: worth nothing in the model, `Plan/OOC.md` 29.37) | From 2 fetch blocks: one block a cycle costs −2.1 %, 2 cost nothing |
| Between decode and rename | group register | **decoded-instruction queue** | the group register (the queue dropped with 6) | Takes 6, gives 4 |
| **Rename, dispatch, commit** | 2 | **4**, 2 checkpoints a cycle (`OOO_RENAME2`) | 4, 2 checkpoints a group | 2 a cycle cost nothing in the model |
| **Issue queue** | unified 10, 3 issues | **unified 24, 6 issues** | unified 24, 6 issues (`OOO_IQ3`) | Distributed −2.4 %, the fallback (`OOO_SCHED`) |
| ALUs | 1 full, 1 limited | **4**: 3 of `OOO_ALUF` and 1 full | 4: ALU0 full (and branches, jumps, the pc); ALU1..3 `OOO_ALU` `MID` (29.27) | 3 ALUs −3.5 %. The slow operations on one port: not yet modelled here; at 100 MHz −0.1 % in CoreMark |
| LSU ports | 1 | **2** | 2 (`OOO_LSU4`) | 1 port −8.0 % |
| Branch | compare and act in EX + 1 | **The same** | the same, on ALU0 | |
| Load-use | 2 | **2** | **2** | 3 costs −12.7 %: **this is what sets the clock** |
| Multiply | 2 | **2, pipelined** (`OOO_PMUL`) | 2, pipelined | |
| Stores | one µop, with data | **The same** | **split** (step G, 29.50 to 29.54: −3.18 % cycles; a wait table by pc, not a replay each time) | Split with replays −8.4 %; the +2.6 % without them cannot be had (`Plan/OOC.md` 29) |
| ROB / LQ, SQ / checkpoints | 24 / 8 / 6 | **48 / 16 / 12**, registers **80** | 48 / 16 / 12, registers 80 | |
| Register file | 3 writes, 6 reads | **6 writes, 11 reads** | 6 writes, **10 reads** | The largest unknown in LUTs |
| Predictor | TAGE S, uBTB 8 | **TAGE M, uBTB 96** (`OOO_UBTB2`) | TAGE M, uBTB 96; FTQ 32 | |
| Fusion | off | **off** | off | +0.7 %: a lever after S1-B |
| Caches | — | — | I$ 128 KB, D$ 128 KB written back (8 ways each), L2 512 KB (steps 1.7, 1.7b, 1.7c) | The author's choice after the study of Linux's working sets (`Plan/OOC.md` 29.64, 29.65) |

### 4.3 The pipeline

The model: `fe_depth` 3, `dec_depth` 3, `iss_to_ex` 2, `redirect` 3, `override_at` 2, `lat_load` 2, `lat_mul` 2, as today's.
Times are today's blocks alone at a 10 ns target (at a 20 ns target).

| Stage | Work | Today, alone |
|---|---|---|
| F0 | Next pc: uBTB 96 | 8.9 ns (`OOO_UBTB2`) |
| F1 | I$, TAGE, BTB: block RAM's data; tags compared, the way chosen | |
| F2 | From registers: predecode of 16 parcels, TAGE's decision, **override**; into the fetch buffer and FTQ | 14.3 ns (19.1), all of today's front end, 8 parcels, with its way select |
| D1 | Fetch buffer: up to 6 instructions | 13.3 ns (16.9) |
| D2 | Decode; decoded queue | 9.0 ns (12.1) |
| R | RAT, dependences inside the 4, new registers, checkpoints | 8.6 ns (11.7), 2 µops; `OOO_RENAME2`, 4 µops, 2 stages of 9.1 ns |
| DS | Issue queue, ROB, LQ / SQ, payload | |
| IS | **Wakeup and select, in 1 cycle** | 11.8 ns (12.8), 10 entries, 3 ports |
| RR | Register file read | (17 to 18) |
| EX | **Bypass, ALU, compare; a load's or store's address and block RAM** | 10.6 ns without the fused compare (14.3 to 18.5 with it) |
| M | **Tags, way, forward, align; result** | 12.6 ns (18.7) |
| WB, CM | Register file write; commit 4 | |

**As built** (2026-11-15): F0, F1, F2, D1a (the fetch buffer, 4 a cycle), D1b (decode), D2 (rename's first stage), DS, IS, RR, EX, M, WB, commit: the fetch buffer and decode each have a cycle, the decoded queue gone (`Doc/UARCH.md` A.2). Each block's time at 20 ns is in `Plan/OOC.md` 29.

### 4.4 The clock of each block

The DDR3 fixes LiteX's clock, not the CPU's: the CPU meets the rest of the chip only through a bus crossing.

| Block | Clock | Why |
|---|---|---|
| Board's oscillator, R4 | 100 MHz | MMCM input |
| **The whole core, L1** | **50 MHz** | Section 1 |
| FPU, MDU, CSR, PTW, PMP | **50 MHz** | The CPU's clock: no half-rate islands; they met 20 ns in `OOO_CPU` |
| L2, debug, CLINT, PLIC | **50 MHz** | `mtime` by a divider of 100, 500 kHz as before |
| **Bus crossings** | 50 / 100 MHz | `AXIClockDomainCrossing`, `AXILiteClockDomainCrossing`, as mmRISC-2 in the bring-up. The delay counts only on a miss; measured at 2.5 |
| **LiteX `sys`**: LiteDRAM, CSR, UART, SD logic, LiteEth's bus side | **100 MHz** | DDR3-800, LiteX's default here. JEDEC's lower limit of 303 MHz at 1:4 needs about 76 MHz or more, 800 MT/s at 1:4 allows 100 MHz at most |
| `sys4x`, `sys4x_dqs` | 400 MHz, 400 MHz at 90° | DDR3-800 |
| IDELAYCTRL | 200 MHz | DDR3 and RGMII's receive delay |
| RGMII | 125 MHz | `LiteEthPHYRGMII` is 1 Gb/s only, from the PHY's receive clock |
| microSD | 25 MHz, then up to 50 MHz | LiteSDCard's divider of `sys`; 3.3 V only |
| JTAG / cJTAG, Pmod JA | At most 10 MHz, asynchronous | JA's 200 Ω series resistors |

One MMCM, for example: VCO 800 MHz, 100 MHz (/8), 400 MHz (/2), 400 MHz at 90° (/2), 200 MHz (/4), 50 MHz (/16). Not yet in Vivado.

### 4.5 The six loops that decide it

| # | Loop | Target | If it fails | Model | Known so far |
|---|---|---|---|---|---|
| 1 | **Wakeup + select** | 1 cycle, unified 24, 6 selects | Distributed queues (`OOO_SCHED`) | −2.4 % | Today's 11.8 ns, 10 entries, 3 ports. `OOO_SCHED` 8.9 ns, 8 entries each. **`OOO_IQ2`, model 8.63 with its limits: about 15.6 ns asked for 15, 8,888 LUTs without the payload** (`Plan/OOC.md` 29.3). Alone |
| 2 | **Bypass + ALU + register file** | RR and EX, 6 results, 11 reads, 6 writes | 3 ALUs; the register file double-pumped on the 100 MHz clock | −3.5 % | `OOO_EXU` with `OOO_PRF2` 9.2 ns a stage, 12,472 LUTs, 3 ALUs, 4 writes, 8 reads. **`OOO_EXU2`, one bypass: met 15 ns, 20,332 LUTs, the register file 12,839 of them** (`Plan/OOC.md` 29.6). Alone |
| 3 | **Load** | Load-use 2, 2 ports | 1 LSU; load-use 3 | −8.0 %; −12.7 % | Today's 12.6 ns, 1 port. **`OOO_LSU3`, a copy of the D$'s arrays a port: about 14.1 ns asked for 15, 3,326 LUTs, 14 tiles, without the miss logic** (`Plan/OOC.md` 29.8). Alone |
| 4 | **Fetch** | 32 B, 3 stages, the override at F2, from registers: the arrays and the way in F1 | A stage more, the override with it | −2.0 % | Today's 14.3 ns, 16 B. `OOC_FE2` 9.5 ns a stage, 5 stages. **`OOO_FDEC2`, F3 and F4 in one stage, with `OOO_UBTB2`, `OOO_FBUF3`: about 15.3 ns asked for 15, 6,539 LUTs** (`Plan/OOC.md` 29.12). Alone, without F1 |
| 5 | **Fetch buffer** | 6 a cycle, from 2 blocks | One block a cycle (`OOO_FBUF2`) | −2.1 % | `OOO_FBUF2` 8.65 ns, one block. **`OOO_FBUF3`, in `OOC_FE3`: `slot` 12.9 ns, 3,187 LUTs** (`Plan/OOC.md` 29.12). Alone |
| 6 | **Rename of 4** | R, with the DS register as `OOO_RENAME2`'s R2 | A stage more | −0.5 % | `OOO_RENAME2` 9.1 ns. **`OOO_BUSY`, joined with `OOO_IQ2`: about 16.0 ns asked for 15, 13,368 LUTs; `OOO_BUSY` 326** (`Plan/OOC.md` 29.14) |

Between blocks, the 4 cuts proposed for 100 MHz (`Plan/OOC.md` 28.26) are not needed now, and are made only if the 20 ns run asks.

### 4.6 What was built for 100 MHz

| Block | At 50 MHz |
|---|---|
| RR1 in `OOO_CORE` | **Removed** (`Plan/OOC.md` 29): −1.1 % in the model, +2.20 % cycles measured |
| `OOO_UBTB2` | **Used as it is** |
| `OOO_RENAME2` | **Used as it is**: its R1 is R, its R2 the DS register. `OOO_BUSY` beside it |
| `OOO_FDEC` | **The starting point** of `OOO_FDEC2`: F3 and F4 in F2 |
| `OOO_FBUF2` | **The starting point** of `OOO_FBUF3`: a second block beside the first |
| `OOO_ALUF` | **Used** on 3 ports |
| `OOO_ALUR` | **Used** on port 0, in 1 cycle (`STAGE2` = 0) |
| `OOO_SCHED`, `OOO_SDISP` | **The fallback** of loop 1 |
| `OOO_EXU`, `OOO_PRF2` | Not used as they are: they split RR in 2 stages. `OOO_EXU2` starts from `OOO_EXU`, with one bypass and today's `OOO_PRF` |
| `OOO_LSU2`, `OOO_DCH` | **The starting point** of `OOO_LSU3`, `OOO_DCH2`: M1 and M2 in one stage, stores one µop, 2 ports. `OOO_LSU`, one port on mmRISC-2's D$, is not extended |
| `OOO_DTLB2` | **Used**, one per port |

All stay in the tree with their benches.

---

## 5. Work order

### Step 1: the core and what belongs to it

| # | Work | Done when |
|---|---|---|
| 1.0 | **Done 2026-11-05**: the configuration in the model (`Plan/model/g50.sh`); RR1 out of the core | 8.68; lock-step and CoreMark as before RR1 |
| 1.1 | **Done 2026-11-06**: harnesses of the six loops at a 20 ns target, in the order of 4.5: unified 24 first (`OOC_IQ2`), then the register file with bypass and 4 ALUs, 2 load ports, fetch, fetch buffer, rename. `OOO_CPU` at 20 ns at each join | **Gate S1-A, passed 2026-11-06: go, by the author** (`Plan/OOC.md` 29.14, 29.15): all within reach of 20 ns, no fallback taken; about 106.5k LUTs by the sums; **the configuration frozen**; working targets RTL 8.0, board 7.8 |
| 1.2 | In `OOO_CORE`, each in lock-step (`Plan/OOC.md` 29.16): **A, done 2026-11-06**: ROB 48, LQ / SQ 16, 12 checkpoints at 2-wide. **B, done 2026-11-06**: `OOO_RENAME2`, `OOO_BUSY`, 80 registers. **C0, done 2026-11-06**: `OOO_IQ2` with 2 ALU ports. **C, done 2026-11-06**: dispatch and commit of 4 (`OOO_IQPL2`, no pairing; `Plan/OOC.md` 29.19). | Lock-step; cycles against the model |
| 1.3 | **D**: `OOO_IQ2`, its payload, `OOO_EXU2`, 4 ALUs, the register file: they go together, as the queue's ports are the units'. **Done 2026-11-07** (`Plan/OOC.md` 29.27): 4 ALU ports with the core's own port code, not `OOO_EXU2`; branches, jumps and the pc on ALU0 only (model −0.1 %); ALU1..3 `OOO_ALU` `MID`; −6.70 % cycles against the model's −9.6 %; with the model's front end as the RTL's (one block a cycle), −6.58 %: the gap is F's (29.30) | Tests; cycles against the model |
| 1.4 | **E**: `OOO_LSU3`, `OOO_DCH2`, the miss logic: the second LSU port. **E1 done 2026-11-07** (`Plan/OOC.md` 29.31, 29.32): `OOO_LSU3` in `OOO_CORE`, the miss handler outside (a model in `tb_core`); −2.1 % cycles against the model's −3.8 %. **E1b done 2026-11-08** (29.33): what is not cacheable, through a device port, at the ROB's head; AMO / LR / SC proposed as E1c. **E2 done 2026-11-08** (29.34): `OOO_DMISS`, the D$ written through, `OOO_CPU` back; −2.1 % on `OOO_CPU`. At 20 ns: −0.144 ns, 67,392 LUTs, three cuts (29.35); **then +0.210 ns, met, 63,938 LUTs (29.36)**. **E1c done 2026-11-15** (29.74): AMO / LR / SC at the ROB head, made of the LSU's parts (LR a load, SC a store decided at its W, an AMO a load and a store with its new value over rs2 in its SQ entry); Spike's reservation rule; Zaamo, Zalrsc, rv64ua and `b4/dir/atomic.S` in lock-step; `atomic.S` part 6 after the campaign's first run; unit mutations 194 of 194, core 166 of 174 (the same 8 undetected; one equivalent left out); CoreMark unchanged (8.244 CoreMark/MHz); **at 20 ns +0.470 ns, 78,156 LUTs (29.75)** | Tests; cycles against the model |
| 1.5 | **F**: `OOO_FDEC2`, `OOO_FBUF3`, `OOO_UBTB2`, the I$ of 32 bytes, 6 decoded, the decoded queue, TAGE M. **Planned 2026-11-08** (`Plan/OOC.md` 29.37): F1a `OOO_FETCH2`, F1b the front end and the core, F2 TAGE M, F3 at 20 ns; model −16.5 % cycles on E; 6 decoded and the decoded queue worth 0 in the model: proposed dropped. **F1a done 2026-11-08** (29.38): `OOO_FETCH2`, `OOO_TAGE2`, 4 decoders kept. **F1b done 2026-11-08** (29.39): in the core; −13.3 % cycles against the model's −15.3 %; a 4th branch by the base counter, a target's form from the boundaries. **F2 done 2026-11-08** (29.40): TAGE M; −1.6 % (model −1.5 %); E → F2 −14.7 % (model −16.5 %). **F3 done 2026-11-08** (29.43): `OOO_CPU` meets 20 ns. In CoreMark's timed part the RTL is 7.2 % above the model, about 7.9 CoreMark/MHz with ideal caches (29.44). **FTQ of 32 blocks 2026-11-10** (29.45, 29.46): −1.30 % on `g14-o2`, 7.98 CoreMark/MHz in the timed part; meets 20 ns (29.47) | Tests; cycles against the model |
| 1.5b | **G**: stores split: a store's address issues without waiting for its data, the data later through an ALU port (1, 29.52); a load that meets a store without its data waits, is replayed at its commit, and a wait table of 256 bits by pc holds it back next time. **Planned 2026-11-10** (`Plan/OOC.md` 29.50): G1 `OOO_LSU4`, G2 `OOO_IQ3`, G3 the core, G4 at 20 ns (the data on port 1, 29.52); model −3.67 % cycles on the RTL's model (29.49), about 8.28 CoreMark/MHz with ideal caches. **G1 done 2026-11-11** (29.51): `OOO_LSU4`, `tb_lsu4`, 65 of 65 mutations; `tb_lsu3`'s `uc_done` driven (it made every event look present). **G2 done 2026-11-11** (29.52): `OOO_IQ3`, the data on port 1 (not 3), `tb_iq3`, 81 of 81 mutations. **G3 done 2026-11-12** (29.53): in the core, the data through port 1 and a register, the wait table, the register file 10 reads; CoreMark −3.18 % cycles (`g14-o2`, ideal caches; `OOO_CPU` −3.17 %), about 8.26 CoreMark/MHz in the timed part (model 8.28); core mutations 131 of 137, the 10 new ones all detected. **G4 done 2026-11-12, step G done** (29.54): `OOO_CPU` meets 20 ns in one run, +0.411 ns, 70,845 LUTs (+958) | Tests; cycles against the model |
| 1.6 | Timing at every step at 20 ns: `OOO_CPU` out of context. **C (2026-11-06)**: −14.114 ns, 55,164 LUTs; the worst, the tval choice, made parallel (`Plan/OOC.md` 29.20); then −0.421 ns, 55,590 LUTs, two more paths cut (29.21); then −2.097 ns, the interrupt request through a register (29.22); then −0.647 ns, the kill not waiting on the trap (29.23); then −0.068 ns, dispatch not waiting on it (29.24); then −0.226 ns, branches and loads complete a cycle later (29.25); **then +0.026 ns, met (between flip-flops +0.698 ns), 54,730 LUTs (29.26)**. **D (2026-11-07)**: −0.640 ns, 66,949 LUTs; three writes and reports made not to wait (29.28); **then between flip-flops +0.144 ns, met; 67,196 LUTs; WNS −0.217 ns only from the I$ input port's 6 ns (29.29)**. **F (2026-11-08)**: −2.226 ns between flip-flops, 68,224 LUTs; four cuts in the front end and the queue's banks (29.41); then −0.306 ns, 68,861 LUTs, two cuts (29.42); **then +0.203 ns, met, 68,526 LUTs (29.43)**; with the FTQ of 32, +0.447 ns (between flip-flops +0.493 ns), 69,887 LUTs (29.47). **G (2026-11-12)**: +0.411 ns in one run, 70,845 LUTs (29.54). **E1c (2026-11-15)**: +0.470 ns, 78,156 LUTs (+1,484), no block RAM more (29.75). **I2 (2026-11-16)**: first −19.402 ns (the PLIC's chain); with its choice a tree and the lines registered, **+0.027 ns** (hold +0.028 ns), 80,345 LUTs (+2,189), 19,942 flip-flops (+626) (29.79) | Slack and LUTs reported |
| 1.7 | The real I$, L2; CoreMark on `OOO_CPU`. **H, planned 2026-11-12** (`Plan/OOC.md` 29.55): H1 `OOO_ICACHE` (32 KB, 8 ways, F2 from flip-flops), H2 mmRISC-2's L2 with partial writes kept in it and an arbiter, H3 in `OOO_CPU` with the board's memory latency, H4 at 20 ns; CoreMark only cold misses (about −0.4 %), the risk the write-through D$'s writes into the L2. **H1 done 2026-11-14** (29.56): `OOO_ICACHE`, `tb_icache`, 42 of 42 mutations; about 1.2k LUTs in Yosys (from 4.2k: the valid bits in LUT RAM with a sweep, the data's output reset, a miss looked up again). **H2 done 2026-11-14** (29.57): mmRISC-2's `CPU_L2` with a part write that hits kept in it (dirty), `OOO_MARB` (the I$ and the D$ in turn), `SIM/L2` (mmRISC-2's bench with two ports), 46 of 46 mutations. **H3 done 2026-11-14** (29.58): the three in `OOO_CPU`; **8.15 CoreMark/MHz** with the board's memory (the timed window of `g14-o2`; ideal caches 8.25), gate S1-B's number met pending H4; the cost (+1.22 %) is almost all stores waiting for the D$'s write queue of 8 (a queue of 64: 8.24); core mutations 134 of 140 (the 6 of before). **H4 done 2026-11-14** (29.59): 20 ns met in one run, WNS +0.644 ns, 72,783 LUTs, 124.5 block RAM tiles. **Step H done; gate S1-B met** (8.15) | **Gate S1-B**: RTL `-O2` ≥ 8.0 with real caches, 50 MHz, tests and bug injection clean |
| 1.7b | **W**: the D$ written back (the author's choice 2026-11-14 after the study of 29.60: write-through holds streams of stores to 1 every 4 cycles, write-back to 1 a cycle). W1 `OOO_DMISS2` and `OOO_DCH2`'s victim's copy, W2 in the core and `OOO_CPU`, W3 at 20 ns. **W1 done 2026-11-14** (29.61): `OOO_DMISS2` (a dirty bit a line, the victim's 8 words read from a 3rd copy of the data and written out as one line write, FENCE.I's walk), `tb_dmiss2`, 36 of 36 mutations. **W2 done 2026-11-14** (29.62): in `OOO_LSU4` (`VR=1`, no `wt_ready`) and `OOO_CPU`; **8.244 CoreMark/MHz** with the board's memory (from 8.152; ideal caches 8.254), memset / memcpy at 1.01 cycles a store (from 3.99); core mutations 136 of 144 (the 5 of before, 3 of `OOO_DMISS2`'s not reachable behind the L2). **W3 done 2026-11-14** (29.63): 20 ns met in one run, WNS +0.511 ns, 73,094 LUTs (+311), 128.5 block RAM tiles (+4). **Step W done** | Lock-step and CoreMark on `OOO_CPU` clean; 20 ns |
| 1.7c | **C**: bigger caches (the author's choice 2026-11-14 after the studies of 29.64 and 29.65 on Linux): C1 the I$ 128 KB (256 sets × 8 ways, no more block RAM), C2 the D$ 64 KB (256 sets × 4 ways, +36 tiles, the synonym check at the fill), C3 the L2 512 KB (+68 tiles, its write port registered), C4 `OOO_CPU` at 20 ns. Measured stall behind the misses 0.389 → 0.135 cycles an instruction on busybox's workload (an upper bound); CoreMark unchanged. **C1 done 2026-11-14** (29.66): `OOO_ICACHE` at 256 sets (the parameter), 47/47 mutations, CoreMark unchanged to the cycle, FENCE.I's sweep 256 cycles; at 20 ns (29.67): WNS +0.254 ns, 74,205 LUTs (+1,111), 128.5 tiles. **C2 done 2026-11-14** (29.68): the D$ at 256 sets, vx with each miss, synonyms taken out at the fill by `OOO_DMISS2` (its tags in 4 banks: no cycle more), dirty bits in LUT RAM; mutations `OOO_DMISS2` 43/43, `OOO_LSU4` 73/73; CoreMark unchanged; FENCE.I walks 1,024 lines; at 20 ns (29.69): WNS +0.639 ns, 74,809 LUTs (+604), 164.5 tiles (+36). **C3 done 2026-11-14** (29.70): `OOO_CPU`'s L2 at 512 KB, its data array's write port registered (`CACHE_DATA_ARRAY` `WR_REG`; a read waits a cycle while it holds a write); `tb_L2` with a directed step for that, 6 configurations PASS, mutations 51/51; CoreMark's timed window unchanged, the reset's walk 1,024 cycles longer; at 20 ns (29.71): WNS +0.166 ns (the core's bypass into the register file, not the L2), 75,027 LUTs (+218), 230.5 tiles (+66). **C4 and step C done 2026-11-15** (29.71): all three caches together at 20 ns. **C5** (the author's choice 2026-11-15, 29.72: the D$ like the I$ for the external specification): the D$ at 128 KB, 256 sets × 8 ways (`DWAYS` in `OOO_LSU4`, `WAYS` in `OOO_DMISS2`); mutations `tb_lsu4` 76/76, `tb_dmiss2` 50/50; CoreMark unchanged to the cycle; at 20 ns WNS +0.477 ns, 76,672 LUTs, 284.5 block RAM tiles (29.73); step C5 done | Tests; 20 ns |
| 1.8 | Interrupts, MMU (Sv39), FPU, debug, PMU; arch tests for F / D / S; Linux on the simulator. **Planned 2026-11-15** (`Plan/OOC.md` 29.76): I1 interrupts (mmRISC-2's CLINT and PLIC in `OOO_CPU`; Spike made to take the interrupt the core took), I2 at 20 ns; V1 Sv39's data side (mmRISC-2's walker on `OOO_LSU4`'s walk port, the DTLBs on, Svade), V2 its fetch side (an ITLB at F1, the I$'s tags physical), P1 PMP, V3 at 20 ns; U1 the FPU (recommended at the ROB head, not renamed: about +10k LUTs), U2 at 20 ns; K1 the PMU's events; L1 Linux in lock-step to its prompt; then J1 debug, J2 at 20 ns. About 96.6k LUTs at the end (72 %). **The FPU renamed, the author's choice 2026-11-15** (29.77: it may run DSP work in assembler): `FPU_PIPE` (9 cycles for every operation, one a cycle) behind an FP map of 64 physical registers, an FP queue of about 16, an FP file of 4 reads and 3 writes, FP in every slot; DSP kernels as the measure (one FMA a cycle); the order now I, U (U0 design, U1 blocks, U2 core, U3 at 20 ns), V, P, K, L, J; about +18k LUTs, about 104.6k at the end (78 %), about 110k with LiteX, about 2k above the ceiling: measured at U3. **I1 done 2026-11-15** (29.78): mmRISC-2's CLINT and PLIC in `OOO_CPU` (`CPU_MMIO`); Spike made to take the interrupt the core took; `b4/irq/irq.S` and riscv-arch-test's InterruptsSm / InterruptsS (32) PASS; three older bugs found (a device load at the head waited for ever, the device port's word address, WFI in U mode); CoreMark unchanged ; core mutations 178/186 (12 new, all detected); **I1 done 2026-11-16**; I2's first run WNS -19.4 ns (mmRISC-2's PLIC chose the best of 31 sources in a chain of about 46 levels, on into the core): the PLIC's choice made a tree and the lines registered (`Plan/OOC.md` 29.79): **+0.027 ns, 80,345 LUTs; I2 done 2026-11-16**; **U0 (2026-11-17**, `Plan/OOC.md` 29.80): the DSP kernels in assembler reach one FMA a cycle where the code has the chains (mm 0.992, FIR 0.975, biquad 0.998 in a model on Spike's log); FP queue 12, 64 FP physical registers (48 loses 11 to 34 %), a bypass at the FPU (latency 9), the FP results for integer registers through port 0's slot shared with the MDU, int-to-FP from port 0; about +17.2k LUTs, about 110.6k with LiteX (2.9k above the ceiling, measured at U3); the author to confirm, then U1. **U1 done 2026-11-17** (`Plan/OOC.md` 29.81): the author confirmed U0's points; `OOO_FREN` (the FP map beside `OOO_RENAME2`), `OOO_FIQ` (12, 2 issues), `OOO_FPUW` (mmRISC-2's `FPU_PIPE` unchanged, latency 9, the FP-to-integer FIFO), the FP file (`OOO_PRF` with register 0 not fixed), each with its bench (every FPU operation against IEEE arithmetic); a bug of the wrapper found by its bench (a killed result in the FIFO behind the head); mutations 1,364 of 1,364 (45 new); next U2. **U2a done 2026-11-17** (`Plan/OOC.md` 29.82): the FP datapath in the core, FP still decoded in slot 0; rv64uf / ud, riscv-arch-test F, D, Zcd and the FP privileged tests, Plan/fpu's DSP kernels and random FP programs in lock-step: all pass; the latency-bound kernels as the model (bq ch1 9,477 cycles against 9,486), the others 1.6 to 2.3 x it until FP is in every slot (U2b). **U2b done 2026-11-17** (`Plan/OOC.md` 29.83): FP in every slot, `OOO_FREN`'s ready exact; the core holds FP registers and queue entries longer than the model (an FP result at issue + 11, the register taken 2 stages before dispatch), so **80 FP registers and an FP queue of 16** (the author's choice from the measurements): bq ch4 as the model (0.998 FPU operations a cycle), mm 1.10 x, fir out12 1.22 x (the whole window full), dot 1.40 x (the LQ); CoreMark unchanged; next U3 at 20 ns. **U3's first run (2026-11-18**, `Plan/OOC.md` 29.84): **105,169 LUTs (+24,824 on I2: the new blocks 17.5k as estimated, the core's own logic +7.4k against 1.5k), WNS −0.108 ns** (6 endpoints, one new path: a branch's kill → `OOO_FPUW`'s FIFO head → port 0's write → the integer file's LVT); about 113.0k at the end of 1.8, about 118.3k with LiteX, 10.6k above the ceiling; proposed U3b: the FIFO's kill from its register alone, the FP arrays per ROB entry into `OOO_ROB`'s LUT RAM, then Vivado again; the budget is the author's. **U3b done 2026-11-18** (`Plan/OOC.md` 29.85): `OOO_FPUW`'s FIFO dropped by its registered kill alone (a head killed in its very cycle goes out, harmless), the FP destination per ROB entry in `OOO_ROB`'s extra payload (LUT RAM); the kernels and CoreMark unchanged to the cycle, run_core and the unit regression PASS. **U3 passed 2026-11-18** (`Plan/OOC.md` 29.86): **WNS +0.216 ns (+0.285 between flip-flops), 101,637 LUTs** (−3,532 on U3's first run; +21.3k on I2 for the renamed FPU); about 109.4k at the end of 1.8, about 114.7k with LiteX, 7.0k above the ceiling (not measured on this device); the budget is the author's, recommended: V1 next and the budget again at V3. **V1 done 2026-11-18** (`Plan/OOC.md` 29.87): Sv39 for loads and stores: `OOO_PTW` (mmRISC-2's walker; the tables read through the D$'s miss handler, found in the D$ or filled), `OOO_DTLB3` (the permissions checked at the lookup against the effective privilege: no flush at a trap or a return; a flush in one cycle; no ASID: flushed by SFENCE.VMA or a change of satp), the page and access faults with their tval; `b4/dir/vm.S` (28 exceptions, Spike's) and `rv64si-p-dirty` pass, run_core and the unit regression PASS, CoreMark unchanged; next V2, the fetch side. **V2 done 2026-11-19** (`Plan/OOC.md` 29.88): the fetch translated: an ITLB (`OOO_DTLB3` in `OOO_FRONT`, read at F0), the I$'s tags physical, the fetch's faults with each instruction (tval pc + 2 across two pages), one walker for both sides; riscv-tests' -v- (155) and riscv-arch-test's Sv39 groups (54; two jumps to an address not canonical left out: a 39-bit pc) pass on both tops, `b4/dir/vmx.S`; a bug of V1 found (a try's address zero extended); CoreMark unchanged; next P1, PMP. **P1 done 2026-11-19** (`Plan/OOC.md` 29.89): PMP on every access (`OOO_PMP`: each LSU port at M, the fetch's block at F0 word by word as Spike checks each 16-bit piece, the walker's entries sharing the fetch's checker); riscv-arch-test's PMP group 81 of 82 (an access to physical address 0 left out: PMA, the SoC's map) and `b4/dir/pmpx.S` pass on both tops; the reference at the core's 8 PMP regions; CoreMark unchanged; next V3, `OOO_CPU` at 20 ns with V and P. **V3's run 2026-11-19** (`Plan/OOC.md` 29.90): **WNS −0.340 ns** (26 endpoints, one path: port 1's load at M, the store search's offset compare → the forwarding index → the store data's mux → the FP file's write; unchanged RTL, +1.543 ns at U3b), **106,051 LUTs** (+4,414 on U3b: V and P as 29.76's 4.5k); about 109.4k at the end of 1.8, about 114.7k with LiteX, 7.0k above the ceiling, as at U3b; proposed V3b: the search's offset and bytes compared at E into a register (M's result unchanged to the cycle), then Vivado again. **V3b done 2026-11-19** (`Plan/OOC.md` 29.91): the search's offset and bytes compared at E into `m_om` (a store writing its entry at M and an SC failing in the load's E taken in): identical to the cycle with every state at zero (834 runs), CoreMark's window unchanged; `b4/dir/atomic.S` part 7 (an SC failing with a load at E in its W); next `OOO_CPU` at 20 ns again. **V3's second run 2026-11-19** (`Plan/OOC.md` 29.92): **WNS −0.203 ns** (2 endpoints: ALU port 0's bypass → the ALU → port 0's write into the integer file, unchanged RTL; V3b's path gone, the LSU's worst +0.277 ns), 106,056 LUTs; proposed V3c: the bypass's tag compare at RR into a register (the same to the bit), then Vivado again. **V3c done 2026-11-19** (`Plan/OOC.md` 29.93): the bypass's tag compare at RR into a register (`byp_nt`: the WB stages' input tags, the loads' in M), on the 4 ALU ports and the LSU's bases: identical to the cycle with every state at zero (834 runs), CoreMark's windows unchanged; next `OOO_CPU` at 20 ns again. **V3's third run 2026-11-21** (`Plan/OOC.md` 29.94): **WNS −0.578 ns** (72 endpoints: the branch kill → the LSU's W → `OOO_DMISS2`'s miss queue and the store completion → the ROB; F0's ITLB → the fault queue), 105,207 LUTs; V3c's path +0.501 ns; proposed V3d: the kill registered from EX's end, the fault queue written at F1 (both the same to the bit), then Vivado again; **V3d done 2026-11-21** (`Plan/OOC.md` 29.95): `k_v`, `k_ckpt` from EX's end into `OOO_CTRL`, `fq_f` written at F1; the same to the bit (834 core runs and 5 front runs at zero; the kill against the ROB's in 100,777 restores), run_core PASS, CoreMark's windows unchanged, mutations 24 of 24; Vivado next; **V3's fourth run 2026-11-21: met** (`Plan/OOC.md` 29.96): **WNS +0.073 ns**, TNS 0, hold +0.028 ns, 105,954 LUTs, 27,680 FF; the worst now inside EX (the bypass → the branch compare → the misprediction → `k_ckpt`'s choice, 31 levels); **V3 done**; next K1, the PMU's events; **K1 designed 2026-11-21** (`Plan/OOC.md` 29.97): 30 events, a count per event and cycle (0 to 8) in place of one bit, 4 slots a cycle at renaming split into used / front end / back end / recovery (they add up to 4 x cycles: Top-Down's first level with µops retired), mmRISC-2's numbers kept where the meaning is the same; about +0.4k LUTs; the author to confirm; **K1 done 2026-11-22** (`Plan/OOC.md` 29.98): the 30 events as designed, `CORE_CSR` counting each event's count (OF from the carry), lock-step's scountovf and minstretcfg rules; `tb_core` checks the events every cycle, `b4/dir/pmu.S` the counters; the same to the cycle with every state at zero, CoreMark's windows unchanged; CoreMark's slots about 62.7 % retiring, 5.1 % bad speculation, 10.3 % front end, 21.9 % back end (mostly the issue queues); mutations 40 of 40; next L1; **L1 done 2026-11-22, gate S1-C met** (`Plan/OOC.md` 29.99): OpenSBI and Linux (mmRISC-2's board kernel with the SBI console, its BusyBox) on `OOO_CPU` in lock-step to the shell's prompt, a few commands, a power-off: PASS, 135.2M instructions in 138.1M cycles (IPC 0.98), 158 minutes of the bench (`SIM/LINUX`); the boot found CBO.ZERO never made in the OoO core (a store with no SQ entry, zeroing nothing; CBZE unchecked): made (an SQ entry marked as its line's, drained as 8 words of zeros; the illegal instruction at D2), `b4/dir/cboz.S`; lock-step's stimecmp, triggers and CBO.ZERO rules; OpenSBI's PMU checked with mmRISC-2's pmu_sbi: PASS; CoreMark unchanged; **`OOO_CPU` on Vivado with K1 and L1 2026-11-22: met** (`Plan/OOC.md` 29.100): **WNS +0.224 ns**, TNS 0, hold +0.028 ns, 105,608 LUTs (−346 on V3d: K1 and L1 below the spread of synthesis), 27,852 FF (+172); V3d's `k_ckpt` path out of the 100 worst; about 113.9k with LiteX at 1.8's end, 6.2k above the ceiling; next J1; **J1 designed 2026-11-22** (`Plan/OOC.md` 29.101): mmRISC-2's DM, DTM, CDC and cJTAG kept as they are (no program buffer, as mmRISC-2); halt, resume, step and EBREAK at the ROB head as an interrupt; registers through short sequences the core executes in debug mode (`csrw` / `csrr` dscratch0, fetched from a debug address answered by the I$; recommended over direct ports on the RR / WB paths); memory (Access Memory, SBA) through `OOO_DMISS2` as the walker's tables, coherent with the write-back D$; the triggers as mmRISC-2's (4 of type 2) at D2 and the LSU's M; about +2.6k LUTs; J1a the core's side with a debugger model in lock-step, J1b the DM joined, OpenOCD (`SIM/OCD`); the author to confirm; **J1 done 2026-11-22** (`Plan/OOC.md` 29.102): as designed (the author: "Implement as is"): `RTL/CPU/DBG` (mmRISC-2's DM, DTM, CDC, cJTAG unchanged; `DBG_TOP`), `OOO_DBG`, halts and steps in `OOO_TRAP`, the I$'s debug-mode answer, `OOO_DMISS2`'s debugger port, the triggers at D2 and the LSU's M (with Spike's MIE rule for action 0); OpenOCD on `OOO_CPU` (`SIM/OCD`, 50 checks, with and without authentication) PASS; `tb_core -dbg` (halts, steps, registers, memory, EBREAK, triggers, resethaltreq) in lock-step on both tops, `b4/dir/trig.S`, `rv64mi-p-breakpoint` PASS; the same to the cycle with every state at zero (2,203 runs), CoreMark's windows unchanged; a reset empties the write-back caches (load after `reset halt`); next J2, `OOO_CPU` at 20 ns: step 1.8 done; **J2's first run 2026-11-24** (`Plan/OOC.md` 29.103): `DBG_TOP` met (836 LUTs, +9.170 ns); `OOO_CPU` **WNS −0.022 ns** (2 endpoints: V3d's path to `k_ckpt`'s choice back by placement, now through ALU port 1's branch compare, logic that never acts since only port 0 resolves branches), 107,104 LUTs (J1 in all +2,332 with `DBG_TOP`; about 113.2k with LiteX, 5.5k above the ceiling); proposed J2b: port 1's branch resolution out (the same to the bit), then Vivado again; **J2b done 2026-11-24** (`Plan/OOC.md` 29.104): port 1's resolution tied off, `k_ckpt` port 0's; port 1 never got a branch in 2,736 checked runs; 2,205 runs identical to HEAD with every state at zero, CoreMark's windows unchanged, run_core PASS, mutations 4 of 4; **J2 done 2026-11-24, step 1.8 done** (`Plan/OOC.md` 29.105): **WNS +0.035 ns**, TNS 0, hold +0.028 ns, 105,963 LUTs (−1,141 on J2's first run), 28,429 FF; with `DBG_TOP` 106,799 LUTs (79.8 %), about 112.1k with LiteX, about 4.4k above the ceiling (measured at 2.6); next phase 2 | **Gate S1-C**: Linux prompt in simulation |

### Step 2: the peripherals and the board

Starts when the board arrives, **in parallel with step 1**, from the most proven CPU to the newest: LiteX's stock SoC,
mmRISC-2, then mmRISC-3.

| # | Work | Done when |
|---|---|---|
| 2.0 | **LiteX's own target as it is** (`Doc/BOARD.md` 2): Rocket at 100 MHz, SD and Ethernet. The Vivado run needs no board. **Generated 2026-11-24** (`LitexSystem/docs/BRINGUP.md` 1): `LitexSystem/scripts/build_stock.sh` (mmRISC-2's LiteX workspace; Rocket `linux_1_1`, 100 MHz, 512 MiB at 0x8000_0000; the SD card's registers in the I/O blocks); **Rocket's run 2026-11-24** (BRINGUP 2): WNS −5.208 ns at 100 MHz (14,607 endpoints, all inside Rocket: about 65 MHz on the -1 part), 37,563 LUTs, 1.04 W; a lower clock would take the DDR3 below DDR3-600; so VexRiscv-SMP (RV32, Linux-capable, pre-generated) at 100 MHz for the board's checks, generated (`CPU=vexriscv_smp`); **VexRiscv-SMP's run 2026-11-24: met** (BRINGUP 3): WNS +0.631 ns (the worst LiteDRAM's bank machine), hold +0.026 ns, 9,262 LUTs, 0.76 W: **the Vivado part done**; next on the board (BIOS, memory test, SD, TFTP, Linux); Linux on Rocket waits for 2.2's crossing; **the board arrived 2026-11-24** (BRINGUP 4): the procedure, `program_nexys_video.bat`, `build_demo.sh`; regenerated for the LAN (board 192.168.0.50, server 192.168.0.42), Vivado again for TFTP; **the BIOS on the board 2026-11-25** (BRINGUP 5): the banner, **DDR3-800 calibrated**, Memtest OK, 156.6 / 77.8 MiB/s; the SD card's `boot.json` read (stopped there: mmRISC-2's card loads to no RAM on this SoC); **programmed from Linux** (openFPGALoader), **`mem_test` of all 512 MiB OK** (BRINGUP 7); **the demo over the UART and over TFTP OK** (BRINGUP 8; Ethernet works), **the SD card hangs before any file** (BRINGUP 9: inside the first SD accesses, not section 5's load addresses; the check by `sdcard_init` / `sdcard_read` into the main RAM and the SRAM); **the cause found** (BRINGUP 10: LiteSDCard's new card reset, 10 ms, against the BIOS's 1 ms wait: CMD8 into the reset, 1000 tries of 1 s, measured `failed` after 1,003 s; by hand every step works, the DMA into both memories); `nexys_video_target.py` builds the PHY without the reset; **met again (WNS +0.758 ns) and the SD card boots** (BRINGUP 11: `sdcard_init` OK in 0.1 s, `sdcardboot` and the BIOS's own boot load the demo): **the board's checks done but Linux**; **Linux 2026-11-26, step 2.0 done** (BRINGUP 12): linux-on-litex-vexriscv's pre-built Linux 5.14 + OpenSBI 0.8 with this SoC's own DTB (`build_linux_vexriscv.sh`) by TFTP: Buildroot's login in 81 s, 512 MiB seen, the SD card (`litex-mmc`, SDHC at 25 MHz, the FAT read, a checksum right), Ethernet (`liteeth`, ping 5 of 5); Linux on Rocket waits for 2.2 | On the board: BIOS, memory test at DDR3-800, SD, TFTP; Linux on Rocket as a reference |
| 2.1 | `LitexSystem/` in this repository from mmRISC-2's, on LiteX's target; mmRISC-2 as the CPU at 50 MHz; constraints. **Generated 2026-11-26** (`LitexSystem/docs/BRINGUP.md` 13): `cpu/mmrisc/` (mmRISC-2's wrapper, its RTL read from mmRISC-2's repository, the debug port off until 2.4), `scripts/build_soc.sh` (LiteX's target, the whole SoC at 50 MHz: the DDR3 at DDR3-400 for this step only, `Doc/BOARD.md` 4 option D; no SD or Ethernet until 2.3); **met and on the board 2026-11-26, step 2.1 done** (BRINGUP 14): WNS +0.387 ns, hold +0.035 ns, 45,954 LUTs (34.3 %), 0.824 W; the banner `mmRISC-2 (RV64GC) @ 50MHz`, the DDR3 calibrated at 400 MT/s (16 ± 14 taps), Memtest OK, **the `litex>` prompt** | LiteX BIOS prompt on the board |
| 2.2 | DDR3 within JEDEC (`Doc/BOARD.md` 4): LiteX at 100 MHz, the CPU at 50 MHz through crossings. **Generated 2026-11-26** (`LitexSystem/docs/BRINGUP.md` 15): the CPU's domain `mmrisc` at 50 MHz from the CRG's MMCM, its memory bus through `AXIClockDomainCrossing`, the peripheral and DMA buses through `AXILiteClockDomainCrossing`, the interrupts and the CPU reset through `MultiReg` (`cpu/mmrisc/core.py`, `--cpu-clk-freq`); the DDR3 at DDR3-800; **the first run 2026-11-26** (BRINGUP 16): WNS −16.423 ns, all inside the CPU's 50 MHz (sys and the crossings met): the interrupt vector's `MultiReg` (dont_touch) kept the 29 unused lines live and with them the PLIC's priority tree for all 31 sources; only the lines LiteX drives cross now, the rest 0 as in step 2.1; regenerated; **the second run met** (BRINGUP 17): WNS +0.256 ns (sys), the CPU's 50 MHz +0.622 ns, hold +0.025 ns, 46,315 LUTs, the PLIC 1,371 → 405 LUTs, 0.904 W; **on the board 2026-11-26, step 2.2 done** (BRINGUP 18): the banner `mmRISC-2 (RV64GC, CPU 50MHz) @ 100MHz`, DDR3-800 calibrated (bitslip 2, 9 ± 7 / 8 ± 6 taps), **`mem_test` of all 512 MiB OK**, 54.3 / 36.3 MiB/s | Memory test of 512 MiB |
| 2.3 | microSD on J3; RGMII with the RTL8211E. **Generated 2026-11-26** (`LitexSystem/docs/BRINGUP.md` 19): `build_soc.sh` with `--with-sdcard` (the PHY without the card reset, its registers in the I/O blocks) and `--with-ethernet --eth-dhcp` (added in `nexys_video_target.py`), the TFTP server 192.168.0.42; interrupts uart 0, timer0 1, ethmac 2, sdcard 3, each through its own `MultiReg`; the SD card's DMA on the CPU's DMA bus; the demo for mmRISC-2's map (`build_demo.sh LitexSystem/build mm2`); **Vivado met 2026-11-26** (BRINGUP 20): WNS +0.117 ns (inside the CPU, its address translation), sys +0.455 ns, Ethernet +0.851 ns, hold +0.017 ns; 48,995 LUTs, 108.5 BRAM tiles, 1.112 W; **on the board 2026-11-26, step 2.3 done** (BRINGUP 21): `eth_dhcp` 192.168.0.10, `netboot mm2.json` loads the demo by TFTP (1 Gb/s link), `sdcardboot` and the BIOS's own boot load it from the card; DHCP runs only in the boot sequence's network step or by `eth_dhcp`; the BIOS's Memspeed write 35.0 MiB/s (step 2.2: 51.7): **not the DRAM** (BRINGUP 22): the BIOS runs from LiteX's ROM, which mmRISC-2 fetches uncached word by word through the crossing (about 14 CPU cycles each), and the write loop moved to span 3 words instead of 2; DRAM's own speed needs a program in the main RAM (2.5) | BIOS boots from the SD card; TFTP and DHCP at 1 Gb/s |
| 2.4 | JTAG / cJTAG on JA, switches and LEDs (`Doc/BOARD.md` 7, 8). **Generated 2026-11-26** (`LitexSystem/docs/BRINGUP.md` 23): `--cpu-jtag pmoda` (JA1-JA4, JA7, JA8 at AB22, AB21, AB20, AB18, Y21, AA21, LVCMOS33 in bank 14), SW3 cJTAG and SW2 authentication as LVCMOS12, the status on LD0-LD3 (halted, running, dmactive, cJTAG online), the LED chaser on LD4-LD7; TCK and TMSC asynchronous to sys and to the CPU's clock; `scripts/jtag_check.tcl` for this SoC's identifier; **Vivado met 2026-11-28** (BRINGUP 24): WNS +0.129 ns (the CPU), sys +0.138 ns, hold +0.007 ns, JTAG TCK +40.9 ns, no path between the JTAG clocks and the others; 50,683 LUTs, 1.072 W; the author's adapter has no nSRST: `LitexSystem/openocd/nexys_jtag.cfg`, `nexys_cjtag.cfg` with `reset_config none` (BRINGUP 25; reset through `ndmreset`); **on the board 2026-11-28, step 2.4 done** (BRINGUP 26): `jtag_check.tcl` PASS in all 4 combinations, a wrong key rejected, `reset halt` / `resume` / `step` / `reg pc` by hand | `jtag_check.tcl` PASS in the 4 combinations |
| 2.5 | Bring-up record; DRAM latency measured through the crossing, fed back to the simulation's memory model. **Measured 2026-11-28** (`LitexSystem/docs/BRINGUP.md` 27): `software/dramlat` (a pointer chase from the main RAM, the BIOS's `mem_speed` measuring the ROM's fetch, BRINGUP 22) on mmRISC-2: D$ hit 2.12, L2 hit 11.00, DRAM 32.2 (random) / 27.9 (in order) cycles a load at 50 MHz: a DRAM miss costs 21.2 / 16.9 cycles over an L2 hit; the same chase on `OOO_CPU` calibrates `tb_core`'s model (memory adds its mean + 0.5): `-mspread` added, `run_coremark.sh` from `-mlat 25` (25 to 45) to **`-mlat 16 -mspread 5`** (16 to 21; the chase 19.0 over an L2 hit); CoreMark 8.244 → **8.249**; seen on the way: `OOO_CPU`'s D$ miss that hits the L2 costs about 42 cycles (mmRISC-2 11); **looked into 2026-11-28** (`Plan/OOC.md` 29.108): every load's D$ miss replays at its commit (flush and refetch, 13 of the 43), port 1's misses go round through port 0 (6), one miss in flight; a sequential read 41.4 MiB/s (mmRISC-2 54.6); Linux's boot 820,849 replays, about 7.5 % of its cycles in their flushes; options A (the miss path, −15) to D (as it is) | |
| 2.6 | mmRISC-3 in place of mmRISC-2 (after S1-C), the same 50 MHz and crossings; whole-chip timing. **Generated 2026-11-28** (`LitexSystem/docs/BRINGUP.md` 28): `RTL/CPU/TOP/CPU_TOP` (`OOO_CPU`, `DBG_TOP`, the start, a DMA port through the D$, coherent; `SIM/TOP` PASS, OpenOCD's 50 checks through it PASS), `LitexSystem/cpu/mmrisc3` (the memory bus split: main RAM to LiteDRAM, the ROM's lines onto the SoC bus, anything else DECERR at once, since the core fetches speculatively and the first simulation hung on a fetch of address 0), `CPU=mmrisc3 build_soc.sh` into `build3/`; the BIOS on mmRISC-3 in simulation (`LitexSystem/sim/run_sim.sh`) to `litex>` (Memtest OK, `help` answered): PASS; **the first Vivado run 2026-11-28** (BRINGUP 29): the chip fits, 114,778 LUTs (85.3 %) and 313 block RAM tiles (85.8 %) after synthesis, WNS +0.383 ns estimated; stopped at a DRC (a LUT1 synthesis put on the inout TMS pad, which LiteX had marked dont_touch for its clock constraint): TMSC's clock moved onto the IOBUF's input net; Vivado again next; **the second run 2026-11-29** (BRINGUP 30): routed, 113,251 LUTs (84.6 %), slices 92.2 %, every clock met but the CPU's: **WNS −0.443 ns** (238 endpoints) from the router's congestion (+0.006 ns after placement), the worst paths spread over the core; flat kept (a CPU locked from its out-of-context run would leave LiteX and the DDR3 PHY only scattered holes); proposed: A congestion directives, B the L2's read data from a register; **A and B made 2026-11-29** (BRINGUP 31, `Plan/OOC.md` 29.110: `CPU_L2`'s R channel from registers, the same to the cycle; Explore / AltSpreadLogic_high / AggressiveExplore for mmrisc3; 29.108's miss path left for after S2); **the third run 2026-11-29** (BRINGUP 32, `Plan/OOC.md` 29.111): **every timing constraint met**, the CPU's WNS +0.218 ns (sys +0.394 ns, hold +0.014 ns), 113,157 LUTs (84.6 %), 313 block RAM tiles, slices 94.5 %, 2 h 01 min; **gate S2 passed 2026-11-29** (BRINGUP 33, `Plan/OOC.md` 29.112): the BIOS on the board with mmRISC-3, LiteDRAM calibrated, Memtest OK, `litex>`; Memspeed 16 MiB write 54.0 / read 70.8 MiB/s (about 43 cycles a line, faster than the simulation's model gives a DRAM stream); **step 2.6 done**; the board checks on mmRISC-3 before Linux prepared (BRINGUP 34: `dramlat` for RV64, the SD card, TFTP, the debug port); **`dramlat` on the board** (BRINGUP 35, `Plan/OOC.md` 29.113): the simulation's memory model within about 1 cycle of the board (an L2 hit about 40 cycles, the DRAM 60.5; mmRISC-2 11 and 32), a stream 44.2 MiB/s (mmRISC-2 54.6); **the SD card, Ethernet and the debug port on mmRISC-3** (BRINGUP 36): the author's run OK, the SD card and Ethernet again from this VM (`scripts/board_check.py`): PASS | **Gate S2**: BIOS on the board with mmRISC-3 |

### Step 3: Linux

| # | Work | Done when |
|---|---|---|
| 3.1 | OpenSBI, device tree (512 MiB, the new CSR map), kernel with LiteEth / LiteSDCard (first on mmRISC-2, after 2.4). **Prepared 2026-11-29** (`LitexSystem/docs/BRINGUP.md` 37): mmRISC-2's kernel, OpenSBI and BusyBox; `software/boot/mmrisc3_nexys.dts`, `scripts/build_linux.sh`, `scripts/linux_check.py`; A the initramfs by TFTP, B the root on the card, C everything from the card; **A done 2026-11-29** (BRINGUP 38): Linux to BusyBox's shell on the board at the first try, Ethernet, the SD card, reboot; **C done, the gate passed 2026-11-29** (BRINGUP 40): the card's first partition from the Mac, the BIOS boots it by itself, BusyBox's shell 6 s after `sdcardboot`, every check PASS with the cable reconnected (BRINGUP 41; the root in an initramfs from the card; the root on the card's ext4 left for later); open: the console's silence under a long run (BRINGUP 39) | Boot to BusyBox from J3 |
| 3.2 | Ethernet under Linux (DHCP, ping, TFTP, NFS or ssh), MAC address **Done 2026-11-29** (`LitexSystem/docs/BRINGUP.md` 38): DHCP, ping and TFTP under Linux (every board measurement fetches its binaries by TFTP); Debian has `openssh-server`; LiteEth's MAC address as LiteX sets it | Traffic on the RTL8211E |
| 3.3 | Debian 13 on the second partition; gcc on the board. **Prepared 2026-12-02** (`LitexSystem/docs/BRINGUP.md` 59): mmRISC-2's `build_debian.sh` / `sd_debian.sh` for mmRISC-3 (Debian 13.8, gcc 14.2.0-19), `sdcard_debian/` for the first partition, `coremark_onboard.sh` (the measured binaries byte for byte when built in the Debian root fs); **done 2026-12-02** (BRINGUP 60): Debian 13.8 runs on the board, CoreMark built there in 202 s (`-O2`) and 283 s (`-O3 ... -flto`), validated (8.090 / 8.499 there: the load wait table, never cleared, filled by the programs run before; a fresh configuration gives 8.197 / 8.828, BRINGUP 65; since BRINGUP 66 the table is swept clean every 5.2 ms, `WT_SWEEP` 10, and the board's `CPU_TOP` has no recorder) | CoreMark built on the board |
| 3.4 | CoreMark under Linux; 120-minute stress test (memory, Ethernet, SD at once). **CoreMark measured 2026-11-29** (`LitexSystem/docs/BRINGUP.md` 42): **8.189 CoreMark/MHz** under Linux on the board (gcc 14, `-O2`, Zba/Zbb/Zbs/Zicond: the simulation's 8.249 build, −0.7 %); `-O3 ... -flto` 8.824; mmRISC-2's `-O2` binary 6.736 (its board 2.794); **the stress test's 10-minute trial** (BRINGUP 43): no data error, but a 24-minute freeze in the kernel's timer tick (interrupts masked, `stimecmp` disarmed), back by itself; the 120-minute run held until it is understood; **looked into 2026-11-29** (BRINGUP 44, `Plan/OOC.md` 29.122): a cacheable load at the ROB's head (`__fstate_restore`, interrupts masked) never completes until a debug halt flushes it: a fault in `OOO_LSU4` / `OOO_DMISS2` under the stress mix (the SD card's DMA through the D$); next the workers one at a time, a `CPU_TOP` bench with DMA, the fix and a Vivado run; **the bench made 2026-11-30** (BRINGUP 45, `Plan/OOC.md` 29.123, `SIM/STRESS`): no stall in 1.8 billion cycles (the stuck load not reproduced yet); found and fixed a device load flushed by an interrupt with its access out (read twice, its late answer taken by the next one: `OOO_LSU4`'s `uc_hold`), the regression all PASS; **the Vivado run 2026-11-30** (BRINGUP 46): the CPU's clock missed by 0.553 ns on the front end's next-PC loop (the fix's paths not among them; placement's spread at 94.5 % of the slices); `build3` for the fifth run with synthesis `AlternateRoutability` (BRINGUP 47): **met timing 2026-11-30** (BRINGUP 48: CPU +0.193 ns, sys +0.147 ns, 1 h 30 min); the board's stress test with it next; **on the board 2026-11-30** (BRINGUP 49): Linux 14/14, but the 120-minute stress test froze 34 times at cacheable loads at the ROB head (S mode, interrupts masked; 7 kernel places), not timing; `SIM/STRESS` made like them (640M cycles) does not reproduce it; an on-chip recorder proposed; **the recorder built 2026-11-30** (BRINGUP 50: `OOO_REC`, read through the DM's custom registers without a halt; `build3` for the sixth run); **the sixth run met timing 2026-12-01** (BRINGUP 51: CPU +0.314 ns, sys +0.492 ns, slices 95.5 %, the recorder 289 LUTs and one RAMB36); the board with the recorder next; **on the board with the recorder 2026-12-01** (BRINGUP 52): 87 freezes in 81 minutes, every one a load whose walk was asked while `OOO_PTW` waited for a cancelled walk's read (`S_DROP`) after a flush, dropped, and never followed by an event; the last with a non-speculative load, which no halt could end; fixed (`OOO_PTW`'s `ended`: a walk's end with no answer an event for the LSU), `SIM/STRESS` now checks that event (HEAD's RTL fails it in every seed tried); **the seventh run met timing 2026-12-02** (BRINGUP 53: CPU +0.016 ns, only after the post-route `phys_opt_design`, the router 8 h; slices 94.9 %); **gate S3 passed 2026-12-02** (BRINGUP 54): the 120-minute stress test PASS on that bitstream (mem 268/268, sd 479/479, net 56/56, no kernel message of trouble), `jiffies` moving every second for 2 hours and the recorder never frozen; with CoreMark's 8.189 (BRINGUP 42), step 3.4 done; **CoreMark again on that bitstream 2026-12-02** (BRINGUP 55): 8.187 (`-O3 ... -flto` 8.818), both of the gate's conditions on one bitstream; **the official figures 2026-12-04** (BRINGUP 67 to 69): CoreMark **8.409** / **9.131**, Dhrystone 3.953 / 5.087 DMIPS/MHz on the eighth bitstream | **Gate S3**: `-O2` ≥ 7.8, stress test PASS |

### Dependencies

- The board's order comes first (`Doc/BOARD.md` 10): step 1 does not need it, steps 2 and 3 do.
- **1.1 comes before any rework**: it decides the ports.
- 2.5's DRAM latency reaches 1.7. 2.6 needs S1-C.

---

## 6. Verification

Unchanged in kind: lock-step with Spike at every instruction, riscv-arch-test, bug injection into every block and the
glue, cycle comparison with the model. The core changes a piece at a time, each passing lock-step before the next; the
board's checks in step 2 run on mmRISC-2 first.

---

## 7. Decisions

| # | Item | State |
|---|---|---|
| R1 | Goal and clock | **Decided by the author, 2026-11-05: CoreMark/MHz first, the CPU at 50 MHz**; 100 MHz given up |
| R2 | Where CoreMark/MHz is measured | On the board under Linux (BusyBox by netboot); **the official figure is the best board run of each build** (the author, 2026-12-04) |
| R3 | Bring-up order | Recommended: stock LiteX, then mmRISC-2, then mmRISC-3 |
| R4 | DRAM clock | Recommended: LiteX at 100 MHz (DDR3-800), the CPU through crossings (`Doc/BOARD.md` 4). MIG only as a fallback |
| R5 | Ethernet speed | **1 Gb/s only** with LiteEth's RGMII (`Doc/BOARD.md` 6); a gigabit switch port is needed |
| R6 | Fusion | Off; +0.7 %, after S1-B if LUTs allow |
| R7 | ROB 64, 5 renamed | After S1-B, if LUTs allow: +1.5 %, +1.3 % |
| R8 | LiteX | Its Nexys Video target as the base (`Doc/BOARD.md` 2) |
| R9 | Load-use 1 at 33.3 MHz | Not taken: +11 % CoreMark/MHz, −26 % CoreMark/s, a new structure. Open if the author wants the last of CoreMark/MHz |
| R10 | 66.7 MHz | Not a goal: −5.4 % CoreMark/MHz, +26 % CoreMark/s. Looked at when 50 MHz is complete and its margin measured |
| R11 | Working targets of section 2 | Accepted at gate S1-A, 2026-11-06 |
| R12 | The stall recorder and the wait table (the author, 2026-12-02) | The recorder off the board's build (`CPU_TOP` `REC` 0, kept in the benches); the load wait table swept clean (`WT_SWEEP` 10) (BRINGUP 66) |
| R13 | Power-on (the author, 2026-12-04) | The eighth bitstream in the Quad-SPI flash (`scripts/flash_nexys_video.sh`, BRINGUP 69) |

---

## 8. Risks

As of 2026-12-04 these are behind: the whole SoC fits (115,819 LUTs, 86.6 %; 95.2 % of the slices), the CPU clock closes with +0.624 ns, and the RTL gives 8.261 in simulation and 8.409 on the board against the target 8.0 / 7.8. The table is kept as it was planned.

| Risk | Effect | Counter |
|---|---|---|
| **The LUTs: about 106k against 107.7k**, loops 1 to 3 measured | Ports come down | Measured at S1-A; 3 ALUs, distributed queues, unified 16; the register file double-pumped |
| **The width does not close at 20 ns** though the depth is today's | A fallback of 4.5 | Measured first; today's core has little margin at 20 ns, but Vivado stops when met |
| **The rework is close to a new core** | Much time | Staged (1.2 to 1.5), lock-step throughout; the 2-wide core stays in git as a working base |
| The RTL falls further behind the model at this width | Margin lost: 8.0 needs × 0.92 of 8.68 | Cycle comparison by function |
| Load-use 2 with 2 ports | Loop 3 | Measured at 1.1. A copy of the D$'s arrays a port: 14 tiles of 365, so no port is taken from a load |
| A longer build | Slower iteration | Out-of-context runs of the loops; Vivado runs under x86 emulation here |
| Board concerns | `Doc/BOARD.md` 10 | |

---

## References

- `Doc/BOARD.md`, `Doc/UARCH.md`; `Plan/model/results/g50.txt`, `g200t.txt`, `g100.txt`; `Plan/CORE.md` 5.19 to 5.22; `Plan/OOC.md` 28, 29; `Plan/STRATEGY_100MHz.md`
- `Ref/` (not in the repository): the Nexys Video reference manual, schematic and constraints; DS180; UG586
