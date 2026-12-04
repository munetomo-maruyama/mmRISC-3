# mmRISC-3 against other cores: a comparison and where it stands

[日本語](COMPARE_J.md)

- Date: 2026-12-04 (the eighth bitstream, `LitexSystem/docs/BRINGUP.md` 67 to 69)
- mmRISC-3's own figures are this repository's measurements. **Every figure of another core carries its source**
  (the numbers in brackets, section 6). Where sources disagree, the range and both sources are given.

---

## 1. How to read the numbers

CoreMark/MHz and DMIPS/MHz divide a score by the clock, so they compare **work per cycle**, not speed. They depend on
much besides the core, and the figures below were not measured the same way:

| What differs | Why it matters |
|---|---|
| The compiler and its flags | `-O2` against `-O3` with unrolling and inlining moves CoreMark by 10 to 20 % on the same core (mmRISC-3: 8.409 against 9.131). Some published figures use flags CoreMark's rules do not allow for an official score ([2]: "-O3 and so many more random flags"; [6]: SiFive's U54 2.87 "with more compiler optimization than is strictly allowed") |
| The ISA extensions | mmRISC-3's builds use Zba / Zbb / Zbs / Zicond; RV32IM, RV64GC and Arm code run different instruction counts for the same work |
| Who measured, and how | vendor claims, simulation (SonicBOOM on FireSim [1]), bare metal or Linux, silicon. Independent measurements are often lower than the vendor's (U74: 4.9 claimed [5], 2.63 measured on a board by a user [5b]) |
| The clock | a core at 50 MHz sees memory a few tens of cycles away; at 2 GHz it is hundreds. CoreMark and Dhrystone fit in the L1 caches, so this matters less for them than for real programs |
| Dhrystone | it rewards inlining and string handling by the compiler, and Arm states no official DMIPS/MHz for the Cortex-A53 [11b] |

So the tables give **orders of magnitude and positions**, not a ranking to two decimals.

---

## 2. mmRISC-3 in brief

| Item | mmRISC-3 (this repository) |
|---|---|
| ISA | RV64GC + Zba / Zbb / Zbc / Zbs / Zicond / Zicboz and others, M / S / U, Sv39; runs Linux (BusyBox, Debian 13) |
| Core | **out of order**, fetch 32 bytes, decode / rename / commit **4 a cycle, 6 issues** (4 ALUs, 2 load / store ports), ROB 48, issue queue 24, LQ / SQ 16, 80 physical registers, load-use 2; FPU renamed (mmRISC-2's pipelined FPU) |
| Prediction | uBTB, TAGE per 32-byte block, BTB 256, RAS 16 |
| Caches | **L1 I$ 128 KB, D$ 128 KB** (8 ways), L2 512 KB |
| Implementation | soft core on an AMD Artix-7 **XC7A200T-1** (speed grade -1), **50 MHz**, LiteX SoC at 100 MHz; `OOO_CPU` 108,316 LUTs, 284.5 block RAM tiles (the whole SoC 86.6 % of the LUTs, 95.2 % of the slices) |
| CoreMark/MHz | **8.409** (`-O2`), **9.131** (`-O3` + unrolling, inlining, `-flto`); gcc 14.2; on the board under Linux, the best of the runs; 8.261 in RTL simulation |
| DMIPS/MHz | **3.953** (`-O2`), **5.087** (`-O3`); Dhrystone 2.2, its files compiled apart, no `-flto` |
| CoreMark/s | 420.5 (`-O2`), 456.6 (`-O3` ...) at 50 MHz |

---

## 3. Work per cycle

Sorted within each group by CoreMark/MHz as published. "OoO" is out of order; "—" is not published or not found.

| Core | Kind | ISA | Pipeline | Implemented as | CoreMark/MHz | DMIPS/MHz | Source |
|---|---|---|---|---|---|---|---|
| **mmRISC-3** | open (this repo), soft core | RV64GC + B, Zicond | **OoO, 4-wide rename, 6 issues** | Artix-7 -1, 50 MHz | **8.409** / 9.131 | **3.953** / 5.087 | this repository (board) |
| mmRISC-2 Rev.02 | open (predecessor), soft core | RV64GC (+ Zba / Zbb) | in order, 1 issue, 8 stages | Artix-7 (Arty A7-100T), 50 MHz | 2.794 (3.034 fastest flags) | 1.501 (1.545) | [14] |
| SonicBOOM (BOOMv3) | open, academic | RV64GC | OoO, up to 4-wide fetch, 8-wide issue configuration | synthesized at 1 GHz (FinFET); measured on FireSim | 6.15 (4.9 without its SFB optimization) | 3.93 | [1] |
| NaxRiscv | open, soft core | RV32IMA / RV64 | OoO, 2 decode, 2 ALUs (the high-performance configuration) | Artix-7 -3: RV32 155 MHz, RV64 137 MHz | 5.02 (RV32), 4.94 (RV64); "-O3 and so many more random flags" | — | [2] |
| CVA6 (Ariane) | open | RV64GC | in order, 1 issue, 6 stages | ASIC and FPGA | 2.83 (simulation, [4]); 1.98 measured on silicon (Headsail) [4b] | — | [4], [4b] |
| VexRiscv | open, soft core | RV32IM | in order, 5 stages | FPGA | 2.30 (full) to 2.70 ("max dmips/mhz") | 1.21 to 1.44 | [3] |
| XuanTie C910 (XT-910) | commercial | RV64GC (+ extensions) | OoO, 3 issues, 12 stages | 12 nm, up to 2.5 GHz | 7.1 (vendor claim; the same paper also says "up to 5.1") | — | [7] |
| SiFive U74 | commercial | RV64GC | in order, 2 issues, 8 stages | silicon (e.g. JH7100 / JH7110), 1 to 1.5 GHz | 4.9 at launch, 5.7 later (vendor); 2.63 to 3.3 measured by users on a board | 2.5 (launch), 3.2 (later) | [5], [5b] |
| SiFive U54 | commercial | RV64GC | in order, 1 issue, 5 stages | silicon (e.g. PolarFire SoC) | 2.75 (vendor); 3.128 bare metal, 3.125 under Linux (Microchip) | 1.7 (vendor); 1.714 (Microchip) | [6], [6b] |
| SiFive P550 | commercial | RV64GC | OoO, 3-wide, 13 stages | 7 nm, about 2.4 GHz | — (SPECint2006 8.65 / GHz, vendor) | — | [8] |
| XiangShan Kunminghu | open, academic | RV64 (application class) | OoO | RTL simulation at 3 GHz | — (SPECint2006 44.0 at 3 GHz, about 14.7 / GHz) | — | [9] |
| Arm Cortex-A76 | commercial | Armv8.2-A | OoO, 4-wide decode | silicon (GHz) | — | 6.4 | [11] |
| Arm Cortex-A72 | commercial | Armv8-A | OoO, 3-wide decode | silicon (GHz; e.g. Raspberry Pi 4) | — | 4.7 to 6.3 | [11] |
| Arm Cortex-A55 | commercial | Armv8.2-A | in order, 2-wide | silicon | — (SiFive and T-Head compare their 4.9 to 5.1 with it [5], [7]) | 2.65 (estimated) | [11] |
| Arm Cortex-A53 | commercial | Armv8-A | in order, 2-wide | silicon | — | 2.24 (no official Arm figure [11b]) | [11], [11b] |
| Arm Cortex-M7 | commercial, microcontroller | Armv7E-M (32-bit) | in order, 2 issues, 6 stages | silicon (e.g. STM32F7) | 5.01 | 2.14 (2.55, 3.23 with other compiler settings) | [10], [10b] |
| AMD MicroBlaze | commercial, soft core | MicroBlaze (32-bit) | in order | Artix-7 -3, 181 to 203 MHz | — | 1.38 (Real-Time / Applications), 1.09 (Microcontroller) | [12] |
| Intel / Altera Nios V/m | commercial, soft core | RV32IA | in order, pipelined | Cyclone 10 | 0.49 | 0.63 | [13] |

---

## 4. FPGA soft cores in absolute terms

Per-cycle figures hide the clock. Among cores built for FPGAs, the score a second and the logic spent on it:

| Core | Device | Clock | LUTs | CoreMark/MHz | CoreMark/s (score × clock) | Source |
|---|---|---|---|---|---|---|
| **mmRISC-3** (RV64GC, OoO, caches 128 + 128 + 512 KB) | XC7A200T **-1** | **50 MHz** | 108,316 (`OOO_CPU`) | 8.409 | **420** (measured) | this repository |
| NaxRiscv RV64 (OoO) | Artix-7 **-3** | 137 MHz | — | 4.94 | about 677 (my arithmetic) | [2] |
| NaxRiscv RV32 (OoO) | Artix-7 **-3** | 155 MHz | 13,300 | 5.02 | about 778 (my arithmetic) | [2] |
| mmRISC-2 (RV64GC, in order) | XC7A100T -1 | 50 MHz | 50,301 (whole SoC) | 2.794 | 140 | [14] |
| VexRiscv (RV32IM, in order) | FPGA | — | — | 2.30 to 2.70 | — | [3] |
| MicroBlaze (32-bit, in order) | Artix-7 -3 | 181 MHz | — | — | — (1.38 DMIPS/MHz, about 250 DMIPS) | [12] |

The speed grade matters: -3 parts are faster than the -1 part on the Nexys Video. mmRISC-3 is measured on the board
under Linux; NaxRiscv's figures are from its documentation with its own flags.

---

## 5. Where mmRISC-3 stands

**Work per cycle: high.** At 8.4 CoreMark/MHz (`-O2`) mmRISC-3 does more work per cycle than every core in section 3
that publishes a CoreMark/MHz figure. That includes the open out-of-order cores (SonicBOOM 6.15, NaxRiscv about 5) and
commercial RISC-V cores (C910's claimed 7.1, U74's 4.9 to 5.7). At about 3 times mmRISC-2's 2.794, it is in the range
vendors use for wide out-of-order application cores. Its Dhrystone at `-O2` (3.95) is at SonicBOOM's level (3.93),
below the Cortex-A72's 4.7 to 6.3 (whose compiler settings are not given).

**Why the per-cycle figure is high, and what it does not show.**
- **A low clock buys a lot per cycle.** At 50 MHz a load uses its data 2 cycles later and an ALU result is ready the
  next cycle, with 4 renames and 6 issues a cycle. A core at 2 to 3 GHz needs a deeper pipeline for the same width.
  In time per iteration mmRISC-3 is far slower: about 2.4 ms per CoreMark iteration, against tens to hundreds of
  microseconds for the GHz cores (for example the U74's 2.63 measured at 1.5 GHz [5b] is about 0.25 ms).
- **The caches are large for the clock.** 128 KB L1 caches answer CoreMark and Dhrystone entirely, and DRAM is about
  32 cycles away at 50 MHz. At GHz clocks memory costs ten times more cycles.
- **CoreMark was the target.** The micro-architecture was chosen by a model and simulation on CoreMark: TAGE per
  32-byte block, the wait table, the issue queue. On this core one build moves by about ±1.7 % with where its code
  lands (BRINGUP 57). No SPEC CPU or other broad workload has been measured, so mmRISC-3 has no figure to compare with
  the P550's SPECint2006 8.65 / GHz or XiangShan's about 14.7 / GHz [8], [9].
- **The flags are mmRISC-3's own best.** The `-O2` build uses Zba / Zbb / Zbs / Zicond; the official figure is the best
  of several runs, which vary by up to 2 % downwards.

**Among FPGA soft cores: per cycle ahead, per second behind the fastest, in far more logic.**
- mmRISC-3's 420 CoreMark/s at 50 MHz is about 3 times mmRISC-2's and below the roughly 680 to 780 that NaxRiscv's
  figures give at 137 to 155 MHz on a faster -3 part. NaxRiscv was designed for "a (relatively) low area usage and high
  fmax (not the best IPC)" [2]; mmRISC-3 takes the other end, IPC first at a fixed 50 MHz.
- `OOO_CPU` takes about 108k LUTs, against NaxRiscv RV32's 13.3k. Much of that is the 64-bit datapath, the FPU, the
  MMU, the debug logic, the PMU and the large caches' tag and control logic, but the out-of-order width is the largest
  part. mmRISC-3 needs a large FPGA (XC7A200T, 95 % of the slices); it does not fit an Artix-7 100T.
- mmRISC-3 runs a full Linux distribution (Debian 13, building with gcc on the board) on its out-of-order 64-bit core,
  measured on a board, verified in lock-step with Spike at every instruction and stressed for 120 minutes. This
  document did not survey which other soft cores do the same.

**In short.** mmRISC-3 is a wide out-of-order RV64GC core that trades clock for work per cycle. Its CoreMark/MHz and
DMIPS/MHz stand with or above application-class cores, but these figures come from a 50 MHz FPGA core with large
caches, tuned for CoreMark, and its absolute speed is that of a soft core. As a demonstration of what an
out-of-order micro-architecture can do per cycle on a mid-range FPGA, and as an open, verified, Linux-capable design,
it is strong; as a fast processor it is not, and its broader performance (SPEC-like workloads) is not measured.

---

## 6. Sources

Accessed 2026-12-04. Vendor figures are the vendor's claims unless noted.

- [1] J. Zhao, B. Korpan, A. Gonzalez, K. Asanović, "SonicBOOM: The 3rd Generation Berkeley Out-of-Order Machine", CARRV 2020: Table 1 (DMIPS/MHz 3.93), sections 4 and 7 (6.15 CoreMark/MHz with SFB, 4.9 without; 1 GHz; FireSim). https://people.eecs.berkeley.edu/~krste/papers/SonicBOOM-CARRV2020.pdf
- [2] NaxRiscv documentation, "Performance and Area". https://spinalhdl.github.io/NaxRiscv-Rtd/main/NaxRiscv/performance/index.html ; NaxRiscv introduction (design goals). https://spinalhdl.github.io/NaxRiscv-Rtd/main/NaxRiscv/introduction/index.html
- [3] SpinalHDL, VexRiscv README (performance of its configurations). https://github.com/SpinalHDL/VexRiscv
- [4] arXiv 2505.03762 (2025), on the superscalar CVA6S / CVA6S+: CVA6 2.83 CoreMark/MHz. https://arxiv.org/html/2505.03762v2 ; CVA6 repository (6-stage, single issue, in order). https://github.com/openhwgroup/cva6
- [4b] Tampere University thesis, "Performance Comparison of Academic and Commercial RISC-V Systems-on-Chip" (Headsail's CVA6: 1.98 CoreMark/MHz). https://trepo.tuni.fi/handle/10024/231182
- [5] CNX Software, "SiFive 7 Series RISC-V cores: E76, S76, U74" (2018-11-02): 2.5 DMIPS/MHz, 4.9 CoreMark/MHz. https://www.cnx-software.com/2018/11/02/sifive-7-series-risc-v-cores-e76-s76-u74/ ; LinuxGizmos on the later Essential U74 (5.7 CoreMark/MHz, 3.2 DMIPS/MHz). https://linuxgizmos.com/sifive-adds-mid-range-essential-6-series-risc-v-cores-including-two-linux-ready-models/
- [5b] SiFive forums, "Coremark benchmark degradation on HiFive Unmatched" (a user's measurements, 2.63 at 1.5 GHz). https://forums.sifive.com/t/coremark-benchmark-degradation-on-hifive-unmatched/5193
- [6] CNX Software, "SiFive U54-MC Coreplex ..." (2017-10-06): 1.7 DMIPS/MHz, 2.75 CoreMark/MHz. https://www.cnx-software.com/2017/10/06/sifive-u54-mc-coreplex-is-the-first-linux-ready-risc-v-based-64-bit-quad-core-application-processor/ ; SiFive forums, "DMIPS/MHz for FU540" (2.87 with more optimization). https://forums.sifive.com/t/dmips-mhz-for-fu540/4464
- [6b] Microchip, "PolarFire SoC Benchmarking", summary of results (U54: 1.714 DMIPS/MHz, 3.128 / 3.125 CoreMark/MHz). https://onlinedocs.microchip.com/oxy/GUID-8CA810D1-5A91-4A25-B308-E300BB856CF7-en-US-3/GUID-2349E843-0F6A-4F45-B491-E4E38CD6F94F.html
- [7] Alibaba T-Head's paper on the XuanTie-910 (XT-910), ISCA 2020 (12-stage, 3-issue out of order, 12 nm, up to 2.5 GHz; 7.1 and "up to 5.1" CoreMark/MHz). https://ftp.libre-soc.org/466100a052.pdf ; LinuxGizmos, "RISC-V gains new performance leader with Alibaba's 16-core XT-910" (7.1 CoreMark/MHz claimed). https://linuxgizmos.com/risc-v-gains-new-performance-leader-with-alibabas-16-core-xt-910/
- [8] SiFive press release, "SiFive Performance P550 Core Sets New Standard as Highest Performance RISC-V Processor IP" (SPECint2006 8.65 / GHz, SiFive's internal measurement). https://www.sifive.com/press/sifive-performance-p550-core-sets-new-standard-as-highest ; Chips and Cheese, "Inside SiFive's P550 Microarchitecture" (3-wide OoO, 13 stages). https://chipsandcheese.com/p/inside-sifives-p550-microarchitecture
- [9] XiangShan, Hot Chips 2024 slides (Kunminghu: SPECint2006 44.00 at 3 GHz, RTL simulation; the per-GHz figure is this document's arithmetic). https://www.hc2024.hotchips.org/assets/program/conference/day2/29_HC2024.ChineseAcademy.XiangShan.Kaifan.final.pdf
- [10] Arm, Cortex-M7 Processor Datasheet (5.01 CoreMark/MHz). https://www.arm.com/-/media/Arm%20Developer%20Community/PDF/Processor%20Datasheets/Arm-Cortex-M7-Processor-Datasheet.pdf
- [10b] Arm news, "ARM Supercharges MCU Market with High Performance Cortex-M7 Processor" (2014: 2.14 / 2.55 / 3.23 DMIPS/MHz). https://arm.com/company/news/2014/09/arm-supercharges-mcu-market-with-high-performance-cortex-m7-processor
- [11] Wikipedia, "Comparison of ARM processors" (DMIPS/MHz and pipeline of the Cortex-A cores, with its own references; a secondary source). https://en.wikipedia.org/wiki/Comparison_of_ARM_processors
- [11b] Arm Community, "Inquire about the official DMIPS/MHz value for Cortex-A53" (no official value on Arm's site). https://community.arm.com/support-forums/f/architectures-and-processors-forum/55797/inquire-about-the-official-dmips-mhz-value-for-cortex-a53
- [12] AMD, MicroBlaze processor page (performance metrics, Vivado 2023.2: 1.09 / 1.38 DMIPS/MHz, Fmax by device). https://www.amd.com/en/products/software/adaptive-socs-and-fpgas/microblaze.html
- [13] Intel, Nios V Processor Reference Manual 24.3, "Processor Performance Benchmarks" (Nios V/m: 0.63 DMIPS/MHz, 0.49 CoreMark/MHz). https://www.intel.com/content/www/us/en/docs/programmable/683632/24-3/processor-performance-benchmarks-30578.html
- [14] mmRISC-2 README (2.794 CoreMark/MHz, 1.501 DMIPS/MHz, LUT 50,301). https://github.com/munetomo-maruyama/mmRISC-2
- EEMBC, CoreMark (the benchmark and its run rules). https://www.eembc.org/coremark/
