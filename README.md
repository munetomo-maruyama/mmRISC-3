# mmRISC-3

[日本語](README_J.md)

> **Designed by Claude Code.** As in [mmRISC-2](https://github.com/munetomo-maruyama/mmRISC-2), the
> specifications, the RTL, the verification, the scripts and the documents in two languages are to be written by
> [Claude Code](https://claude.com/claude-code), Anthropic's AI coding agent. The author sets the goals, chooses
> among the options it proposes, and runs Vivado and the board.

The successor of mmRISC-2: a home-made **4-issue out-of-order 64-bit RISC-V CPU (RV64GC)** in SystemVerilog that runs
Linux (BusyBox, Debian 13) on a **Digilent Nexys Video (XC7A200T-1SBG484C) at 50 MHz**, from the microSD slot J3, with
Ethernet (RTL8211E) and a JTAG / cJTAG port on Pmod JA. The peripherals come from LiteX, and the assets of mmRISC-2
(caches, MMU, CSR, debug, FPU, verification environment) are reused.

## Goal

The top priority is **CoreMark performance**:

| Build | Goal | mmRISC-3 (board, 2026-12-04) | mmRISC-2 Rev.02 (board) |
|---|---|---|---|
| `-O2` | **as high a CoreMark/MHz as can be had, the clock not insisted on**; CPU at 50 MHz (working target 8.0 in RTL, 7.8 on the board) | **8.409** at 50 MHz (gcc 14, Zba/Zbb/Zbs/Zicond; the best of the board runs, 8.287 to 8.409 over five, 2026-12-04; mmRISC-2's own binary 6.842) | 2.794 at 50 MHz |
| `-O3` + optimization | the fastest build | **9.131** at 50 MHz (gcc 14, Zba/Zbb/Zbs/Zicond, `-O3 -funroll-all-loops -finline-functions --param max-inline-insns-auto=20 -falign-functions=4 -falign-jumps=4 -falign-loops=4 -flto`; the best of the board runs, 456.551514 iterations/s, the eighth bitstream loaded from the flash, 2026-12-04; the author's five runs 9.106 to 9.126) | |

Measured on the board under Linux (BusyBox, netboot), with the eighth bitstream (gate S3's design with the load wait table swept clean and no stall recorder), by EEMBC's CoreMark (POSIX port, 6,000 iterations, `Correct operation validated`; `LitexSystem/docs/BRINGUP.md` 67). The official figure is the best of the board runs (the author, 2026-12-04). On this core one build moves by about ±1.7 % with where its code lands (BRINGUP 57).

The official **Dhrystone** figures, on the same bitstream and the same way (the best of five board runs, 2026-12-04):

| Build | mmRISC-3 (board, 2026-12-04) | mmRISC-2 Rev.02 (board) |
|---|---|---|
| `-O2` | **3.953 DMIPS/MHz** (347,264 Dhrystones per second at 50 MHz; five runs 3.952 to 3.953) | 1.501 DMIPS/MHz |
| `-O3` | **5.087 DMIPS/MHz** (446,892 per second; five runs 5.080 to 5.087) | 1.545 (its fastest options) |

Dhrystone 2.2 of riscv-tests, gcc 14.2, `-march=rv64imafdc_zicsr_zifencei_zba_zbb_zbs_zicond`, static, its two files compiled apart with no `-flto`, as its rules ask; every checked value correct; 1 DMIPS = 1,757 Dhrystones per second (BRINGUP 68).

## Status (2026-12-04)

**mmRISC-3 runs Linux on the board, from power-on.** Every step of the work order ([`Doc/STRATEGY.md`](Doc/STRATEGY.md)
section 5) is done, and gates S1 to S3 are passed. The board loads the eighth bitstream from its Quad-SPI flash at
power-on; the BIOS boots BusyBox (by TFTP) or Debian 13 (from the SD card in J3), and the official CoreMark and
Dhrystone above were measured on it. `OOO_CPU` (`RTL/CPU/OOO`) is the core with its caches; its specification is
[`Doc/UARCH.md`](Doc/UARCH.md) section A:

| Item | As built |
|---|---|
| Core | out of order, fetch 32 bytes, decode / rename / dispatch / commit 4, **6 issues** (4 ALUs + 2 load / store ports), ROB 48, issue queue 24 (unified), LQ / SQ 16, 80 physical registers, 12 checkpoints, load-use 2, stores split (a load wait table by pc, swept clean every 5.2 ms) |
| Prediction | uBTB 96, TAGE-M per 32-byte block, BTB 256, RAS 16, FTQ 32 |
| Caches | I$ 128 KB and D$ 128 KB (8 ways each; the D$ write back, 2 load ports), L2 512 KB |
| ISA | RV64GC (IMAFDC) + Zba / Zbb / Zbc / Zbs / Zicond / Zicboz / Zicsr / Zifencei / Zicntr / Zihpm / Sscofpmf / Sstc / Smcntrpmf, M / S / U modes, Sv39, PMP, debug (JTAG / cJTAG) |
| CoreMark/MHz | **8.409** (`-O2`) and **9.131** (`-O3` + optimization) on the board (official); 8.261 in simulation (`-O2`, the timed part of 10 iterations, the board's memory latency) |
| The chip | the LiteX SoC on the XC7A200T: 115,819 LUTs (86.6 %; `CPU_TOP` 109,266), 95.2 % of the slices, 313 block RAM tiles (86 %), 42 DSP; CPU clock 50 MHz with +0.624 ns to spare, LiteX at 100 MHz (the eighth Vivado run, `LitexSystem/docs/BRINGUP.md` 67) |

**The way here** (the steps are in [`Plan/OOC.md`](Plan/OOC.md) 29, the board's in
[`LitexSystem/docs/BRINGUP.md`](LitexSystem/docs/BRINGUP.md)):
- 2026-11-24, step 1.8 done (gate S1-C): interrupts, Sv39, the FPU, debug, the PMU; Linux to its prompt in simulation, in lock-step with Spike.
- 2026-11-29, step 2.6 and gate S2: mmRISC-3 in the LiteX SoC meets timing, runs the BIOS (DDR3-800 512 MiB), the SD card, Ethernet and the debug port; Linux boots to BusyBox's shell by TFTP and from the SD card.
- 2026-12-02, gate S3: the 120-minute stress test (memory, Ethernet and SD at once) with no freeze, after a lost page-walk wakeup was found with an on-chip stall recorder and fixed (BRINGUP 50 to 54). Debian 13 runs on the board and builds CoreMark with its own gcc (step 3.3).
- 2026-12-04: the load wait table, never cleared, had filled with every program's loads (the boot's too); it is now swept clean, and the recorder is off the board's build (BRINGUP 65, 66). The eighth bitstream gives the official figures and is in the flash (BRINGUP 67 to 69).

On the way: the target moved from the Arty A7-100T to the Nexys Video (2026-11-02), and 100 MHz was given up for 50 MHz
with a wider core (2026-11-05).

## Documents

| File | Content |
|---|---|
| [`Doc/20261204_WhitePaper_mmRISC-3.pdf`](Doc/20261204_WhitePaper_mmRISC-3.pdf) / [`_J`](Doc/20261204_WhitePaper_mmRISC-3_J.pdf) | **The white paper** (A4, 17 pages each): the goal and how it changed, the core explained block by block, the history, the freeze and the wait table on the board, the comparison, the 2 nm estimate, an evaluation of AI-driven design. Source: `Doc/src/` (`make_pdf.sh`) |
| [`Doc/STRATEGY.md`](Doc/STRATEGY.md) / [`_J`](Doc/STRATEGY_J.md) | **Start here**: the goal, the resources, the micro-architecture chosen and as built, the work order, the risks |
| [`Doc/BOARD.md`](Doc/BOARD.md) / [`_J`](Doc/BOARD_J.md) | The Nexys Video: DDR3, microSD, Ethernet, JTAG, the flash, switches and LEDs, as planned before the board and as found on it |
| [`Doc/UARCH.md`](Doc/UARCH.md) / [`_J`](Doc/UARCH_J.md) | Micro-architecture specification: **section A is `OOO_CPU` as built**; sections 0 to 9 are the G0 specification of the 2-wide core, history |
| [`Doc/COMPARE.md`](Doc/COMPARE.md) / [`_J`](Doc/COMPARE_J.md) | mmRISC-3 against other cores (RISC-V open and commercial, Arm, FPGA soft cores): specifications, CoreMark/MHz, DMIPS/MHz with their sources, and where mmRISC-3 stands |
| [`Doc/ASIC_N2.md`](Doc/ASIC_N2.md) / [`_J`](Doc/ASIC_N2_J.md) | An estimate of mmRISC-3's clock if its logic were ported as it is to TSMC N2: about 0.45 to 0.85 GHz, from the FPGA-to-ASIC gap and TSMC's published node-to-node gains, with the critical paths that set it |
| [`Doc/PROMPT.md`](Doc/PROMPT.md) / [`_J`](Doc/PROMPT_J.md) | Every prompt the author gave Claude Code and Claude Code's answer to it, with date and time (the Japanese original, and its translation) |
| [`LitexSystem/`](LitexSystem/README.md) | The LiteX SoC on the Nexys Video: the builds, the scripts that program the board, boot Linux and measure, and the bring-up record [`LitexSystem/docs/BRINGUP.md`](LitexSystem/docs/BRINGUP.md) |
| [`RTL/CPU/`](RTL/CPU/OOO/README.md), `SIM/` | The RTL (`OOO`, `TOP`, `DBG`, `CORE`, `CACHE`, `FPU`, `MMIO`) and the benches (`CORE` lock-step with Spike, `LINUX`, `OCD`, `STRESS`, `TOP`, ...), a README each |
| [`Plan/`](Plan/README.md) | The studies and their working files: the performance model, the bring-up of the core ([`Plan/CORE.md`](Plan/CORE.md)), the Vivado runs ([`Plan/OOC.md`](Plan/OOC.md)), and the strategy for the Arty as history ([`Plan/STRATEGY_A100T.md`](Plan/STRATEGY_A100T.md)) |

`Ref/` (board and device documents of others) is kept locally and is not in the repository.

## Branches

- `main`: released versions only
- `dev`: development

## License

Apache License 2.0 (see [`LICENSE`](LICENSE) and [`NOTICE`](NOTICE)).
