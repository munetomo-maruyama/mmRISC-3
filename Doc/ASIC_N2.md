# mmRISC-3's logic on TSMC N2: an estimate of its clock

[日本語](ASIC_N2_J.md)

- Date: 2026-12-04. A general estimate, not a design study: no synthesis for any ASIC process was run.
- The question (the author): if mmRISC-3, as it runs on a speed grade -1 FPGA at 50 MHz, were ported **with its logic
  as it is** to TSMC's 2 nm process (N2, the performance-oriented process), what clock could it reach? TSMC publishes
  the relative speed of each generation; can the estimate be built from that?
- Every figure not measured in this repository carries its source (section 7).

---

## 1. In short

| | Clock | CoreMark/s at `-O2` (8.409 / MHz) |
|---|---|---|
| Today: XC7A200T-1 (TSMC 28 nm HPL) | 50 MHz (measured, +0.624 ns to spare) | 420 (measured) |
| As an ASIC at 28 nm (FPGA to ASIC, × 3.0 to 4.6) | **150 to 230 MHz** | 1,260 to 1,930 |
| **As an ASIC on TSMC N2** (28 nm to N2, × 3.0 to 3.7 more) | **about 450 to 850 MHz, about 0.6 GHz in the middle** | **about 3,800 to 7,100** |

So the same RTL would run **roughly 9 to 17 times faster on N2** than on the FPGA: well under a gigahertz. The low
clock is not the process: it is how much work mmRISC-3 does in one cycle (section 4). Cores designed for ASICs reach
2.4 to 2.5 GHz on 7 nm and 12 nm (section 5).

---

## 2. The method: two steps

1. **FPGA to ASIC on the same process.** Kuon and Rose measured the same designs on a 90 nm FPGA (Altera Stratix II)
   and as 90 nm standard-cell ASICs: the FPGA's critical path was **roughly 3 to 4 times longer** (the journal
   paper [1]); the thesis gives **3.4 to 4.6 times on average**, hard memories and multipliers changing it little
   [1b]. The Artix-7 is made on **TSMC's 28 nm HPL** process [2]; the step assumes the same ratio holds there.
2. **28 nm to N2 by TSMC's published gains.** TSMC states each node's speed gain **at the same power** over the
   previous one; multiplied along the way from 28 nm to N2 they give the second factor (section 3).

The product, applied to the measured 50 MHz, is the estimate. Both factors are ratios measured on other designs
(benchmark circuits for [1], representative circuits for TSMC's figures), so the result is a range, not a number.

---

## 3. TSMC's gains from 28 nm to N2

Speed at the same power, as TSMC announced it (taken from the reports cited; TSMC's own technology pages did not give
their text to the tools used here):

| Step | Speed at the same power | Source |
|---|---|---|
| 28HPM → 16FF+ | **above 65 %** (or 70 % less power; about 2 × density) | [3] |
| (20SoC → 16FF+) | (40 %; shown for the record, not used: 28 → 20 has no figure here) | [3b] |
| 16FF+ → N7 | **about 30 %** (35 to 40 % from N16 to N7 in another report) | [4], [4b] |
| N7 → N5 | **15 %** (or 30 % less power) | [5], [5b] |
| N5 → N3 | **10 to 15 %**; N3E about 18 to 20 % over N5 | [6], [6b] |
| N3E → N2 | **10 to 15 %** (or 25 to 30 % less power) | [7], [7b] |

| | Low | Middle | High |
|---|---|---|---|
| The product 28 nm → N2 | 1.65 × 1.30 × 1.15 × 1.10 × 1.10 = **2.98** | 1.65 × 1.30 × 1.15 × 1.18 × 1.125 = **3.27** | 1.65 × 1.40 × 1.15 × 1.20 × 1.15 = **3.67** |

- The chain starts at 28HPM, TSMC's performance 28 nm process. The Artix-7's 28HPL is a lower-leakage variant chosen
  for power [2]; it is not faster than HPM, so starting from HPL the real gain would be at least this. The estimate
  is on the cautious side here.
- The gains are for the same power. At the same clock N2 would use far less power; at a higher voltage it could be
  faster. Neither is in the estimate.

---

## 4. What decides mmRISC-3's clock: its critical paths

The eighth run's worst setup paths of the CPU clock (20 ns, `LitexSystem/build3/gateware`, timing report):

| Path | Slack | Data path | Logic | Routing | Logic levels |
|---|---|---|---|---|---|
| `OOO_IQPL` (issue-queue payload) → `OOO_BUSY` | +0.624 ns | 19.30 ns | 2.78 ns (14 %) | 16.52 ns (86 %) | 15 (LUT 14, LUT RAM 1) |
| `OOO_IQ` entry → `OOO_BUSY` | +0.637 ns | 19.34 ns | 2.32 ns (12 %) | 17.02 ns (88 %) | 13 |
| `OOO_IQ` entry → `OOO_IQ` entry (wakeup) | +0.678 ns | 19.15 ns | 2.33 ns (12 %) | 16.82 ns (88 %) | 13 |
| uBTB's pc → `OOO_PTW` | +0.779 ns | 18.69 ns | 4.45 ns (24 %) | 14.24 ns (76 %) | 25 (4 carry chains) |

- **The longest loop is the issue queue's wakeup and select into the busy bits**, done in one cycle for 24 entries
  and 6 issues so that dependent µops issue back to back. That is the core of the "work per cycle" of
  `Doc/COMPARE.md`: it is kept in one cycle by design.
- **86 to 88 % of the delay is routing.** The design fills 95 % of the slices, and its paths cross the chip. In an
  ASIC the same logic is far more compact, so this kind of path gains at least as much as Kuon and Rose's average:
  the **upper part of the range** of step 1 is the more likely for these paths.
- **13 to 25 levels of 6-input LUTs per cycle** is a long cycle in any process. A LUT level stands for a few gates; an
  ASIC pipeline built for gigahertz puts a small fraction of this logic in a stage.

---

## 5. Why not gigahertz, and what would get there

- **The RTL is built for a 20 ns cycle.** At 50 MHz mmRISC-3 renames 4 and issues 6 a cycle with load-use 2, a
  1-cycle ALU and wakeup-select in one cycle (`Doc/STRATEGY.md` 4). Ported as it is, every such loop stays one cycle,
  and the clock is set by the longest of them.
- **Cores designed for ASICs reach gigahertz on older processes**: XuanTie C910 up to 2.5 GHz on 12 nm with a
  12-stage, 3-issue out-of-order pipeline; SiFive P550 about 2.4 GHz on 7 nm with 13 stages, 3 wide
  (`Doc/COMPARE.md` [7], [8]). Their pipelines split what mmRISC-3 does in one stage into several.
- **To approach such clocks** mmRISC-3 would need re-pipelining: wakeup and select split or speculated, more stages
  in the front end and the rename, the 128 KB L1 caches accessed over more cycles (or made smaller), the register
  file and the issue queue as ASIC register files, not LUT RAM. That is a redesign. Its CoreMark/MHz would fall with
  the longer pipeline (more cycles a misprediction, longer load-use), so the gain is not the clock ratio alone.
- **The memories change too.** The block RAMs and LUT RAMs become SRAM macros and register files with their own
  access times. CoreMark fits the L1 caches, but DRAM, the same nanoseconds away, would be about 12 times more cycles
  away at 0.6 GHz than at 50 MHz, and programs that miss would lose more per cycle than on the FPGA.

---

## 6. What the estimate leaves out

- The FPGA-to-ASIC ratio is from 2007 and a 90 nm FPGA [1]; it is assumed to hold for a 28 nm Artix-7.
- TSMC's gains are for its representative circuits at the same power, not for this design; each step's figure is the
  advertised one.
- No ASIC synthesis, placement or timing was run; the corner (voltage, temperature), the standard-cell library, the
  physical design and the SRAMs' timing would each move the result.
- Power, area and cost are not estimated.

---

## 7. Sources

Accessed 2026-12-04.

- [1] I. Kuon, J. Rose, "Measuring the Gap Between FPGAs and ASICs", IEEE Transactions on Computer-Aided Design of Integrated Circuits and Systems, vol. 26, no. 2, February 2007 (critical-path delay ratio roughly 3 to 4). https://www.eecg.utoronto.ca/~jayar/pubs/kuon/kuontcad06.pdf
- [1b] I. Kuon, "Measuring and Navigating the Gap Between FPGAs and ASICs", thesis, University of Toronto (on average 3.4 to 4.6 times slower at 90 nm). https://utoronto.scholaris.ca/items/2f7aea0d-494b-49a1-a331-1fac7caa6577/full
- [2] Xilinx, "7 Series FPGAs Data Sheet: Overview" (DS180: 28 nm high-k metal gate HPL process); EE Journal on Xilinx's choice of TSMC's 28 nm HPL. https://eng.auburn.edu/~nelson/courses/elec4200/FPGA/ds180_7Series_Overview.pdf ; https://www.eejournal.com/article/2010062501-xilinx/
- [3] STATNANO product entry for TSMC 16FF+ ("above 65 percent higher speed, around 2 times the density, or 70 percent less power than its 28HPM technology"). https://product.statnano.com/product/6775/16ff-(finfet-plus)
- [3b] TechPowerUp, "TSMC 16FinFET Plus Process Achieves Risk Production Milestone" (2014: 40 % faster than 20SoC, or 50 % less power). https://www.techpowerup.com/207127/tsmc-16finfet-plus-process-achieves-risk-production-milestone
- [4] TSMC, HPC platform / advanced technology page (N7: about 30 % speed at the same power versus 16FF+, as quoted in search results). https://www.tsmc.com/english/dedicatedFoundry/technology/platform_HPC_tech_advancedTech
- [4b] WikiChip Fuse, "TSMC Talks 7nm, 5nm, Yield, And Next-Gen 5G And HPC Packaging" (35 to 40 % from N16 to N7). https://fuse.wikichip.org/?p=2567
- [5] Tom's Hardware, "TSMC Dishes on 5nm and 3nm Process Nodes, Introduces 3DFabric Tech" (N5: up to 15 % more performance at the same power, or 30 % less power). https://www.tomshardware.com/news/tsmc-5nm-4nm-3nm-process-node-introduces-3dfabric-technology
- [5b] IEEE Spectrum, "TSMC 5-nanometer process" (15 % performance or 30 % power, not both). https://spectrum.ieee.org/tsmc-5-nanometer-process
- [6] AnandTech, "TSMC Details 3nm Process Technology: Full Node Scaling for 2H22 Volume Production" (N3: 10 to 15 % at the same power versus N5). https://www.anandtech.com/show/16024
- [6b] TSMC's later material on N3E (about 20 % speed versus N5), as in [4]; Cadence Breakfast Bytes on N3's HPC library (15 % over N5). https://community.cadence.com/cadence_blogs_8/b/breakfast-bytes/posts/tsmc-report
- [7] Tom's Hardware, "TSMC Reveals 2nm Node: 30% More Performance by 2025" (N2: 10 to 15 % at the same power, or 25 to 30 % less power, versus N3E; the 2022 Technology Symposium). https://www.tomshardware.com/news/tsmc-reveals-2nm-fabrication-process
- [7b] Tom's Hardware, "TSMC begins quietly volume production of 2nm-class chips ..." (up to 15 % at the same power). https://tomshardware.com/tech-industry/semiconductors/tsmc-begins-quietly-volume-production-of-2nm-class-chips-first-gaa-transistor-for-tsmc-claims-up-to-15-percent-improvement-at-iso-power
- mmRISC-3's figures: `LitexSystem/docs/BRINGUP.md` 67 (the eighth run), its timing report; `Doc/COMPARE.md` for the other cores.
