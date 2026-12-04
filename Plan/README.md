# Plan

[日本語](README_J.md)

The studies of mmRISC-3 and their working files. **Most were made for the Arty A7-100T** (Phase 0 of
[`STRATEGY_A100T.md`](STRATEGY_A100T.md)); the plan is now [`Doc/STRATEGY.md`](../Doc/STRATEGY.md), for the XC7A200T. The
findings and measurements stand; the budgets and reductions are history. The work they led to is done (2026-12-04): the 4-wide core runs Linux on the board, CoreMark 8.409 / 9.131 (`README.md`); `OOC.md` 29 records each step. Added for the XC7A200T: `model/g200t.sh`, `model/g100.sh`.

| Document | Content |
|---|---|
| [`STRATEGY_A100T.md`](STRATEGY_A100T.md) / [`_J`](STRATEGY_A100T_J.md) | The strategy for the Arty A7-100T (history): 2-wide, fusion, the phases and gates G0 to G4 that the other documents refer to |
| [`MODEL.md`](MODEL.md) / [`_J`](MODEL_J.md) | Phase 0-3: the trace-driven C++ cycle model; (1) framework and calibration against mmRISC-2 (5 points within ±0.3 %); (2) the 2-wide out-of-order core: 6.07 / 6.57 CoreMark/MHz without fusion, 7.06 / 7.59 with it |
| [`OOC.md`](OOC.md) / [`_J`](OOC_J.md) | Phase 0-4: RTL blocks of the fusion configuration (RTL/CPU/OOO), their tests and bug injection, Yosys estimates, register-file ports against performance, the Vivado OOC runs; **section 29: Phase 1's steps of the 4-wide core, each with its tests and its Vivado run, up to `OOO_CPU` as built (`Doc/UARCH.md` A), then the SoC and the board, to the official figures and the flash (29.147)** |
| [`PRESTUDY_MMRISC2.md`](PRESTUDY_MMRISC2.md) / [`_J`](PRESTUDY_MMRISC2_J.md) | The study memo made during mmRISC-2 (2026-10-13): an out-of-order RV64GC on the Arty A7-100T; resources, NaxRiscv, Linux and non-speculative execution, compromises |
| [`ICOUNT.md`](ICOUNT.md) / [`_J`](ICOUNT_J.md) | Phase 0-1: CoreMark instructions per iteration by compiler, options and ISA extensions; the IPC the goals need |
| [`CORE.md`](CORE.md) / [`_J`](CORE_J.md) | Phase 1 step 4: putting the integer core together to G1: the top, the formats between the blocks, the glue still to write, decisions on the way, the bring-up order, what G1 measures |
| [`ISSUES.md`](ISSUES.md) / [`_J`](ISSUES_J.md) | Remaining study items of Phase 0 up to G0, with problems and countermeasures; the measured resources of mmRISC-2 Rev.02 and the revised budget; decisions for the author |
| [`REDUCE.md`](REDUCE.md) / [`_J`](REDUCE_J.md) | Options to reduce the logic (triggers, PMP, LUTRAM for D$ buffers / TLBs / CSRs, PMU, Zbc, FPU, LiteX), with savings measured by Yosys on mmRISC-2's RTL |
| [`TRACE.md`](TRACE.md) / [`_J`](TRACE_J.md) | Phase 0-2: trace analysis of CoreMark: instruction mix, branch predictors (gshare of mmRISC-2, TAGE), SFB and fusion candidates, an uncalibrated limit model |

| Directory | Content |
|---|---|
| `icount/` | `icount.sh` (builds CoreMark and counts on Spike), `port/` (the bare-metal port), `results/icount.csv`; `pad.sh` and `place.sh` (the same objects at shifted or the board's addresses on `OOO_CPU`: code placement, `LitexSystem/docs/BRINGUP.md` 57). `work/` is output and not kept |
| `trace/` | `trace.sh` (build, trace on Spike, analyze), `capture.py` (the timed part of Spike's log as a compact trace), `analyze.py` (all the analyses and the limit model), `results/` (`<build>.json`, `<build>.limit.txt`). `work/` is not kept |
| `model/` | `mktrace.py` (trace → 32-byte records), `model.h`, `pred_mm2.h`, `inorder.h`, `tage.h`, `ooo.h`, `model.cpp`, `calib.sh`, `sweep.sh`, `results/` (`calib.txt`, `sweep.txt`). `work/` (binaries, traces) is not kept |
| `reduce/` | `synth.sh` (one module of mmRISC-2 with changed parameters, sv2v + Yosys for the Artix-7), `deps.py`, `sweep.sh`, `results/sweep.txt`. `work/` is not kept |
| `wpol/` | The D$'s write policy (`OOC.md` 29.60): `wpol.sh` (copies of the RTL and the bench: write queues of 8 to 64, an L2 answering part writes in 3 cycles, a store that never waits), `tb_core_wp.patch`, `cpu_l2_b3.patch`, `tb_cpu_wp.vlt`, `stset.S` / `stcpy.S` (memset, memcpy in the D$), `results/`. `work/` is not kept |
| `csize/` | The caches' sizes on Linux (`OOC.md` 29.64, 29.65): `csize.sh` (Linux and a busybox initramfs under Spike with its cache models, OpenSBI's `fw_jump` built from mmRISC-2's copy), `init_work` / `init_boot` / `init_big` (29.65: larger working sets), `initrd.txt`, `parse.py` (the workload = work − boot), `results/` (`table.txt`). `work/` is not kept |
| `fpu/` | The renamed FPU's design (`OOC.md` 29.80, step 1.8 U0): `gen.py` (the DSP kernels in assembler: dot, FIR, matrix product, biquad, single and double, each checking itself), `fpsched.py` (a scheduling model of the core with the FP side on Spike's log), `fpu.sh` (build, Spike, the model and its sweep), `yest.sh` (Yosys estimates of the FP file and map), `results/` (`kernels.txt`, `sweep.txt`, `yest.txt`). `work/` is not kept |

## Tools outside the repository

| Tool | Where | How it was made |
|---|---|---|
| Spike 1.1.1-dev | `~/RISCV/toolchain/spike-install/bin/spike` | `configure --without-boost --without-boost-asio --without-boost-regex` of `~/RISCV/toolchain/riscv-gnu-toolchain/spike`, built in `~/RISCV/toolchain/spike-build2` |
| GCC 14.2 (Debian 13) | `~/RISCV/toolchain/debian13-rootfs` | `~/mmlitex_build/debian-riscv64.tar` (mmRISC-2's Debian root fs) unpacked; run with `unshare -r chroot` and qemu-user |
