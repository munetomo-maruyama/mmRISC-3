# mmRISC-3

[日本語](README_J.md)

> **Designed by Claude Code.** As in [mmRISC-2](https://github.com/munetomo-maruyama/mmRISC-2), the
> specifications, the RTL, the verification, the scripts and the documents in two languages are to be written by
> [Claude Code](https://claude.com/claude-code), Anthropic's AI coding agent. The author sets the goals, chooses
> among the options it proposes, and runs Vivado and the board.

The successor of mmRISC-2: a home-made **4-issue out-of-order 64-bit RISC-V CPU (RV64GC)** in SystemVerilog that is to run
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

## Status (2026-11-29)

**The 4-wide core runs in lock-step with Spike and meets 50 MHz out of context.** `OOO_CPU` (`RTL/CPU/OOO`) is the core with
its caches; its specification is [`Doc/UARCH.md`](Doc/UARCH.md) section A:

| Item | As built |
|---|---|
| Core | out of order, fetch 32 bytes, decode / rename / dispatch / commit 4, **6 issues** (4 ALUs + 2 load / store ports), ROB 48, issue queue 24 (unified), LQ / SQ 16, 80 physical registers, 12 checkpoints, load-use 2, stores split |
| Prediction | uBTB 96, TAGE-M per 32-byte block, BTB 256, RAS 16, FTQ 32 |
| Caches | I$ 128 KB and D$ 128 KB (8 ways each; the D$ write back, 2 load ports), L2 512 KB |
| ISA | RV64GC (IMAFDC) + Zba / Zbb / Zbc / Zbs / Zicond / Zicboz / Zicsr / Zifencei / Zicntr / Zihpm / Sscofpmf / Sstc / Smcntrpmf, M / S / U modes, Sv39, PMP, debug (JTAG / cJTAG) |
| CoreMark/MHz | **8.249** (`-O2`, the timed part, with the board's memory latency as measured at step 2.5; 8.244 with the earlier estimate; the working target 8.0 met) |
| Resources, timing | 105,963 LUTs (79 %), 284.5 block RAM tiles (78 %); WNS +0.035 ns at 20 ns (`OOO_CPU` out of context at the end of step 1.8, 2026-11-24) |

**Step 2.6 done, gate S2 passed (2026-11-29)**: mmRISC-3 in the LiteX SoC on the Nexys Video (`RTL/CPU/TOP`, `LitexSystem/cpu/mmrisc3`)
meets timing in Vivado (WNS +0.218 ns at 50 MHz, 113k LUTs) and runs the BIOS on the board (DDR3-800 512 MiB, Memtest OK, `litex>`).
The SD card, Ethernet and the debug port work on the board, and **Linux boots on it to BusyBox's shell** (step 3.1 A, 2026-11-29: an
initramfs loaded by TFTP); and **from the SD card in J3** (step 3.1's gate, 2026-11-29); and runs **CoreMark under Linux at 8.189 CoreMark/MHz** (2026-11-29). **Gate S3 passed (2026-12-02)**: the 120-minute stress test with no freeze, CoreMark 8.188 (`-O2`) and 8.815 (`-O3` + optimization) on the same bitstream. **With the load wait table swept clean (2026-12-04, the eighth bitstream)**: **8.409** and **9.131**, this core's official figures (`LitexSystem/docs/BRINGUP.md` 67, 69); official Dhrystone **3.953** (`-O2`) and **5.087** (`-O3`) DMIPS/MHz (BRINGUP 68). **Debian 13 runs on the board (2026-12-02)**, and CoreMark is built there with its gcc (step 3.3): every step of the work order is done. Step 1.8 (interrupts,
Sv39, the FPU, debug, the PMU, Linux in simulation: gate S1-C) is done. The work order is [`Doc/STRATEGY.md`](Doc/STRATEGY.md) section 5; the steps so far
are in [`Plan/OOC.md`](Plan/OOC.md) 29.

On the way: the target moved from the Arty A7-100T to the Nexys Video (2026-11-02), and 100 MHz was given up for 50 MHz with a
wider core (2026-11-05).

## Documents

| File | Content |
|---|---|
| [`Doc/STRATEGY.md`](Doc/STRATEGY.md) / [`_J`](Doc/STRATEGY_J.md) | **Start here**: the goal, the resources, the micro-architecture chosen and as built, the work order, the risks |
| [`Doc/BOARD.md`](Doc/BOARD.md) / [`_J`](Doc/BOARD_J.md) | The Nexys Video: DDR3, microSD, Ethernet, JTAG, switches and LEDs, the concerns before ordering |
| [`Doc/UARCH.md`](Doc/UARCH.md) / [`_J`](Doc/UARCH_J.md) | Micro-architecture specification: **section A is `OOO_CPU` as built**; sections 0 to 9 are the G0 specification of the 2-wide core, history |
| [`Doc/PROMPT.md`](Doc/PROMPT.md) / [`_J`](Doc/PROMPT_J.md) | Every prompt the author gave Claude Code and Claude Code's answer to it, with date and time (the Japanese original, and its translation) |
| [`Plan/`](Plan/README.md) | The studies and their working files: the performance model, the bring-up of the core ([`Plan/CORE.md`](Plan/CORE.md)), the Vivado runs ([`Plan/OOC.md`](Plan/OOC.md)), and the strategy for the Arty as history ([`Plan/STRATEGY_A100T.md`](Plan/STRATEGY_A100T.md)) |

`Ref/` (board and device documents of others) is kept locally and is not in the repository.

## Branches

- `main`: released versions only
- `dev`: development

## License

Apache License 2.0 (see [`LICENSE`](LICENSE) and [`NOTICE`](NOTICE)).
