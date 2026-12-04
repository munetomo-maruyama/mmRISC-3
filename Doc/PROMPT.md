# mmRISC-3 log of prompts and answers

The prompts the author gave Claude Code and Claude Code's answers to them, in the order they were typed, with the date
and time (JST), from the first prompt at 2026-10-23 23:23. This is the English translation of `PROMPT_J.md`, the
original in Japanese.

- Prompts: entries 1 to 8 (up to 2026-10-24 01:01) were written out from the session log; later ones are appended to
  `PROMPT_J.md` by a Claude Code hook (`.claude/hooks/record_prompt.py`) at every prompt. The text is translated as
  it is (an attached file stays as `@path`). Messages of the system (background jobs finishing and so on) are not
  included.
- Answers: the last answer Claude Code wrote in the turn of that prompt. Up to entry 13 they were written out from the
  session log; later ones are written into `PROMPT_J.md` by the same script at the end of each turn (Stop hook).
  Headings are two levels down and links are relative to this file. Short progress notes during the work and tool
  output are not included.
- "(button)" marks a prompt sent from the next-step choices Claude Code offered (the wording was prepared by Claude
  Code).
- "(shell)" marks a command typed in the shell mode (`!`), with its output.
- Claude Code translates a prompt here in the same turn, and an answer at the start of the next turn (the answer is the
  last thing written in a turn).

## 1. 2026-10-23 23:23:47 JST

```text
@"/media/psf/Home/Documents/CQ/RISCV/mmRISC/mmRISC-2/Doc/20261020_WhitePaper_mmRISC-2.pdf"
I want to start the development project of mmRISC-3.
(1) Last time I developed a single-issue, in-order 64-bit RISC-V CPU core and succeeded in running Linux (BusyBox, Debian 13) on the FPGA board ARTY-A7-100T (50 MHz). The details are documented as .md files in each level of the repository https://github.com/munetomo-maruyama/mmRISC-2 (the attachment is the white paper of mmRISC-2).
(2) mmRISC-3 is to be designed as a dual-issue, out-of-order 64-bit RISC-V CPU core, and as before I want to run Linux (BusyBox, Debian 13) on the FPGA board ARTY-A7-100T. The material you studied in the previous session is under Doc in this directory mmRISC-3.
(3) What I want to weigh most in this goal is pushing CoreMark performance to the limit: 5 to 6 CoreMark/MHz with -O2, and 6 CoreMark/MHz or more with -O3 + maximum optimization.
(4) Please study what strategy to take to settle the direction.
(5) The work is done in this directory mmRISC-3. Early on, I want to create a repository mmRISC-3 on GitHub https://github.com/munetomo-maruyama and work there.
```

<!-- answer -->
**Claude Code's answer**

Based on the white paper, the earlier study memo and the measurements in mmRISC-2's BENCH.md / TIMING.md, I put the strategy together in [STRATEGY_J.md](../Doc/STRATEGY_J.md) (English: [STRATEGY.md](../Doc/STRATEGY.md)).

#### Key points

**1. Splitting the goal into "instruction count × IPC" shows how hard it is**
mmRISC-2's `-O2` (Zba/Zbb) runs 318.6k instructions per CoreMark iteration (measured). At that count, the IPC needed is:
- 5.0 /MHz: IPC 1.59
- 6.0 /MHz: IPC 1.91

The limit of 2-wide is IPC 2.0, so **6.0 with `-O2` is not realistic for 2-wide**. I recommend the goals "5.0 with `-O2`, 6.0 with the most optimization". The earlier memo's expectation (about 4.9 /MHz) does not reach this, so the design's center of gravity has to change.

**2. The main enemy is branch misprediction**
Today there are 13 mispredictions per 1000 instructions (measured). At about 10 cycles each in an out-of-order core, that is 130 cycles lost per 1000 instructions, while the budget for losses at 5.0 /MHz is only 128 cycles: this alone uses it up. Three things to make work first:
- A large TAGE-like predictor in block RAM (CoreMark has the same input every time, so long histories work well)
- Use the slack of 50 MHz for fewer stages, keeping a misprediction at 10 cycles or less
- Short-forward-branch predication (SFB) to remove mispredictions altogether

**3. Get past the IPC-2 wall by means other than width**
About 30k LUTs are available for the core on the Arty. About 15k remain for the out-of-order engine, less than NaxRiscv RV64 (about 18k, integer only), so 3-wide decode hardly fits. Make up for it with:
- Macro-op fusion
- SFB
- Fewer instructions (compiler and ISA extensions)
- The FPU does nothing for CoreMark, so shrink it and give its LUTs to the integer side

**4. To "measure before building", a performance model in Phase 0**
- Take CoreMark traces with Spike and build a trace-driven C++ model.
- Calibrate it to reproduce mmRISC-2's CPI 1.103, then compare widths, predictors and fusion.
- Freeze the micro-architecture once the predicted CoreMark/MHz and the LUT budget are in numbers (gate G0).

**5. CoreMark first**
Build only the integer out-of-order core first and reach the CoreMark goal in simulation; then add MMU / FPU / Linux. So that nothing breaks later, the hooks for non-speculative execution and precise exceptions are in the spec from the start. Commit-level comparison with Spike is used for correctness from day one.

**Realistic expectation**: 4.5 to 5.0 with `-O2`, 5.0 to 5.5 with the most optimization. These are estimates, to be checked in Phase 0. 6.0 or more with the most optimization is the upside if fusion, SFB and fewer instructions all work.

Section 8 of the document lists the points for your decision with recommendations (D1 to D6: the goal, width, FPU, frequency, Ethernet, repository).

GitHub is authenticated and the name `mmRISC-3` is still free. Once created, I will make the first commit in the same form as mmRISC-2 (Apache-2.0, main / dev, README in English and Japanese) and push it.
<!-- /answer -->

## 2. 2026-10-23 23:32:00 JST (button)

```text
Create the mmRISC-3 repository in the same form as mmRISC-2 (public, Apache-2.0, main/dev, README in English and Japanese), make the first commit of Doc and push it.
```

<!-- answer -->
**Claude Code's answer**

I created the public mmRISC-3 repository on GitHub and pushed the first commit.

- **URL**: https://github.com/munetomo-maruyama/mmRISC-3 (default branch main)
- **Branches**: main and dev point to the same first commit `bb7e952`. dev is checked out locally, and work goes on there.
- **Content of the first commit**:
  - Doc: `STRATEGY.md` / `STRATEGY_J.md` and the earlier study memo
  - `README.md` / `README_J.md`: the goals (5.0 CoreMark/MHz with `-O2`, 6.0 with the most optimization), status (Phase 0), list of documents, branch policy
  - `LICENSE` (Apache-2.0 as mmRISC-2) and `NOTICE`
  - `.gitignore`: Spec/ and .DS_Store excluded (as in mmRISC-2)
- **Repository description**: set in English as "2-wide OoO RV64GC, Linux on Arty A7, aiming at 5-6 CoreMark/MHz, designed by Claude Code, successor of mmRISC-2".

The note at the top of the README about the design by Claude Code does not copy mmRISC-2's "designed entirely" but says "is to be written".

This session's working directory is still mmRISC-2. From Phase 0 on, opening a new session with mmRISC-3 as the working directory will make paths simpler.
<!-- /answer -->

## 3. 2026-10-23 23:37:15 JST

```text
Please gather the working files and documents of the performance evaluation, as preliminary studies, in a directory called Plan.
Please start the instruction-count measurement of Phase 0.
```

<!-- answer -->
**Claude Code's answer**

(No answer in this turn: it stopped on a tool search that took too long. The result is in the answer to entry 4.)
<!-- /answer -->

## 4. 2026-10-23 23:58:41 JST

```text
Please try again.
```

<!-- answer -->
**Claude Code's answer**

I finished counting CoreMark's instructions. GCC 14.2 + Zicond gives the fewest instructions, and the IPC the goals need goes down from the first estimate. The results are in [Plan/ICOUNT_J.md](../Plan/ICOUNT_J.md) (English: [ICOUNT.md](../Plan/ICOUNT.md)), pushed to dev in commit `8b52ea7`.

#### Results

| Goal | Fewest with | Instructions per iteration | IPC needed (first estimate) |
|---|---|---|---|
| 5.0 /MHz with `-O2` | GCC 14.2, Zba/Zbb/Zbs/Zicond | 311,890 | **1.56** (1.59) |
| 6.0 /MHz with the most optimization | GCC 14.2, sf + `-flto` | 280,958 | **1.69** (1.77) |

- **Reliability**: Spike's count agrees with mmRISC-2's SIM_SYS measurement within 7 instructions (0.0002 %). crcfinal is right in every build, and the count per iteration does not change from 10 to 20 iterations.
- **Compiler**: GCC 14.2 gives the fewest. clang 18 gives 19 to 29 % more, so it should not be used for measuring CoreMark. Ubuntu's 13.3 gives exactly the same count as 13.2.
- **ISA extensions**:
  - Zba/Zbb: −11 to 13 %, the largest effect
  - Zicond: −1.5 % with GCC 14 (GCC 13 and older do not use it)
  - Zbs: almost no effect
- **Most optimization**: `-flto` reduces the count with GCC 14 but increases it by 7 to 8 % with GCC 12/13. And fewer instructions do not always mean fewer cycles (the code grows to 34 KB, the I$ is 16 KB). The final options are chosen by the cycles of the performance model.

#### What was built

- **Plan/icount/**: `icount.sh` (builds compiler × options × `-march` and counts on Spike), the bare-metal port for Spike (`port/`), all data (`results/icount.csv`)
- **Tools outside the repository**:
  - Spike built into `~/RISCV/toolchain/spike-install`.
  - Debian 13's gcc 14.2 (the same as the gcc on the board) runs under qemu-user, from mmRISC-2's Debian root fs unpacked into `~/RISCV/toolchain/debian13-rootfs`. Where and how are in Plan/README.
- **Existing documents updated**: the estimates of §1.1 of Doc/STRATEGY replaced by the measurements, links from the README to Plan/ added.

#### For your decision (ICOUNT §4)

- Fix the compiler for measurements at GCC 14.2 (Debian 13)
- Include Zicond in the definition of `-O2`, and put Zicond in the hardware

Doc/ still holds STRATEGY and the earlier study memo. If you want the preliminary memo moved to Plan/ too, please say so.
<!-- /answer -->

## 5. 2026-10-24 00:20:03 JST

```text
Please move the preliminary study memo in Doc to Plan, give it a file name meaning "preliminary study made during the development of mmRISC-2", and also keep an English translation of it. For the study, please go on to the trace analysis with the following.

* Fix the compiler for measurements at GCC 14.2 (Debian 13)
* Include Zicond in the definition of `-O2`, and put Zicond in the hardware too
```

<!-- answer -->
**Claude Code's answer**

(No closing answer: the author switched to the next question during the turn. The work is in commit 9d79414 (the study memo moved and translated, the decisions recorded) and 34a0dcd (the trace analysis), the document in `Plan/TRACE.md`.)
<!-- /answer -->

## 6. 2026-10-24 00:47:09 JST

```text
In the left pane of this screen, "mmRISC-3開発戦略" (mmRISC-3 development strategy) under Code is inside the light-colored mmRISC-2. Can it be placed under the light-colored mmRISC-3?
```

<!-- answer -->
**Claude Code's answer**

Yes, it can be moved. I changed this session's working folder to mmRISC-3, so when this turn ends "mmRISC-3開発戦略" will appear under the mmRISC-3 heading of the sidebar. The sidebar groups sessions by working folder, and the cause was that the working folder was still mmRISC-2.

**Copying the memory**: Claude Code's memory is kept per working folder, so after the move the notes made on the mmRISC-2 side would no longer be loaded. So I copied them to mmRISC-3's memory: the warning about make on the shared folder, documents in two languages, the policy of mmRISC-3 and so on. Only the note about mmRISC-2's GF180 was left out as unrelated.

**Interrupted work**: the results and documents of the trace analysis are pushed to dev in commit `34a0dcd`. But the check that `trace.sh` run from scratch reproduces the same results was interrupted and is not done yet.

Which do you want next?
- Run the interrupted reproduction check of `trace.sh` (about 5 minutes for one build)
- Leave the check for later and go on to the next work (the cycle model calibrated against mmRISC-2's measurements)
<!-- /answer -->

## 7. 2026-10-24 00:48:24 JST (button)

```text
Run the interrupted reproduction check of trace.sh (run it end to end with g13-o2-zb and see whether it matches the committed results).
```

<!-- answer -->
**Claude Code's answer**

I ran `trace.sh` from scratch with g13-o2-zb, and the rebuilt results match the committed ones byte for byte.

- **Run**: build → trace on Spike → analysis went through without errors, in 2 minutes 32 seconds.
- **Match**: `results/g13-o2-zb.json` (all analyses) and `results/g13-o2-zb.limit.txt` (the limit model) were both rebuilt now, and git shows no difference. The procedure is reproducible.
- **Cleanup**: on the way `icount.sh` rewrote `icount.csv`, but only the order of the rows changed and the values are the same, so I restored it. The working tree is clean, with no extra commit.
<!-- /answer -->

## 8. 2026-10-24 01:01:12 JST

```text
In this development project, I want the prompts I type recorded, going back to the very first one and continuing with the ones to come. Please append them, with the date and time, in a file Doc/PROMPT.
```

<!-- answer -->
**Claude Code's answer**

I made [Doc/PROMPT.md](../Doc/PROMPT.md) and recorded the 8 prompts from the first one to this request, with the date and time (JST) they were typed. Pushed to dev in commit `c931a77`.

- **The past ones**: written out as they are from this session's log.
  - The first one keeps the attached white paper as `@path`.
  - The two sent from the next-step buttons (creating the repository, and the reproduction check of trace.sh) are marked "(button)", because I prepared their wording.
  - Messages of the system, such as background jobs finishing, are not included.
- **The ones to come**: I set up a mechanism (a Claude Code hook) that appends every prompt you type automatically.
  - The script that appends is `.claude/hooks/record_prompt.py`, put in the repository.
  - The hook is registered in `.claude/settings.local.json`, which is not committed, so that someone else who gets the repository does not have their own prompts appended to this file.
- **Not yet checked**: whether the hook actually works. When you type your next prompt I will check that it was appended as entry 9. If not (for example if a new session is needed to load the settings), I will append it myself in the same form. This arrangement is also in my memory.
- **File name**: I added `.md` to the `Doc/PROMPT` you named, making `Doc/PROMPT.md`, so that GitHub shows the headings and text as they are. If you prefer no extension, I will change it.
- **README**: the English and Japanese READMEs link to this record.
<!-- /answer -->

## 9. 2026-10-24 01:05:02 JST

```text
Thank you. Please keep an English translation of PROMPT as well.
```

<!-- answer -->
**Claude Code's answer**

I put an English translation of the prompt log in place. Pushed to dev in commit `875fa8c`.

- **File names**: following this project's rule for documents (English `XXXX.md`, Japanese `XXXX_J.md`).
  - Original: [Doc/PROMPT_J.md](../Doc/PROMPT_J.md) (as typed)
  - Translation: [Doc/PROMPT.md](../Doc/PROMPT.md)
- **Scope of the translation**: all 9 entries, with numbers, times and button marks the same as the original.
- **The hook checked**: the hook appended this prompt automatically as entry 9, so what could not be checked last time is now confirmed. It now appends to `PROMPT_J.md`.
- **Translations from now on**: a hook cannot translate. I append the translation of each new prompt to `PROMPT.md` within the same turn. This arrangement is also in my memory.
- **README**: the links of both READMEs now point to both files.
<!-- /answer -->

## 10. 2026-10-24 01:21:12 JST

```text
Please sort out here the items to study next, including the problems and their countermeasures.
```

<!-- answer -->
**Claude Code's answer**

I sorted out the items to study before G0, as problems and countermeasures, in [Plan/ISSUES_J.md](../Plan/ISSUES_J.md) (English: [ISSUES.md](../Plan/ISSUES.md)). With this prompt's record and translation, pushed to dev in commit `c986141`.

#### New this time (resources measured)

A post-placement report of utilization by hierarchy was left in mmRISC-2's build results, and I used it.

- **Where the estimate was off**: I had estimated LiteX's peripherals at 11 to 13k LUTs; they are actually **4.8k LUTs**. What is left for the core grows to about 34.6k LUTs.
- **The FPU is the largest block**: the FPU takes 27 % of the core (**8.8k LUTs**).
  - The parts needed regardless of out-of-order execution (CSR, MMU, multiply/divide, FPU and so on) take 21.7k LUTs.
  - So about 12.9k LUTs remain for the out-of-order engine itself, less than NaxRiscv's integer core (about 18k): **whether to make the FPU smaller is the largest lever of the resource allocation**.
  - The correction is added to the resource-budget section of Doc/STRATEGY.

#### Main items, problems and countermeasures

| Item | Problem | Countermeasure |
|---|---|---|
| ① Calibrated cycle model (first priority) | The limit model so far is idealized; the loss of a real core is unknown | Calibrate by reproducing mmRISC-2's 8-stage in-order core (CPI 1.103, 5.4 % mispredictions), then compare out-of-order configurations |
| ② Front end | One empty cycle per taken branch costs −19 %; a TAGE in block RAM takes 2 cycles to read | A small predictor that gives the next PC in one cycle (uBTB), with TAGE overriding later: two levels. In CoreMark a 64-entry uBTB covers 87 to 93 % of taken branches, 128 entries 98 to 99.6 % (measured this time) |
| ③ Instruction fusion | Whether two ALU stages close at 50 MHz, the need to decode 4 instructions a cycle, exceptions in the middle of a fused pair | Synthesize small blocks first and measure the delay; on an exception, split the pair and re-execute one at a time; if it does not close, narrow the fusion (the gain drops to about +8 %) |
| ④ Timing at 50 MHz | Several things must close in one cycle: wakeup-select, renaming, next PC, two ALU stages | Synthesize each as a small RTL before freezing the spec |
| ⑤ Others | LSU (speculative use of load results, passing values from stores), the non-speculative hooks for Linux, verification by commit-level comparison with Spike, measuring on the board | Sorted out in ISSUES 3.6 to 3.9 |

**For your decision**: D-1 to D-6, six points with recommendations (FPU style, L2 size, Ethernet, fusion scope, TAGE size, most-optimization options). All assume decisions after the model and the early syntheses; nothing needs deciding now.

**How to proceed**: the cycle model (me) and early synthesis of small blocks (RTL by me, synthesis in Vivado by you) are independent and can run in parallel. Their results go into the G0 specification.
<!-- /answer -->

## 11. 2026-10-24 17:08:53 JST

```text
(D1) Target performance: basically the recommendation is OK. With the most optimization I want to exceed 6 cm/mhz.
(D2) Width: the recommendation is OK.
(D3) FPU: at first I want to think of it as pipelined. To be reconsidered depending on the logic size.
(D4) Frequency: fixed at 50 MHz.
(D5) Ethernet: go ahead with it. The logic-size problem is shared with D3, but please put forward various ideas, such as making the triggers 2.
(D6) Repository: as recommended, OK.
```

<!-- answer -->
**Claude Code's answer**

I recorded the decisions D1 to D6 and put the options for reducing the logic in [Plan/REDUCE_J.md](../Plan/REDUCE_J.md) (English: [REDUCE.md](../Plan/REDUCE.md)). Pushed to dev in commit `b8385d6`.

#### Decisions recorded

A column "Decision (2026-10-24)" added to section 8 of STRATEGY, and written into D-1 (FPU) and D-3 (Ethernet) of ISSUES.

- The goal is to exceed 6.0 CoreMark/MHz with the most optimization
- The FPU stays pipelined at first, reconsidered at G0 depending on the logic size
- Ethernet is kept

#### Reduction options

The savings were measured by synthesizing mmRISC-2's RTL with Yosys, with parameters changed, and converting the differences to Vivado terms (Vivado is only on your machine).

**Group A: no effect on CoreMark or on Linux performance (recommended from G0)**

| Option | Saving (LUT) | Basis |
|---|---|---|
| A1 Triggers 4 → 2 | about 0.3k (0.1 to 0.55k) | Measured |
| A2 PMP 8 → 4 entries | about 0.95k | Measured |
| A3 D$ 512-bit line buffers from FFs to LUTRAM | 0.8 to 1.5k | Estimate |
| A4 TLBs as set-associative LUTRAM (same capacity) | about 1k | Estimate |
| A5 Rarely written CSRs in LUTRAM | 0.5 to 1k | Estimate |
| **Total** | **about 3.5 to 5k** (FFs about 7 to 8k) | |

- A2 needs a simulation check that 4 entries are enough for OpenSBI.
- With group A, even with the pipelined FPU kept, the LUTs for the out-of-order engine grow from about 12.9k to **about 16 to 18k**, close to NaxRiscv's integer core (about 18k).

**Group B: trades Linux features or performance (no effect on CoreMark)**
- HPM counters 4 → 2 (about 0.65k): `perf` counts fewer events at once, so measurements take twice the runs.
- Remove Zbc (clmul) (0.3 to 0.6k): Linux's crc32 gets slower. Not in CoreMark's `-march`.
- TLBs back to Rev.01's size (about 1.2k): user-mode loads 11 to 20 % slower.
- No PMP (about 1.9k): no M-mode protection.

**Group C: the FPU (reconsidered at G0)**
- First get the FPU's breakdown; this time the rounder was about 23 % of the FPU.
- Options: share the multiplier with the MDU (0.5 to 1k), keep only FMA pipelined, and so on.

Also included: removing unneeded LiteX peripherals (group D) and principles for building the out-of-order parts small (group E). As an example of E, decoders are cheap, so 4-wide decode for fusion is expected to add only about 0.7k.

**Reliability of the measurement**
- CSR LUTs varied by about ±0.2k between syntheses of the same conditions, so they are given as ranges. FF and MMU values were stable every time.
- The PLIC gave an unnatural result (no fewer LUTs with fewer interrupt sources), so it is not counted. The PLIC itself is only 0.46k, so it does not matter.

#### The prompt log

This input is recorded as three entries, 11, 12 and 13. 11 and 12 seem to be partial submissions of the same content as 13. I kept all three as typed, with translations. If they are not needed, I will delete them.
<!-- /answer -->

## 12. 2026-10-24 17:24:45 JST ("11 and 12" in the text are the numbers before deletion: the two partial submissions of entry 11)

```text
Prompts 11 and 12 are not needed.
When that is done, let's go on to the cycle model.
```

<!-- answer -->
**Claude Code's answer**

After deleting entries 11 and 12 of the prompt log, I built the framework of the cycle model and calibrated it against mmRISC-2's 8-stage in-order core. It reproduces all five measured CoreMark points within ±0.3 %. Pushed to dev in commit `e1a8ecb`.

#### Prompt log

- Entries 11 and 12 deleted; the old 13 is now 11.
- This input is entry 12; its heading notes that "11 and 12" in the text are the numbers before the deletion.
- The numbers in STRATEGY and REDUCE that referred to the decisions were corrected too.

#### Cycle model (step 1)

The calibration uses five points left in mmRISC-2's BENCH. Each measured CoreMark in simulation, with one change in the hardware from point to point.

| Point | Change in mmRISC-2 | Measured (cycles) | Model | Difference |
|---|---|---|---|---|
| P1 | Start (multiply wait 3, 2-bit counters) | 4,312,829 | 4,314,572 | +0.04 % |
| P2 | Multiply wait 1 | 4,124,913 | 4,126,652 | +0.04 % |
| P3 | + gshare | 4,033,497 | 4,044,524 | +0.27 % |
| P4 | + branches waiting for a load value resolved in MR | 3,908,766 | 3,911,568 | +0.07 % |
| P5 | The Zba/Zbb build | 3,513,870 | 3,518,805 | +0.14 % |

- **Only one parameter was tuned** (2 cycles from resolving a misprediction to refetch), and with it the five points fit at once.
- **The breakdown of the waits agrees too**: the multiply waits exactly, the load-use waits 203,282 / 67,982 (measured 203,281 / 67,982). A misprediction costs 4.16 cycles (measured 4.12).
- **What is off**: the split of mispredictions between `jal` and `jalr`. The totals are close, so the effect on cycles is small; I think the cause is the simplified details of the predictor (handling of branches across words).

The model is in `Plan/model/`: the conversion of traces to fixed records, mmRISC-2's predictor, the in-order timing, and `calib.sh`, which reproduces the table above. The description is in [Plan/MODEL_J.md](../Plan/MODEL_J.md) and its English version.

#### Limits

Only the in-order parts could be calibrated: fetch, predictor, dependences, multiply. The parts specific to out-of-order (renaming, issue queues, TAGE, fusion) have no real core to compare with. So in step 2 the timing of each part is stated as a specification, in a form that explains part by part the difference to TRACE's limit model.
<!-- /answer -->

## 13. 2026-10-24 17:34:44 JST (button)

```text
Go on to step 2 of MODEL_J.md section 5, the 2-wide out-of-order model.
```

<!-- answer -->
**Claude Code's answer**

I built the 2-wide out-of-order cycle model and put the results in section 6 of [Plan/MODEL_J.md](../Plan/MODEL_J.md) (English: [MODEL.md](../Plan/MODEL.md)). By the model, **2-wide reaches the goals even without fusion**. Pushed to dev in commit `d7c53e3`.

#### Results (CoreMark/MHz)

| Configuration | -O2 | Most optimization |
|---|---|---|
| Baseline (TAGE-S, 16 B fetch, load-use 2, no fusion) | **6.07** | **6.57** |
| Pessimistic (small structures + 1 more cycle per part + load-use 3) | 5.61 | 6.05 |
| Baseline + fusion (up to ALU+ALU) | 7.06 | 7.59 |
| Pessimistic + fusion (up to ALU+ALU) | 6.41 | 6.88 |
| Reference: gshare like mmRISC-2 | 5.27 | 5.73 |

The goal of exceeding 6.0 with the most optimization is just met even by the pessimistic configuration; fusion gives margin.

#### How the model was checked

- With perfect prediction and the limits removed, IPC is 1.9507, matching TRACE's limit model (1.951).
- The C++ TAGE gives exactly the mispredictions of the Python trace analysis.
- A configuration close to NaxRiscv (gshare, load-use 3) gives 4.83, close to NaxRiscv RV64's published 4.94. Compiler and ISA differ, so only as a rough comparison.

#### Findings (that bear on the policy)

- **One correction to TRACE.** "−19 % for one empty cycle per taken branch" was the estimate of a limit model tying fetch directly to dispatch. With 16-byte fetch decoupled by a buffer, these empty cycles are almost all absorbed: even without a uBTB the loss is −0.9 %, and fetch width matters instead (8 bytes: −3.8 %). ISSUES 3.2 notes the correction.
- **What matters**: the branch predictor (gshare: −13 %), keeping load-use at 2 cycles (3: −5.9 %), store-to-load forwarding (none: −4.3 %), the 4-wide decode fusion needs (with 2-wide decode fusion gives only +3 %).
- **Structures that can be small**: ROB 32, issue queue 16, LQ/SQ 12 to 16, 8 checkpoints are enough (−0.3 %); the freed LUTs can go elsewhere.
- **What hardly matters**: pipeline depth (about −0.3 % per stage), uBTB size, multiply latency, limiting issue to 3 per cycle.

#### Limits (when reading the results)

- Caches always hit. In mmRISC-2 the board was about 2 % below the simulation; read the numbers with about that subtracted.
- Wrong-path instructions are not executed, so reality is a little worse.
- Whether the timing assumptions of the stages (1-cycle wakeup-select, chaining two ALU stages, the TAGE override in the second cycle) close at 50 MHz is not checked yet; the next OOC synthesis must confirm it.
<!-- /answer -->

## 14. 2026-10-24 18:49:10 JST

```text
Before going on: I had PROMPT record only what I type, but I also want Claude's answers recorded. They contain very valuable insights. Please change PROMPT (English and Japanese) that way.

After that, reflecting the policy,
please create the RTL in the "fusion" configuration.
```

<!-- answer -->
**Claude Code's answer**

I changed PROMPT to record "prompt and answer", then wrote the RTL of the fusion configuration reflecting the policy. Pushed to dev in commit `b88fd90` and others.

#### 1. Answers recorded in PROMPT

- **Entries so far**: to every entry 1 to 13 I attached the last answer I wrote in that turn, transcribed from the session record, in both the Japanese and English versions. Headings are lowered by two levels and links rewritten to work from Doc/.
- **Two entries without an answer**: entry 3 (a turn that stopped) and entry 5 (a turn that moved on to the next instruction midway) have no summarizing answer. They carry a note saying so, and where the results are (commits and documents).
- **From now on**: I added a hook (Stop) that writes the answer automatically at the end of a turn. This answer also goes into entry 14. The English translation can only be made after the answer is written, so I add it at the start of the next turn.

#### 2. Reflecting the policy

I added a "fusion configuration" column to section 4 of STRATEGY and made it the baseline. Its main points: 4-instruction decode with fusion up to ALU+ALU, ROB 32, issue queue 16, 96 physical registers, TAGE-S. D-4 (go with the fusion configuration) and D-5 (TAGE-S) of ISSUES are also recorded as decisions.

#### 3. RTL of the fusion configuration (`RTL/CPU/OOO/`)

Six blocks: the two-stage ALU, fusion, issue queue, renaming, physical registers and uBTB, in a form usable as they are in Phase 1.

- **Verification**: all six unit tests PASS. Each test checks against an independently written reference, and state without a reset starts at random values. All 21 deliberately injected bugs were detected, and the results were checked line by line.
- **Fusion matches the model**: streaming CoreMark's instructions through the 4-instruction window forms 99.99 % of the pairs the model forms (415,297 / 415,337).
- **What the tests found**:
  - One RTL bug: the checkpoint number advanced even for requests of invalid µops.
  - A coding problem: tables indexed by run-time values were written as packed arrays, and the logic grew to tens of thousands of LUTs. Fixed by rewriting them as arrays.
  - One hole in the tests: whether x0 returns zero was missed by relying on memory starting at 0.

**The biggest finding is the number of register-file ports.** If a fused pair uses 3 reads and 2 writes, 8 to 9 read and 5 to 6 write ports are needed. In Yosys' estimate that alone is 17k to 19k LUTs, using up the whole out-of-order budget. The model sweep:

| Fusion limit | -O2 | Most optimization | Read / write ports |
|---|---|---|---|
| No limit | 7.06 | 7.59 | 8 to 9 / 5 to 6 |
| **Up to 2 sources** | **6.94** (−1.7%) | **7.51** (−1.1%) | **6 / 5** |
| Up to 1 write | 6.75 (−4.4%) | 6.90 (−9.1%) | 8 to 9 / 3 |

I recommend adopting the 2-source limit. The number of write ports is decided from the Vivado results. Details in [Plan/OOC.md](../Plan/OOC.md).

#### Request (Vivado)

`FPGA\OOO_OOC\synth_ooo.bat` synthesizes each block and five register-file configurations out of context at 50 MHz through place and route. The results go to `output\<top>\summary.txt`. With them I want to settle three points:

- Whether chaining the two-stage ALU closes at 50 MHz
- The size of the issue queue (Yosys puts it large, at 15.6k LUTs)
- The number of write ports
<!-- /answer -->

## 15. 2026-10-24 21:03:00 JST

```text
I ran synth_ooo.bat of FPGA/OOO_OOC in Vivado. Please read the results under output and make the decisions of section 6 of OOC_J.md.
```

<!-- answer -->
**Claude Code's answer**

I made the section 6 decisions from the Vivado results. Two blocks miss 50 MHz: the 2-stage ALU and the uBTB. The size is the bigger problem: the blocks measured so far come to about twice the out-of-order budget by themselves. The details are in section 7 of [Plan/OOC_J.md](../Plan/OOC_J.md) (English: [OOC.md](../Plan/OOC.md)) and in ISSUES D-4, pushed to dev as `4f683c3`.

**The register-file runs did not happen.** `vivado` is itself a batch file. Without `call`, `synth_ooo.bat` stopped after the five block runs. I fixed it with `call` and added `synth_ooo.bat prf`, which runs only the five register-file configurations.

| Block | LUT | Register-to-register slack | Decision |
|---|---|---|---|
| 2-stage ALU | 8,248 | **−0.70 ns** | Keep ALU + ALU fusion (dropping it costs −6%). Narrow the second stage and rewrite the ALU. |
| Issue queue | 6,783 | +2.37 ns | One-cycle wakeup-select works; keep it. Reduce the size to about 4k. |
| Renaming | 6,934 | +4.79 ns | Closes; keep 8 checkpoints. Measure the breakdown before reducing it. |
| Fusion | 186 | +10.6 ns | No problem. |
| uBTB | 3,194 | **−24.5 ns** | Keep it with 16 entries, choose the hit in parallel, and use partial tags. |
| Register file | not run | — | Pairs are fixed at 2 sources at most (6 read ports). Write ports (5 or 3) after the rerun. |

**The ALU:**
- **Why it misses:** in the worst path, the second stage alone takes about 10.8 ns, and it ends in the min/max compare and select.
- **Narrowing the second stage costs nothing:** I counted the operations that appear in the second half of ALU + ALU pairs in the CoreMark traces. slt, min/max, clz/ctz/cpop, rotates and orc.b/rev8 never appear there, so removing them from the second stage loses no performance.
- **Why rewrite it:** a single OOO_ALU is 3–4.7k LUTs, 2–3 times mmRISC-2's whole CORE_EXU (1,670). It has a separate circuit for every operation. The rewrite shares one adder and one shifter across operations, as CORE_EXU does.

**The uBTB:** it misses because picking the first taken hit was written as a loop, which Vivado built as 32 comparisons in series (65 logic levels). I also had to correct an earlier statement. "No uBTB costs only −0.9%" was measured without fusion. With fusion, no uBTB costs −4.8% at -O2, and 16 entries cost only −0.2%.

**Budget:** the measured blocks total 33.6k LUTs plus the register file. The out-of-order part has a budget of 16–18k, and that also has to cover the ROB, LSU and decode. Even if every reduction hits its target, these blocks alone come to about 19–22k. So at G0 we will probably need to revisit the budget itself. The main option is D3, going back to a multi-cycle FPU (8.8k LUTs now).

For your next Vivado run:
```
synth_ooo.bat prf
```

The prompt log is up to date: the English for answer 14 and prompt 15 is in Doc/PROMPT.md. I committed the Vivado reports but not the .dcp checkpoints.
<!-- /answer -->

## 16. 2026-10-24 21:17:19 JST (shell)

```text
<bash-input>synth_ooo.bat prf</bash-input><bash-stdout>synth_ooo.bat: command not found</bash-stdout><bash-stderr></bash-stderr>
```

<!-- answer -->
**Claude Code's answer**

That command ran in this Linux VM's shell, where `synth_ooo.bat` can't run. It's a Windows batch file, and Vivado runs on your Windows side. It also only works from inside its own folder. Run it from a Windows Command Prompt the same way you ran the first batch:

```
cd FPGA\OOO_OOC
synth_ooo.bat prf
```

This runs only the five register-file configurations, which take place and route at 50 MHz. The results go to `output\OOC_PRF_NW3_NR8\summary.txt` and so on. When it finishes, tell me and I'll read them and decide between 5 and 3 write ports.
<!-- /answer -->

## 17. 2026-10-24 21:18:04 JST

```text
I will run synth_ooo.bat prf myself. Meanwhile, please go ahead with the RTL changes of section 8 of OOC_J.md (rewriting the ALU and narrowing its second stage, the limits in OOO_FUSE, and the 16-entry parallel uBTB).
```

<!-- answer -->
**Claude Code's answer**

The RTL changes of section 8 of OOC_J.md (the ALU, the fusion limits, the uBTB) are done. All six unit tests PASS and all 34 injected bugs are detected. The `synth_ooo.bat prf` results also came in during the work, so I decided the number of write ports too. Pushed to dev as `d1af292`.

**RTL changes**

- **ALU**: one adder and one shifter, shared between operations, and the second stage narrowed to the operations CoreMark puts there. The only shift in a second stage is srliw, so sll and sra are out too. In Yosys, one port goes from 8.2k to about 4.6k.
- **Fusion**: three limits added. On the CoreMark stream the number of pairs equals the model's exactly (276,058 / 276,058 at `-O2`), and the second-stage flag loses no pair.
  - whether the operation can be a second stage (`alu2ok`)
  - at most 2 sources
  - at most 1 write
- **uBTB**: 16 entries, 12-bit partial tags, the hit chosen in parallel. In Yosys, 5,041 → about 2.3k LUTs, and 2,635 → 970 FFs.

**Register file: 3 write ports decided**

| Writes / reads | Physical LUTs | Register-to-register slack |
|---|---|---|
| **3 / 6** | **4,942** | +2.70 ns |
| 5 / 6 | 8,350 | +2.21 ns |

- Every configuration closes at 50 MHz.
- The difference from 5 ports is 3.4k LUTs, about a fifth of the out-of-order budget. Performance is −4.7% / −8.2% (6.59 / 6.84), but 3 ports still exceed the goals.
- 5 ports became the first thing to buy back if G0 finds room in the budget.
- With one write per pair, 64 physical registers are enough. The issue queue and renaming also need only 2 sources and 1 destination per µop, so they can shrink further.

**A correction to how sizes were read**

The "LUT" of the earlier `summary.txt` was the number of LUT cells and did not include LUT RAM. Counted again in physical LUTs, as the budget is, the measured blocks total 31.4k + the register file. From now on `synth_ooo.tcl` also gives physical LUTs.

**The next Vivado runs** (OOC_J.md 8.4)

```
cd FPGA\OOO_OOC
synth_ooo.bat OOC_ALU2
synth_ooo.bat OOO_UBTB
synth_ooo.bat OOC_FUSE
synth_ooo.bat OOC_PRF 20.0 1 "NREG=64 NW=3 NR=6"
```

They should settle three things:

- whether the two-stage chain closes at 50 MHz with the rewritten ALU
- whether the uBTB closes in one cycle
- the size of the 64-register file

**Noticed along the way**

- **Batch file**: I edited `synth_ooo.bat` once during the work, but rewriting a batch file while it runs can make it misbehave, so I put it back at once. The PRF runs finished normally at 21:35. The change that keeps a separate log for a single run went in again afterwards.
- **Prompt log**: answer 15 was missing. The hook had taken the summary of a context compaction for the prompt; I fixed the hook and filled the answer in. My previous two answers were in English, so the Japanese versions were translated and put in. From now on I answer in Japanese.
<!-- /answer -->

## 18. 2026-10-24 21:58:40 JST

```text
I will run the Vivado runs of 8.4 (OOC_ALU2, OOO_UBTB, OOC_FUSE, the 64-register OOC_PRF). Meanwhile, please go ahead with rebuilding the issue queue and renaming of section 9 of OOC_J.md (2 sources and 1 destination per µop, 64 physical registers).
```

<!-- answer -->
**Claude Code's answer**

I rebuilt the issue queue and renaming: 2 sources and 1 destination per µop, 64 physical registers (6-bit tags). All six unit tests PASS and all 39 injected bugs are detected. The Vivado runs of 8.4 that I asked for all close too. The record is in section 10 of OOC_J.md (English: OOC.md), pushed to dev as `f4af1b8` and `1198110`.

**The rebuilt blocks** (Yosys)

| Block | Before | Now | Main change |
|---|---|---|---|
| Renaming | about 9.0k | **3,216** | The checkpoints are copied a cycle late from the RAT flip-flops |
| Issue queue | about 15.5k | **5,009** | Wakeup tag buses from 14 to 6; comparators from 672 to 192 |

- **Checkpoints**: before, each of the 1,792 bits chose between the RAT "after µop 0" and "after µop 1". Now the RAT after the group is copied into every bit as it is, and a checkpoint of µop 0 keeps an undo of µop 1 (11 bits). No performance is lost.
  - The condition is that a checkpoint is not restored in the cycle after the renaming, which the pipeline always meets.
  - The alternative "at most one checkpoint a cycle" was −1.7% / −2.0% in the model, so it was not taken.
- **The rules that allow fewer wakeup buses**: they go into the specification as rules of dispatch.
  - ALU1 issues latency 1 only; a multiply is dispatched as "ALU0 only".
  - The LSU writes a register only for a load.

**The Vivado results of 8.4** (physical LUTs)

| Block | Before | Now |
|---|---|---|
| Two-stage ALU | 7,879 / −0.696 ns | **3,133 / +0.512 ns** (closes) |
| uBTB | 3,132 / −24.5 ns | **910 / +5.10 ns** |
| Fusion | 172 | **215 / +10.1 ns** |
| Register file | 4,942 (96 registers) | **2,503 / +7.92 ns** (64 registers) |

- The 64-register file is about half because it fits the 64-deep LUT RAM in one level.
- **The measured blocks total about 14k to 16k, inside the out-of-order budget (16k to 18k)** (36k to 40k last time). The issue queue and renaming are estimates from Yosys. The ROB, LSU and decode are not counted yet, so the budget revision at G0 is still needed.
- The ALU is 3.1k per port, 0.6k over the 2.5k target. The next candidate is an asymmetric ALU with a simpler ALU1, but the first halves of fused pairs are often Zbb-type operations, so the model checks the effect first.

**Noticed along the way**

- **A gap in the fusion harness**: the OOC_FUSE harness did not connect the `alu2ok` input added last time. It was fixed before this OOC_FUSE run started, so the 215 LUTs include `alu2ok`.
- **Swapping the RTL in**: Vivado reads all the RTL at every run, so the work was done on a copy and swapped in after the tests passed.

The next Vivado runs (issue queue and renaming):

```
cd FPGA\OOO_OOC
synth_ooo.bat OOO_IQ
synth_ooo.bat OOC_RENAME
```
<!-- /answer -->

## 19. 2026-10-24 22:19:04 JST

```text
I ran synth_ooo.bat OOO_IQ and synth_ooo.bat OOC_RENAME. Please read the results and record them in section 10 of OOC_J.md.
```

<!-- answer -->
**Claude Code's answer**

(No answer in this turn. The same prompt was sent again as entry 20, and the answer is there.)
<!-- /answer -->

## 20. 2026-10-24 22:28:40 JST

```text
I ran synth_ooo.bat OOO_IQ and synth_ooo.bat OOC_RENAME. Please read the results and record them in section 10 of OOC_J.md.
```

<!-- answer -->
**Claude Code's answer**

I read the Vivado results of the issue queue and renaming and recorded them in 10.8 of OOC_J.md section 10 (English: OOC.md). Both close at 50 MHz and fit their size targets. Pushed to dev as `925552b`.

| Block | First version | Now | Register-to-register slack |
|---|---|---|---|
| Issue queue | 6,200 | **3,143** (−49%) | +5.07 ns (12 levels) |
| Renaming | 6,098 | **2,271** (−63%) | +9.60 ns (2 levels) |

- **Issue queue**: the worst wakeup-select path is 2.7 ns faster than in the previous version.
- **Renaming ran without its harness.** What ran was `OOO_RENAME`; what I asked for was `OOC_RENAME`, which puts flip-flops on the inputs and outputs (sorry for the confusing names). The result can be used as it is anyway.
  - The harness adds only flip-flops, so the LUT count is the same.
  - The worst path overall (+0.90 ns) is combinational from input to output, and it fits in the 8 ns left after the 6 ns input and output delays. In the core it gets a whole cycle (20 ns), so it closes with ample margin.

**Budget**: all measured blocks now have Vivado numbers, totalling **15,308 LUTs** (36k to 40k at first).

- Breakdown: ALUs (2 ports) 6,266, issue queue 3,143, renaming 2,271, register file 2,503, uBTB 910, fusion 215
- The out-of-order budget is 16k to 18k. But only 0.7k to 2.7k is left for the ROB, LSU, LQ / SQ, decode and front end, not written yet, so the budget revision at G0 (including the FPU of D3) is needed.

In the prompt log, entries 19 and 20 were the same prompt (sent again). I noted in 19 that its answer is in 20, and added the English for answer 18 and prompts 19 and 20.
<!-- /answer -->

## 21. 2026-10-24 22:37:08 JST

```text
I reran OOC_RENAME; please check it.
```

<!-- answer -->
**Claude Code's answer**

I checked the rerun of OOC_RENAME. It is a fresh result (22:34), the log has no errors, and it closes at 50 MHz.

| Run | LUT | FF | Worst register to register |
|---|---|---|---|
| OOO_RENAME (no harness, last time) | 2,271 | 2,151 | +9.598 ns |
| **OOC_RENAME (with the harness, now)** | **2,267** | 2,296 | **+8.912 ns** (4 levels) |

- **LUTs**: about the same as without the harness; the difference of 4 is placement. The 145 more FFs are the harness's flip-flops on the inputs and outputs.
- **Worst path**: the restore (`restore_id` → checkpoint select → RAT), with +8.9 ns of slack.
- **The input-to-output path that was the concern last time** (the RAT and busy reads): inside the harness it is a register-to-register path and is not even among the 10 worst (+9 ns or more). As expected last time, it closes with ample margin.

I added the row with the harness to 10.8 of OOC_J.md / OOC.md and updated the total to **15,304 LUTs** with this value. The prompt log (answer 20 and the English of 21) is updated too. Pushed to dev as `16f28c5`.
<!-- /answer -->

## 22. 2026-10-24 22:39:35 JST

```text
Please go on to the G0 specification. Put together the freeze of the micro-architecture and the budget revision including the ROB, LSU and decode (and the FPU of D3).
```

<!-- answer -->
**Claude Code's answer**

I put the G0 specification together in [Doc/UARCH_J.md](../Doc/UARCH_J.md) (English: [Doc/UARCH.md](../Doc/UARCH.md)). The micro-architecture is frozen, but the budget does not close yet, so the proposed verdict is "a conditional pass, with the budget decided at G0b inside Phase 1". Pushed to dev as `c878b09`.

**Performance (the goals are met)**

| Configuration | `-O2` | Most optimization |
|---|---|---|
| **G0** | **6.56** | **6.80** |
| G0, pessimistic pipeline | 5.85 | 6.14 |
| G0 without fusion, pessimistic | 5.51 | 5.97 |

Only without fusion and with the pessimistic pipeline does the most optimization fall below 6.0. What keeps "above 6.0" safe against a slower pipeline is fusion.

**The frozen configuration**: 2-wide, 4-wide decode with fusion (2 sources and 1 write per pair), uBTB 16 + TAGE-S, ROB 24, issue queue 12, 64 physical registers, LQ / SQ 12, 6 checkpoints. The changes from before G0 (ROB 32 → 24, issue queue 16 → 12, checkpoints 8 → 6) cost −0.4% / −0.6% and save about 1k LUTs.

**Budget (does not close yet)**

| | LUT |
|---|---|
| Blocks measured in Vivado (with the G0 changes) | about 14.0k |
| Estimate of what is not written yet (front end, TAGE, decode, ROB, LSU, control) | 9.3k to 14.5k |
| Needed | 23.3k to 28.5k |
| Room (52k ceiling, group A included) | 16.4k to 17.9k |
| **Over** | **5.4k to 12.1k (about 8.8k in the middle)** |

**Reconsidering D3 (FPU) found a wrong premise.** In mmRISC-2's measurements the multi-cycle FPU (9,757 LUTs) is larger than the pipelined one (9,060), so going back to multi-cycle frees nothing. FPU_PIPE stays; its breakdown (C1) is measured first, then sharing the multiplier (C2) and moving the rare operations to an iterative unit (C3) are considered (1.5k to 3k).

**Closing the gap** (section 6, in the recommended order)

- Without touching fusion, Ethernet or the ceiling: 4.4k to 7.1k: Linux-side reductions, the FPU, three small structures (−0.7% or less each), asymmetric ALUs. At the low end of the estimate this is enough.
- In the middle of the estimate, fusion level 2 (only ALU + ALU out, −3.4% / −0.7%) and raising the ceiling to 54k are needed as well.
- No fusion (−7.8% / −4.3%) and no Ethernet are the last resort. Fusion is efficient in performance per 1k LUTs, so it comes last.

The spread of the estimate for the blocks not yet written (±2.6k) is as large as most levers, so measuring it first is the point of G0b. Phase 1 starts with the lock-step framework and the RTL and Vivado measurements of the front end, decode, ROB and LSU. What I ask of the author is to measure the FPU breakdown (C1) in parallel.

The model runs are reproduced by `Plan/model/g0.sh` (results in `results/g0.txt`). STRATEGY, ISSUES, REDUCE and the READMEs are updated for G0.
<!-- /answer -->

## 23. 2026-10-24 23:38:35 JST

```text
I want to keep Zbc of L2. As a principle I want to keep the instruction set. Everything else, let's go as recommended.
```

<!-- answer -->
**Claude Code's answer**

(No summarizing answer in this turn: the PC was rebooted in the middle of the work. The decisions had been recorded in UARCH section 9 and elsewhere and pushed in commit `634b9c4`, and step 1 of Phase 1 (the lock-step framework) had just begun. The work continued in entry 24.)
<!-- /answer -->

## 24. 2026-10-25 00:07:41 JST

```text
The PC was behaving strangely, so I rebooted it. Please continue the work.
```

<!-- answer -->
**Claude Code's answer**

I resumed the work after the reboot. But **the usage limit was reached, so I stop here**.

**Done**

- **The G0 decisions recorded**: Zbc stays, and as a principle the instruction set is kept. Everything else is as recommended, and G0 passed with a condition (commit `634b9c4`).
- **Step 1 of Phase 1: lock-step comparison (`SIM/LOCKSTEP`)**. Pushed as commit `87cbbc6`.
  - Every instruction the core commits is compared with Spike, one at a time. Spike is used as a library, set to the instruction set and PMP of mmRISC-2.
  - Compared: PC, instruction, the register written and its value, stores, traps and their cause
  - The first half of a fused pair whose result is not written is compared by its PC and instruction only.
  - Self-test: with a second Spike standing in for the core, on 175 riscv-tests. No mismatch, and all 3,500 deliberately injected errors were caught at the very place they were injected. Only ma_data and amocas end with a nonzero exit code, as expected in mmRISC-2 too.
- Prompt log: a note on entry 23, cut off by the reboot, and the English of entry 24.

**Left**

- **CoreMark, open**: the two CoreMark builds pass the comparison. But on this reference CoreMark prints only "2" and exits with 37, and the cause is not known yet. I think a CSR or device missing from the reference is the cause. It is recorded as open in the README.
- After that, step 2 of Phase 1: the RTL and Vivado measurements of the front end, decode, ROB and LSU. In parallel I ask the author for the Vivado run of the FPU breakdown (C1).

Also: the `find /` (a search of the whole file system) I ran in the previous turn reached into the shared folder and may have caused the PC's trouble. From now on I search in named places only, and recorded that in memory.
<!-- /answer -->

## 25. 2026-10-25 02:01:28 JST

```text
I was reset, so please continue.
```

<!-- answer -->
**Claude Code's answer**

I solved the CoreMark problem left last time, and **step 1 of Phase 1 (lock-step comparison) is done**. Pushed to dev as `0e97174`.

**The exit code 37 came from the checker, not from CoreMark.**

- One character written through HTIF has the form `(1 << 56) | (1 << 48) | character code`. The checker looked at bit 0 before the device number, so a character with an odd code was taken for an "exit".
- "2" (0x32, even) was printed, the next "K" (0x4B, odd) was taken as the exit, and the exit code became 37 (0x25).
- Now the device number is checked first. Both CoreMark builds run to the end and print what running `spike` directly printed in Phase 0. The "Errors detected" in the output is only because 10 iterations fall short of the 10 seconds CoreMark asks for, the same as in Phase 0.

**Results of the self-test** (`SIM/LOCKSTEP/run_selftest.sh`, PASS)

| Target | Result |
|---|---|
| 175 riscv-tests | No mismatch. All 3,500 deliberately injected errors caught at the very place injected |
| 2 CoreMark builds (about 3 million instructions each) | No mismatch, exit code 0. All 20 injected errors caught |
| Tests ending with a nonzero code | Only ma_data and amocas (the ones expected to fail in mmRISC-2 too) |

Step 1 is marked done in UARCH section 8, and the prompt log (answer 24 and the English of 25) is updated.

Next is step 2 (RTL and Vivado measurements of the front end, decode, ROB and LSU), to narrow the spread of the estimates with measurements for the budget decision at G0b. For the FPU breakdown (C1) I first need to prepare an OOC script that synthesizes FPU_PIPE in parts, so I will make it together with step 2.
<!-- /answer -->

## 26. 2026-10-25 10:17:51 JST

```text
Please go on to step 2 of Phase 1. Start with the LSU (LQ / SQ and forwarding), whose estimate has the widest spread, and prepare its unit test and Vivado scripts. If you also make the OOC script for the FPU breakdown (C1), I will run it in Vivado.
```

<!-- answer -->
**Claude Code's answer**

As the first part of step 2 of Phase 1, I prepared the LSU's RTL, unit test and Vivado scripts, and the OOC script for the FPU breakdown (C1). Pushed to dev as `d44b69a`. The instruction given midway, "instruction tests with riscv-arch-test from now on", is recorded in UARCH and STRATEGY. riscv-arch-test is fetched to `~/RISCV/riscv-arch-test`; setting it up is a separate piece of work after the LSU.

**LSU (`RTL/CPU/OOO/OOO_LSU`)**

- **Structure**: LQ 12 / SQ 12. A load forwards from the youngest older matching store when that store covers its data. Ordering is conservative, with `lsu_st_known` given out for the issue queue. On a miss or a wait it raises `ld_cancel` and returns the result later. Recovery works both to a checkpoint (`restore`) and to the committed state (`flush_all`).
- **D$**: the port is abstract; the adapter to mmRISC-2's D$ sits outside.

**Verification (`tb_lsu.cpp`)**

The test bench plays the rest of the core. It makes a random instruction stream with reordered issue, D$ misses, branch mispredictions and exceptions, and checks every load's value against the program-order answer.

- **Result**: 2.1 million cycles over 7 seeds, all PASS.
- **Three RTL bugs found by the test** (all fixed):
  1. Counting from the SQ head wrapped at 16 (the queue is 12)
  2. A load in M in a cycle of recovery was lost
  3. The D$ fill of a flushed load was taken by a later owner of the same LQ entry. Fixed by adding `dc_kill`
- **Bug injection**: 11 added, all detected (50 in all). The injection showed the epoch bit redundant, so it was removed. One that was at first not detected was a hole in the test, so the D$ model was fixed.

**Size**: the LSU is 4,768 LUTs in Yosys, about 2.9k to 3.6k expected in Vivado. Even without the D$ adapter it is near the top of the G0 estimate (2.5k to 3.5k, adapter included). Putting the SQ data and LQ addresses in LUTRAM should save a few hundred LUTs.

**What the specification was missing** (found writing the LSU; recorded in UARCH)

- **Going back to the committed state**: a full flush for exceptions and the like needs the committed RAT and the committed head of the free list. Renaming gets them (about 0.3k LUTs).
- **Holding back dependents when a load misses**: the way to hold back dependents already woken (replay) must be decided before the core is put together.

**Vivado runs asked**

```
cd FPGA\OOO_OOC
synth_ooo.bat OOC_LSU
cd ..\FPU_C1
synth_fpu_c1.bat
```

`synth_fpu_c1.bat` reads the neighbouring mmRISC-2 tree as `..\..\..\mmRISC-2`. If it is elsewhere, set `MMRISC2=<path>` first. The result goes to `output\FPU_C1\breakdown.txt`, as LUT counts per register group.
<!-- /answer -->

## 27. 2026-10-25 10:18:39 JST

```text
Also, from now on please do the instruction tests with riscv-arch-test.
https://github.com/riscv/riscv-arch-test
```

<!-- answer -->
**Claude Code's answer**

(A prompt sent in the middle of the turn of entry 26. Its answer is part of the answer of entry 26.)
<!-- /answer -->

## 28. 2026-10-25 11:09:39 JST

```text
I ran synth_ooo.bat OOC_LSU and synth_fpu_c1.bat. Please read the results and record them.
```

<!-- answer -->
**Claude Code's answer**

I read the two results and recorded them in 11.5 to 11.6 of OOC_J.md / OOC.md. The LSU's size is inside the estimate, but it fell 4 ns short of 50 MHz, so I rewrote it right away. Pushed to dev as `6e456de`.

**LSU (OOC_LSU)**

| | LUT | Register-to-register slack |
|---|---|---|
| First version | **2,912** (estimate 2.5k to 3.5k, adapter included) | **−4.019 ns** (29 levels) |

It did not close because three things were in series. As with the uBTB, a serial choice was the main cause.

1. The SQ boundary was computed from the load's LQ number
2. The youngest matching store was chosen by a loop comparing with "the best so far" (a chain of compares, about 15 ns)
3. Whether the write port went to a fill or to the load waited for the result of the search

What was rewritten:

- **A mask of older stores**: each LQ entry keeps the SQ entries older than it as a bit mask. The boundary arithmetic goes.
- **An age matrix of the SQ**: the youngest match comes out as a one-hot select in two levels.
- **Write-port priority**: whenever a load is in M, the port always goes to M. The choice no longer waits for the search.

After the rewrite all 7 seeds still PASS, and all 14 LSU mutations are detected (53 in all). In Yosys 4,768 → 4,292 LUTs, about 2.6k expected in Vivado. The test bench had one place where it crashed on an RTL error; it now reports it instead of crashing.

**FPU breakdown (C1)**: FPU_PIPE is 9,060 LUTs, the same as mmRISC-2's measurement.

| Function | LUT |
|---|---|
| FMA datapath (alignment 1.5k, normalization 1.2k, add 0.8k, others) | about 4.3k |
| Divide / square root (iterative) | about 1.3k |
| Rounder | 1.0k |
| Other operations (compares, min / max, sign, classification and so on) | 0.86k |
| Second half of the float-to-integer conversion | 0.34k |

- **The FPU levers turned out smaller than thought.** The multiply is mostly DSPs, so sharing the multiplier (C2) saves about 0.3k LUTs. Moving the rare operations to an iterative unit (C3) saves about 0.7k to 0.9k. Together about 1.0k to 1.3k, less than the 1.5k to 3k assumed at G0.
- Reflecting this, I updated the outlook for closing the gap in UARCH 6.2. The levers usable without touching fusion, Ethernet or the ceiling come to 3.6k to 4.8k; closing the middle of the estimate (8.8k over) needs fusion level 2 and raising the ceiling to 54k, or more.
- The FMA datapath (about 4.3k) is the double-precision FMA itself, the part kept for performance.

**The next Vivado run** (checking the rewritten LSU):

```
cd FPGA\OOO_OOC
synth_ooo.bat OOC_LSU
```
<!-- /answer -->

## 29. 2026-10-25 11:47:56 JST

```text
I reran synth_ooo.bat OOC_LSU. Please read the result and record it.
```

<!-- answer -->
**Claude Code's answer**

I read the result of the rerun and recorded it in 11.7 of OOC_J.md / OOC.md. The previous rewrite took the shortfall from 4 ns down to 0.35 ns. It is still a little short, so I fixed the remaining path as well. Pushed to dev as `96d9f5f`.

| Run | LUT | Register-to-register slack | Logic levels |
|---|---|---|---|
| First version | 2,912 | −4.019 ns | 29 |
| Previous rewrite (this run) | **2,943** | **−0.352 ns** | 25 |

The size is about the same and stays inside the estimate.

**The remaining path**: from an LQ valid bit to a store's write into the SQ.

1. The choice of the load to try again was once more a loop keeping "the oldest so far", in series
2. Its result chose E's address (a new µop, or a load tried again)
3. A store's misaligned check waited for that choice

A store never comes from a retry, so this was a path with no need to wait.

**What was fixed**

- **The retry choice a cycle ahead**: a waiting entry is chosen by a parallel priority select and put in a register. E only checks with bits that it is still valid and waiting. Retries are rare and any order is correct, so there is no effect on performance.
- **The misaligned check per source**: the issued µop's straight from its address, a retried load's from the LQ, chosen afterwards.

The test PASSes on 7 seeds. One bug injection was added for the new mechanism, and all 15 LSU ones are detected (54 in all).

The next Vivado run (checking the fixed LSU):

```
cd FPGA\OOO_OOC
synth_ooo.bat OOC_LSU
```
<!-- /answer -->

## 30. 2026-10-25 12:07:09 JST

```text
I reran synth_ooo.bat OOC_LSU. Please read the result and record it.
```

<!-- answer -->
**Claude Code's answer**

**The LSU closes at 50 MHz.** Recorded in 11.8 of OOC_J.md / OOC.md and pushed to dev as `4ad3206`.

| Run | LUT | Register-to-register slack | Logic levels |
|---|---|---|---|
| First version | 2,912 | −4.019 ns | 29 |
| First rewrite (mask of older stores, age matrix, write-port priority) | 2,943 | −0.352 ns | 25 |
| **Second fix (the retry choice a cycle ahead, the misaligned check per source)** | **2,969** | **+6.265 ns** | 13 |

- The worst path now is aligning and sign-extending the result of the load in M into `wb_data`, with more than 6 ns of slack.
- 2,969 LUTs. With the D$ adapter (about 0.3k to 0.6k expected) about 3.3k to 3.6k, at the top of the G0 estimate (2.5k to 3.5k, adapter included).

**Effect on the budget** (a row added to UARCH 4.4)

With the LSU measured and the committed-state RAT found while writing the LSU (about 0.3k), the gap widens a little:

| | Low | Middle | High |
|---|---|---|---|
| At G0 | 5.4k | 8.8k | 12.1k |
| **Now (2026-10-25)** | **6.5k** | **9.5k** | **12.5k** |

The blocks not written yet are the front end, TAGE, BTB / RAS, decode, the ROB and control, whose estimates still have their spread. The way forward is unchanged: measure the rest and decide the levers at G0b.
<!-- /answer -->

## 31. 2026-10-25 12:24:35 JST

```text
As the next block of step 2, please go on with the ROB and renaming with the committed-state RAT added. Prepare the unit tests and Vivado scripts too.
```

<!-- answer -->
**Claude Code's answer**

As the second block of step 2, I made the ROB and the committed state of renaming (the committed-state RAT), with unit tests and Vivado scripts. The record is in section 12 of OOC_J.md (English: OOC.md), pushed to dev as `f7435e5`.

**ROB (`RTL/CPU/OOO/OOO_ROB`)**

- **Structure**: 24 µops, 2 in and 2 committed a cycle.
  - The payload (pc, destination, new and old physical registers and so on) is in LUTRAM split in two by the parity of the index. Two consecutive entries always fall in different banks, so each bank needs one write and one read.
  - Done and exception are flip-flops, written by 4 completion ports.
- **Branch mispredictions**: with two in a cycle the older is chosen; `restore` is given and the tail cut back to just after that branch.
- **The head**: an exception at the head becomes a trap with a full flush. A µop that runs only at the head, such as a CSR instruction, is told by `head_ns` that it may run.

**The committed state of renaming**: a RAT written at commit and the committed head of the free list are added; `flush_all` goes back to that state. This was missing from the G0 specification.

**Verification**

- **`tb_rob` (new)**: checked against a reference ROB every cycle, with out-of-order completion, two mispredictions at once, completions for indices not in the ROB, and dispatch in cycles of trap or restore. All PASS on 4 seeds (1.6 million cycles in all).
- **`tb_rename`**: commits and `flush_all` added; PASS (909 flushes).
- **Bug injection**: of the 12 added, 4 were not detected at first. All four turned out to be redundant logic, so they were taken out of the RTL. For example, clearing every busy bit on a flush is not needed, since the registers of the committed state have busy at 0 already. The remaining 8 are all detected (62 in all).

**Size** (Yosys)

| Block | Yosys | Expected in Vivado | G0 estimate |
|---|---|---|---|
| ROB | 1,446 LUTs + 80 LUTRAM | about 1.0k to 1.2k | 0.7k to 1.2k |
| Renaming | 3,216 → 3,769 | about 2.6k to 2.7k (about +0.4k) | +0.3k for the committed state |

The number of checkpoints is 6 at G0, but the RTL's renaming keeps 8, because its ring of numbers assumes a power of two. Whether to go to 6 is decided when the core is put together; in the model 8 → 6 is −0.3% / −0.5%.

**Vivado runs asked**:

```
cd FPGA\OOO_OOC
synth_ooo.bat OOC_ROB
synth_ooo.bat OOC_RENAME
```
<!-- /answer -->

## 32. 2026-10-25 14:04:50 JST

```text
I ran synth_ooo.bat OOC_ROB and synth_ooo.bat OOC_RENAME. Please read the results and record them.
```

<!-- answer -->
**Claude Code's answer**

I read the two results and recorded them in 12.6 of OOC_J.md / OOC.md. Renaming came out as expected, but the ROB came out large because of how it was written, so I fixed it. Pushed to dev as `3e7384c`.

| Block | LUT | LUTRAM | Register-to-register slack |
|---|---|---|---|
| Renaming (with the committed state) | **2,624** (+357) | 0 | +9.905 ns |
| ROB | **5,173** | **0** | +7.018 ns |

- **Renaming**: the committed state added 357 LUTs, as expected (+0.3k to 0.4k). It has plenty of margin at 50 MHz.
- **The ROB closes, but its payload became flip-flops instead of LUTRAM.** Each bank was written by two statements, "slot 0 writes" and "slot 1 writes", so Vivado took them for two write ports and did not use LUTRAM, which has one write. In fact the two never write the same bank in the same cycle, but Vivado cannot see that (Yosys could, which is why the estimate had LUTRAM).
- **What was fixed**: one write per bank, with the writing slot chosen first. The test PASSes on 4 seeds. One bug injection that breaks this choice was added, and all 8 ROB ones are detected (63 in all).

The next Vivado run (checking the fixed ROB; about 1.0k to 1.2k expected):

```
cd FPGA\OOO_OOC
synth_ooo.bat OOC_ROB
```
<!-- /answer -->

## 33. 2026-10-25 14:20:56 JST

```text
I reran synth_ooo.bat OOC_ROB. Please read the result and record it.
```

<!-- answer -->
**Claude Code's answer**

**The fixed ROB is inside the estimate.** Recorded in 12.7 of OOC_J.md / OOC.md and pushed to dev as `67e6150`.

| Run | LUT | of it LUTRAM | Register-to-register slack |
|---|---|---|---|
| First version | 5,173 | 0 | +7.018 ns |
| **Fixed version** | **1,073** | 160 | **+11.060 ns** |

The payload is in LUTRAM now, 4,100 LUTs fewer. It is within the G0 estimate (0.7k to 1.2k), with plenty of margin at 50 MHz.

**Effect on the budget** (a row added to UARCH 4.4)

With the ROB and the renaming with its committed state (2,624) replaced by measurements, the gap becomes:

| | Low | Middle | High |
|---|---|---|---|
| At G0 | 5.4k | 8.8k | 12.1k |
| After the LSU was measured | 6.5k | 9.5k | 12.5k |
| **After the ROB and renaming were measured** | **7.2k** | **9.9k** | **12.7k** |

It widened mainly because the committed state of renaming came in, and because the checkpoints were measured at 8. G0 counted 6; going to 6 saves about 0.25k.

Every block measured so far (ALU, uBTB, fusion, register file, issue queue, renaming, LSU, ROB) closes at 50 MHz. What remains is the front end (fetch, fetch buffer, TAGE, BTB / RAS), decode and control, where the spread of the estimates still lies.
<!-- /answer -->

## 34. 2026-10-25 14:32:31 JST

```text
As the next block of step 2, please go on with fetch and the fetch buffer. Prepare the unit tests and Vivado scripts too.
```

<!-- answer -->
**Claude Code's answer**

I wrote the fetch buffer (`OOO_FBUF`) and the FTQ (`OOO_FTQ`). Both unit tests PASS, and all 16 mutations added are detected. The Vivado scripts are ready, and everything is pushed to dev (bb06c8c). Vivado has not been run yet.

**What I wrote**
- **[OOO_FBUF.sv](../RTL/CPU/OOO/OOO_FBUF/OOO_FBUF.sv)**
  - Instead of UARCH's "ring of 16 parcels", a queue of 4 whole 16-byte blocks.
  - A ring needs a select in front of every parcel; a block queue needs one only at the exit, and the data goes into LUTRAM.
  - Up to 4 instructions a cycle come out of a window of 8 parcels over the head block and the next. 32-bit instructions across blocks are handled.
- **[OOO_FTQ.sv](../RTL/CPU/OOO/OOO_FTQ/OOO_FTQ.sv)**
  - 8 entries in LUTRAM. Each holds the PC, the next address, the taken parcel and 32 bits of predictor state.
  - Two reads for decode and one for branch resolution.
  - pop at commit, restore on a misprediction, and flush_all.

**Verification**
- `tb_fbuf`: a random program runs with random taken transfers, and the run is cut into blocks as fetch would. Every slot's contents and the exact number of instructions given are checked every cycle. PASS on 9 seeds.
- `tb_ftq`: against a reference queue, PASS on 4 seeds. With the existing ones, all 10 tests PASS.
- The tests found two RTL bugs: popping from an empty queue, and not setting the head parcel when a block went into an empty queue. Both fixed.
- 16 mutations added, all detected (79 in all). The two not detected at first were both redundant conditions: stopping the write during flush or restore, which in fact only writes a free slot. They were removed.

**Size (Yosys estimate)**

| Block | Physical LUTs | G0 estimate |
|---|---|---|
| OOC_FBUF | about 1.56k (LUT 1,381 + LUTRAM 176) | the buffer 1.3k to 1.8k |
| OOC_FTQ | about 0.24k (LUT 15 + LUTRAM 224) | within the fetch's 2.0k to 2.8k |

- In the OOC_FBUF harness, decode takes all the instructions given unless it is stalled. That measures the very loop the core will have: state → window → instruction lengths → count taken → head pointer.

Recorded in `Plan/OOC.md` section 13 (and the Japanese version), the fetch rows of `Doc/UARCH`, and the RTL READMEs.

**Request**: please run these two in Vivado.
```
cd FPGA\OOO_OOC
synth_ooo.bat OOC_FBUF
synth_ooo.bat OOC_FTQ
```

The rest of the fetch budget (PC generation, the I$ interface, predecode) is written together with TAGE, BTB and RAS.
<!-- /answer -->

## 35. 2026-10-25 15:16:49 JST

```text
I ran FBUF and FTQ in Vivado.
```

<!-- answer -->
**Claude Code's answer**

(No answer was recorded: the safety check returned no verdict and the turn stopped. Reading the Vivado results and the fix are in the answer to 36.)
<!-- /answer -->

## 36. 2026-10-25 15:25:30 JST

```text
Please try again
```

<!-- answer -->
**Claude Code's answer**

I tried again, but the shell is still unusable. The safety check returns no verdict, so even a simple command like `ls` is stopped. The FBUF fix is neither tested nor committed.

**Vivado results** (recorded in `Plan/OOC.md` 13.6, the Japanese version, and `Doc/UARCH`)

| Block | LUT | of it LUTRAM | FF | Register-to-register slack | Levels |
|---|---|---|---|---|---|
| OOC_FBUF | **931** | 192 | 323 | **+0.539 ns** | 16 |
| OOC_FTQ | **148** | 132 | 329 | +15.844 ns | 1 |

- Both are smaller than the Yosys estimates (1.56k → 931, 0.24k → 148) and well inside the G0 estimate.
- The FTQ has plenty of margin too.
- The FBUF closes at 50 MHz, but with only 0.539 ns. The worst path reads LUTRAM twice.
  - Path: `hb` → block data read → window → chain of instruction lengths → count taken → `npop` → read of `bs[hb+npop]` → `hoff`
  - In the core, place and route will be worse than alone, so this margin is too thin.

**Fix (written, not run yet)**
- In [OOO_FBUF.sv](../RTL/CPU/OOO/OOO_FBUF/OOO_FBUF.sv), every candidate for the next head parcel is ready before `npop`, and `npop` only selects among them.
  - The four candidates: further into the head block, into the next block, the start of the block after it (a third read port), the block coming in.
  - The end of the path loses a LUTRAM read and a LUT, about 2 ns.
- I checked by reading the code, case by case of `npop`, that it gives the same values as before. Not yet by the tests.
- Three mutations rewritten for the new code, and one (M86) added.
- The contract for the core is recorded too: decode's count taken comes only from the buffer's own valid instructions and a registered stall.

When the shell is back, in this order:
1. lint, `tb_fbuf` (9 seeds), all 10 tests
2. the FBUF mutations
3. commit and push

Then please rerun `synth_ooo.bat OOC_FBUF`.
<!-- /answer -->

## 37. 2026-10-25 15:29:36 JST

```text
Please try again. Go on through the tests, the bug injection, commit and push.
```

<!-- answer -->
**Claude Code's answer**

I tried again, and again it could not run. The safety check returns no verdict, so not only Bash but also running from the terminal panel is stopped. The FBUF fix is as written; no tests, bug injection or commit yet.

The checks are in one script:

```bash
bash SIM/OOO_UNIT/obj_dir/fbuf_check.sh
```

Please run it at the top of the repository. It does four things:
- lint of `OOO_FBUF.sv`
- all 10 tests (`run.sh`)
- `tb_fbuf` on 8 seeds
- the 12 FBUF mutations (M70 to M80 and M86)

The results go into `SIM/OOO_UNIT/obj_dir/fbuf_check.txt`. Reading files works without the check, so tell me when it has run and I will read and judge it.

If all is well, I commit and push as soon as the shell is back: the fix, `mutate.py`, `OOC 13.6`, `UARCH`, the prompt log. Then please rerun `synth_ooo.bat OOC_FBUF`.

If you switch the permission mode away from auto in the settings, I may be able to run it myself.
<!-- /answer -->

## 38. 2026-10-25 15:31:39 JST

```text
I ran fbuf_check.sh. Please read obj_dir/fbuf_check.txt, and if there is no problem go on through commit and push.
```

<!-- answer -->
**Claude Code's answer**

Thank you for running it, but the result file `SIM/OOO_UNIT/obj_dir/fbuf_check.txt` is not there. The script seems not to have run in this repository. The work folder of M86, the mutation just added, is missing too, so it did not run partway either. Most likely it was run from a folder other than the top of the repository, and the relative path `bash SIM/OOO_UNIT/...` found no file.

With the absolute path it runs from anywhere:

```bash
bash /media/psf/Home/Documents/CQ/RISCV/mmRISC/mmRISC-3/SIM/OOO_UNIT/obj_dir/fbuf_check.sh
```

It runs all the tests and 12 mutations, so it takes several minutes to a quarter of an hour.

The `/auto-mode-setup` settings went in, but the safety check on my side still returns no verdict, and both Bash and reading the terminal stay stopped. If you switch the permission mode away from auto (to approval), I can run it myself without this check and go on through commit and push.
<!-- /answer -->

## 39. 2026-10-25 15:35:45 JST

```text
I reran fbuf_check.sh with the absolute path. Please read fbuf_check.txt, and if there is no problem go on through commit and push.
```

<!-- answer -->
**Claude Code's answer**

I checked `fbuf_check.txt`, found no problem, and committed and pushed the FBUF fix to dev (e668be9). The slack of the new path has not been measured in Vivado yet.

**Results of the check**
- No lint warnings.
- All 10 unit tests PASS, and `tb_fbuf` PASSes on 9 seeds.
- In the first run of the bug injection, 11 were detected and 1 (M80) was not applied.
  - Rewriting the npop line had removed the text M80 replaces.
  - I fixed its definition and reran it; M80 is detected too. All 12 FBUF mutations are detected (80 in all).
- The shell came back partway, so I reran M80 and did the commit and push myself.

**What was committed**
- The fix to `OOO_FBUF.sv`: the candidates for the next head parcel are read before `npop`, which only selects among them.
- `mutate.py`, `Plan/OOC` 13.6, `Doc/UARCH`, the RTL READMEs (all in both languages).
- The Vivado reports of OOC_FBUF and OOC_FTQ.
- The prompt log (English for 35 to 39). 35 has a note that no answer was recorded, since the turn stopped on the safety check's failure.
- The temporary `fbuf_check.sh` was removed.

**Request**: please rerun `synth_ooo.bat OOC_FBUF`. The size should hardly change, and the slack should grow by about 2 ns from +0.539 ns.
<!-- /answer -->

## 40. 2026-10-25 16:00:46 JST

```text
I ran synth_ooo.bat OOC_FBUF.
```

<!-- answer -->
**Claude Code's answer**

The fetch buffer rerun widened the slack from +0.539 ns to **+3.541 ns**. The size, 940 LUTs, hardly changed.

| Run | LUT | of it LUTRAM | FF | Register-to-register slack | Levels |
|---|---|---|---|---|---|
| OOC_FBUF (first version) | 931 | 192 | 323 | +0.539 ns | 16 |
| **OOC_FBUF (fixed)** | **940** | 192 | 323 | **+3.541 ns** | 14 |

- **The slack grew by 3.0 ns**, more than the 2 ns or so expected, for only 9 more LUTs (the third port reading the block starts).
- **The worst path is now the loop itself.** It starts and ends at the head pointer `hb`, and the second LUTRAM read is gone.
  - Path: `hb` → block data → window → chain of instruction lengths → count taken → `npop` → `hb`
  - What remains is the window and the length chain; 79 % of the delay is routing.
- **Budget**: the fetch buffer and the FTQ together come to about 1.09k (940 + 148).
  - The fetch row of UARCH 4.3 (2.0k to 2.8k) also holds PC generation, the I$ interface and predecode, not written yet.
  - So the gap in 4.4 is left as it is until the whole fetch is measured.

Recorded in `Plan/OOC.md` 13.7 (and the Japanese version) and the fetch rows of `Doc/UARCH`, with the English of the prompt log (answer 39 and prompt 40). Pushed to dev (cfc712f).
<!-- /answer -->

## 41. 2026-10-25 16:16:40 JST

```text
Please lay out the work from here on.
```

<!-- answer -->
**Claude Code's answer**

I laid out the work up to G1 from the steps of `Doc/UARCH.md` section 8, the budget table of 4.3 and the open items of `Plan/OOC.md` 11.4. We are now in the second half of step 2 (the RTL block by block).

#### Done so far
- **Step 1**: the lock-step checker (`SIM/LOCKSTEP`).
- **Blocks of step 2 measured**: ALU2, uBTB, fusion, PRF, IQ, renaming (with the committed state), LSU, ROB, fetch buffer, FTQ. All close at 50 MHz.
- **Step 2'**: the FPU breakdown (C1).

#### Work left

**A. The remaining blocks of step 2** (each with unit tests, bug injection and Vivado scripts)

| # | Block | G0 estimate | Content |
|---|---|---|---|
| A1 | The rest of the front end | about 2.1k to 3.9k | PC generation and redirects (F0), I$ interface, predecode, TAGE-S logic (tables in BRAM), BTB, RAS 16 |
| A2 | Decode × 4 and RVC expansion × 4 | 1.0k to 1.6k | Takes the FBUF's output and feeds the measured fusion block |
| A3 | D$ adapter | 0.3k to 0.6k | Connects the LSU to mmRISC-2's D$ |
| A4 | Issue-queue payload | 0.4k to 0.7k | LUTRAM, 2 writes / 3 reads |

- A1 has the widest estimate (about 1.8k), so as with the LSU I recommend measuring it first.
- A1 also checks the timing of the F0 loop (uBTB → next PC).

**B. To decide before assembling the core**
- **B1 How to stop the dependents of a missing load (the replay policy)**: the biggest design decision left open in 11.4.
  - It will likely add the cancellation of speculative wakeups to the issue queue, which changes the size and timing of the measured `OOO_IQ`.
  - So it should be decided well before assembly, at the latest before G0b.
- **B2 Checkpoints 8 → 6**: the RTL has 8 now. 6 saves about 0.25k, −0.3 % / −0.5 % in the model. It can be decided at G0b.

**C. In parallel**
- **C1 Step 2''**: give the model the kind of operation per instruction, to measure L7 (asymmetric ALUs, −0.7k to −1.0k). Needed before G0b.
- **C2 riscv-arch-test setup**: `~/RISCV/riscv-arch-test` is cloned. Building the tests and running them through Spike and the lock-step checker can be done now, without the core.

**D. Step 3: G0b (the budget gate)**
- Once A1 to A4 are measured, rebuild the tables of 4.3 and 4.4.
- The gap is now about 9.9k in the middle.
- Then apply the levers of 6.2 in the decided order and let the author decide (L1 → L3 → L4 to L6 → L7 → L9 → L10 ...). No lever that removes instructions.

**E. Step 4: assembling the core** (M-mode, bare metal)
- Dispatch, branch resolution and redirect, commit and exceptions, MDU, minimal CSRs (estimate 1.5k to 2.5k).
- Checked by riscv-arch-test and the lock-step checker; CoreMark in simulation compared with the model.

**F. Step 5: G1**
- CoreMark in simulation within ±5 % of the model.
- The whole core synthesized OOC in Vivado: LUTs and 50 MHz.

#### Recommended order
1. **A1 the rest of the front end**: the widest budget, and the F0 timing.
2. **B1 the replay policy**: decide it in the documents, add the cancellation to `OOO_IQ`, measure again.
3. **A2 decode**, **A3 D$ adapter**, **A4 IQ payload**.
4. **C1 operation kinds in the model**, at the same time as A2.
5. **D G0b**, the author's decision.
6. **E assembly**, with C2 (riscv-arch-test) ready before it.
7. **F G1**.

The Vivado runs of A1 to A4 and B1 are each asked of the author.

The English of the prompt log (answer 40 and prompt 41) is added but not committed yet; it goes in with the next block.
<!-- /answer -->

## 42. 2026-10-25 16:20:52 JST

```text
As recommended, please go on next with the front end (PC generation, the I$ interface, predecode, TAGE-S, BTB, RAS). Prepare the unit tests and Vivado scripts too.
```

<!-- answer -->
**Claude Code's answer**

I wrote the front end: PC generation, the I$ interface, predecode, TAGE-S, BTB and RAS. All 15 unit tests PASS, and all 42 mutations added are detected (122 in all). The Vivado script is ready, and everything is pushed to dev (299588c). Vivado has not been run yet.

#### Measured first: TAGE-S per block
The block-RAM tables are read in F1 with the fetch address only, before predecode has found the branches. So predicting one branch at a time as the model does cannot be built. I compared per-block forms on CoreMark's conditional branches.

| Predictor | -O2 | max. optimization |
|---|---|---|
| The model (per branch) | 0.761 % | 0.683 % |
| Per block, 2 slots | 0.808 % | **1.303 %** |
| **Per block, 3 slots** (the realistic case, history lagging 2 blocks) | 0.821 % | 0.845 % |

- With 2 slots, the maximum-optimization build has many blocks with a third branch, and accuracy drops. 3 slots fix it, and no branch ever reaches a 4th slot.
- Against the model, the cost is estimated at about −0.2 % / −0.5 %.
- The periodic halving of the useful counters has no effect, so it is left out: no scan of every row is needed.

#### The blocks
- **`OOO_PREDEC`**: instruction boundaries and the kind of control transfers; the targets of branches and jal from 8 adders in parallel.
- **`OOO_BTB`**: since predecode gives the direct targets, it holds **indirect jumps only**; 256 rows in block RAM.
- **`OOO_TAGE`**: 4 tables of 1024 rows, each row with direction counters for 3 slots; updated at commit from 270 bits of metadata kept in the FTQ.
- **`OOO_RAS`**: 16 entries, recovered from per-block snapshots.
- **`OOO_FETCH`**: the F0–F2 control, with the uBTB inside.
  - The I$ is handled with the timing of mmRISC-2's ICACHE.
  - Requests go out only as far as the fetch buffer and the FTQ have room (credit).
  - When F2's decision differs from the uBTB, F0 starts again (override) and the uBTB is trained.
  - A 32-bit instruction across two lines is carried to the next block for predecode.

#### Found in verification
- Bug injection left 2 mutations undetected. Tracing them showed that the counter predicting a block's 4th or later conditional branch was never trained, so it was in effect "always taken".
- So a 4th or later branch is now predicted **not taken**, constantly. No branch in CoreMark gets that far. The test program got places with compressed branches packed densely.
- `tb_fetch` runs a random program along its true path. Every fetch address of every cycle and every block's decision (end, taken, next address, 270 bits of metadata, RAS snapshot) are checked against mirrors of the predictors. PASS on 11 programs.

#### Size (Yosys)
- `OOC_FRONT`: 5,884 LUTs + 116 LUTRAM, 6 block RAMs.
- Yosys has given 1.6 to 2.4 times Vivado's LUTs so far, so about 3k to 3.7k are expected in Vivado. The G0 estimate for this part is 3.0k to 4.8k.
- What worries me most is the timing of the F2 path (I$ data → predecode → first taken → compare with the next address → redirect).

#### Left for the core's assembly
- The state the FTQ keeps grows from 32 to 312 bits a block (about +0.2k), and it must also hold the outcomes of the slot branches.
- The I$ (mmRISC-2's ICACHE) is widened to 16 bytes; no kill is used.

Recorded in `Plan/OOC.md` section 14 (and the Japanese version), 3.2 and 4.3 of `Doc/UARCH`, the RTL READMEs, and `Plan/model/results/tageblk.txt`.

**Request**: please run this in Vivado.
```
cd FPGA\OOO_OOC
synth_ooo.bat OOC_FRONT
```
<!-- /answer -->

## 43. 2026-10-25 17:28:39 JST

```text
I ran synth_ooo.bat OOC_FRONT.
```

<!-- answer -->
**Claude Code's answer**

The whole front end is **2,968 LUTs**, at the bottom of its estimate (3.0k to 4.8k) even with the uBTB. But the timing missed by **−0.162 ns (25 levels)**, so I fixed it. Pushed to dev (56e266a); whether it closes now waits for the rerun.

| Run | LUT | of it LUTRAM | FF | Block RAM | Register-to-register slack | Levels |
|---|---|---|---|---|---|---|
| OOC_FRONT | **2,968** | 106 | 2,538 | 5.5 tiles | **−0.162 ns** | 25 |

- **Size**: Vivado / Yosys was 0.50.
  - Vivado moved the logic of predecode and control into the instances next to it (u_ubtb grew from 910 alone to 1,565). So the breakdown by module means nothing; only the total counts.
  - Block RAM: 4.5 tiles for TAGE, 1 for the BTB.
- **Timing**: the worst path was the F2 override path I was worried about.
  - Path: the head request's address read from the queue's LUTRAM (1.4 ns) → predecode → slots → TAGE → first taken → target select → 38-bit compare with the next address (a carry chain, 1.7 ns) → into the uBTB's fetch address. 75 % of the delay is routing.

**Fixed** (two places)
- The head request's address is kept in a register of its own. The path now starts at a flip-flop, not at a LUTRAM read.
- The compare is taken out from behind the select. Every candidate (8 targets, the RAS top, the BTB, the next line) is compared in parallel, and the one-hot of the first taken transfer selects the result. The targets come out of the adders long before the decision, so the compares are not on the path.

**Checked**
- `tb_fetch` gives the same results as before, cycle for cycle, and PASSes on 11 programs.
- 3 mutations added for the new logic (M129–M131); all 17 of the fetch control are detected (125 in all).
- Yosys: 5,797 LUTs + 88 LUTRAM, no larger.

Recorded in `Plan/OOC.md` 14.5 (and the Japanese version), the TAGE-S row of `Doc/UARCH`, the RTL READMEs and the prompt log (answer 42 and the English of 43).

**Request**: please rerun `synth_ooo.bat OOC_FRONT`. About 3 ns more slack is expected, with about the same size.
<!-- /answer -->

## 44. 2026-10-25 17:42:54 JST

```text
I reran it.
```

<!-- answer -->
**Claude Code's answer**

The front end closes at 50 MHz.

| Run | LUT | of it LUTRAM | FF | Block RAM | Register-to-register slack | Levels |
|---|---|---|---|---|---|---|
| OOC_FRONT (first version) | 2,968 | 106 | 2,538 | 5.5 tiles | −0.162 ns | 25 |
| **OOC_FRONT (fixed)** | **3,076** | 82 | 2,576 | 5.5 tiles | **+0.959 ns** | 16 |

- **The slack grew by 1.1 ns and it closes.** Not the 3 ns or so expected: with the override path shortened, another path became the worst. 25 levels went to 16, and the parallel compares cost 108 LUTs.
- **The worst path now** runs from the head address through F2's decision and the uBTB's training (the match against its 16 entries) into the write enable of a uBTB entry.
  - If the core lacks margin later, registering the training and applying it a cycle late shortens it, with hardly any effect on the predictions. Not done now.
- **The budget** (a row added to UARCH 4.4): the estimates of the fetch buffer, the FTQ and the front end are replaced with the measured values, with the FTQ widened and the I$ to 16 bytes added.

| | Low | Middle | High |
|---|---|---|---|
| After the ROB and renaming were measured | 7.2k | 9.9k | 12.7k |
| **After the front end was measured** | **7.5k** | **9.5k** | **11.4k** |

The spread narrows and the middle drops by 0.4k. What is left unwritten is decode, the issue-queue payload, the D$ adapter and the control, about ±1.4k together.

Recorded in `Plan/OOC.md` 14.6 (and the Japanese version), 4.3 and 4.4 of `Doc/UARCH`, and the prompt log (answer 43 and the English of 44); pushed to dev (5f1663d).

Next, in the order laid out before, I recommend deciding how to hold back the dependents of a missing load (the replay policy, B1).
<!-- /answer -->

## 45. 2026-10-25 17:47:09 JST

```text
As recommended, next please decide how to hold back the dependents of a missing load (the replay policy, B1), and add the cancellation to OOO_IQ. Prepare the unit tests and Vivado scripts too.
```

(During this turn I asked the author which policy to take, with the CoreMark measurement: a replay trap at commit, recommended, about +0.05k LUTs, or selective replay in the issue queue, about +0.7k to 1.2k. The author chose selective replay in the issue queue.)

<!-- answer -->
**Claude Code's answer**

As you decided, a missing load is handled by selective replay in the issue queue, built into `OOO_IQ`. All 15 unit tests PASS and all 21 IQ mutations are detected (146 in all). Pushed to dev (5935e45). Vivado has not been run yet.

**Measured first**: in 10 iterations of CoreMark, the only loads that could not give their result in the expected cycle were the 26 cold D$ misses. Partial overlaps with stores: 0. You chose the policy having seen this.

**The policy**
- **Load slots**: a load issued in cycle c owns slot "c mod 4", and at c+3 the `ld_cancel` of the LSU's M decides "cancel" or "confirm".
- **Masks**: the wakeup buses carry the mask of the open loads a value relies on. Each source remembers it, and a µop issues with its sources' masks combined (`iss_ldm`).
- **Kept entries**: a µop issued on an open load keeps its entry until the load is confirmed. On a cancel it goes back to waiting, and the sources woken through that load go back to not ready.
- **The cancelled load**: not issued again from the queue. It waits in its entry until the LSU's late answer.
- **Correction at dispatch**: a source whose producer waits in the queue is not ready whatever renaming says, and gets the producer's mask if the producer is unconfirmed. Instead of a table of masks for 64 registers (about 1k LUTs), the queue's producers are compared.

**Changed on the way**: at first I decided at c+4, with `ld_cancel` through a register. But measured in the model, keeping the entries a cycle longer cost a lot.

| Configuration (G0) | -O2 | max. optimization |
|---|---|---|
| Entries freed at issue (so far) | 6.564 | 6.801 |
| Kept until c+4 (through a register) | 6.491 (−1.1 %) | 6.766 (−0.5 %) |
| **Kept until c+3 (as built)** | **6.550 (−0.2 %)** | **6.786 (−0.2 %)** |

The M-stage signal comes at the end of the cycle, so it is kept out of the select loop and acts only on the entries' next state. A µop selected in the cycle of the cancel is taken back as if not issued. `ld_kill` for the units is given a cycle later.

**Verification**
- `tb_iq` is rewritten: an account follows, for every value, "the open loads it relies on". A quarter of the loads are cancelled.
- Renaming's ready bits are given without knowing about cancels, so the queue's correction is tested too. PASS on 12 seeds.
- Checked: every cycle's issue, its mask, `ld_kill`, and the number of free entries.

**Size**: Yosys 5,255 → 7,288 LUTs at 16 entries (+2.0k). With the ratios so far, about **+1.0k** in the core. The budget gap is updated once Vivado gives the number.

**Needed at the core's assembly** (recorded in `Plan/OOC.md` 15.2)
- Every unit drops a µop in RR/EX whose `iss_ldm` meets `ld_kill`; in the LSU, no SQ write and no D$ request either.
- Renaming's ready bits are set with the wakeup broadcasts. This is unrelated to this change: it was needed before, and I noticed now that setting them at write-back would miss some.
- Holding loads in the queue until `lsu_st_known` is still to be wired.

Recorded in `Plan/OOC.md` section 15 (and the Japanese version), 3.5, 3.7 and 4.3 of `Doc/UARCH`, the RTL READMEs, the model (`keep_spec` and `results/g0.txt`) and the prompt log.

**Request**: please run this in Vivado.
```
cd FPGA\OOO_OOC
synth_ooo.bat OOO_IQ
```
<!-- /answer -->

## 46. 2026-10-25 19:47:18 JST

```text
I have finished running OOO_IQ.
```

<!-- answer -->
**Claude Code's answer**

The issue queue with selective replay closes at 50 MHz, but came out larger than estimated.

| Run | LUT | FF | Register-to-register slack | Levels |
|---|---|---|---|---|
| OOO_IQ, 16 entries (previous version) | 3,143 | 702 | +5.065 ns | 12 |
| **With selective replay, 16 entries** | **4,974** | 975 | **+3.309 ns** | 13 |

- **Timing**: it closes with 3.3 ns to spare. The worst path is still the wakeup-select loop; `ld_cancel` is not on it. The 1.8 ns lost is mostly longer routing in a larger block (83 % of the delay is routing).
- **Size**: +1,831 LUTs at 16 entries, about **+1.4k** at G0's 12 entries.
  - The estimate was +1.0k, and the range shown when you decided was +0.7k to 1.2k; it is above even its top.
  - Two causes: the per-source masks (32 sources × 4 bits, chosen from 6 buses and cleared by confirm and cancel) and the dispatch compares against the 16 producers.
- **Budget** (a row added to UARCH 4.4):

| | Low | Middle | High |
|---|---|---|---|
| After the front end was measured | 7.5k | 9.5k | 11.4k |
| **After the IQ (with replay) was measured** | **8.9k** | **10.9k** | **12.8k** |

- **A lever for G0b**: going back to the replay trap at commit saves about 1.4k and gains 0.2 % on CoreMark (no kept entries). In exchange, code that misses refetches on every D$ miss. It is listed in the levers, but the policy stays as you decided; whether to change it is yours at G0b.

Recorded in `Plan/OOC.md` 15.5 (and the Japanese version), 4.3 and 4.4 of `Doc/UARCH`, and the prompt log (answer 45 and the English of 46). The English of 45 notes the question I asked about the policy. Pushed to dev (adf12c8).

Next is either decode × 4 and RVC expansion (A2), in the order laid out, or first looking at whether this IQ can be made smaller.
<!-- /answer -->

## 47. 2026-10-25 19:50:21 JST

```text
First, please look at whether the IQ with selective replay can be made smaller.
```

<!-- answer -->
**Claude Code's answer**

The IQ got smaller: in Yosys, 7,288 → **6,172 LUTs** at 16 entries (−15 %). The issue is the same, cycle for cycle; all 15 tests PASS and all 146 mutations are detected. Pushed to dev (7d93d41); not yet checked in Vivado.

**How**: each part was taken out and measured in Yosys. But the same logic moves by hundreds of LUTs with how it is written, so I checked against a count of the structure before deciding.

**Changes taken**
- **Freeing the cancelled load's entry**: it was compared with all 6 wakeup buses; now with the 2 external ones only. The late answer always comes on the external buses.
- **Load slots from 4 to 3**: a load is open for 3 cycles after its issue, so the masks only ever hold the last 3 loads.
  - The 4th slot was there because the next load takes the slot in the cycle it is decided.
  - With 3, a load's own bit is kept out of that cycle's decision and out of the mask for the units.
  - Every mask bit is a quarter fewer.
- **Redundant logic removed**: with 3 slots, clearing confirmed bits in a load's delayed wakeup became unnecessary; bug injection found it, so it was removed.

**Considered and not taken**
- **Waiting at dispatch for the producer's confirmation**: hardly any loss in the model (−0.06 % / 0.00 % / −0.14 %). But every source needs an entry number and a 16-to-1 select, more than the logic it replaces.
- **Stopping dispatch until the confirmation**: cheap logic, but −1.5 % / −5.9 % in performance.
- **The per-source masks themselves**: the largest part, but needed to handle the cancels correctly; they cannot go.

**Expected**: with last time's Vivado / Yosys of 0.68, 4,974 → about 4.2k at 16 entries, about 3.3k at 12. The increase over the version without replay (about 2.45k at 12) would shrink from +1.4k to about +0.85k. The budget table is updated once Vivado gives the number.

Recorded in `Plan/OOC.md` 15.6 (and the Japanese version) and the prompt log (answer 46 and the English of 47).

**Request**: please run `synth_ooo.bat OOO_IQ` once more.
<!-- /answer -->

## 48. 2026-10-25 21:29:43 JST

```text
I ran synth_ooo.bat OOO_IQ. Please check it.
```

<!-- answer -->
**Claude Code's answer**

I checked it. The estimate I gave last time was wrong: Yosys had fallen 15 %, but in Vivado **the LUTs did not fall**.

| Run (16 entries) | LUT | FF | Register-to-register slack | Levels |
|---|---|---|---|---|
| Before the replay | 3,143 | 702 | +5.065 ns | 12 |
| With selective replay | 4,974 | 975 | +3.309 ns | 13 |
| **After last time's reductions** | **4,977** | **924** | **+2.857 ns** | 12 |

- **The LUTs are the same** (4,974 → 4,977). Only the FFs fell, by the 4th mask bit (975 → 924).
  - Vivado apparently built efficiently from the start the parts Yosys counted twice: the compare of the cancelled load's tag with buses that never carry it, and the 4th mask bit.
  - Vivado's numbers also move by a few percent from run to run.
  - Last time I said "shrinks to about +0.85k"; taking the Yosys difference as the estimate was the mistake. This made it clear that Yosys cannot judge small structural differences. The lesson is recorded, and from now on a saving is promised only subject to Vivado's confirmation.
- **Timing**: it still closes at 50 MHz with 2.9 ns to spare.
- **Budget**: the gap stays at 8.9k / 10.9k / 12.8k; selective replay costs about +1.4k at 12 entries. Last time's RTL changes stay: the behavior is the same, with fewer FFs and a simpler build.
- **Further reduction**: no more can come from details. Most of it is the per-source masks, which cannot go while the replay is selective. The big lever left is the policy itself (the replay trap at commit, about −1.4k), listed for your decision at G0b.

Recorded in `Plan/OOC.md` 15.7 (and the Japanese version), the issue-queue row of `Doc/UARCH`, and the prompt log (answer 47 and the English of 48); pushed to dev (51ce7c1).
<!-- /answer -->

## 49. 2026-10-25 21:58:01 JST

```text
Next, please go on with decode × 4 and RVC expansion (A2). Prepare the unit tests and Vivado scripts too.
```

<!-- answer -->
**Claude Code's answer**

I wrote decode × 4 and RVC expansion (A2). All 16 unit tests PASS and all 20 mutations added are detected (166 in all). The Vivado script is ready, and everything is pushed to dev (8c31e6a). Vivado has not been run yet.

**How: mmRISC-2's decoders as they are**
- mmRISC-2 Rev.02's `CORE_DECOMP` (RVC → 32-bit) and `CORE_DEC` (RV64GC + Zba/Zbb/Zbc/Zbs/Zicond/Zicsr/Zifencei/Zicboz, privileged instructions) are brought unchanged into `RTL/CPU/CORE`.
  - The instruction set is kept as mmRISC-2's, and the ALU's operation encoding is the same, so the decode result goes on as it is.
  - In mmRISC-2 these booted Linux.
- The new **`OOO_DEC`** expands RVC and decodes in each of the 4 slots, and derives the fields the other blocks use.

| To | Fields |
|---|---|
| Fusion (`OOO_FUSE`) | class, op kind, integer registers, whether the narrowed second stage can run it |
| Issue queue | port, 2-cycle result, result from outside |
| ROB | illegal, the mark of instructions that run only at the ROB head |

**How it is checked (`tb_dec`)**
- Two references. One is a decoder and RVC expander written separately from the specification's tables; the RVC expansion uses Spike's own field extractors. The other decides whether an instruction exists, by **actually running it in Spike**.
- At first I tried to decide that with Spike's disassembler, but it could not be used: whatever the ISA string, it knows every extension, vector and quad included, and it takes the reserved RVC encodings.
- Running it, Spike still accepts vector instructions without V, so only the vector encoding space is left out of the judgment.
- All 49,152 RVC encodings and 3,000,000 32-bit words. First the reference and Spike were checked to agree (no difference); then every output of the RTL against the reference: PASS.
- Two redundant conditions found on the way were removed. The test now also checks that illegal instructions have no register or port.

**Size (Yosys)**: `OOC_DEC` is 2,246 LUTs. With the ratios so far, about 1.1k to 1.8k, near the top of the estimate (1.0k to 1.6k). The harness keeps every field, FP and CSR included, so in the Phase 1 core the unused part is removed by synthesis and it should be smaller.

Recorded in `Plan/OOC.md` section 16 (and the Japanese version), 3.3 and 4.3 of `Doc/UARCH`, `RTL/CPU/CORE/README` (new), the RTL READMEs and the prompt log (answer 48 and the English of 49).

**Request**: please run this in Vivado.
```
cd FPGA\OOO_OOC
synth_ooo.bat OOC_DEC
```
<!-- /answer -->

## 50. 2026-10-25 23:25:04 JST

```text
synth_ooo.bat OOC_DEC has finished.
```

<!-- answer -->
**Claude Code's answer**

Decode closes at 50 MHz with plenty of margin, but its size is above the estimate.

| Run | LUT | FF | Register-to-register slack | Levels |
|---|---|---|---|---|
| OOC_DEC (4 slots, every field) | **1,980** | 628 | **+8.048 ns** | 9 |

- **Timing**: 11.8 ns, comfortably closed.
- **Size**: the estimate was 1.0k to 1.6k; it came to about 495 LUTs a slot.
  - Inside mmRISC-2's pipeline, `CORE_DEC` + `CORE_DECOMP` were 356 LUTs.
  - The difference is the fields `OOO_DEC` derives and the outputs mmRISC-2's pipeline did not use.
  - Last time I said "the fields Phase 1 does not use disappear and it gets smaller", but I counted the FP and CSR fields in the budget: the instruction set is kept, so the final core decodes them too.
- **Budget** (a row added to UARCH 4.4):

| | Low | Middle | High |
|---|---|---|---|
| After the IQ with replay was measured | 8.9k | 10.9k | 12.8k |
| **After decode was measured** | **9.9k** | **11.6k** | **13.2k** |

- What is left unwritten is the issue-queue payload, the D$ adapter and the control.
- Sharing or narrowing decode in some slots would change the model's assumptions, so I did not try it. If needed, it becomes an item for G0b.

Recorded in `Plan/OOC.md` 16.4 (and the Japanese version), 4.3 and 4.4 of `Doc/UARCH`, and the prompt log (answer 49 and the English of 50); pushed to dev (e5a12df).

The gap has widened to 11.6k in the middle. There are two ways on: measure the remaining small blocks first (the issue-queue payload A4 and the D$ adapter A3), or start the G0b budget review now.
<!-- /answer -->

## 51. 2026-10-25 23:31:14 JST

```text
Next, please go ahead with the issue-queue payload (A4) and the D$ adapter (A3). Prepare everything up to the unit tests and the Vivado scripts.
```

<!-- answer -->
**Claude Code's answer**

I wrote the issue-queue payload (A4) and the D$ adapter (A3), up to the unit tests and the Vivado scripts. All 18 tests PASS and all 183 bug injections are detected. It is pushed to dev (ecd950c), but Vivado has not been run yet.

**A4: the issue-queue payload (`OOO_IQPL`)**
- A LUTRAM with 2 writes and 3 reads. It has two banks with one write port each, and remembers per entry, in one bit, which bank wrote it last (LVT).
- Each bank is written by one statement so that Vivado makes LUTRAM of it (what we learned with the ROB).
- The write address is needed, so `OOO_IQ` now outputs `disp_entry`. tb_iq now also checks the entry number of every µop.
- The record is 96 bits for now. Counting the fields needed gives about 91 bits; it is fixed when the core is put together.

**A3: the D$ adapter (`OOO_DCAD`)**
- **What did not match**: the LSU waits for hit and data in the cycle after the request (M), while mmRISC-2's D$ answers 2 cycles later at the earliest, in request order.
- **Only one output was added to the D$**: `d_hit_now` gives a load hit in the cycle stage 1 finds it. The D$ files were copied to `RTL/CPU/CACHE`.
  - mmRISC-2's condition "no older answer waiting" is only there to answer in order, so I left it out.
  - Hits now come back under misses too. In the layout with many evictions, hits in M went from about 4,400 to about 10,300.
- **Answers of misses**: the D$'s in-order answers are given to the LSU as fills by LQ entry.
- **The rule that keeps stale values out**: a load the LSU tries again can receive the answer of its first request late. That answer is an old value without the store that came in between. So when an entry sends a new request, its older answers are dropped.
- **`dc_kill` was removed**: bug injection showed it is not needed given the rule above, as with the LSU's epoch.

**Verification**
- tb_dcad puts together the LSU, the adapter, the real D$ and an AXI4 memory model, keeping all of tb_lsu's checks.
  - 6 lines are put in one set of the 4-way D$, so that evictions and write-backs happen all the time.
  - PASS on 5 seeds in each of two layouts.
- Bug injection found one hole in the test: the adapter seldom kept answers. A hook that holds the fills now and then was added, and it is detected now.

**Size (Yosys)**

| Block | Yosys | G0 estimate |
|---|---|---|
| OOC_IQPL | 1,202 LUTs + 384 LUT RAM | 0.4k to 0.7k |
| OOO_DCAD (alone) | 486 LUTs + 72 LUT RAM | 0.3k to 0.6k |

**What worries me: the timing of the hit path**
- The path is the D$'s tag RAM → hit → the LSU's M → `wb_data` / `ld_cancel`.
- In mmRISC-2, tag to hit is already 12 levels (+4.4 ns of margin), and the LSU's M is 13 levels. Whether it fits 50 MHz is not known until OOC_LSUDC (LSU + adapter + D$) is run.
- The result's `summary.txt` now also has a row per instance (the adapter's own size).

The other points left for the assembly (reporting the D$'s bus errors, loads to peripherals) are in `Plan/OOC.md` 17.4.

```
cd FPGA\OOO_OOC
synth_ooo.bat OOC_IQPL
synth_ooo.bat OOC_LSUDC
```
<!-- /answer -->

## 52. 2026-10-26 20:36:45 JST

```text
I ran synth_ooo.bat OOC_IQPL and synth_ooo.bat OOC_LSUDC. Please check output/*/summary.txt.
```

<!-- answer -->
**Claude Code's answer**

Both close at 50 MHz. The payload is just above the top of its estimate; the adapter is below its estimate.

| Run | LUT | of it LUT RAM | Register-to-register slack | Levels |
|---|---|---|---|---|
| OOC_IQPL (16 entries × 96 bits) | **711** | 384 | **+12.237 ns** | 3 |
| OOC_LSUDC (LSU + adapter + D$) | 8,439 | 70 | **+1.254 ns** | 21 |
| └ adapter `OOO_DCAD` | **227** | 70 | | |
| └ `OOO_LSU` | 3,004 | 0 | | |
| └ D$ `DCACHE` | 5,211 | 0 | | |

- **Payload**: 711 against an estimate of 0.4k to 0.7k. The 384 LUT RAM are as counted; the remaining 327 logic LUTs are mostly the bank choice. About 7.4 LUTs a bit, so once the record width is fixed, the size follows directly.
- **Adapter**: 227 against an estimate of 0.3k to 0.6k.
- **The hit path I was worried about last time was not a problem.**
  - The worst path is the D$'s `d_req_ready` → the adapter → the LSU's store drain → the SQ's valid bits, 21 levels, +1.254 ns.
  - The path `d_hit_now` → the LSU's M → `wb_data` / `ld_cancel` is not among the 10 worst, so its slack is above 2.07 ns.
  - In the core `ld_cancel` goes on into the issue queue; that part is checked when the core is put together.
  - If the drain path gets in the way, it can be cut by draining stores a cycle later. Stores drain after commit, so performance is not affected.
- **The D$**'s 5,211 is already counted in the budget, as the L1 caches outside the engine (8,217). It has 5,012 FFs, mostly line buffers; moving them to LUTRAM, A3 of `REDUCE.md` (0.8k to 1.5k), stays a G0b candidate.

**Budget** (a row added to UARCH 4.4)

| | Low | Middle | High |
|---|---|---|---|
| After decode was measured | 9.9k | 11.6k | 13.2k |
| **After the payload and the adapter were measured** | **10.1k** | **11.5k** | **12.8k** |

Only the control (1.5k to 2.5k) is left unwritten, so the remaining uncertainty is about ±0.5k.

Recorded in `Plan/OOC.md` 17.6 (English and Japanese), 4.3 and 4.4 of `Doc/UARCH`, and the prompt log (answer 51 and the English of 52); pushed to dev with the Vivado reports (d3b49dd).
<!-- /answer -->

## 53. 2026-10-26 20:40:28 JST

```text
Start the G0b budget review now: list the levers against the 11.5k gap and recommend a set.
```

<!-- answer -->
**Claude Code's answer**

I've done the G0b review. The levers listed at G0 (about 4.2k, or 5.4k with fusion level 2) can no longer close the middle 11.5k. Measuring turned up new levers. With them and some decisions from you, the middle closes with about +0.25k to spare. The high end (12.8k) does not close with any set.

**What I found while measuring** (every lever that affects performance was run in the model)
1. Renaming was measured with 8 checkpoints, but G0 specifies 6. Building it as specified saves about −0.25k at no cost; G0's performance figures already assume 6.
2. **With the replay trap at commit, the issue queue can drop to 10 entries for free.** Only the entries kept for open loads need 12. Cutting to 10 loses 1.9% with them and nothing without them. Together that is about −1.9k, at +0.2% CoreMark.
3. Decoding the rare classes (FP, CSR, system, AMO) only in slot 0 saves about −0.4k to −0.7k. None of them is in CoreMark's loop.
4. Narrowing the payload per port saves −0.1k to −0.2k.

**The levers** (`-O2` change against the design as written, 6.550)

| Tier | Lever | LUT | `-O2` |
|---|---|---|---|
| 1: nothing lost | Checkpoints 6, HPM 2 (already decided), FPU C2+C3, LiteX peripherals, rare classes in slot 0, payload narrowed | **−3.1k** | 0 |
| 2: small loss | Trap at commit + issue queue 10 | −1.9k | +0.2% |
| | LQ/SQ 8, uBTB 8, fetch buffer 8 (L4 to L6) | −1.2k | −1.7% |
| | Asymmetric ALUs (L7) | −0.7k to −1.0k | not modelled yet |
| 3: your choice | Fusion level 2 | −1.2k | −3.1% |
| | 54k ceiling | +2k | 0 (timing risk) |
| | No PMP, no HPM counters | −1.5k | 0 (Linux features lost) |
| | No fusion (instead of level 2) | −2.7k | −7.0% |

- **Measured, not worth taking**: 4 checkpoints (−3.2% for 0.25k), issue queue 8, ROB 20.
- Tiers 1 and 2 together give about 7.0k, which leaves about 4.5k in the middle.

**Two ways to close the rest**

| End state | CoreMark `-O2` / most optimization (pessimistic) | Middle margin |
|---|---|---|
| **A: fusion level 2 + 54k ceiling + no PMP / HPM** | **6.25 / 6.70** (5.50 / 5.93) | +0.25k |
| B: no fusion + 54k ceiling | 5.99 / 6.47 (5.36 / 5.83) | +0.25k |

Both meet the `-O2` goal (5.0) with margin. The "above 6.0" goal holds in the normal pipeline but fails in the pessimistic one (L4 to L6 alone already bring it to 5.97). Without the 54k ceiling, both end states are about 2k short in the middle.

**Recommendation** (decisions D-11 to D-14 in UARCH section 9)
1. Take all of tier 1 now (3.1k).
2. Switch to the trap at commit with a 10-entry issue queue (1.9k). You chose selective replay when it was estimated at +0.7k to 1.2k; it measured +1.4k, and it needs 2 more queue entries. The cost moves to code that misses in the D$ (Linux), which the model can't show. The selective-replay RTL stays in the repository if you want it back.
3. Take L4 to L6, and model L7 first, taking it if it costs about 1% or less.
4. End state A: fusion level 2 now, because it fixes the shape of the ALU ports the core is built with. Keep the 54k ceiling and no PMP / HPM (3.5k together) in reserve, and decide them at G1 once the whole core has a Vivado number. The control (±0.5k) and whole-chip effects can move the total by more than the margin. I prefer A over B because it gets 4% more CoreMark for the same LUTs; B keeps PMP and `perf`.

One correction to my last answer: moving the D$ line buffers to LUTRAM (REDUCE A3) is already counted in the room as part of group A, so it isn't a new lever. I fixed that line in Plan/OOC 17.6.

Everything is in `Doc/UARCH` 6.3 (English and Japanese), with the model runs in `Plan/model/g0b.sh` and `results/g0b.txt`. Pushed to dev (32fce9d).
<!-- /answer -->
## 54. 2026-10-26 20:58:53 JST

```text
I accept D-11 to D-14 as recommended. Record the decisions and apply tier 1 first.
```

<!-- answer -->
**Claude Code's answer**

I have stopped. I am waiting for your instructions on how to go on.

Where things stand (nothing committed or pushed):
- **Recorded**: the decisions D-11 to D-14, in section 9 and 6.3 of `Doc/UARCH` (English and Japanese).
- **The three tier-1 items that are in the RTL are changed**:
  - **G1**: `OOO_RENAME` has 6 checkpoints. The ring now wraps at 6; tb_rename PASSes on 4 seeds.
  - **G2**: `OOO_DEC` decodes the rare classes in slot 0 only. A `cut` output was added; tb_dec PASSes.
  - **G3**: port 2 of `OOO_IQPL` reads only the low 48 bits; tb_iqpl PASSes on 4 seeds.
  - 5 bug injections added, all 5 detected.
- **Yosys** (a hint only): renaming −313, decode −168, payload −194 LUTs. output/yosys_size.txt updated.
- **Not checked yet**:
  - All tests and all bug injections ran in the background; the notice that they finished came, but I have not read the results.
  - I stopped while about to read the `OOC_DEC` harness, to add the new `cut` output to it.
- **The rest of tier 1 (L1, L3, L8)**: their blocks (CSR, FPU, LiteX) are not in this repository yet, so they are not touched.
- **Not started**: UARCH 6.4 (the record of tier 1), the READMEs, the prompt log, the Vivado request.
<!-- /answer -->

## 55. 2026-10-26 21:21:17 JST

```text
Please sort out the items that need a decision here and tell me the pros and cons of each.
```

<!-- answer -->
**Claude Code's answer**

Seven items need a decision now. For each: the options, their pros and cons, and my recommendation.

First the state. All the background tests (18) PASS. Of 188 bug injections 183 are detected and the other 5 are NOT APPLIED: G2 changed the text of `OOO_DEC`, so their targets are no longer found. That needs no decision; I will rewrite them.

---

**1. What to do with G2 (rare classes decoded in slot 0 only)**

Yosys gives −168 LUTs, short of the estimate of −0.4k to −0.7k. `CORE_DEC` is used as it is with its outputs forced to 0, so the logic that tells whether an instruction is of a rare class stays in slots 1 to 3.

| Option | Pros | Cons |
|---|---|---|
| **a. Keep it and measure in Vivado** | Changed and tested already; no effect on CoreMark (2 in 3 million instructions) | One more contract at the assembly: the fetch buffer and fusion end the group by `cut`. The gain may be small |
| b. Write a new light decoder, integer only, for slots 1 to 3 | May come close to the estimated saving | Leaves `CORE_DEC`, proven in mmRISC-2, and needs new verification |
| c. Revert | No new contract | Loses about 0.2k |

Recommendation: a. Whether to go to b is decided on the Vivado number.

**2. Whether the `OOC_DEC` harness registers `cut`** (the work you stopped)

| Option | Pros | Cons |
|---|---|---|
| **Register it** | Measured as it sits in the core | The harness's output bus changes, so a comparison with the last number needs a note |
| Leave it out | The harness stays as it is | The logic of `cut` is removed by synthesis, and the result comes out a few tens of LUTs smaller |

Recommendation: register it.

**3. G3 (port 2 of the payload reads only the low 48 bits)**

Yosys gives −194 LUTs, but the LUT RAM stays 384: a RAM32M comes with 3 read ports, so narrowing port 2 removes only the bank choice. And 48 bits is a provisional width, before the record's contents are fixed.

| Option | Pros | Cons |
|---|---|---|
| **a. Keep 48 bits** | A number soon | Commits early to a layout with the LSU's fields in the low bits; the width changes if they do not fit |
| b. Fix the record's contents now | Exact | Before the control is written, some of it cannot be decided |
| c. Revert | No new contract | Loses 0.1k to 0.2k |

Recommendation: a, reviewed when the contents are fixed at the assembly.

**4. G1 (6 checkpoints)**: less a decision than a contract to confirm.
- The control has to keep unresolved transfers at 6 or fewer. The model's G0 numbers already assume it.
- 6 is not a power of two, so turning the ring at 6 takes a few compares more.
- Keeping 8 numbers and limiting the unresolved ones to 6 saves no LUTs.

Recommendation: go on as it is.

**5. When to apply L1, L3 and L8** (the CSR, the FPU and LiteX are not in this repository yet)
- **L1 (HPM counters 4 → 2)**: a parameter change only; applied at the assembly, when the CSRs are brought in.
- **L3 (FPU C2 + C3)**: a large task, designing a new small iterative unit for the rare operations.

| L3 option | Pros | Cons |
|---|---|---|
| **In Phase 2, when the FPU comes in** | Phase 1 (up to CoreMark) is not held up | Its 1.15k stays an estimate in the budget until then |
| Build it now | The number is fixed | Phase 1 is delayed |

- **L8 (removing unused LiteX peripherals)**: at the LiteX build.

Recommendation: those times. Until then they are counted at their estimates in the budget.

**6. When to ask for Vivado**

| Option | Pros | Cons |
|---|---|---|
| **Three now (OOC_RENAME, OOC_DEC, OOC_IQPL)** | Tier 1's effect is known early, and whether 1b is needed can be decided | Fusion level 2 (D-14) makes decode's `alu2ok` unneeded, so `OOC_DEC` has to run again later |
| Together, after the changes of D-12 to D-14 | One run for you | Tier 1's numbers come later |

Recommendation: now. All three are short runs.

**7. The order of D-12 to D-14**

| Item | Size of the work | Content |
|---|---|---|
| D-12 trap + issue queue 10 | Medium | Remove the selective replay from `OOO_IQ`; the ROB gets the trap mark and the LSU's `ld_cancel` goes to the ROB |
| D-14 fusion level 2 | Medium | Remove the second stage of `OOO_ALU2` and ALU + ALU from `OOO_FUSE` |
| D-13 L4 to L6 | Small | Parameters LQ/SQ 8, uBTB 8, fetch buffer 8, and the tests adjusted |
| D-13 L7 | Medium (model) | Add the operation class per instruction to the model and measure the loss of asymmetric ALUs |

Recommended order: D-12 → D-14 → L4 to L6 → L7.
- D-12 is the largest (1.9k), and the shape of the issue queue fixes the payload's entry count, so it comes first.
- D-14 fixes the shape of the ALU ports, so it comes next.
- L4 to L6 are small and can be done at any time.
<!-- /answer -->

## 56. 2026-10-26 21:25:43 JST

```text
Proceed as recommended on all seven items: keep G2 and G3, add cut to the OOC_DEC harness, then commit and ask for the three Vivado runs, and start D-12.
```

<!-- answer -->
**Claude Code's answer**

I went ahead on the seven items as recommended. Tier 1 is pushed to dev as `ace55f7` and D-12 as `eb600dd`. All 18 tests PASS and all 175 bug injections are detected. Vivado has not been run yet.

**Tier 1 (`ace55f7`)**
- The decisions D-11 to D-14 are recorded in section 9 and 6.3 of `Doc/UARCH`; what tier 1 did is in 6.4.
- **G1**: renaming has 6 checkpoints. 6 is not a power of two, so the numbers now turn in a ring of 6.
- **G2**: the rare classes are decoded in slot 0 only. The output `cut` is also registered by the `OOC_DEC` harness.
- **G3**: port 2 of the payload reads only the low 48 bits.
- The 5 bug injections that G2's change of text had moved off their targets were rewritten and are detected.

**D-12: replay after commit and an issue queue of 10 (`eb600dd`)**
- **Issue queue**: back to the version before the selective replay (git f4af1b8), with 10 entries. The masks and the kept entries are gone; entries are freed at issue. Its test went back to that version too, with checks of `disp_ready` and the entry numbers added.
- **LSU**: a load that raised `ld_cancel` (a miss, a wait) is marked, and its late completion carries the mark (`cmp_ld_rp`).
- **ROB**: a marked µop commits alone, and then the ROB empties. Fetch starts again from the next instruction (`replay`, `replay_pc` = pc + the µop's length).
  - The load itself is not run again, so a peripheral read never happens twice.
  - For that the payload got the length (3 bits).
- **Bug injection**: the 21 for the selective replay went with the logic they targeted; 8 added, 4 rewritten.
- The selective replay's RTL and test stay in git (5935e45, 7d93d41).

**Size in Yosys** (a hint only; Vivado decides)

| Block | Before | After |
|---|---|---|
| Issue queue | 6,172 | **2,513** |
| Renaming | 3,769 | 3,456 |
| Decode | 2,246 | 2,078 |
| Payload | 1,202 | 515 |
| ROB | 1,544 | 1,621 (the replay adds a little) |

**Contracts for the assembly** (in `Doc/UARCH` 6.4 and 6.5)
- The fetch buffer and fusion take `valid & ~cut` from decode.
- Dispatch stops when 6 transfers are unresolved.
- `replay` is a `flush_all` for the rest of the core.
- A load that runs only at the head (MMIO) must not wake what follows it on a guess.

The rest of tier 1 (L1, L3, L8) is not touched yet: the CSR, the FPU and LiteX are not in the repository. The budget counts them at their estimates.

**Vivado request** (six; `OOC_IQPL` again, now with 10 entries)
```
cd FPGA\OOO_OOC
synth_ooo.bat OOC_RENAME
synth_ooo.bat OOC_DEC
synth_ooo.bat OOC_IQPL
synth_ooo.bat OOO_IQ
synth_ooo.bat OOC_ROB
synth_ooo.bat OOC_LSU
```
<!-- /answer -->

## 57. 2026-10-26 22:07:41 JST

```text
I ran synth_ooo.bat for OOC_RENAME, OOC_DEC, OOC_IQPL, OOO_IQ, OOC_ROB and OOC_LSU. Please check output/*/summary.txt.
```

<!-- answer -->
**Claude Code's answer**

All six close at 50 MHz. Together they saved about 2.57k LUTs, and the gap in the middle is now 8.9k. That is 0.28k short of the 2.85k planned, and the middle margin of the G0b plan is now about 0.

| Run | Before | **Now** | Change | Register-to-register slack | Estimate |
|---|---|---|---|---|---|
| Issue queue (10 entries, no replay) | about 3.9k in the budget | **1,621** | **−2,279** | +7.843 ns (was +2.857) | G4: −1.9k with the ROB and LSU parts |
| ROB (replay after commit) | 1,073 | 1,232 | +159 | +11.233 ns | (in G4) |
| LSU (the replay mark) | 2,969 | 2,981 | +12 | +5.698 ns | (in G4) |
| Renaming (6 checkpoints) | 2,624 | 2,464 | −160 | +8.179 ns | G1: −0.25k |
| Decode (rare classes in slot 0) | 1,980 | 1,808 | −172 | +7.803 ns | G2: −0.4k to −0.7k |
| Payload (10 entries, port 2 at 48 bits) | 711 | 585 | −126 | +12.620 ns | G3: −0.1k to −0.2k |
| **Together** | | | **−2,566** | | −2.85k |

- **G4 (replay after commit with 10 entries) did better than estimated**: −2.11k with the ROB and LSU increases included (estimate −1.9k). The issue queue also gained 5 ns of slack.
- **G2 (decode) fell short** (−172), as Yosys said: while `CORE_DEC` is used whole, the logic that recognizes the rare classes stays in slots 1 to 3. The remaining −0.3k to −0.5k needs a light integer-only decoder for slots 1 to 3 (1b of the earlier list), with new verification.

**Budget** (a row added to UARCH 4.4)

| | Low | Middle | High |
|---|---|---|---|
| After the payload and the adapter were measured | 10.1k | 11.5k | 12.8k |
| **After tier 1 and D-12 were measured** | **7.5k** | **8.9k** | **10.2k** |

**Where we stand against the plan**
- The levers still to come add up to 8.9k: the rest of tier 1 (L1, L3, L8) 2.15k, L4 to L6 1.2k, L7 0.85k, fusion level 2 (L9) 1.2k, and the reserve, the 54k ceiling (L10) and no PMP / HPM (B4 / B5), 3.5k.
- With the reserve the middle margin is about 0 (−0.03k), +1.4k at the low end, −1.3k at the high end.
- Getting through without the reserve is hard, and even the small ups and downs of each measurement can make it short. The light decoder (1b above) is one candidate to fill that difference.

Recorded in `Doc/UARCH` 6.6 and 4.4 (English and Japanese) and the prompt log (answer 56 and the English of 57); pushed to dev with the Vivado reports (d633f71).
<!-- /answer -->

## 58. 2026-10-26 22:13:33 JST

```text
Go on to D-14 (fusion level 2) as planned.
```

<!-- answer -->
**Claude Code's answer**

D-14 (fusion level 2) is in the RTL and pushed to dev (`3600489`). All 18 tests PASS and all 173 bug injections are detected. Vivado has not been run yet.

**What was done**
- **`OOO_FUSE`**: level 2. The ALU + ALU rule and the `alu2ok` input are gone.
  - On the CoreMark stream the RTL forms exactly as many pairs as the model (156,004).
- **`OOO_ALU2`**: one full ALU and the branch comparison only.
  - The narrowed second ALU went with ALU + ALU.
  - **The third source `s3` went too.** G0 counted "no third source" in the budget (about −0.4k), but the RTL still had it.
  - A pair reads at most 2 registers, so a fused branch only has to compare the ALU result with s1, s2 or zero (`br_o_sel`).
  - The harness bypasses 2 sources now.
- **`OOO_DEC`**: `alu2ok` removed.
- **Bug injection**: the 5 aimed at the second stage, ALU + ALU and `alu2ok` went with them; 3 added.

**Size in Yosys** (a hint only; Vivado decides)
- ALU port: 4,617 → **3,235**
- Fusion: 285 → 269
- Decode: about the same

The budget counts the two ALU ports at about 5.9k, and L9 was expected at −1.2k. How much is saved is decided by the Vivado number.

**Contracts for the assembly** (in `Doc/UARCH` 6.7)
- Decode and fusion give a fused branch `br_o_sel`: which of the two source ports holds the branch's other register, or 0 for x0.
- The payload loses the second operation's fields.

Recorded in 3.1, 3.3, 3.6 and 6.7 of `Doc/UARCH` (English and Japanese), the READMEs, and the prompt log (answer 57 and the English of 58).

**Vivado request**
```
cd FPGA\OOO_OOC
synth_ooo.bat OOC_ALU2
synth_ooo.bat OOC_FUSE
synth_ooo.bat OOC_DEC
```
<!-- /answer -->

## 59. 2026-10-26 22:47:01 JST

```text
I ran synth_ooo.bat for OOC_ALU2, OOC_FUSE and OOC_DEC. Please check output/*/summary.txt.
```

<!-- answer -->
**Claude Code's answer**

All three close at 50 MHz. Fusion level 2 saved about 2.07k LUTs, well beyond the −1.2k planned. The gap in the middle is now 6.8k.

| Run | Before | **Now** | Change | Register-to-register slack |
|---|---|---|---|---|
| ALU port (one) | 3,133 | **1,926** (`OOO_ALU` 801 of it) | −1,207 a port | +1.753 ns (was +0.512) |
| Two ALU ports | about 5.9k counted | **3,852** | **−2,048** | |
| Fusion | 215 | 208 | −7 | +10.591 ns |
| Decode | 1,808 | 1,791 | −17 | +8.034 ns |
| **Together** | | | **−2,072** | |

- **Why it beat the plan**: besides the second ALU and its bypass, the third source went too. G0 had already taken about 0.4k off the budget for it, but the RTL still had it.
- **Timing**: the ALU port gained 1.2 ns of slack. The worst path is the bypass → the ALU's adder → the fused branch's comparison → `take_branch`, 46 levels with two carry chains in a row.

**Budget** (a row added to UARCH 4.4)

| | Low | Middle | High |
|---|---|---|---|
| After tier 1 and D-12 were measured | 7.5k | 8.9k | 10.2k |
| **After D-14 was measured** | **5.4k** | **6.8k** | **8.1k** |

**Where we stand against the plan**
- **L7 (asymmetric ALUs) is worth less now.** Its −0.7k to −1.0k assumed ports of two chained ALUs. With one ALU a port (801 LUTs), an ALU1 with only add / sub, logic, compares and branches saves about −0.3k to −0.5k. Its loss is to be modelled before it is taken.
- The levers still to come add up to 7.25k: the rest of tier 1 (L1, L3, L8) 2.15k, L4 to L6 1.2k, L7 about 0.4k, and the reserve, the 54k ceiling and no PMP / HPM (L10 + B4 / B5), 3.5k.
- The middle margin is now **about +0.4k** (+1.8k low, −0.9k high). Better than the about 0 of last time, but without the reserve the middle is about 3.1k short.

Recorded in `Doc/UARCH` 6.8 and 4.4 (English and Japanese) and the prompt log (answer 58 and the English of 59); pushed to dev with the Vivado reports (174a21b).
<!-- /answer -->

## 60. 2026-10-26 22:54:51 JST

```text
Go on to L4 to L6 (LQ/SQ 8, uBTB 8, fetch buffer 8) as planned.
```

<!-- answer -->
**Claude Code's answer**

L4 to L6 are in the RTL and pushed to dev (`662a191`). All 18 tests PASS. Of 173 bug injections 171 are detected; the other 2 are mutations that change nothing with 2 blocks (equivalent). L6 (the fetch buffer) came out larger in Yosys.

**What was done**
- **L4 (LQ / SQ to 8)**: `OOO_LSU` and `OOO_DCAD` have 8 entries.
  - The bit widths written out in the tests are now computed from the sizes.
  - The two LSU harnesses (OOC_LSU, OOC_LSUDC) were rewritten for 3-bit entries and 4-bit tails.
- **L5 (uBTB to 8)**: `OOO_UBTB` has 8 entries, the one inside `OOO_FETCH` too, and tb_fetch's mirror of the uBTB.
- **L6 (fetch buffer to 2 blocks)**: `OOO_FBUF` has 2 blocks.

**Size in Yosys** (a hint only; Vivado decides)

| Block | Before | After |
|---|---|---|
| LSU | 4,662 | 3,055 |
| uBTB | 2,207 | 1,037 |
| Whole front end | 5,797 | 5,148 |
| LSU + adapter + D$ | 13,843 | 12,455 |
| Fetch buffer | 1,381 | **1,829 (larger)** |

**L6 may save nothing.**
- The blocks were in LUTRAM, and LUTRAM costs the same at any depth up to 32: 2 blocks instead of 4 save no RAM.
- And the 2-deep memory was built of flip-flops and selects instead.
- The −0.3k estimate counted the model's buffer in instructions; it did not look at this structure.
- If Vivado shows no saving either, I recommend going back to 4 blocks; as it is, it pays CoreMark's −0.3 % for nothing.

**The 2 not detected (M77, M86)**
- Both break "the start of the next (third) block when 2 blocks are popped". With 2 blocks there is no third block, so breaking it changes nothing.
- With 4 blocks they are detected. L6 may go back, so the RTL stays general.
- In this campaign my filter also dropped the "NOT DETECTED" lines; the count line (171 of 173) caught it. I wrote it into memory for next time.

Recorded in 3.1, 3.2, 3.7 and 6.9 of `Doc/UARCH` (English and Japanese), the READMEs, and the prompt log (answer 59 and the English of 60).

**Vivado request** (OOC_LSUDC for the timing with the D$)
```
cd FPGA\OOO_OOC
synth_ooo.bat OOC_LSU
synth_ooo.bat OOO_UBTB
synth_ooo.bat OOC_FBUF
synth_ooo.bat OOC_FRONT
synth_ooo.bat OOC_LSUDC
```
<!-- /answer -->

## 61. 2026-10-26 23:50:11 JST

```text
I ran synth_ooo.bat for OOC_LSU, OOO_UBTB, OOC_FBUF, OOC_FRONT and OOC_LSUDC. Please check output/*/summary.txt.
```

## 62. 2026-10-26 23:54:11 JST

```text
Yes, put the fetch buffer back to 4 blocks (revert L6) and record it.
```

<!-- answer -->
**Claude Code's answer**

Fetch buffer back at 4 blocks, as you asked, and recorded. Pushed to dev as `aee000c`.

- **RTL**: `OOO_FBUF` is back to 4 blocks, and the harness and `tb_fbuf` match. Apart from comments, this RTL is the 4-block version measured before (940 LUTs), so I restored that Vivado report instead of asking for a new run.
- **Tests**: `tb_fbuf` passes on 4 seeds. The two bug injections that couldn't be caught with 2 blocks (M77, M86) are caught again, so all 173 are now detected.
- **Performance**: the model gives 6.28 / 6.71 CoreMark/MHz for the decided set (pessimistic 5.55 / 5.97), about 0.5% better than with 2 blocks.
- **Budget**: the gap stays 4.2k / 5.6k / 6.9k. Going back adds only 16 LUTs.
- **Docs** (English and Japanese): the change is in `Doc/UARCH` 3.2, 6.10 and decision D-13, and in the READMEs.
- **Fix in the docs**: the D-11 to D-14 rows had an extra empty cell since I first recorded those decisions. It's corrected in both versions.
<!-- /answer -->

## 63. 2026-10-27 21:39:54 JST

```text
Next, add the operation class to the model and measure L7 (asymmetric ALUs).
```

<!-- answer -->
**Claude Code's answer**

I added the operation class of each instruction to the model and measured L7 (asymmetric ALUs). The loss is −0.3 % / −0.2 %, inside D-13's criterion (about 1 % or less). There is one condition: the issue queue has to give simple operations to ALU1 first. The other way round it is −6 %.

**Changes to the model** (`alu_split` added to `Plan/model/ooo.h`)
- Until now the two ALU ports were pooled: either could take any operation.
- `alu_split` 1: ALU0 and ALU1 apart, MUL / DIV and system instructions on ALU0 only (as the RTL).
- `alu_split` 2: also the "complex" operations (shifts, Zba, Zbb, Zbs, Zicond) on ALU0 only; simple operations take ALU1 first (L7).
- `alu_split` 3: as 2, with simple operations taking ALU0 first.

**Results** (the decided set as the base: 6.279 / 6.710)

| Configuration | `-O2` | Most optimization |
|---|---|---|
| Ports apart only (1) | 6.279 (no loss) | 6.710 |
| **L7, simple operations to ALU1 first (2)** | **6.260 (−0.3 %)** | **6.695 (−0.2 %)** |
| L7, simple operations to ALU0 first (3) | 5.882 (−6.3 %) | 6.264 (−6.6 %) |

- In the pessimistic pipeline L7 (2) is −0.5 % / −0.4 %.
- **Why the order matters**: the complex operations are 30 % of the ALU instructions (16.5 % of all). If simple operations take ALU0 first, the complex ones wait behind them.
- **What it means for the RTL**: the issue queue now selects port 0 (ALU0) first. With L7 it selects port 1 first (the oldest ready simple operation) and port 0 from the rest. The select's depth stays the same.

**Size expected**
- The ALU of a port is 801 LUTs in Vivado now.
- In Yosys an ALU with only add / sub, logic and compares is 165 LUTs, the full one 2,174. With the full one's Vivado / Yosys ratio (0.37), ALU1 saves **about −0.5k to −0.65k**.
- Yosys differences are only a hint; Vivado decides.

**Work to put it into the RTL** (not in the RTL yet)
- Decode and fusion: complex operations, and fused pairs with a complex ALU part, become "ALU0 only", the class MUL / DIV already use.
- Issue queue: the select order turned round.
- ALU1's `OOO_ALU2`: an `OOO_ALU` with only the simple operations; the parameter `FULL`, free since D-14, can be used for it.

Recorded in `Doc/UARCH` 6.11 (English and Japanese), `Plan/model/results/g0b.txt` and the prompt log (answer 62 and the English of 63); pushed to dev (`728ceaa`).

By the way, my last answer (62) was written in English by mistake. From now on I answer in Japanese.
<!-- /answer -->

## 64. 2026-10-27 21:52:16 JST

```text
Build L7 into the RTL: complex ALU ops ALU0-only in decode and fusion, the issue queue selecting port 1 first, and ALU1 with the limited ALU. Then tests and Vivado scripts.
```

<!-- answer -->
**Claude Code's answer**

L7 (asymmetric ALUs) is in the RTL and pushed to dev (`12e5a60`). All 19 tests PASS, including the new tb_alu1, and all 180 bug injections are detected. Vivado has not been run yet.

**What was done**
- **ALU1's limited ALU**: `OOO_ALU`'s `FULL = 0` now has only ALU1's operations: add / sub (with the word forms), slt / sltu, xor / or / and.
  - `OOO_ALU2` passes this parameter down, so ALU1 is `OOO_ALU2 #(.FULL(0))`.
  - Its new test is `tb_alu1`; `run.sh` got a way to pass parameters to Verilator (`GV`).
- **Decode**: the other ALU instructions (shifts, Zba, Zbb, Zbs, Zicond) are "ALU0 only" (port 1), as MUL / DIV are.
- **Fusion**: gives the issue port of each µop. A pair is LSU if a half is, else ALU0 only if a half is, else any ALU.
  - On the CoreMark stream it still forms exactly the model's pairs.
- **Issue queue**: port 1 selects first (the oldest ready simple operation), and port 0 from the rest.
  - The test's reference uses the same order, and "ALU0 only" µops now come with latency 1 and 2.
- **Bug injection**: 7 added for the new parts, 2 rewritten whose text changed.

**Size in Yosys** (a hint only; Vivado decides)
- ALU port: full 3,088 → ALU1 **1,263** (−1,825 a port).
- With the port's Vivado / Yosys ratio (about 0.6), **about −1.1k**.
- More than last time's −0.5k to −0.65k, which looked only at the ALU itself; this compares the whole port (operand selection and so on).

Performance in the model: −0.3 % / −0.2 % (6.260 / 6.695).

**Contract for the assembly**: the payload of a µop going to port 1 needs no shift or Zba / Zbb fields.

Recorded in 3.5, 3.6 and 6.12 of `Doc/UARCH` (English and Japanese), the READMEs, and the prompt log (answer 63 and the English of 64).

**Vivado request** (ALU1 is the run with `FULL=0`; running `synth_ooo.bat` without arguments also does it at the end of the loop)
```
cd FPGA\OOO_OOC
synth_ooo.bat OOC_ALU2 20.0 1 FULL=0
synth_ooo.bat OOC_ALU2
synth_ooo.bat OOC_FUSE
synth_ooo.bat OOO_IQ
synth_ooo.bat OOC_DEC
```
<!-- /answer -->

## 65. 2026-10-27 22:26:36 JST

```text
I ran synth_ooo.bat for OOC_ALU2 (and with FULL=0), OOC_FUSE, OOO_IQ and OOC_DEC. Please check output/*/summary.txt.
```

<!-- answer -->
**Claude Code's answer**

All five close at 50 MHz. L7 saved about 1.23k LUTs, beyond what was expected (about 0.4k in the plan, about 1.1k by the Yosys ratio). The gap in the middle is 4.4k.

| Run | Before | **Now** | Change | Register-to-register slack |
|---|---|---|---|---|
| ALU1's port (`FULL=0`) | 1,926 | **684** (the limited ALU 226 of it) | **−1,242** | +5.735 ns |
| ALU0's port (unchanged) | 1,926 | 1,928 | +2 | +1.480 ns |
| Fusion (with the port outputs) | 208 | 215 | +7 | +9.565 ns |
| Issue queue (port 1 selects first) | 1,621 | 1,597 | −24 | +7.438 ns |
| Decode (the "ALU0 only" marks) | 1,791 | 1,823 | +32 | +7.813 ns |
| **Together** | | | **−1,225** | |

It saved more than expected because besides the ALU itself (799 → 226), the port's operand selection shrank with it.

**Budget** (a row added to UARCH 4.4)

| | Low | Middle | High |
|---|---|---|---|
| After L4 to L6 were measured | 4.2k | 5.6k | 6.9k |
| **After L7 was measured** | **3.0k** | **4.4k** | **5.7k** |

**Where we stand against the plan**
- The levers still to come add up to 5.65k: the rest of tier 1 (L1, L3, L8) 2.15k and the reserve (the 54k ceiling, L10, and no PMP / HPM, B4 / B5) 3.5k.
- The middle margin is now **about +1.3k** (+2.7k low, about 0 high).
- Without any of the reserve, the middle is about 2.2k short; with only one of its parts, about 0.2k short with L10 alone, about 0.7k with B4 / B5 alone. Both are still assumed, but the margin has grown from last time's +0.4k.

**A fault in the run, and the fix**
- The `FULL=0` of the command I gave was not quoted, so cmd.exe split it at the `=` and Vivado got only `-generic FULL`. My instruction was wrong.
- Vivado took FULL as 0 (I checked the log), so the result is valid for ALU1.
- For the future, `synth_ooo.tcl` now puts split `NAME value` pairs back together. This run's output was moved to `output/OOC_ALU2_FULL0`.

Recorded in `Doc/UARCH` 6.13 and 4.4 (English and Japanese) and the prompt log (answer 64 and the English of 65); pushed to dev with the Vivado reports (`ae6d8a7`).
<!-- /answer -->

## 66. 2026-10-27 22:33:20 JST

```text
Start writing the control (dispatch, branch resolution, redirects, commit and exceptions), with unit tests and Vivado scripts.
```

<!-- answer -->
**Claude Code's answer**

I wrote the control's first part (`OOO_CTRL`) and the issue queue's branch masks, and pushed them to dev (`642bda5`). All 20 tests PASS, including the new tb_ctrl, and all 191 bug injections are detected. Vivado has not been run yet. Five parts of the control remain.

**What was missing, found while writing it**
- **A misprediction emptied the issue queue completely** (`flush`). That loses the µops older than the branch that are still waiting.
  - Fixed with branch masks: each µop carries one bit (6 bits) for every unresolved checkpoint older than it.
  - A restore throws away only the µops with that bit, the ones younger than the branch. A branch resolved as predicted clears its bit everywhere.
- **The checkpoint id has to be checked at renaming, not at dispatch.** Renaming copies the RAT into the id it gives in the next cycle, so giving out an id still in use overwrites it.

**What `OOO_CTRL` holds**
- **Renaming (D2)**: decides which µops may rename now: the DS register comes free, registers are free, no recovery, the checkpoint id is free.
- **Dispatch (DS)**: sends the DS register's two µops both or none, only when the ROB, the issue queue, the LQ and the SQ all have room.
  - It can lose a cycle when exactly one entry is free; not in the model yet.
- **The checkpoint table**: per branch, the LSU's tails and the FTQ index.
- **Recovery**: trap → replay → branch restore, in that priority. It gives the throw-away mark (kill), the clear mark (clr) and the pc fetch restarts from.

**Issue queue**: a mask per entry. kill removes the entries the mask meets, clr clears bits. The issued µop's mask (`iss_bm`) goes out so that the units can throw away what they have in flight.

**Verification**
- `tb_ctrl` checks against an account in program order, playing renaming's ring of ids and the ROB, with the checkpoints running out at times. PASS on 4 seeds.
- `tb_iq` with kills and clears PASS on 6 seeds.
- **A hole in `tb_iq` itself was found too.** It made combinations where an older µop of a group read a younger µop's result. The two waited for each other until the next flush; with it fixed, the issues a run went from about 100,000 to about 278,000, a stronger test.

**Size in Yosys** (a hint only): the control's first part 384 LUTs, the issue queue +262 for the masks.

**What remains of the control** (`Plan/OOC.md` 18.6)
1. Holding non-speculative µops (CSRs and so on) until they are at the ROB head.
2. The commit's follow-up (the free list and so on) and the FTQ's pops. The pops need "which µop is the last of a fetch block", not in the ROB yet.
3. The units' pipelines throwing away by mask, and the DS register's payload.
4. Restoring the branch history and the RAS state.
5. Exceptions and interrupts (the CSR writes, the refetch with fusion off after an exception inside a pair, FENCE.I).

Recorded in `Plan/OOC.md` 18 (English and Japanese), 3.5 and 4.3 of `Doc/UARCH`, the READMEs and the prompt log (answer 65 and the English of 66).

**Vivado request**
```
cd FPGA\OOO_OOC
synth_ooo.bat OOC_CTRL
synth_ooo.bat OOO_IQ
```
<!-- /answer -->

## 67. 2026-10-27 23:02:53 JST

```text
I ran synth_ooo.bat OOC_CTRL and synth_ooo.bat OOO_IQ. Please check output/*/summary.txt.
```

<!-- answer -->
**Claude Code's answer**

Both close at 50 MHz. The gap in the middle is now 4.6k, a little wider than last time's 4.4k: the issue queue's branch masks are a new cost that was in no estimate.

| Run | LUT | Register-to-register slack | Levels |
|---|---|---|---|
| The control's first part (`OOC_CTRL`) | **340** | +13.564 ns | 4 |
| Issue queue (with branch masks) | **1,775** (+178 for the masks) | +7.841 ns | 10 |

- The control has plenty of timing margin.
- The issue queue's worst path is the same wakeup-select loop as before; the masks are not on it.

**How the budget counts it**
- The whole control's estimate (1.5k to 2.5k) stays, and these 340 are counted inside it. The remaining parts are to be written and measured.
- The issue queue's masks (+178) are added: a new cost, to fix last time's finding that a misprediction emptied the issue queue completely.

| | Low | Middle | High |
|---|---|---|---|
| After L7 was measured | 3.0k | 4.4k | 5.7k |
| **After the control's first part was measured** | **3.2k** | **4.6k** | **5.9k** |

With the levers still to come (5.65k including the reserve), the middle margin is about +1.1k.

Recorded in `Plan/OOC.md` 18.6 and 4.3 / 4.4 of `Doc/UARCH` (English and Japanese) and the prompt log (answer 66 and the English of 67); pushed to dev with the Vivado reports (`1b5dfdd`). By the way, last time's answer called the list of remaining parts "18.6"; since the Vivado results went into 18.6, that list is now 18.7.
<!-- /answer -->

## 68. 2026-10-27 23:05:07 JST

```text
Go on with the control's next part: non-speculative µops held until the ROB head, the commit fan-out, and the FTQ pops (with the block end in the ROB).
```

<!-- answer -->
**Claude Code's answer**

I wrote the control's second part and pushed it to dev (`d26ae01`): holding non-speculative µops until the ROB head, the commit's follow-up, and the FTQ's pops. All 20 tests PASS and all 200 bug injections are detected. Vivado has not been run yet. On the way, a fault around the replay was found and fixed.

**The fault found and fixed**
- The replay (refetching after a load that missed commits) flushed renaming in the same cycle as it committed the load.
- A flush takes renaming back to its committed state, but that cycle's commit only goes in at the clock edge, so the load's register mapping would have been lost.
- The fix: the front end (fetch, FTQ, fetch buffer) is flushed at once (`fe_flush`), the back end (renaming, LSU, issue queue, units) a cycle later (`flush_all`). In between nothing is renamed or dispatched, and the ROB is already empty.

**What was done**
- **Non-speculative µops** (CSRs, system instructions, AMO and so on): a mark on the issue queue's entries.
  - Such a µop may issue only with the control's permission (`ns_ok`) and as the oldest non-speculative µop in the queue.
  - The permission is given when "the ROB head is a non-speculative µop not run yet, and none has issued since it became the head". An issued CSR stays at the head while it executes, so this keeps a second one from going.
- **What changes what younger µops do** (CSR writes, FENCE.I, MRET and so on): completes marked for replay after commit, and what follows is fetched again. It uses the ROB's existing mechanism, so no new logic: recorded as a contract the units keep.
- **The commit's follow-up**: the old register mappings go back to the free list, the LQ / SQ get the commit counts.
- **The FTQ's pops**: the ROB keeps the µop's fetch block number (3 bits).
  - The blocks before the block of the latest committed µop are popped, up to 2 a cycle; after a replay, that block itself too.
  - Only when 3 or more blocks end in a cycle can a flush lose a predictor update (rare).

**Size in Yosys** (a hint only): control +4, issue queue +153, ROB +47 LUTs.

**What is left of the control**: the units' pipelines throwing away by mask and the DS register's payload, restoring the branch history and the RAS, exceptions and interrupts (`Plan/OOC.md` 19.4).

Recorded in `Plan/OOC.md` 19 (English and Japanese), 3.5, 3.9 and 4.3 of `Doc/UARCH`, the READMEs and the prompt log (answer 67 and the English of 68).

**Vivado request**
```
cd FPGA\OOO_OOC
synth_ooo.bat OOC_CTRL
synth_ooo.bat OOO_IQ
synth_ooo.bat OOC_ROB
```
<!-- /answer -->

## 69. 2026-10-27 23:44:13 JST

```text
I ran synth_ooo.bat for OOC_CTRL, OOO_IQ and OOC_ROB. Please check output/*/summary.txt.
```

<!-- answer -->
**Claude Code's answer**

I checked the three Vivado runs. CTRL and ROB meet timing, but the IQ missed by 0.261 ns on a path through its ports. I fixed it by registering ns_ok. All 20 unit tests PASS and all 200 mutations are detected. Not yet confirmed in Vivado.

**Results (physical LUTs / WNS)**

| Block | LUT | Before | WNS |
|---|---|---|---|
| OOC_CTRL | 355 | 340 | +13.444 ns |
| OOO_IQ | 1,885 | 1,775 | register to register +7.417 ns, **through the ports −0.261 ns** |
| OOC_ROB | 1,235 | 1,232 | +9.856 ns |

- **Where the IQ fails:** input ns_ok → issue select → output iss_src, 10 levels, 8.225 ns against the 8 ns limit.
- **Cause:** ns_ok was made by logic from the ROB head's state and then went through the IQ's select.

**Fix**
- ns_ok is now a register inside OOO_CTRL.
  - `ns_ok <= head_ns && !ns_busy_n && !fe_flush && !flush_q`
  - As a side effect, µops that wait for the ROB head (CSR writes and so on) issue a cycle later. They are rare, so CoreMark is hardly affected.
- synth_ooo.tcl gives ns_ok a 1 ns input delay only in the OOO_IQ run, for the time from the register's output to the IQ.
- tb_ctrl now expects the registered ns_ok. The mutations retargeted for it (M224/M225) are detected.

**Budget**
- The gap is 3.3k / 4.7k / 6.0k LUTs (low / middle / high).
- The control's first and second parts together are 355 LUTs, inside the original estimate of 1.5k to 2.5k.
- Recorded in section 19.4 of Plan/OOC(_J).md and 4.4 of Doc/UARCH(_J).md, pushed to dev in commit 444160b.

Please resynthesize the IQ and CTRL in Vivado and let me check output/*/summary.txt.

```bat
cd FPGA\OOO_OOC
synth_ooo.bat OOO_IQ
synth_ooo.bat OOC_CTRL
```

Two things to confirm:
- the WNS of the IQ's port path is positive;
- the CTRL's LUTs hardly change: it is only one more register bit.
<!-- /answer -->

## 70. 2026-10-28 00:25:44 JST

```text
I ran synth_ooo.bat OOO_IQ and synth_ooo.bat OOC_CTRL. Please check output/*/summary.txt.
```

<!-- answer -->
**Claude Code's answer**

I checked the resynthesis. With ns_ok registered, the IQ now fits in 50 MHz too.

| Block | LUT | Before | Register to register | Worst (with the ports) |
|---|---|---|---|---|
| OOO_IQ | **1,866** | 1,885 | +6.573 ns (12 levels) | **+0.776 ns** (−0.261 ns before) |
| OOC_CTRL | **350** | 355 | +13.433 ns (5 levels) | +11.501 ns |

- **The IQ's worst path:** now the IQ's own select, `vq` (a register) → `iss_src` (output), 12.215 ns; no longer the ns_ok input.
  - That slack is with a strict 6 ns output delay.
- **LUTs:** the IQ lost 19, CTRL 5.
- **Budget:** unchanged at 0.1k; the gap stays 3.3k / 4.7k / 6.0k LUTs (low / middle / high).

Every block measured in Vivado so far now meets 50 MHz. Recorded in section 19.4 of Plan/OOC(_J).md and 4.4 of Doc/UARCH(_J).md, with the English of answer 69 in PROMPT.md; pushed to dev in commit 6b2667c.
<!-- /answer -->

## 71. 2026-10-28 00:29:52 JST

```text
Go on with the control's next part: the units' pipelines dropping by branch mask and the DS register's payload.
```

<!-- answer -->
**Claude Code's answer**

As the control's third part, I built the units dropping µops by branch mask and the DS register's payload. On the way I found two bugs that lead to deadlock and fixed them. All 22 tests PASS and all 219 mutations are detected. Pushed to dev in commit 1dbff9a; not yet confirmed in Vivado.

**Bugs found**
1. **The LSU lost older µops issued in a restore cycle.** It threw away everything in E and M on every restore.
   - An older load or store issued in that cycle never completes, since its issue queue entry is already free.
   - `tb_lsu` never issued in a cycle of recovery, so it did not show. Issuing there, the old code deadlocks in 2,800 cycles.
2. **A µop could miss its wakeup between renaming and dispatch.** The busy bits were cleared at the write-back, but the issue queue takes only the wakeups of the cycle a µop is dispatched.
   - A µop renamed in that gap is never woken.
   - UARCH 6.5 was written assuming busy follows the wakeup buses, but 3.4 and the RTL still had the write-back ports.
   - No unit test ran renaming and the issue queue together, so it did not show.

**Changes**
- **OOO_STAGE (new):** one pipeline register of a unit. A µop with a killed bit is dropped, whether it is being taken or held.
  - Cleared bits leave the mask both when it is taken and while it is held.
  - I first left out the clear when taking. Without it, a stage that holds (like a divide) keeps a stale bit and another µop's kill hits it by mistake. tb_stage caught it.
- **OOO_DSREG (new):** the DS register's payload. Its ready bits are updated every cycle from the wakeup tags of the cycle before.
- **OOO_LSU:** drops by mask in E and M. A µop older than the branch goes on through a restore.
- **OOO_RENAME:** the busy bits are cleared by the issue queue's 6 wakeup tags.
- **OOO_IQ:** the wakeup tags go out. No delayed wakeup for a µop killed or flushed as it issues.
- **OOO_CTRL:** `ds_load`, the payload's enable.

**Size (Yosys, a hint only)**

| Block | Before | Now |
|---|---|---|
| OOC_RENAME | 3,456 | 3,753 (+297) |
| OOO_IQ | 2,986 | 3,163 (+177) |
| OOC_LSU | 3,055 | 3,148 (+93) |
| OOC_DSREG (new) | — | 121 |

The budget will be updated once the Vivado results are in.

**Timing to watch:** the busy bits now take the wakeup tags, which come late (about 13 ns) from the issue queue's select.
- The OOC_RENAME and OOC_DSREG harnesses take these tags unregistered with an input delay of 13 ns.
- If renaming does not fit, the busy bits are cleared a cycle after the tag and the DS register snoops two cycles back; the comparators double.

Recorded in chapter 20 of Plan/OOC(_J).md, 3.4 / 3.5 / 3.7 of Doc/UARCH(_J).md, the READMEs and PROMPT.md (the English of answer 70).

Please run these four in Vivado and let me check output/*/summary.txt. OOC_DSREG has been added to the list in synth_ooo.bat.

```bat
cd FPGA\OOO_OOC
synth_ooo.bat OOC_RENAME
synth_ooo.bat OOO_IQ
synth_ooo.bat OOC_LSU
synth_ooo.bat OOC_DSREG
```
<!-- /answer -->

## 72. 2026-10-28 01:28:52 JST

```text
I ran synth_ooo.bat for OOC_RENAME, OOO_IQ, OOC_LSU and OOC_DSREG. Please check output/*/summary.txt.
```

<!-- answer -->
**Claude Code's answer**

All four fit in 50 MHz. The busy bits can take the late wakeup tags directly.

| Block | LUT | Before | Worst slack | Note |
|---|---|---|---|---|
| OOC_RENAME | **2,702** | 2,464 | **+3.443 ns** | the worst path is the new one: `wk_tag` (arriving at 13 ns) → `busy`, 3 levels, 4.477 ns |
| OOO_IQ | **1,874** | 1,866 | +1.248 ns | +8 for the wakeup tags as outputs |
| OOC_LSU | **1,942** | 2,290 | +6.875 ns | −348 |
| OOC_DSREG | **69** | new | +6.835 ns | Yosys estimated 121 |

- **Renaming:** 3.4 ns to spare even with the tags assumed at 13 ns. The alternative raised last time (a cycle later, the DS register snooping two cycles back) is not needed.
- **The LSU's −348:** more than the change explains, and the reason is not clear.
  - I think Vivado could simplify the LQ / SQ write conditions now that they all share `e_iss`.
  - Flip-flops are +18 as expected (`m_bm` and the harness's 12 inputs), so nothing was trimmed away.
- **Budget:** renaming +238, the LSU −348, the IQ +8 added. DSREG's 69 stays inside the control's estimate (the control so far 350 + 69).
  - The gap is now **3.2k / 4.6k / 5.9k LUTs** (low / middle / high), 0.1k less than before.

Recorded in section 20.4 of Plan/OOC(_J).md and 4.4 of Doc/UARCH(_J).md, with the English of answer 71 in PROMPT.md; pushed to dev in commit 921385d.
<!-- /answer -->

## 73. 2026-10-28 18:39:36 JST

```text
Go on with the control's next part: the front end's restore (the FTQ entry's history and RAS state into OOO_FETCH).
```

<!-- answer -->
**Claude Code's answer**

As the control's fourth part, I built the front end's restore. All 23 tests PASS and all 232 mutations are detected; pushed to dev in commit 958d318. Not yet confirmed in Vivado.

**How it works**
- **Cycle R (the cycle the control redirects):** the front end stops at once with `be_stop` and issues no request and no block. Without the stop, a wrong-path block would enter the FTQ or the fetch buffer and go on to renaming.
  - In the same cycle OOO_FERS (new) takes the point to go back to into a register: for a misprediction the transfer of the ALU port that resolved it, for a trap or a replay the ROB's µop.
- **Cycle R+1:** it reads the FTQ entry of the point's block and restarts fetch.
  - The history is the block's history plus the slot branches up to the point: those before it not taken, the point itself with its actual outcome.
  - The RAS is the block's snapshot with the point's own push (call) or pop (return).

**For you to decide (D-15):** with the restart a cycle after the resolution, a misprediction costs 10 cycles from EX to EX instead of 9.
- −0.27 % / −0.22 % / −0.26 % in the model (6.260 → 6.243 CoreMark/MHz on -O2).
- Restarting in the same cycle would need the branch compare → the ROB's choice → the control → the checkpoint table → the FTQ read → the history push → TAGE's BRAM address in one cycle, which I judged impossible at 20 ns.
- It is applied as recommended and recorded as waiting for your confirmation.

**Found**
- **A trap can happen at a branch:** when a debug trigger is on a branch. The trap comes before the branch, so that branch's slot is kept out of the history. At first I thought it happens only at a resolved branch; tb_fers found it.
- **One more contract with the back end:** a µop's block is the block holding the last half of its instruction.
  - An instruction across two lines belongs to the second block in predecode, but the fetch buffer gives the first half's block number.
  - Decode has to add 1 to the block of such an instruction before passing it on.

**Other changes**
- `restore_port` added to OOO_CTRL.
- `rcv_ftq` / `rcv_end`, the point of a trap / replay, added to OOO_ROB. A replay can be the µop after the head.
- The bits of the slots before the point are always 0, so the prediction-bit input was removed.
- M128's target line was rewritten, so the mutation was retargeted.

**Size (Yosys):** OOC_FERS's logic is about 38 LUTs, plus 88 LUT RAM of the FTQ put in the harness.

Recorded in chapter 21 of Plan/OOC(_J).md, 3.1 / 3.2 and D-15 of Doc/UARCH(_J).md, the READMEs and PROMPT.md (the English of answer 72).

If you accept D-15, please also run these four in Vivado. OOC_FERS has been added to the list in synth_ooo.bat.

```bat
cd FPGA\OOO_OOC
synth_ooo.bat OOC_FERS
synth_ooo.bat OOC_FRONT
synth_ooo.bat OOC_ROB
synth_ooo.bat OOC_CTRL
```
<!-- /answer -->

## 74. 2026-10-28 19:56:35 JST

```text
I accept D-15 (restart a cycle after the resolution). I will run synth_ooo.bat for OOC_FERS, OOC_FRONT, OOC_ROB and OOC_CTRL.
```

<!-- answer -->
**Claude Code's answer**

I recorded D-15 (restart fetch a cycle after the resolution) as the author's decision. Pushed to dev in commit 3d0272c.

- **Doc/UARCH(_J).md chapter 9:** D-15's row now reads "as recommended (2026-10-28, entry 74)", and the history of decisions at the top of the chapter has it too.
- **Plan/OOC(_J).md 21.1:** "for the author to confirm" became "decided by the author as recommended on 2026-10-28".
- **PROMPT.md:** the English of answer 73 and prompt 74.

When the four Vivado results are in, I will check output/*/summary.txt and put them into the budget.
<!-- /answer -->

## 75. 2026-10-28 20:00:25 JST

```text
I ran synth_ooo.bat for OOC_FERS, OOC_FRONT, OOC_ROB and OOC_CTRL. Please check output/*/summary.txt.
```

<!-- answer -->
**Claude Code's answer**

FRONT, ROB and CTRL fit in 50 MHz. OOC_FERS had failed in synthesis because of my mistake in its harness; it is fixed. Please run OOC_FERS alone again.

| Block | LUT | Before | Worst slack | Note |
|---|---|---|---|---|
| OOC_FRONT | **2,611** | 2,588 | +0.835 ns (+0.574 before) | +23 for `be_stop` |
| OOC_ROB | **1,246** | 1,235 | +10.606 ns | +11 for `rcv_ftq` / `rcv_end` |
| OOC_CTRL | **351** | 350 | +11.501 ns | +1 for `restore_port` |
| OOC_FERS | — | | | failed in synthesis (below) |

- **Why OOC_FERS failed:** the harness took `ft_pc[38:4]` from a `[37:0]` bus; on that bus the line is bits 37:3.
  - Verilator did warn (SELRANGE), but I missed it because I was looking only at the errors of the lint.
  - After the fix I linted every harness again with `-Wall` and checked every warning. I also saved this practice in memory.
- **Budget:** +35 in all, so unchanged at 0.1k; the gap stays 3.2k / 4.6k / 5.9k LUTs.
- **About the last commit:** the three results were already in the files before I wrote my answer, and went into the last commit (3d0272c, D-15) without notice. This commit's message explains it.

Recorded in section 21.4 of Plan/OOC(_J).md; pushed to dev in commit 2afc2ea.

```bat
cd FPGA\OOO_OOC
synth_ooo.bat OOC_FERS
```
<!-- /answer -->

## 76. 2026-10-28 20:11:44 JST

```text
I ran synth_ooo.bat OOC_FERS. Please check output/OOC_FERS/summary.txt.
```

<!-- answer -->
**Claude Code's answer**

OOC_FERS fits in 50 MHz too. That finishes the front end's restore, confirmed in Vivado.

| Item | Value |
|---|---|
| LUT | **151** (37 logic + 114 LUT RAM) |
| Register to register | +13.393 ns (10 levels) |
| Worst with the ports | +11.501 ns |

- **LUT RAM 114:** the FTQ put in the harness; only the bits read are kept.
- **Longest path:** the restore point's register → the FTQ read → the slot compares → the history bits, 10 levels.
- **Budget:** the restore's 37 logic LUTs go inside the control's estimate (the control so far 351 + 69 + 37). Widening the FTQ to 312 bits a block is the FTQ's matter and is counted at the assembly. The gap stays 3.2k / 4.6k / 5.9k LUTs.

Recorded in section 21.4 of Plan/OOC(_J).md and PROMPT.md (the English of answer 75); pushed to dev in commit ea49d54.

What is left of the control is its last part, exceptions and interrupts.
<!-- /answer -->

## 77. 2026-10-28 20:36:28 JST

```text
Go on with the control's last part: exceptions and interrupts (trap vector and CSR writes, interrupts at a µop boundary, refetch with fusion off after an exception inside a pair, FENCE.I / SFENCE.VMA).
```

<!-- answer -->
**Claude Code's answer**

I built the control's last part, exceptions, interrupts and the system µops; all five items of the control are now there. All 25 tests PASS and all 260 mutations are detected; pushed to dev in commit 8118131. Not yet confirmed in Vivado.

**OOO_TRAP (new): what happens at the ROB head**
- **Interrupts:** taken before the head µop. The ROB empties without committing anything, mepc gets the head's pc, mcause the interrupt cause, mtval 0, and fetch goes to mtvec (mtvec + 4 × cause when vectored).
  - Not taken while the head is a non-speculative µop that has issued (a CSR write, an MMIO load, WFI): its effect has already happened, so discarding it here would run it twice.
  - An interrupt wins over an exception at the head.
- **Exceptions:** mepc and mcause are written; mtval gets the tval of the oldest exception reported.
- **An exception inside a fused pair:** no CSR is written. The pair is fetched again from its pc with fusion off, and stays unfused until two instructions have committed or the next trap comes.
- **MRET:** its replay goes to mepc and updates mstatus.

**OOO_SYS (new): the system µops at the head**
- **FENCE:** waits until every committed store is in the D$.
- **FENCE.I:** waits the same, then FLUSHes the D$ and invalidates the I$ in mmRISC-2's order, and fetches again by replay.
  - The D$ FLUSH was added to OOO_DCAD as a fourth request.
  - The predictors are not cleared: predecode reads targets from the instructions themselves, so a stale entry costs only a misprediction.
- **SFENCE.VMA:** waits for the stores, flushes the TLBs (TLBs come in Phase 2), and replays.
- **WFI:** completes when an interrupt is pending in mie.

**Found in testing**
- Reports of tval from flushed or killed µops still on their way must not be taken; taken, such a stale report hides the next real one. None are taken in the cycles of flush_all and of a restore.
- The check "is the tval held the head's?" turned out redundant in bug injection and was removed.
- tb_sys's failures on other seeds were the tb's: the 200-cycle limit on WFI's wakeup was exceeded by chance about once a run. The limit was widened and five other seeds PASS.

**Size (Yosys)**

| Block | LUT |
|---|---|
| OOC_TRAP | 644 |
| OOC_SYS | 18 |

OOC_TRAP is larger than I expected; most of it, I think, is holding the oldest tval (three 64-bit report ports and their ROB-age compares). If Vivado also finds it large, the tval can be narrowed to 40 bits or the two dispatch slots can share one port.

**What is left before the assembly (G1):** the CSRs (`CORE_CSR`), MUL/DIV and the FPU, the I$ and the TLBs, debug, and the core's assembly itself. The contract for the CSRs' inputs and outputs is in section 22.1.

Recorded in chapter 22 of Plan/OOC(_J).md, 3.8 / 3.9 of Doc/UARCH(_J).md, the READMEs and PROMPT.md (the English of answer 76).

Please run these five in Vivado. OOC_TRAP and OOC_SYS have been added to the list in synth_ooo.bat.

```bat
cd FPGA\OOO_OOC
synth_ooo.bat OOC_TRAP
synth_ooo.bat OOC_SYS
synth_ooo.bat OOC_ROB
synth_ooo.bat OOC_CTRL
synth_ooo.bat OOC_LSUDC
```
<!-- /answer -->

## 78. 2026-10-28 21:57:49 JST

```text
I ran synth_ooo.bat for OOC_TRAP, OOC_SYS, OOC_ROB, OOC_CTRL and OOC_LSUDC. Please check output/*/summary.txt.
```

<!-- answer -->
**Claude Code's answer**

All five fit in 50 MHz. With this the control is all written and confirmed in Vivado.

| Block | LUT | Before | Worst slack | Note |
|---|---|---|---|---|
| OOC_TRAP | **203** | (Yosys 644) | +6.577 ns (13 levels) | the worst path is the tval's update (a report's ROB index → the age compares → the enable of `tv_d`) |
| OOC_SYS | **15** | (Yosys 18) | +11.501 ns | |
| OOC_ROB | **1,235** | 1,246 | +9.615 ns (17 levels, 8 before) | `irq` entered the commit and pointer paths |
| OOC_CTRL | **351** | 351 | +11.501 ns | `ns_busy` is only an existing register brought out |
| OOC_LSUDC | **7,678** | 7,562 | +0.820 ns (+1.552 before) | below |

- **OOC_TRAP:** Yosys's 644 is 203 in Vivado; narrowing the tval, raised last time, is not needed.
- **OOC_LSUDC's +116:** the LSU +2, the adapter +4, the D$ +110.
  - The D$ itself is unchanged. Until now the adapter sent only LOAD and STORE, so Vivado had trimmed the D$'s flush logic; now that FLUSH can arrive, that logic stays.
  - The worst path is the same as before, the D$'s stage 1 → the LSU's fill buffer. Its slack has narrowed to 0.8 ns.
- **Budget:** the control so far is 351 + 69 + 37 + 203 + 15 = **675 LUTs**, inside its 1.5k–2.5k estimate.
  - The ROB's −11 and the adapter's +4 do not show at 0.1k.
  - The D$ is counted at mmRISC-2's measured value, which includes its flush logic.
  - The gap stays 3.2k / 4.6k / 5.9k LUTs.

Recorded in section 22.4 of Plan/OOC(_J).md and PROMPT.md (the English of answer 77); pushed to dev in commit fb8ea6b.

What is left before the assembly (G1) are the blocks to bring from mmRISC-2 (CSR, MDU, FPU, I$, TLB, debug) and the assembly itself.
<!-- /answer -->

## 79. 2026-10-28 22:01:47 JST

```text
Go on: bring mmRISC-2's CORE_CSR (with L1) and CORE_MDU into mmRISC-3, wired to OOO_TRAP / OOO_SYS and port 0, with tests and Vivado scripts.
```

<!-- answer -->
**Claude Code's answer**

I brought mmRISC-2's CORE_CSR (with L1 applied) and CORE_MDU in, put them behind port 0 and wired them to OOO_TRAP / OOO_SYS. All 27 tests PASS and all 288 mutations are detected; pushed to dev in commit 5344aff. Not yet confirmed in Vivado.

**Brought in (RTL/CPU/CORE)**
- **CORE_CSR:** one change only: `instret_inc` went from one bit to "the number of instructions retired in a cycle (0 to 4)", since two µops that are fused pairs make four instructions.
- **CORE_MDU:** without change.
- Both were checked identical to mmRISC-2 Rev.02.

**New blocks**
- **OOO_CSRU:** CORE_CSR with `HPM_COUNTERS = 2` (L1 applied).
  - CSR µops are non-speculative, so they read, check and write their CSR in EX at the ROB head.
  - A µop that wrote completes marked for replay. A violation is an illegal instruction exception with the instruction bits as tval.
  - Trap entry, MRET / SRET, the vector, mepc / sepc, the interrupt to take and WFI's wakeup go to and from OOO_TRAP / OOO_SYS.
- **OOO_MDUP:** CORE_MDU behind port 0.
  - mul / mulw at latency 2.
  - mulh, clmul and the divides answer from outside: written when port 0's write slot is free, with their wakeup.
  - It gives the issue queue `mdu_ok` and `p0_hold`.

**Found on the way**
- **Port 0's write slot taken twice:** the issue queue let port 0 issue a latency-1 µop in the cycle after a multiply, so both used port 0's only write port in the same cycle. Now port 0 does not take it in that cycle (port 1 can).
- **OOO_TRAP's vector:** now the one the CSRs compute; delegation to S mode is done there too, so the own computation from mtvec is gone.
- **SRET and privilege checks added:** MRET below M, SRET under TSR, SFENCE.VMA under TVM and WFI under TW are illegal instructions.

**For you to decide (D-16):** CORE_MDU does one operation at a time, so mul goes at most one every 2 cycles.
- In the model −0.8 % / 0 / 0, only the matrix code of -O2; for this I added an option for the MDU's occupancy to the model.
- With every operation answered from outside: −2.4 % / −0.9 % / −3.0 %.
- A pipelined multiplier beside CORE_MDU would win the 0.8 % back, for LUTs and DSPs.
- As the budget is tight, it is in as recommended with CORE_MDU as it is, recorded as waiting for your confirmation.

**Size (Yosys, a hint only)**

| Block | Yosys | For comparison |
|---|---|---|
| OOC_CSRU | 2,823 | mmRISC-2's CSR is 4,750 in Vivado (4 HPM); L1's estimated saving −0.65k |
| OOC_MDUP | 3,742 | Yosys builds the multipliers of LUTs here; Vivado uses DSPs (mmRISC-2's MDU is 3,423) |

Recorded in chapter 23 of Plan/OOC(_J).md, 3.6 / 6.4 / D-16 of Doc/UARCH(_J).md, the READMEs of RTL/CPU/CORE and OOO, and PROMPT.md (the English of answer 78).

If you accept D-16, please also run these five in Vivado. OOC_CSRU and OOC_MDUP have been added to the list in synth_ooo.bat.

```bat
cd FPGA\OOO_OOC
synth_ooo.bat OOC_CSRU
synth_ooo.bat OOC_MDUP
synth_ooo.bat OOO_IQ
synth_ooo.bat OOC_TRAP
synth_ooo.bat OOC_SYS
```
<!-- /answer -->

## 80. 2026-10-28 22:47:46 JST

```text
Before deciding D-16, estimate what a pipelined multiplier beside CORE_MDU would cost in LUTs and DSPs.
```

<!-- answer -->
**Claude Code's answer**

I measured a pipelined multiplier beside CORE_MDU with Yosys (for the Artix-7, DSP48E1 inferred). Two stages to fit the latency-2 slot: the operands go into the DSPs in EX, and the sum is taken in the next cycle.

| Variant | LUT | DSP48E1 | FF | What it gains |
|---|---|---|---|---|
| **A: mul / mulw only** (the low 64 bits) | 143 | 10 | 100 | every multiply of CoreMark → wins back the 0.8 % on -O2 |
| **B: mulh / mulhsu / mulhu too** (the 128-bit product, signs corrected) | 499 | 16 | 326 | nothing more for CoreMark |

- **The multiplies and divides CoreMark uses:** the traces of all three builds have 93,960 mulw a run and no mulh, no divide. A wins back the whole 0.8 %.
- **The estimate with what is around it:** port 0's write-back gets one more 64-bit input (about 64 LUTs). mul / mulw no longer go through the MDU, and OOO_MDUP's mul path is no longer needed.
  - **A is about 0.2k LUTs and 10 DSPs.** mmRISC-2 uses only 32 of 240 DSPs, so there is room.
  - **B is about 0.55k LUTs and 16 DSPs.**
- **How it pays:** A's 0.2k is about 4 % of the gap (4.6k in the middle), and it helps only -O2's +0.8 % (0 on the other two builds). That is about the yield of the reductions taken so far; even fusion, the most efficient, was about 3 % per 1k on -O2.

**Recommendation:** keep D-16 with CORE_MDU now, and leave A as a candidate to buy back if the whole measurement at G1 leaves room.

Recorded in section 23.4 of Plan/OOC(_J).md and the D-16 row of UARCH; pushed to dev in commit 6ad3c31.
<!-- /answer -->

## 81. 2026-10-28 22:53:40 JST

```text
Add the pipelined mul/mulw multiplier (variant A) beside CORE_MDU now, with tests and Vivado scripts.
```

<!-- answer -->
**Claude Code's answer**

I added D-16's variant A, a pipelined multiplier for mul / mulw only, beside CORE_MDU. All 28 tests PASS and all 293 mutations are detected; pushed to dev in commit db85eec. Not yet confirmed in Vivado.

**Changes**
- **OOO_PMUL (new):** mul / mulw on port 0, one a cycle, at latency 2.
  - The operands go into the DSPs in EX; the next cycle the three 32×32 products are added and written into port 0's write-back register.
  - Only the low 64 bits are computed, so signs do not matter. mulw sign extends the low 32 bits.
  - It is killed by mask or flush in either cycle.
- **OOO_MDUP:** CORE_MDU now handles only mulh, clmul and the divides.
  - The mul path and the long / short distinction are no longer needed and were removed.
  - It writes when port 0's write-back slot is free: a cycle with no latency-1 writer in EX and no PMUL result.
- **OOO_IQ:** the MDU bit marks only the long operations. `iss_md_long` was removed.
- **Performance:** in the model, back to the pipelined multiplier's 6.243 / 6.680 / 6.066. Cost about 0.2k LUTs and 10 DSPs.
- **D-16:** recorded in UARCH as the author's decision (variant A).

**Tests**
- **tb_pmul (new):** back-to-back mul / mulw with operands on the signs and the 32-bit edges, against the product, with masks, kills and flushes.
- **tb_mdup:** port 0 now also issues muls for PMUL. And for a quarter of the time it issues no mul and a latency-1 writer every cycle, a situation where nothing can be written without `p0_hold`.
- **Bug injection:** the new mutations found two holes in my test benches.
  - tb_pmul built the mask from the ids left after the kill, so a µop never carried the killed bit.
  - tb_mdup's busy phase had muls mixed in, which left the slot free even without `p0_hold`.
  - Both were fixed, and those mutations are detected.

**Other:** in chapter 23 I had written the date as 2026-10-29 by mistake; corrected to 2026-10-28.

**Size (Yosys)**

| Block | Yosys |
|---|---|
| OOC_PMUL | 149 LUTs, 10 DSP48E1 |

Recorded in chapter 24 of Plan/OOC(_J).md, 3.6 and D-16 of Doc/UARCH(_J).md, the READMEs and PROMPT.md (the English of answer 80).

Please run these six in Vivado. OOC_PMUL has been added to the list in synth_ooo.bat.

```bat
cd FPGA\OOO_OOC
synth_ooo.bat OOC_PMUL
synth_ooo.bat OOC_CSRU
synth_ooo.bat OOC_MDUP
synth_ooo.bat OOO_IQ
synth_ooo.bat OOC_TRAP
synth_ooo.bat OOC_SYS
```
<!-- /answer -->

## 82. 2026-10-28 23:40:52 JST

```text
I ran synth_ooo.bat for OOC_PMUL, OOC_CSRU, OOC_MDUP, OOO_IQ, OOC_TRAP and OOC_SYS. Please check output/*/summary.txt.
```

<!-- answer -->
**Claude Code's answer**

All six fit in 50 MHz. But in the budget the gap grew by 0.3k, mostly for the multiplier added, to 3.5k / 4.9k / 6.2k LUTs.

| Block | LUT | DSP | Before | Worst slack |
|---|---|---|---|---|
| OOC_PMUL | **164** | 10 | (Yosys 149) | +11.501 ns |
| OOC_CSRU | **2,537** (CORE_CSR 2,499 of it) | 0 | (Yosys 2,823) | **+0.569 ns** (28 levels, the CSR read) |
| OOC_MDUP | **3,258** (CORE_MDU 3,240 of it) | 16 | (Yosys 3,759) | +5.921 ns |
| OOO_IQ | **1,894** | | 1,874 | +1.165 ns |
| OOC_TRAP | **217** | | 203 | +6.915 ns |
| OOC_SYS | **23** | | 15 | +11.501 ns |

- **The least margin is the CSR unit's**, +0.569 ns. The CSR read multiplexer is deep, the same structure as mmRISC-2's EX.
- **The size of the CSRs:** CORE_CSR synthesized alone is 2,499 LUTs, much smaller than the 4,750 LUTs of mmRISC-2's whole-chip report.
  - The flip-flops, 2,475 against 2,629, are nearly the same, so the circuit is the same. The LUT difference cannot be explained by L1 alone (two HPM counters fewer, estimated 0.65k).
  - The D$ shows the same kind of difference (7,497 in the chip against 5,325 alone), while the MDU hardly any (3,423 against 3,240).
  - The budget has counted mmRISC-2's blocks at their in-chip sizes, so that stays, and only what changed this time is added. Which way of counting is right will be settled by synthesizing the whole core at G1.
- **Measuring L1:** I added a parameter for the number of HPM counters to the harness. A run with 4 counters gives, by its difference to this run (2), what L1 saves, to replace the estimate.
- **Budget:** the multiplier's 164, its write-back input (about 64) and the issue queue's +20 were added. The trap and system units go inside the control's estimate (the control so far 697 in all).
  - The gap is **3.5k / 4.9k / 6.2k LUTs** (3.2k / 4.6k / 5.9k before).
  - DSPs: 42 of 240 (mmRISC-2's 32 plus the multiplier's 10).

Recorded in section 24.4 of Plan/OOC(_J).md, 4.4 of Doc/UARCH(_J).md and PROMPT.md (the English of answer 81); pushed to dev in commit 073a76f.

To measure L1, please run this one.

```bat
cd FPGA\OOO_OOC
synth_ooo.bat OOC_CSRU 20.0 1 "HPM=4"
```
<!-- /answer -->

## 83. 2026-10-28 23:49:29 JST

```text
I ran synth_ooo.bat OOC_CSRU 20.0 1 "HPM=4". Please check output/OOC_CSRU_HPM4/summary.txt.
```

<!-- answer -->
**Claude Code's answer**

L1's saving measured out of context is **233 LUTs**. The budget, true to its base, keeps the −0.65k measured in the chip, so the gap stays at 3.5k / 4.9k / 6.2k LUTs. But comparing them brought out a large risk for the whole budget.

| Run | LUT | FF | WNS |
|---|---|---|---|
| 4 HPM counters (mmRISC-2's configuration) | **2,770** (CORE_CSR 2,732 of it) | 2,623 | +2.081 ns |
| 2 HPM counters (L1 applied) | 2,537 (CORE_CSR 2,499 of it) | 2,475 | +0.569 ns |
| **L1's saving (out of context)** | **−233** | **−148** | |
| L1's saving (measured in mmRISC-2's chip, REDUCE B1) | −0.65k | −0.15k | |

- **How the budget takes it:** the budget counts mmRISC-2's blocks at their in-chip sizes, and B1's −0.65k was measured in the chip too. So L1 stays at −0.65k.

**The risk found (a calibration is needed)**
- The 4-counter configuration is exactly mmRISC-2's CORE_CSR (2,623 flip-flops here, 2,629 in the chip). Yet its LUTs are 2,732 alone and 4,750 in the chip: **1.74×**.
- The other blocks with both numbers lean the same way: the D$ 1.41×, CORE_MDU 1.06×, L1's difference 2.8×.
  - The flip-flops agree, so the logic is the same and the chip adds LUTs. Possible causes: the crowded placement at 79 % LUTs / 93 % slices, replication for timing, logic moving across the hierarchy, LiteX's synthesis settings.
- **The out-of-order part (about 21k LUTs) has only out-of-context numbers.** If it grows the same way in the chip, the gap may grow by 1k (1.06×) to 15k (1.74×).
- So before G1 I propose a calibration measuring the ratio for a whole core: mmRISC-2's whole CPU_CORE (32,929 LUTs in the chip) synthesized alone with this flow. Summing every block cancels the differences at the hierarchy's boundaries.

Recorded in section 24.5 of Plan/OOC(_J).md, 4.1 / 6.4 of Doc/UARCH(_J).md and PROMPT.md (the English of answer 82); pushed to dev in commit b367994.
<!-- /answer -->

## 84. 2026-10-28 23:55:11 JST

```text
Set up the calibration: a synth_ooo run of mmRISC-2's whole CPU_CORE out of context, to compare with its 32,929 LUTs in the chip.
```

<!-- answer -->
**Claude Code's answer**

I set up the calibration run. It synthesizes mmRISC-2's whole CPU_CORE alone with the same flow as before. It has not run yet, so please run it in Vivado. The result is compared with the 32,929 LUTs in the chip.

**What was set up**
- **synth_ooo.tcl:** a new top name `MM2_CPU_CORE`.
  - It reads mmRISC-2 Rev.02's CPU_CORE from the repository beside this one, `../../../mmRISC-2/RTL`: IFU / EXU / LSU / RF / FRF / DEC / DECOMP / CSR / MDU, FPU_PIPE and CORE_MMU.
  - mmRISC-3's copies of CORE_CSR / CORE_DEC have the same module names, so this run reads only mmRISC-2's sources.
  - The settings are the same as before (xc7a100tcsg324-1, 20 ns, alone, place and route).
- **Parameters:** CPU_CORE's defaults were checked to be the chip build's (PMP 8, TLBs 16/32, BTB 256, the fetch queue 16 parcels).
- **Checks:** the sources pass Verilator's lint alone, and the script is complete Tcl.
- **synth_ooo.bat:** the command is noted. It takes long, so it is not in the loop of all runs.
- **Output:** summary.txt has the rows of the sub-blocks (u_*) too, for a block-by-block comparison with the chip's report.

**What the result decides** (the ratio R = 32,929 / the total alone)
- **R about 1.0 to 1.15:** synthesis alone is a fair measure of a whole core. The differences block by block seen in section 24.5 are logic counted in other blocks in the chip. The budget can stay as it is.
- **R about 1.3 or more:** the chip really adds LUTs. The out-of-order part's about 21k has to be counted again as "21k × R"; at R = 1.3 the gap grows by about 6k. Then I propose a trial synthesis of the whole chip before G1 and redoing the plan of reduction measures.

Recorded in chapter 25 of Plan/OOC(_J).md and PROMPT.md (the English of answer 83); pushed to dev in commit a2df4e0.

```bat
cd FPGA\OOO_OOC
synth_ooo.bat MM2_CPU_CORE
```
<!-- /answer -->

## 85. 2026-10-29 00:23:46 JST

```text
I ran synth_ooo.bat MM2_CPU_CORE. Please check output/MM2_CPU_CORE/summary.txt.
```

<!-- answer -->
**Claude Code's answer**

The calibration came out with mmRISC-2's whole CPU_CORE at **33,014 LUTs** synthesized alone, nearly equal to the 32,929 LUTs in the chip (ratio R = 1.00, difference +0.3 %). Synthesis alone measures a whole core as the chip does, so the risk feared in section 24.5 is gone. The out-of-context numbers of the out-of-order part can be used as they are, and the budget (gap 3.5k / 4.9k / 6.2k LUTs) does not change.

| Block | In the chip | This run (alone) |
|---|---|---|
| **CPU_CORE whole** | **32,929** | **33,014** |
| FPU_PIPE | 8,815 | 8,660 |
| CORE_IFU (with the BTB) | 5,738 | 6,614 |
| CORE_CSR | 4,750 | **8,251** (the CSR synthesized alone: 2,732) |
| CORE_MMU | 4,190 | 4,269 (the 3 PMPs in it: **0** LUTs) |
| CORE_MDU | 3,423 | 3,410 |

- **What the block-by-block differences are:** not the amount of logic, but which block Vivado counts it in.
  - In this run the PMP checks inside the MMU have 0 LUTs and CORE_CSR has 8,251 LUTs. The PMP checks take the CSRs' pmpaddr / pmpmask as inputs, so Vivado optimizes them across the hierarchy's boundary into the CSR side.
  - In the chip part of them went into the CSR (4,750); in the CSR synthesized alone none (2,732). The D$'s 1.41× is the same kind of difference.
  - A block's number changes with the boundary it was measured at, so what to compare is the sum over whole units. The budget compares that way already.
- **Timing:** register to register +0.002 ns (28 levels); mmRISC-2's core just fits 50 MHz alone too. The −2.496 ns with the ports comes from assuming 6 ns of I/O delay on the combinational paths to the caches, a condition the chip does not have.

Recorded in section 25.3 of Plan/OOC(_J).md, 4.1 of Doc/UARCH(_J).md and PROMPT.md (the English of answer 84). "Compare sums, not blocks" is also kept in memory. Pushed to dev in commit 9cdc987.
<!-- /answer -->

## 86. 2026-10-29 00:28:41 JST

```text
I want to go on to the next step: where should I start?
```

<!-- answer -->
**Claude Code's answer**

Next is step 4 of the plan, putting the integer core together (UARCH chapter 8): run it in M-mode, bare metal, bring it up in lock-step with Spike and aim at G1.

G1 has two pass criteria.
- CoreMark in simulation within ±5 % of the model.
- The core synthesized alone in Vivado for its LUT count and 50 MHz.

The parts are almost all there, and the control is confirmed in Vivado. The lock-step framework (SIM/LOCKSTEP) exists too. The FPU, the MMU / TLBs and S mode come in Phase 2 or later, so they are not needed here.

**The "glue" not written yet**
1. **The ALU ports' pipelines:** the RR → EX → WB registers, the bypass network, branch resolution (deciding mispredictions, making `br_*`), the result multiplexer (ALU / CSR / PMUL / MDU).
2. **The format µops are passed in:** the fields from decode to DS, IQPL and ROB, and the wiring by the contracts such as `disp_md`.
3. **The predictors' update paths:** the TAGE update at commit and the BTB update at resolution.
4. **The I$:** mmRISC-2's ICACHE widened to 16 bytes. The first bring-up can use a simulation memory model instead and switch to the real one later.
5. **The commit-trace port:** to connect to the lock-step.
6. **The top OOO_CORE:** the wiring of every block.

**The recommended way**
- **I recommend writing the integration plan Plan/CORE(_J).md first:** the top's structure, the formats, the list of glue, the bring-up order and what G1 measures.
  - The blocks so far have their "contracts for the assembly" scattered over the chapters. Gathering them once before the biggest step keeps anything from being missed.
- The order after that:
  1. The ALU ports' pipelines with the bypass and branch resolution (with unit tests)
  2. Wiring OOO_CORE with memory models
  3. Straight-line integer programs
  4. riscv-arch-test
  5. CoreMark against the model
  6. Switching to the real I$ / D$
  7. The core alone in Vivado (G1)

It is also possible to skip the plan and start writing the ALU ports' pipelines straight away.
<!-- /answer -->

## 87. 2026-10-29 00:34:24 JST

```text
Start with the integration plan: write Plan/CORE(_J).md with the core's top, the payload formats, the glue still missing, the bring-up order and what G1 measures.
```

<!-- answer -->
**Claude Code's answer**

I wrote the integration plan Plan/CORE(_J).md. It is pushed to dev as commit d3f15c0; no RTL was changed.

**What the plan contains**
1. **The core's top OOO_CORE:** a diagram, and a list of the about 20 kinds of blocks used (how many of each, and the chapter each was written in).
2. **The formats between the blocks:**
   - The fields of a µop from fusion to dispatch.
   - The layout of the payload record (about 96 bits), split into the low 48 bits that port 2 reads and the high part for the ALU ports.
   - The fields given to the ROB.
3. **The glue not written yet (10 items):** the D2 / DS wiring, the ports' pipelines, the bypass and the register-file writes, branch resolution, port 0's units, port 2's fields and pairs, commit and the TAGE update, the front end, the commit trace, memory for the simulation.
4. **Decisions to make on the way (with recommendations):**
   - **4.1 / 4.5:** a µop's pc and a jalr's predicted target are not put in the payload; they are read in RR from small arrays holding a value per FTQ block.
   - **4.2:** the register file is written at the same clock as the result enters its write-back register. This keeps the 4-source bypass already measured. For it, the LSU must give out its M stage's result.
   - **4.3:** OOO_SYS completes in port 0's free slot.
   - **4.4:** fusion is off at first. The pairs that involve the LSU (ALU + load, store pairs) need new logic in the LSU, so they come last, and whether to keep them is decided after measuring what they bring in the model.
   - **4.6:** a model stands in for the I$ at first, replaced by the real one before CoreMark.
5. **The bring-up order:**

   | Step | What |
   |---|---|
   | B0 | The test bench |
   | B1 | The front end alone |
   | B2 | The core with ALU µops only |
   | B3 | Loads / stores |
   | B4 | riscv-arch-test |
   | B5 | Fusion, the MDU, interrupts |
   | B6 | CoreMark against the model |
   | B7 | The core alone synthesized in Vivado |

6. **What G1 measures:**
   - Correctness: no mismatch in lock-step.
   - Performance: within ±5 % of the model for each build (6.243 / 6.680 / 6.066).
   - Size and 50 MHz: checked by synthesizing the whole core alone. That out-of-context synthesis gives about the same value as in the chip was confirmed in section 25.3.

**What I found on the way**
- The LSU as it is cannot handle fused pairs (ALU + load, store pairs).
- The ports need a µop's pc and a jalr's predicted target, but nothing gives them yet.
- The ROB does not hold the instruction bits and the values written that the lock-step needs, so a simulation-only trace is put beside it.

All of these are in the plan. It is linked from Plan/README and from step 4 of UARCH chapter 8.
<!-- /answer -->

## 88. 2026-10-29 00:47:27 JST

```text
I accept the plan's recommendations (4.1 to 4.6). Start with B0: the core's test bench (ELF loader, memory model, HTIF, the commit trace into SIM/LOCKSTEP).
```

<!-- answer -->
**Claude Code's answer**

B0 (the core's test bench) is done. It is in `SIM/CORE`, pushed to dev as commit fffec6d; no RTL was changed.

**What the bench contains** ([bench.h](SIM/CORE/bench.h), [bench.cc](SIM/CORE/bench.cc))
- **Memory:** a sparse memory model holding the RAM region (64 MB from 0x8000_0000) in 4 KB pages, only as many as are used.
  - The ELF loader is written apart from LOCKSTEP's, so a wrong image shows as a mismatch.
  - The models of the I$ / D$ ports from B1 on read and write this memory.
- **HTIF:**
  - The exit and the console are taken from the committed stores. That gives them correctly in program order, whatever the caches still hold.
  - tohost is put back to 0 on the memory side, when the write reaches the memory.
- **The commit-trace port:** 2 slots a cycle. Each slot has the pc, 1 or 2 instructions, whether it is a fused pair, the trap, the one write (with `wr_first`) and each instruction's store. These are turned into LOCKSTEP's Commit records. The specification of the RTL's signals is in the README.
- **Also:**
  - Lock-step comparison.
  - A watchdog.
  - The architectural memory (the ELF plus the committed stores). B4's riscv-arch-test signature comes from it, so the write-back D$ does not affect it.
  - On a failure, the last 16 commits disassembled.

**Verification** ([results/standin.txt](SIM/CORE/results/standin.txt), [results/mutate.txt](SIM/CORE/results/mutate.txt))
- The stand-in core is a second Spike running on the bench's memory.
  - Stores to tohost are delayed 0 to 24 cycles in a queue, imitating being behind the SQ and the D$.
  - Commits go through the port, 0 to 2 slots a cycle, fused at random.
- All 177 programs passed: 175 riscv-tests and 2 CoreMark builds.
  - Exit codes and console output agree with the reference, and so does the memory.
  - The only nonzero exit codes are ma_data and amocas_*, which are nonzero on the reference too.
- All 2,019 cases with a broken port field were caught by the lock-step.
- Bug injection into the bench itself: 18/18 detected. It found one redundant piece of code, which I removed, and where detection fell short I added a unit check of HTIF.
- LOCKSTEP's own self-test still passes.

**Rules decided (recorded in Plan/CORE section 5.1)**
1. **Polling tohost:** in the core a character's store reaches the memory later than in Spike, so `while (tohost)` loops more times. I changed LOCKSTEP so that, as for the counters, loads of tohost / fromhost give the core's value to the reference. In CoreMark there are 3,667 and 6,715 such extra loads, and the reference loops the same number of times.
2. **tohost's line is not kept in the D$ (to do at B3):** with the real write-back D$ the core would read back the character it wrote for ever. At B3, when the D$ comes in, this line is made non-cacheable as a bench parameter.
3. **The architectural memory is right only without address translation:** stores commit with their virtual address. The physical address is added to the trace in Phase 2. The comparison is left out for rv64si-p-dirty, which uses translation.

Decisions 4.1 to 4.6 are recorded as accepted in Plan/CORE(_J), and answer 87 and prompt 88 were added to PROMPT.md.
<!-- /answer -->

## 89. 2026-10-29 17:55:34 JST

```text
Go on with B1: the front end alone (fetch through the I$ model, FBUF, decode, fusion off), checked against Spike's pc sequence.
```

<!-- answer -->
**Claude Code's answer**

B1 (the front end alone) is done. It is pushed to dev as commit 04effe7.

**What I built**
- **[OOO_FRONT.sv](RTL/CPU/OOO/OOO_FRONT/OOO_FRONT.sv):** a module that puts the front end together up to the D1/D2 register. OOO_CORE will use it as it is.
  - It holds fetch, the FTQ, the restore (FERS), the fetch buffer, decode, and the group register of 4 decoded instructions.
  - Besides those, it has the credit (the fetch buffer's and the FTQ's free room), the branch outcomes kept for the TAGE update, and the target array for jalr.
- **[tb_front.cpp](SIM/CORE/tb_front.cpp):** a bench that fetches and decodes real programs through the I$ model and compares them with Spike's path.
  - The bench stands in for D2 and the back end (redirect on a misprediction, flush on traps and FENCE.I, commit, the FTQ's pops).
  - Every TAGE update and every restore is compared with what the block's push wrote.

**Decided on the way (Plan/CORE section 5.2)**
- **A skid between D1 and D2:** there is the contract (OOC 13.6) that the fetch buffer's consume must not depend on D2's result. Without the skid every group leaves a 1-cycle gap, 4 instructions in 3 cycles. The skid's select is on the 164 raw bits before decode, cheaper than on the 680 bits after it.
- **FTQ:** widened to 312 bits a block, with a fourth read port, reading the head, for the TAGE update.
- **One FTQ pop a cycle:** OOO_CTRL changed from 2 to 1, because TAGE can update only one block a cycle. Its unit test and the bug injection (M330) were updated too.
- **How the branch outcomes are kept:** in flip-flops by block × parcel, turned into slots at the pop.
- In Phase 1 the FP fields are not put in the group register.

**Results**
- 175 riscv-tests (2 seeds) and 2 CoreMark builds all ran to their exit in the same order as Spike.
  - CoreMark's 1.74 million TAGE updates and its restores all matched too.
- What the front end can deliver, with 2 instructions taken a cycle and no I$ miss: 1.51 / 1.56 instructions a cycle.
- Bug injection into the front end's glue: 35/35 detected.
  - At first 4 slipped through. A wrong RAS slice or not stopping fetch in cycle R only costs a few predictions, or shows nothing outside.
  - So the bench got an exact comparison with what was pushed, and a check that "there is no I$ request in cycle R".
- For the changed FTQ / FBUF / CTRL, the unit tests and the unit bug injection (35/35) pass as well.

**The gap with the model (to look at before B6)**
- Mispredicted conditional branches are 6,466 / 5,870, 25 to 73 % more than the model's 4,772 / 4,177.
- The updates' contents were all checked correct, so the cause is the update's timing. The model updates TAGE at once, but in the real core it is not updated until the block's last instruction commits and the block is popped.
- In the core commit comes about 6 cycles after D2, so I expect CoreMark's cycles to grow by 1 to 1.5 %. The model does not have this.

**Request:** please run `synth_ooo.bat OOC_FE` in Vivado. It checks the LUTs and 50 MHz of the whole front end. The .bat is unchanged; only synth_ooo.tcl and OOC_WRAP.sv were changed.
<!-- /answer -->

## 90. 2026-10-29 19:04:07 JST

```text
Add the TAGE update delay to the model (tageblk.h / ooo.h) and measure how much it changes CoreMark's mispredictions and cycles, against B1's numbers.
```

<!-- answer -->
**Claude Code's answer**

I put the TAGE update delay into the model and compared it with B1. In short, **the loss from the update delay itself is small, and the main cause of B1's extra mispredictions lies elsewhere**: the history lag changes every time fetch stalls. Pushed to dev as commit 5e222fb.

**What was added to the model** (`Plan/model`, [results/tagedelay.txt](Plan/model/results/tagedelay.txt))
- **tage.h:** prediction and update are apart. As in the RTL, the update is computed from the entries as read at the prediction, and writes them back whole.
- **ooo.h:** with `upd=1`, each branch's update is made at that branch's commit.
- **tageblk.h:** with `delay`, a block's update comes the given number of blocks later.
- **A new mode `model tageref`:** runs the RTL's TAGE algorithm itself (tage_ref.h, which tb_tage holds the RTL to) on the same blocks. The history lag, the update delay and fetch stalls can be set.
- **tb_front:** now measures the distance from a block's prediction to its update (6.4 to 6.6 blocks on the true path). It can also give the mispredictions by branch address.

**Results (mispredicted conditional branches, CoreMark/MHz in brackets)**

| | g14 -O2 | g14 sf+flto |
|---|---|---|
| Model (TAGE per branch, updated at once) | 4,393 (6.193) | 3,291 (6.680) |
| Model, updated at commit | 4,436 (6.191) | 3,393 (6.675) |
| The RTL's algorithm, updated 6 blocks later | 5,279 | 4,526 |
| The same, fetch stalled at 10 % / 30 % of the blocks | 7,177 / 9,643 | 6,225 / 7,295 |
| **B1** (D2 at random / at full speed) | **6,582 / 8,426** | **5,742 / 6,106** |

1. **The update at commit costs little:** −0.03 to −0.15 % of CoreMark/MHz with the per-branch TAGE. Even the RTL's per-block TAGE, delayed by B1's distance, gets only +700 / +600.
2. **The main cause is the history lag varying:**
   - The RTL's TAGE reads its tables at F0 with the history of that cycle. While fetch streams, the 2 blocks in F1/F2 are not in the history; right after a stall (a full FTQ, an I$ miss, an override, a restore) fewer are missing.
   - So the same branch reads with another history, that is another row, and its training does not stick.
   - In a loop of one block a pass (`core_bench_list` at 0x80000f18) the exit and one iteration are missed every time. 1,788 in B1; 1,687 in the model with 30 % stalls; almost 0 with a constant lag.
3. **The size of the loss:** B1 mispredicts +2.2k to +4.0k (-O2) and +2.5k to +2.8k (sf+flto) more than the model, +1.4 to +2.5 % / +1.7 to +1.9 % in cycles. Inside G1's ±5 %, but a loss.
4. **The fix (proposed as D-17, entered as open in UARCH chapter 9):**
   - Fix the read's lag at 2 blocks always. The bits of the 2 blocks before are left out of the index even when they are already in the history.
   - The cost is about 0.15k LUTs (a 7:1 shift before the fold, 2 more bits a block in the FTQ).
   - Expected: about −1.2k to −3.1k mispredictions, **CoreMark +0.8 to +2.0 %**.
5. **To do before B6:** even with D-17, the RTL's TAGE is +0.9k / +1.2k above the model's per-branch TAGE (cycles +0.6 % / +0.8 %). The model used as G1's reference (ooo.h) should get the RTL's TAGE structure and the commit timing.

Besides that, with `-lag` the bench could resolve a branch after its commit, which made the update comparison fail falsely; I fixed it. After the fix I reran the whole B1 set, which all passed, and the bug injection is still 35/35.

**The Vivado result of OOC_FE was there**
- 6,602 LUTs, **WNS −2.168 ns** (23 levels): it does not reach 50 MHz.
- The worst path is the loop: the fetch buffer's window → slot 2's decode → decode's `cut` → `consume` → the buffer's head parcel.
- Putting `cut` into `consume` put a whole decode into the loop OOC 13.6 forbade. B1's RTL needs fixing.
<!-- /answer -->

## 91. 2026-10-29 19:41:01 JST

```text
Analyze the OOC_FE result (WNS -2.168 ns through decode's cut into the fetch buffer's consume) and fix the path, with tests and Vivado scripts.
```

<!-- answer -->
**Claude Code's answer**

I analyzed OOC_FE's timing violation and took decode out of the path that caused it. Commit 2fbe489 is pushed to dev. Whether it now fits 50 MHz is not yet confirmed by a Vivado rerun.

**Analysis (Plan/OOC chapter 26)**
- All ten worst paths were one loop: from the fetch buffer's head pointer (`hb`) back to the head parcel (`hoff`) and `hb` itself.
- The worst path, step by step:

  | Section | Time |
  |---|---|
  | LUTRAM read | 3.5 ns |
  | Window and length chain (to slot 2's bits) | 10.0 ns |
  | RVC expansion | 12.7 ns |
  | CORE_DEC's illegal | 16.9 ns |
  | `cut` | 17.6 ns |
  | `consume` → `npop` → `hoff` | 22.8 ns |

- The **7.6 ns from 10.0 to 17.6 ns are a full decode**. Plan/CORE 2.1 sent decode's `cut` to the fetch buffer, which put decode into the loop that OOC 13.6 forbade.
- Size: 6,602 LUTs, 1.08k more than the parts measured alone.
  - Most of it is the FTQ with four read ports, +0.6k; the budget allowed only 0.15k to 0.25k for widening it.
  - The remaining 0.3k or so is B1's glue.
  - The budget table (UARCH 4.4) is updated after the rerun.

**The fix**
- **New module OOO_RARE:** tells from the first parcel alone whether an instruction is of a "rare class" decoded in slot 0 only. A few gates, 2 or 3 levels.
  - 32-bit instructions by major opcode (LOAD-FP, STORE-FP, FMA, OP-FP, AMO, MISC-MEM, SYSTEM).
  - Compressed: c.fld / c.fsd / c.fldsp / c.fsdsp / c.ebreak.
- **OOO_FRONT:** the fetch buffer's group is cut with OOO_RARE on the buffer's own output, before the skid's select, so both decode and the skid's select leave the loop.
- **OOO_DEC:** illegal is no longer a cut class; it is reported in every slot (in slots 1 to 3 for illegal encodings outside the rare opcodes).
- The OOC 13.6 contract now reads: the count taken comes only from the buffer's own valid instructions, a predecode of a few gates and a registered stall; nothing of decode.
- Expected: decode's 7.6 ns and the skid's select leave, OOO_RARE's ~1 ns enters: about +4 ns of slack.

**Verification**
- **tb_dec:** the expected `cut` checked against a predecode written in the test from the opcode list; every legal instruction of a rare class caught by OOO_RARE; illegal in every slot. 3 million instructions (1.5 million illegal) and every RVC encoding: PASS.
- **Unit tests:** all 28 PASS.
- **B1:** 175 riscv-tests × 2 seeds and both CoreMark builds PASS; CoreMark's numbers unchanged.
- **Bug injection:**
  - Unit side: 10 mutations (OOO_RARE's opcodes, c.ebreak, RVC FP loads/stores, the RVC/32-bit select, the old behaviour of illegal in slot 0 only; M192 rewritten, M331 to M339 added), all detected. The unit campaign now has 303.
  - Front-end side: still 35/35.
- **Scripts:** OOO_RARE added to synth_ooo.tcl and yosys_size.sh. The .bat unchanged. The first OOC_FE reports committed too.

**Request:** please rerun in Vivado:
- `synth_ooo.bat OOC_FE` (to check the fix)
- `synth_ooo.bat OOC_DEC` (illegal now in every slot and cut taken from OOO_RARE, so its size may move a little)
<!-- /answer -->

## 92. 2026-10-29 21:39:05 JST

```text
I ran synth_ooo.bat OOC_FE and synth_ooo.bat OOC_DEC. Please check output/*/summary.txt.
```

<!-- answer -->
**Claude Code's answer**

OOC_FE now fits 50 MHz, but only by +0.030 ns. The loop from last time has left the worst paths; D1's forward path (read the buffer, decode slot 3) is the limit now. The results are recorded and pushed (57ba5e4).

**Results**

| Run | LUT | Slack | Levels |
|---|---|---|---|
| OOC_FE (before) | 6,602 | −2.168 ns | 23 |
| **OOC_FE (now)** | **6,162** | **+0.030 ns** | 18 |
| OOC_DEC | 1,823 → **1,807** | +7.813 → **+7.900 ns** | 9 |

- **Size:** 440 LUTs fewer, nearly all in the fetch buffer with decode (3,240 → 2,849).
- **Against the budget:** the budget counted the parts one by one (OOC_FRONT 2,588, FBUF 940, FTQ 148, DEC 1,808, the FTQ widened 0.15k to 0.25k). OOC_FE is +0.4k to 0.5k above them: the FTQ's four reads and the glue. UARCH 4.4 now uses the measured 6,162 instead, and the gap is **4.0k / 5.4k / 6.6k** (was 3.5k / 4.9k / 6.2k).

**The new worst path**
All ten worst paths are one forward path, not a loop, into `g_d[3]`:

| ns | Section |
|---|---|
| 1.0 → 4.0 | `hb` (fan-out 150) → LUTRAM read |
| → 10.9 | window and length chain to slot 3's bits (through the skid's select) |
| → 20.4 | the whole decode of slot 3 (9 levels, 9.5 ns) |

- This is D1 as planned (read and decode in one cycle), 80 % of it routing.
- In 13.6 even 0.539 ns was judged too thin and fixed. Inside the whole core place and route gets worse, so 0.030 ns is not enough.
- The loop's own slack is not in the reports (all ten end at `g_d[3]`).

**What can be done (Plan/OOC 26.7)**
- **A. One raw stage before decode (recommended)**
  - The window goes into a raw register first and is decoded the next cycle. Both the read side and the decode side are expected at about 8 ns of slack.
  - The cost is a cycle more from a redirect: in the model CoreMark/MHz 6.191 → 6.172, 6.675 → 6.660 (−0.3 % / −0.2 %); also about 170 FFs and a few tens of LUTs.
  - To keep the fetch buffer's `consume` free of D2's `g_take` (the 13.6 contract), the current skid stays as a second raw entry.
- **B. Trim D1 as it is:** duplicate `hb`, precompute the instruction starts. Expected 1 to 2 ns, not sure.
- **Not possible:** decoding only slots 2–3 a cycle later, since OOO_FUSE may take all 4 slots in the cycle after the group arrives.

If A is taken, I fix OOO_FRONT, B1 and the front end's bug injection, and add a report of the loop's own worst path to synth_ooo.tcl.
<!-- /answer -->

## 93. 2026-10-29 21:58:09 JST

```text
Implement plan A of Plan/OOC 26.7 (a raw stage before decode), with B1, the bug injection and the Vivado script.
```

<!-- answer -->
**Claude Code's answer**

I put plan A (a raw stage before decode, D1a / D1b) in, checked it with B1 and the bug injection, and pushed it (d8de863). It is not yet measured in Vivado. B1 also found another problem: the FTQ's 8 blocks are too shallow and cap what the front end can deliver.

**RTL (OOO_FRONT)**
- **D1a:** the fetch buffer's group goes raw into a register R; when R is not freed that cycle, into the skid S.
- **D1b:** R is decoded into the group register. The FTQ's two line reads also come from R, now a register.
- Whether R is freed waits for D2's `g_take`, but it only enables R and S. `consume` is as before, from S's occupancy (a register) only. The 13.6 contract holds.
- S holds a group only while R does, so groups of 4 follow without a bubble.
- Lint (-Wall): only PINCONNECTEMPTY, as before.

**Verification**
- **B1:** 175 riscv-tests × 2 seeds and both CoreMark builds both ways: all PASS.
- **Bug injection:** 40 of 40 detected.
  - 5 added for R and S, 1 for R alone not flushed, 7 rewritten for the new lines.
  - The first run left "R empty not counted as free", which only adds a bubble and changes no result. The bench now checks that S holds a group only while R does, which catches it.
- **Vivado script:** OOC_FE's summary.txt now gives the worst path into each stage of D1 (the loop, D1a, D1b), with the full paths in timing_d1.rpt, so the loop's slack shows even when it is not among the ten worst.

**What B1 found: the FTQ is too shallow**
With `-full` the delivered rate fell from 1.504 / 1.560 to **1.442 / 1.488 instructions a cycle (−4 %)**, against the model's −0.3 %. The cause is the FTQ.

| D2 to commit | before, FTQ 8 | now, FTQ 8 | now, FTQ 16 |
|---|---|---|---|
| 2 cycles | 1.834 | 1.814 | 1.826 |
| 7 cycles | 1.668 | 1.572 | 1.824 |
| 10 cycles | 1.455 | 1.386 | 1.825 |
| 4 to 10 at random | 1.504 | 1.442 | **1.824** |

(g14 -O2; sf + -flto shows the same.)

- A block stays in the FTQ from its push to the pop after its last commit. With 8 blocks, with or without the stage, the rate falls the longer commit takes (9 % at 7 cycles, 21 % at 10).
- In the real core the FTQ must cover the ROB (24 µops, about 7 blocks), the fetch buffer (4 blocks) and D1 / D2: 14 to 16 blocks.
- The model has no FTQ, so its CoreMark numbers assume one deep enough.
- With 16 blocks it delivers 1.82 to 1.83 instructions a cycle whatever the delay, and the raw stage then costs 0.0 to 0.5 %, as the model said.
- The cost of 16 blocks is estimated at about +0.1k to 0.2k LUTs: the LUTRAM is the same, the slot branches' outcome flip-flops go from 128 to 256, and every FTQ index gets a bit.
- I entered it as **D-18** in UARCH chapter 9, "Open". The script that measures it is SIM/CORE/ftqdepth.sh.

Recorded in Plan/OOC 26.8, Plan/CORE B1-1, UARCH D-18, the READMEs and PROMPT.md, in both languages.

**Vivado request:** please run `synth_ooo.bat OOC_FE`. I expect several ns of slack on both D1a and D1b, and about +0.2k in size. If you take D-18, running it after the FTQ is made 16 saves a second Vivado run.
<!-- /answer -->

## 94. 2026-10-29 22:22:55 JST

```text
I accept D-18. Make the FTQ 16 blocks (OOO_FRONT, OOO_FTQ, FERS, CTRL, ROB and their tests), then I will run synth_ooo.bat OOC_FE.
```

<!-- answer -->
**Claude Code's answer**

The FTQ is now 16 blocks (D-18), on top of D1a / D1b. All tests and both bug-injection campaigns pass, and it is pushed as 724f535. Next is your Vivado run of OOC_FE.

**RTL**
- OOO_FTQ and OOO_FRONT now default to 16 entries with a 4-bit index; OOO_FERS, OOO_FBUF, OOO_CTRL and OOO_ROB default to a 4-bit index too.
- Every block was already written for any power-of-two depth, so nothing else in the logic had to change.
- I rewrote the credit (the smaller of the fetch buffer's and the FTQ's free room) without a truncated intermediate, because `-Wall` lint warned once the FTQ's free count grew to 5 bits.

**Tests**
- Unit tests updated for 16 entries: tb_ftq, tb_fers, tb_fbuf, tb_ctrl, tb_rob and tb_fetch.
- B1 (`tb_front` / `build_front.sh`) now defaults to 16; `FTQW=3` still builds the 8-entry version.

| Check | Result |
|---|---|
| Unit tests (28) | All PASS |
| B1 | All PASS |
| Delivered rate (`-full`) | **1.824 / 1.826** instructions/cycle (1.442 / 1.488 with 8) |
| Unit bug injection (FTQ, FERS, FBUF, CTRL, ROB, fetch) | 84 of 84 detected |
| Front-end bug injection | 40 of 40 detected |

**A gap the change opened, now closed**
- With 16 blocks, the FTQ never fills at B1's commit delays (4–10 cycles). So two mutations went undetected at first: "credit: the FTQ not counted" and "FTQ: one free too many".
- B1 now also runs the riscv-tests with `-full` and commit 40 cycles after D2. There the FTQ fills for about 100–200 cycles per program; `tb_front -v` reports the count.
- The bug-injection campaign runs that case as well, and both mutations are now caught.

**Harnesses**
- OOC_FE now uses the 16-block FTQ (295 bits in, 753 out), and `-Wall` lint shows only the expected PINCONNECTEMPTY.
- OOC_ROB, OOC_FBUF, OOC_FTQ, OOC_CTRL and OOC_FERS stay at the 8 blocks their reports were measured with. I added an explicit `FTQW(3)` to OOC_ROB, since it had been relying on the default.

D-18 is marked decided in UARCH chapter 9. The FTQ depth is updated in UARCH, Plan/CORE and the READMEs, and the work is recorded in Plan/OOC 26.9, all in both languages. PROMPT.md is updated too.

**Please run `synth_ooo.bat OOC_FE`.** It measures D1a / D1b and the 16-block FTQ together. I expect several ns of slack on both D1a and D1b, and the size to grow by about 0.2k for the raw register plus 0.1k–0.2k for the deeper FTQ. I will update the UARCH 4.4 budget from the result.
<!-- /answer -->

## 95. 2026-10-29 23:20:37 JST

```text
I ran synth_ooo.bat OOC_FE. Please check output/OOC_FE/summary.txt.
```

<!-- answer -->
**Claude Code's answer**

OOC_FE fits 50 MHz (slack +0.622 ns). The D1a / D1b split worked as intended, and making the FTQ 16 barely grew the whole. But the worst path has moved to the fetch buffer's loop, and I think 0.622 ns is too thin. The result is recorded and pushed (d6ef8b4).

**Results**

| Path | Slack | Levels |
|---|---|---|
| The fetch buffer's loop (into `hb` / `hoff`) | **+0.622 ns** | 18 |
| D1a (into R and the skid) | +5.005 ns | 14 |
| D1b (R → decode → group register) | +5.752 ns | 15 |
| Next: the uBTB's training from the I$ answer | +0.715 ns | 16 |

- **Size:** 6,171 LUTs, only 9 more than before.
  - The FTQ at 16 entries went 745 → 950 LUTs (+205); the LUTRAM stays 302, the logic grew.
  - Decode, now reading from a register, no longer needs replicating: decode and around lost 163 LUTs, which nearly cancels the FTQ.
  - FFs +319: R's 164 bits and the branch-outcome flip-flops.
- **Budget:** a row is added to UARCH 4.4; the gap stays 4.0k / 5.4k / 6.6k.

**The new worst path (the fetch buffer's loop)**

| ns | Section |
|---|---|
| 1.0 → 5.0 | `hb` → LUTRAM read |
| → 12.0 | window and length chain, to slot 3's first parcel (all 16 bits) |
| → 15.1 | OOO_RARE and the group's run (4 levels) |
| → 20.0 | `consume` → `npop` → `hb` |

- In the fetch buffer alone (13.7, +3.5 ns), `consume` waited only for the slots' valid bits, which come early from the length chain.
- OOO_RARE needs slot 3's parcel itself, which does not come out until 12.0 ns, so it is about 3 ns worse than 26.3 expected. The FTQ of 16 has nothing to do with this path.
- The uBTB training (+0.715 ns) was already +0.574 ns in OOC_FRONT alone. It starts at the harness's register of the I$ answer, so its real timing depends on how the I$ gives its data in the core. Not touched now.

**Proposal (Plan/OOC 26.11)**
- In OOO_FBUF, OOO_RARE on each of the window's 8 parcels. It runs in parallel with the length chain, so each slot only takes its own bit with the same select as its length.
- Slot 3's rare bit then arrives at about 10 ns. The loop gains about 2 to 3 ns, back near the +3.5 ns of the buffer alone.
- Cost: about 20 to 40 LUTs, no storage.

Recorded in Plan/OOC 26.10 to 26.11, UARCH 4.4 and PROMPT.md, in both languages.
<!-- /answer -->

## 96. 2026-10-29 23:25:29 JST

```text
Implement Plan/OOC 26.11: OOO_RARE on the window's parcels in OOO_FBUF (out_rare), with tb_fbuf, B1, the bug injection and the scripts.
```

<!-- answer -->
**Claude Code's answer**

I put Plan/OOC 26.11 in, checked it with the tests and the bug injection, and pushed it (50df306). The rare classes are now told from the fetch buffer's window parcels. Not yet measured in Vivado.

**RTL**
- **OOO_FBUF:** OOO_RARE on each of the window's 8 parcels, and a new output `out_rare`.
  - Each slot takes its bit with the same select that takes its length bit. It runs in parallel with the length chain, so it does not wait for slot 3's parcel.
- **OOO_FRONT:** cuts the group at `out_rare`, and drops its four OOO_RARE on the slots' bits. The group is cut the same way as before.
- **OOC_FBUF harness:**
  - It now cuts its group at the rare classes as the core does, so the harness's loop is the core's.
  - `out_rare` goes to the output (173 bits).
  - The `free_n` connection left out since B1 is fixed.
  - Lint (-Wall): only the expected PINCONNECTEMPTY.

**Verification**
- **tb_fbuf:** every slot's `out_rare` checked against a predecode written in the test from the opcode list; c.ebreak put in the random program. 4 seeds PASS, about 270,000 to 370,000 rare slots each.
- **Unit tests:** all 28 PASS.
- **B1:** PASS, with exactly the same numbers (1.824 / 1.826 instructions a cycle with `-full`).
- **Bug injection:**
  - M340 to M342 added: a slot's bit from the next parcel, every window parcel told by the first, AMO missed. The unit campaign now has 306.
  - With the fetch buffer's mutations and OOO_RARE's in tb_dec: 18/18 detected.
  - Front-end side: 40/40.

Recorded in Plan/OOC 26.12, Plan/CORE B1-1, the READMEs and PROMPT.md, in both languages.

**Vivado request:** please run `synth_ooo.bat OOC_FE` and `synth_ooo.bat OOC_FBUF`. I expect the loop at about +2.5 to 3.5 ns, and about 20 to 40 LUTs more.
<!-- /answer -->

## 97. 2026-10-29 23:49:17 JST

```text
I ran synth_ooo.bat OOC_FE and synth_ooo.bat OOC_FBUF. Please check output/*/summary.txt.
```

<!-- answer -->
**Claude Code's answer**

OOC_FE meets 50 MHz with +0.868 ns of slack. The loop improved less than I expected: +0.39 ns, not the 2–3 ns I estimated. Three groups of paths now sit at about +0.9–1.0 ns, so a fix to the loop alone would not widen the margin. The results and a proposal are recorded and pushed (5d4b356).

**Results**

| Run | LUT | Slack | Levels |
|---|---|---|---|
| OOC_FBUF (before, no cut) | 940 | +3.541 ns | 14 |
| **OOC_FBUF (cut at `out_rare`, as in the core)** | **1,001** | **+3.078 ns** | 15 |
| OOC_FE (before) | 6,171 | +0.622 ns | 18 |
| **OOC_FE (`out_rare`)** | **6,231** | **+0.868 ns** | 18 |

| OOC_FE's paths | Before | Now |
|---|---|---|
| Fetch buffer loop | +0.622 ns | +1.016 ns |
| D1a / D1b | +5.0 / +5.8 ns | +5.3 / +5.5 ns |
| TAGE update (FTQ head read → TAGE block RAM write) | not in the worst 10 | **+0.868 ns** |
| uBTB training (fetch's `carry_v` → predecode → entry write) | +0.715 ns | +0.943 ns |

- **The loop:** the rare-class bit now arrives about 1.3 ns earlier. Inside the whole front end, though, the loop is 2 levels and about 1.8 ns of routing longer than in OOC_FBUF alone. 79 % of its delay is routing, and `hb` has a fan-out of 150. On its own, cutting at `out_rare` costs only 0.46 ns compared with no cut.
- **Size:** +60 LUTs, more than my estimate of 20–40.
- **Budget:** I added a row to UARCH 4.4. The overshoot is now 4.1k / 5.5k / 6.7k (it was 4.0k / 5.4k / 6.6k).
- **Three paths at the edge:** all three are about 80 % routing, so placement decides which one is worst. The whole core is about 3.5 times as large, so routing will get longer there.

**Proposal (Plan/OOC 26.14)**
- **A. Register the TAGE update.** The popped block's metadata and outcomes go into a register, and TAGE updates from it one cycle later.
  - Cost: about 280 FFs.
  - Effect on prediction: in the model, one more block of update delay (6 → 7) added +194 / +36 mispredicted branches. A cycle is only about half a block, so the cost should be about 0.1 % of CoreMark or less.
- **B. Register the uBTB training.** This was already named as a fallback in 14.6.
  - Cost: about 50 FFs.
  - Effect: a block fetched in the cycle right after a training may miss that new entry once.
- **C. Duplicate `hb` (fan-out 150).** I would leave this until G1, and do it only if the loop is the worst path there.

I recommend A and B now. Both cost only flip-flops and barely change prediction, and together they take two of the three paths off the edge. B1 can check both. On its own the loop has +3.1 ns, so only the whole core will show whether it needs C.

Everything is recorded in Plan/OOC 26.13–26.14, UARCH 4.4 and PROMPT.md, in both languages.
<!-- /answer -->

## 98. 2026-10-30 21:25:42 JST

```text
Implement Plan/OOC 26.14 A and B: register the TAGE update and the uBTB training, with the unit tests, B1, the bug injection and the scripts.
```

<!-- answer -->
**Claude Code's answer**

I put Plan/OOC 26.14 A and B in, checked them with the tests and the bug injection, and pushed them (a6c7639). Both the TAGE update and the uBTB training now go through a register and arrive a cycle later. Not yet measured in Vivado.

**RTL**
- **A (OOO_FRONT):** the popped block's update goes into a register of 277 FFs: valid, the 270 bits of metadata read from the FTQ's head, the slots that ran and their outcomes. TAGE is updated from it a cycle after the pop. OOO_FETCH and OOO_TAGE are unchanged.
- **B (OOO_FETCH):** F2's training of the uBTB goes into a register of 80 FFs and reaches the uBTB a cycle after the override. The writes stay one a cycle and in order, so "no two entries with the same tag and parcel" holds.
- Lint (-Wall): only the expected PINCONNECTEMPTY.

**Tests**
- **tb_fetch:** the uBTB mirror now trains a cycle late; every F0 address is checked against it. 4 seeds PASS.
- **B1:** checks every cycle, all 270 bits, that the update TAGE receives is the pop's of the cycle before.
- **Overall:** all 28 unit tests and B1's 5 runs PASS.

**Effect on prediction (B1, both CoreMark builds)**

| | Before | Now |
|---|---|---|
| Mispredicted (D2 at random) | 6,561 / 5,862 | 6,796 / 6,114 |
| Mispredicted (`-full`) | 6,511 / 5,868 | 6,619 / 5,907 |
| Instructions a cycle (`-full`) | 1.824 / 1.826 | 1.824 / 1.828 |

- About 0.1k to 0.25k more mispredictions, as the model predicted; at 10 cycles each, 0.1 to 0.2 % of CoreMark's cycles.

**Bug injection**
- **Unit:** M343 to M345 added (the uBTB never trained, trained at the next cycle's address, trained in the override's cycle with the last training's fields). With the fetch and uBTB mutations, 29/29 detected; the unit campaign now has 309.
- **Front end:** 3 added (TAGE never updated, the slots run taken from the outcomes, updated with the previous pop's metadata). 43/43 detected.

Recorded in Plan/OOC 26.15, the READMEs and PROMPT.md, in both languages.

**Vivado request:** please run `synth_ooo.bat OOC_FE` and the fetch side alone, `synth_ooo.bat OOC_FRONT`. I expect several ns of margin on both the TAGE update and the uBTB training, with the fetch buffer's loop (about +1 ns) as the worst path. Size: about 360 FFs and a few LUTs more.
<!-- /answer -->

## 99. 2026-10-30 22:32:50 JST

```text
I ran synth_ooo.bat OOC_FE and synth_ooo.bat OOC_FRONT. Please check output/*/summary.txt.
```

<!-- answer -->
**Claude Code's answer**

The TAGE update and the uBTB training are both off the list of worst paths. OOC_FE's margin is +1.095 ns. Only the fetch buffer's loop is still under 2 ns. The result is recorded and pushed (54f14a2).

**Results**

| Run | LUT | FF | Slack | Levels |
|---|---|---|---|---|
| OOC_FRONT (before) | 2,611 | 2,112 | +0.835 ns | 16 |
| **OOC_FRONT (training registered)** | **2,570** | 2,119 | **+2.235 ns** | 15 |
| OOC_FE (before) | 6,231 | 3,015 | +0.868 ns | 18 |
| **OOC_FE (both registered)** | **6,184** | 3,288 | **+1.095 ns** | 17 |

| OOC_FE's paths | Before | Now |
|---|---|---|
| Fetch buffer loop | +1.016 ns | **+1.095 ns** (all 7 of the worst) |
| D1a / D1b | +5.3 / +5.5 ns | +5.9 / +5.1 ns |
| TAGE update | +0.868 ns | not among the worst 10 |
| uBTB training | +0.943 ns | not among the worst 10 |
| Next: fetch's pc → the RAS's write enable | — | +2.683 ns |

- **TAGE update and uBTB training:** both gained margin as expected. In fetch alone (OOC_FRONT) the uBTB training also left the worst path, +0.835 to +2.235 ns.
- **Size:** OOC_FE lost 47 LUTs. The TAGE update logic no longer has to be squeezed into the cycle of the FTQ read, so it is built smaller. FFs +273.
- **Budget:** UARCH 4.4 recounted with 6,184; the gap is 4.0k / 5.4k / 6.6k (was 4.1k / 5.5k / 6.7k).
- **The loop:** the front end stops here until G1. The remaining lever is duplicating `hb` (26.14 C), but whether it is needed cannot be decided before seeing the routing in the whole core.

Recorded in Plan/OOC 26.16, UARCH 4.4 and PROMPT.md, in both languages.

With the front end at a break, the next step by the plan is B2 (the core with ALU µops only, in lock-step). D-17 (the TAGE history lag), still open, could also be decided first.
<!-- /answer -->

## 100. 2026-10-30 22:35:48 JST

```text
Go on with B2: the core with ALU µops only (port 0 / 1), no memory, fusion off, lock-step at every commit.
```

<!-- answer -->
**Claude Code's answer**

B2 is running: the core with ALU µops only (ports 0 and 1, fusion off, no memory) executes random programs in lock-step with Spike at every instruction. It is pushed as 0bffdf2.

**What I built**
- **OOO_CORE (new):** the B2 core with:
  - the front end and D2 (fusion off, renaming, the control's go);
  - the DS register, the ROB, the issue queue and its payload, the register file;
  - two ALU ports (RR, EX, WB, bypass from the write-back registers);
  - branch resolution, commit, and a commit trace for simulation.
- **Front end:** OOO_FRONT now has a pc array and a second read of the target array (one read per ALU port). B1's bench checks them too.
- **Bench:** tb_core, plus a generator for test programs. B2's programs have no memory, so they end at the symbol `pass` instead of the HTIF exit.

**Two issues that came up while connecting the blocks**
- **Combinational loop between renaming and the control.** Renaming's `ready` depended on its `in_valid`, which is the control's `r_go`, which waits for `ready`. The unit tests drove each block alone, so this never showed. I fixed renaming to count the µops offered instead (the same for µop 1's checkpoint id). tb_rename now offers µops the way the control does, and I added mutation M346 for it.
- **D2 has to rotate the group (B2-1, not in the plan).** The group register leaves the remaining instructions in their slots after a partial take, but OOO_FUSE expects the group to start at slot 0. I rotated it to the oldest valid slot just before OOO_FUSE. I estimate this costs about 0.3k–0.5k LUTs, which is not in the budget. B7 will measure it.

**Results**

| Check | Result |
|---|---|
| 20 random ALU programs + 20 with branches, loops, calls and jumps; 2 seeds, plus a run with no I$ misses | **All pass in lock-step** |
| ALU programs | IPC 1.58–1.63 |
| Branch programs | 6k–16k instructions, 136–552 mispredictions each, IPC 0.70–0.98 |
| Core glue bug injection | **35 of 35 detected** |
| Unit tests (28), B1, front-end bug injection (43/43), renaming mutations (11/11) | All pass |

- The first bug-injection run left 12 of 40.
  - **7 are caught now:** by a new bench check of each resolved branch and jalr against its instruction (call/return, the last parcel, taken; lock-step cannot see these, since they only steer the predictors), and by programs that now include c.jalr, jalr with an offset, a call through the other link register, and bursts of branches that use up the checkpoints.
  - **5 I left out as equivalent at today's design**, with the reasons recorded in `mutate_core.py`. For example, a killed µop acts at most 2 cycles after a restore, while the restarted fetch reaches renaming no sooner than 6 cycles after it.

Everything is recorded in Plan/CORE 5.4, the READMEs, UARCH and PROMPT.md, in both languages.

One thing for Vivado: the OOC_FE harness now includes the new pc-array ports. If you want to measure them, rerun `synth_ooo.bat OOC_FE`; it is not urgent.
<!-- /answer -->

## 101. 2026-10-31 00:05:56 JST

```text
I ran the OOC_FE by Vivado.
Go on with B3: loads and stores, the LSU with a D$ model first, then OOO_DCAD and the real D$, in lock-step.
```

<!-- answer -->
**Claude Code's answer**

B3 is done: loads and stores run in lock-step with Spike, first against a D$ model and then on OOO_DCAD with the real D$. Everything is pushed as 4e05b40. Your OOC_FE rerun is recorded too (pushed as 01bbaff): +70 LUTs for the pc array and the second target-array read, +1.703 ns, and no path under +1.7 ns.

**RTL**
- **OOO_CORE:** I added port 2 (the load/store port) and OOO_LSU. Port 2 has the same RR and EX stages as the ALU ports, because the LSU's address stage is the core's EX. The bypass now takes from three write-back registers: the two ALU ports and the LSU.
- **OOO_LSU:** it now also outputs its M result, so the register file is written at the edge the load enters WB (decision 4.2). Writing from the WB register a cycle later would let a dependent read the old value.
- **OOO_CPU (new):** OOO_CORE plus OOO_DCAD and mmRISC-2's D$, on an AXI4 memory bus and an AXI4-Lite peripheral bus. OOO_CORE keeps an abstract D$ port, the same way it keeps the I$ port.
- **DCACHE:** for simulation only (`DCACHE_SIM_UC`), it can leave one line uncached. The bench uses this for tohost, so HTIF sees writes in memory (rule 2 of 5.1).

**Tests**
- **Random load/store programs (20):** every access size into a 24 KB buffer. They cover store→load forwarding, stores that only partly cover a load, values passed through memory, bursts that fill the store queue, and conflicts that make the D$ evict and write lines back.
- **riscv-tests (95):** all of rv64ui except `ma_data` and `fence_i` (the load/store and forwarding tests included), plus rv64uc and the Zb*/Zicond tests. They need CSRs normally, so I built them on a minimal environment without CSRs. Plus a console test that prints through tohost.

| Run | Result |
|---|---|
| OOO_CORE + D$ model: 60 random programs and 96 tests, several seeds and hit rates (0–100 %) | **All pass** |
| OOO_CPU + real D$: the same 60 + 96 | **All pass** (about 230 line fills and 17 write-backs per program) |
| Replay after a load miss (D-12) | 30–106 replays per program, all correct |
| Core glue bug injection | **54 of 54 detected**: 20 new port-2 mutations; the one survivor was redundant logic, which I removed |
| Unit tests | All 28 pass; unit mutations now 312 |

**One redundant piece removed:** I had made a late load's result wake the issue queue again. The bug injection showed this does nothing, because the queue already wakes a load's dependents 2 cycles after issue, and anything that ran on that guess is replayed after commit.

**A performance problem found (results stay correct)**
- The LSU only writes a committed store to the D$ in a cycle when no load is in its address stage.
- The console test's polling loop issues a load nearly every cycle. With the real D$, printing 25 characters took 301,300 cycles, against 1,509 with the D$ model.
- The same thing holds back stores behind any load-heavy loop until the store queue fills.
- **Proposed fix:** let a store drain when the load in the address stage is to a different 8-byte word; once a committed store has waited a few cycles, drain it anyway and send that load to wait in the load queue for a retry.

Everything is recorded in Plan/CORE 5.5, the READMEs, UARCH and PROMPT.md, in both languages.
<!-- /answer -->

## 102. 2026-10-31 01:14:51 JST

```text
Fix the store drain in OOO_LSU as proposed in Plan/CORE 5.5 (drain when the load in E is to another word; after some cycles drain anyway and send the load to wait), with tests and the bug injection.
```

<!-- answer -->
**Claude Code's answer**

OOO_LSU's store drain is fixed. Once loads in E have held a committed store off for 8 cycles, the store takes the D$ port. Pushed as dc18aab.

**Why I built only the second half of the proposal**
- The D$ takes one request per cycle. OOO_DCAD sends the load in E first and never takes a store while a load is in E or waiting.
- Draining past a load to a different word would need two requests in the same cycle, which can't happen with the real D$. So I didn't add it.

**What I changed (OOO_LSU, `DRAIN_WAIT` = 8)**
- A counter tracks how many cycles a load in E has held the oldest committed store off.
- When it reaches 8, the store gets the D$ port. The load in E sends no request and waits in the load queue, the same way a load waits when an older store has no address yet. It is retried after the store has left.
- **First version, too costly:** it counted every cycle the store waited, including cycles where the D$ was simply busy. Each forced drain costs a replay of the load's dependents (`ld_cancel`), so the 20 load/store programs got 0.3–4 % slower. Counting only the cycles a load actually blocks the store removes that cost:

| OOO_CPU cycles | Before | Wait 4 | **Wait 8** | Wait 16 |
|---|---|---|---|---|
| Console (25 characters) | 301,300 | 2,005 | **2,240** | 2,611 |
| `ld_st` / `st_ld` | 4,594 / 1,788 | unchanged | **unchanged** | unchanged |
| The 20 load/store programs | 159,485 | 159,986 | **159,366** | 159,490 |

**Tests**
- **tb_lsu and tb_dcad** now include bursts of loads, and tb_lsu also includes polling windows (only loads to the last store's word, with no store after it). tb_lsu checks:
  - a load request and a store never go to the D$ in the same cycle;
  - loads never hold a committed store off longer than 8 cycles;
  - a load never gives up the port to a store that hasn't waited that long.
  
  Every load value is still checked. Each passes on 4 seeds.
- **Bug injection:** I updated the old drain mutation (M46) and added M349–M355; all 8 are detected. Unit mutations now total 319.
  - One of them only shows up in the polling windows. If a retried load gives up the port in the same cycle its store drains, and no store follows, nothing retries it again. With that mutation, the console test hangs on OOO_CPU.
- **Everything else still passes:** 28 unit tests, all 47 LSU/D$-adapter mutations, B2/B3 on both tops (7 runs), and the core glue mutations (54/54).

Recorded in Plan/CORE 5.6, the READMEs and PROMPT.md, in both languages.

Since OOO_LSU changed, its size and timing may have moved a little. A Vivado run of `OOC_LSU` and `OOC_LSUDC` would measure that.
<!-- /answer -->

## 103. 2026-10-31 13:00:46 JST

```text
Go on with B4
```

<!-- answer -->
**Claude Code's answer**

B4 is done and pushed to dev as 8a57aef. On both tops (OOO_CORE and OOO_CPU), every test passes in lock-step, with each instruction checked against Spike. The changes to OOO_CORE, OOO_CSRU and CORE_CSR have not been through Vivado yet.

**Results (all 12 runs of run_core.sh pass)**

| Run | Result |
|---|---|
| riscv-arch-test, 185 tests (I, M, Zca, Zba, Zbb, Zbc, Zbs, Zicond, Zicsr, Zifencei, Zicntr, Sm, Exceptions) plus 1 directed test | all pass on both tops (OOO_CORE on 2 seeds) |
| riscv-tests -p-, 127 programs | all pass on both tops |
| B2 and B3 regression | all pass |

Three of the 130 -p- programs are left out because Phase 1 cannot run them: breakpoint (the triggers' firing is not wired), csr (it uses an FP instruction) and si-dirty (it needs paging). ma_fetch failed before; it now passes thanks to the reference-side misa adjustment below.

**Six bugs found and fixed**
1. **A load to x0:** its result kept tag 0 and went onto the write-back bypass, so instructions reading x0 received the loaded value. This made 19 of the 51 arch-test I tests fail.
2. **A multiply to x0:** OOO_PMUL's result took port 0's write slot, and the ALU result of the same cycle was lost. It was also forwarded with tag 0, and so was a divide's. It showed only in M-mul / M-mulw on OOO_CPU.
3. **mcountinhibit:** it was written in EX, so the writing instruction itself was counted under the new IR setting. The write now waits for the commit, so the instruction counts under the old setting, as in Spike and Sail.
4. **mconfigptr:** required by privileged spec 1.12, but missing from CORE_CSR (inherited from mmRISC-2). Added as read-only 0.
5. **FP loads and stores** were not illegal (only FP arithmetic was).
6. **fcsr and the other FP CSRs with FS off** were not illegal. mmRISC-2 checked this in CPU_CORE, so the check moved to OOO_CSRU.

Bugs 5 and 6 were found by `b4/dir/illegal.S`, a directed test I wrote to reach mutations that had survived.

**How arch-test runs here**
- The recommended Sail, UDB and binutils 2.44 are not on this machine. Each test is built like the framework's signature ELF, and lock-step does the checking instead of expected values. The signature is stores, so the check is the same.
- The DUT configuration (`b4/act`) is written by hand. The Sm and Exceptions tests are not in the checkout, so they are generated with the framework's testgen.
- With binutils 2.43 the alignment padding at the tests' entry came out as zeros; `-mno-relax` avoids it.

**Adjustments on the reference side (LOCKSTEP)**
For some CSR WARL fields, CORE_CSR and Spike make different choices that are both legal. There, LOCKSTEP now puts Spike where CORE_CSR is:
- misa is treated as read-only (Spike lets it be written);
- mcountinhibit, which Spike lacks, is kept by LOCKSTEP, and while IR is set the minstret increment is cancelled;
- medeleg's bit 18 is not kept;
- a reserved mode written to mtvec / stvec becomes direct;
- reads of the HPM events take the DUT's value.

The stand-in test (Spike against Spike) turns these adjustments off.

**Bug injection**
- `mutate_core.py` detects 84 of 84. The first campaign left 6 undetected; the directed test and the gen_b2 extensions (multiplies after divides, loads and multiplies into x0) caught 5 of them.
- The last one (cutting an illegal RVC instruction's tval to 16 bits) was equivalent, because FBUF already passes the upper half as 0. The redundant mask is gone from the RTL.
- 3 unit mutations added (M356–M358), 322 in all.
- The 28 unit tests, B1 and the LOCKSTEP self-test pass, and the `-Wall` lint shows no new warning.

The author's Vivado results for OOC_LSU / OOC_LSUDC are also recorded in Plan/CORE 5.6 and included in the same commit. The store-drain fix costs 5 LUTs in the LSU, and OOC_LSU's WNS went from 6.875 to 6.548 ns.

Everything is recorded in Plan/CORE 5.7, the READMEs, UARCH and PROMPT.md, in both languages.
<!-- /answer -->

## 104. 2026-10-31 20:18:30 JST

```text
Please suggest the next steps.
```

<!-- answer -->
**Claude Code's answer**

G1 measures four things: correctness, performance (CoreMark within ±5 % of the model), size, and 50 MHz. Judging the remaining B5–B7 against those, I propose this order.

**1. Run CoreMark on the core as it is (part of B6 brought forward, fusion off) [recommended]**
- **Why:** arch-test is a set of short tests. Running a real program of millions of instructions in lock-step catches bugs that only long runs show (the ROB wrapping, the FTQ or free list running dry, races with D$ evictions).
- **What:** run the three builds of Plan/trace on OOO_CORE (D$ model) and OOO_CPU (real D$), take the cycles without fusion, and compare with the model run without fusion. Before fusion goes in, this shows where the front end, the IQ and the LSU differ from the model.
- **Size:** small, since the bench is used as it is.

**2. B5a: fusion, kind by kind**
- **Why:** the model's targets (6.243 and so on) include fusion, so it is needed before B6's ±5 % judgement.
- **What:** add one kind of fusion at a time, rerun the whole B4 set (arch-test, -p-) in lock-step each time, and add bug injection.
- **Interrupts:** the timer interrupt planned for B5 is not needed by CoreMark, so I propose moving it later (B5b).

**3. A real I$ for B6**
OOO_CPU's I$ is still the bench's model. G1 is judged with the real caches, so mmRISC-2's I$ and FENCE.I's invalidate path need to be connected.

**4. Vivado (on the author's machine, in parallel)**
- **OOC_CSRU:** the block with the least slack (+0.569 ns); the FS check and the mcountinhibit delay were just added, so I'd measure it first.
- **B7 brought forward (OOC_CORE, the whole core):** the size is already over budget (4.1k / 5.5k / 6.7k). The sooner the whole core's LUTs and timing are known, the more choices remain. I'll prepare the wrapper and the tcl.

**A separate decision: the A extension (AMO / LR / SC)**
misa has A set, but it was outside B4: arch-test's Zaamo and Zalrsc have not been run, and how far AMOs work in OOO_LSU has not been checked. Since the instruction set is kept, a step to verify it should go in somewhere before B5 or B6.

This prompt (104) and the English of the previous answer are in PROMPT.md, not committed yet.
<!-- /answer -->

## 105. 2026-10-31 20:23:17 JST

```text
Start with CoreMark
```

<!-- answer -->
**Claude Code's answer**

The three CoreMark builds (g14 -O2, g14 sf + -flto, g13 -O2 Zb) now run to the end in lock-step on both tops, pushed to dev as fa2e3d6. They also pass with I$ / D$ misses at random on 2 seeds. Performance, though, is about 26 % behind the model without fusion; the main cause and the fix are in sight.

**Found and fixed**
- **An RTL bug:** port 0's WB register used, for a result of the multiplier or divider (MDU), the branch mask of "whatever other µop was in EX then". A kill of that µop alone dropped the multiply's bypass for a cycle, and a dependent instruction read the old value. Found at the 56,598th instruction of g14-sflto; B2–B4 never made the case. OOO_CORE is fixed, and the mutation campaign now ends with a CoreMark stage (85 of 85 detected).
- **On the bench (2):**
  - The PRF has no reset, so it is set to 0 after reset, as Spike's registers. CoreMark's start-up saves registers it has not written yet.
  - The D$ model kept, instead of dropping, the fill of a miss killed in the very cycle it was in M. The order is fixed.

**Performance (whole-run cycles, as the model counts them)**

| | g14 -O2 | g14 sf+flto | g13 -O2 |
|---|---|---|---|
| Model (fusion off) | 1,689,007 (5.92) | 1,551,318 (6.45) | 1,718,813 (5.82) |
| OOO_CORE (the model's ideal caches) | 2,284,618 (4.38) | 2,100,584 (4.76) | 2,290,569 (4.37) |
| OOO_CPU (the real D$) | 2,307,398 (4.33) | 2,149,465 (4.65) | 2,304,948 (4.34) |

The numbers in parentheses are CoreMark/MHz.

**Where the difference goes (g14 -O2, on a build with counters)**
- **The biggest cause is replayed loads:** 25,861 loads issued before an older store's address was known could not complete in M. That led to 20,618 replays after commit (a flush of the whole pipeline and a refetch).
  - The RTL's store is one µop issued together with its data, so its address is known late and the loads behind it go first.
  - The model assumes "a load waits until the older stores' addresses are known" and has no such cost.
  - With a new `st_data_issue` option in the model ("a store issues with its data, loads wait for it"), the loss is only 0.7 % without fusion and 1.9 % with fusion.
  - **Proposal:** add to the IQ the condition "no load issues while an older store is still in the IQ". It depends on registered state only, so like the non-speculative condition it can sit outside the wakeup-select loop.
- **Branch prediction is also worse:** conditional branches mispredicted on the true path are 1.7 times the model's. jalr (returns and indirect jumps) is 1,593 in sflto against the model's 8, an order of magnitude off. I suspect the RAS after a replay or a flush, or the repair of the branch history after a replay.
- **The pipeline depth is not the cause:** one or two more decode stages in the model cost only 0.3–0.5 %.

Recorded in Plan/CORE 5.8, MODEL, the READMEs and UARCH in both languages. This prompt (105) and the English of the previous answer are in PROMPT.md, included in this commit.
<!-- /answer -->

## 106. 2026-10-31 21:42:24 JST

```text
Yes, implement it
```

<!-- answer -->
**Claude Code's answer**

The IQ no longer issues a load while an older store is still in the queue. Pushed to dev as 1ce7f1b. CoreMark is 16–18 % faster, and the gap to the model went from 26 % to 10–13 %. OOO_IQ has not been through Vivado yet.

**Changes**
- **OOO_IQ:** a `disp_st` port and a store bit per entry. A load is ready only when "no older valid store is in the queue". The condition depends on registered state only and sits beside the non-speculative condition, so it is not in the wakeup-select loop.
- **Timing:** a store's address is known in E. A load issued after it reaches M a cycle later at the earliest, when the LSU already has the address.
- **OOO_CORE:** only connects DS's "is it a store" to the IQ.

**CoreMark (cycles; CoreMark/MHz in parentheses)**

| | g14 -O2 | g14 sf+flto | g13 -O2 |
|---|---|---|---|
| Model (fusion off, stores issued with their data) | 1,701,808 (5.88) | 1,562,105 (6.40) | 1,730,925 (5.78) |
| Before (OOO_CORE, ideal caches) | 2,284,618 (4.38) | 2,100,584 (4.76) | 2,290,569 (4.37) |
| **Now (OOO_CORE, ideal caches)** | **1,913,926 (5.23)** | **1,718,063 (5.82)** | **1,956,056 (5.11)** |
| Now (OOO_CPU, real D$) | 1,933,121 (5.17) | 1,764,874 (5.67) | 1,967,483 (5.08) |

- Replays went from 20,618 to 96, and loads held by an unknown store address from 25,861 to 0.
- Mispredicted jalr went from 218 to 62 (sf+flto: 1,593 to 76). The RAS disturbance I suspected last time was caused by the replays' flushes.

**Candidates for the remaining 10–13 %**
- Conditional branches mispredicted on the true path are still about 1.75 times the model's (g14 -O2: 7,706 against 4,393).
- Dispatch stops for a full ROB in 166k cycles. The model has the same 24 entries but its ROB is hardly ever full.

**Tests**
- tb_iq now has stores and checks that "a load issues only when no older store is in the queue".
- 3 unit mutations added (M359–M361), and M230, whose line changed, is fixed. The IQ mutations: 23 of 23 detected; 325 in all.
- A mutation that cuts `disp_st` into the IQ leaves values correct and only adds cycles, so lock-step cannot see it. tb_core got a replay limit, `-replays-max`, used in the mutation campaign's CoreMark stage. The core's mutations: 86 of 86 detected.
- run_core.sh (12 runs), run_coremark.sh (4 setups), the 28 unit tests and the stand-in test all pass, and the lint shows no new warning.

OOO_IQ only gains a flip-flop and a 10-bit AND-OR per entry, but `synth_ooo.bat OOO_IQ` would measure its size and timing.

Recorded in Plan/CORE 5.9 (5.8's proposal marked done in 5.9), the READMEs and UARCH in both languages. This prompt (106) and the English of the previous answer are in PROMPT.md, included in this commit.
<!-- /answer -->

## 107. 2026-10-31 22:35:51 JST

```text
Branch mispredicts
```

<!-- answer -->
**Claude Code's answer**

The core's poor branch prediction is the "TAGE history lag" found in Plan/CORE 5.3: every fetch stall changes the lag, and the same branch reads a different row. No other cause appears. The result is recorded in Plan/CORE 5.10 and pushed as a545127. The fix, D-17, is still open and not implemented.

**What I measured**
On a build with counters I counted, branch by branch, the mispredictions that commit (true path), next to the model running OOO_TAGE's own algorithm (g14 -O2).

| Branch | RTL | Model (lag always 2) | Model (lag changing with fetch stalls) |
|---|---|---|---|
| 0x80000f18 `bnez` (core_bench_list's one-block loop) | **1,280** | almost 0 | 1,687 |
| 0x80000f8c `bnez` (core_bench_list) | **796** | almost 0 | 718 |
| 0x80000de8 `bge` (mergesort) | 564 | 327 | 544 |
| 0x80000e2e `blez` (mergesort) | 977 | 952 | 1,037 |
| 0x80001492 / 0x80001508 `beq` (matrix) | 364 / 361 | 361 / 361 | 401 / 388 |
| Total | 7,706 | 5,279 | 9,643 |

- **Branches that are hard by nature** (e2e, the matrix beqs) miss about as often in the RTL as in the model.
- **The excess sits in particular branches**, those a changing lag breaks (f18, f8c, part of de8): the same symptom as B1 in 5.3.
- **Why it is not another cause:**
  - jalr mispredictions are down to 62.
  - A misprediction costs about the same as in the model: 88,499 cycles with the front end empty for 8,439 restores is 10.5 cycles each; the model's is 10.2.

**The fix would be D-17 (Open in UARCH's decision table)**
- **What:** TAGE always reads with the history "lagging 2 blocks".
- **Cost:** about 0.15k LUTs: a 7:1 shift of the history before the fold, and 2 more bits in each FTQ entry.
- **Expected effect:**
  - Mispredictions go from 7,706 to about 5,279, about 2.4k fewer.
  - At 10.2 cycles each, about 25k cycles fewer: about +1.3 % CoreMark (g14 -O2).
  - The difference left, 5,279 against 4,393, comes from OOO_TAGE keeping its rows per block (5.3, point 5).

**Where it stands among the rest**
Of the remaining 10–13 % to the model, branch prediction is about 1.3 %, the smaller part. The larger part is dispatch stopping for a full ROB: 166,098 of 1,913,926 cycles. Whether or not D-17 goes in, that is worth looking at next.

This prompt (107) and the English of the previous answer are in PROMPT.md, included in this commit.
<!-- /answer -->

## 108. 2026-10-31 22:46:32 JST

```text
Yes, accept D-17
```

<!-- answer -->
**Claude Code's answer**

D-17 is in: TAGE always reads with a history "lagging 2 blocks", so the same branch reads the same row even when fetch stalls. Pushed to dev as 65cef7f. CoreMark is 0.6–1.7 % faster, and the gap to the model is 9–12 %. The new shift sits on the path from F0 to the tables' addresses, so its timing, not measured yet, can be checked with `synth_ooo.bat OOC_FE`.

**Implementation**
- **OOO_TAGE:**
  - Keeps c1 / c2, the bit counts of the last 2 blocks pushed.
  - When F0 reads, the history is shifted by the bits of those of the 2 blocks before that are already in it: 0 if both are still in flight, c1 if one is, c1+c2 if neither.
  - The history register is 76 bits: 70 plus the 6 a shift uses.
  - The metadata gets the "bit count of the block before" (cprev, 2 bits): the metadata is 272 bits, the FTQ's entries 314. A restore puts it back as c2.
- **OOO_FETCH:** gives TAGE the number of live requests in flight (`f0_live`); requests dropped by an override or a redirect do not count.
- **OOO_FRONT / FERS:** the history field a restore reads is 72 bits, with cprev.

**Results**

| | g14 -O2 | g14 sf+flto | g13 -O2 |
|---|---|---|---|
| B1 mispredictions (full speed) | 6,619 → **5,614** | 5,907 → **4,765** | |
| The core's restores | 8,439 → **5,453** | 6,080 → **5,426** | 6,883 → **6,064** |
| OOO_CORE (ideal caches) | 1,913,926 → **1,882,020 (5.31)** | 1,718,063 → **1,706,123 (5.86)** | 1,956,056 → **1,945,090 (5.14)** |
| OOO_CPU (real D$) | 1,933,121 → **1,907,780 (5.24)** | 1,764,874 → **1,755,555 (5.70)** | 1,967,483 → **1,958,830 (5.11)** |
| Model (fusion off) | 1,701,808 (5.88) | 1,562,105 (6.40) | 1,730,925 (5.78) |

B1's mispredictions are now about the model's (OOO_TAGE's algorithm, constant lag): 5,279 / 4,526. The numbers in parentheses in the cycle rows are CoreMark/MHz.

**Tests**
- The unit tests' mirror (tage_ref.h) has the lag and c1 / c2 / cprev.
  - tb_tage gives `f0_live`.
  - tb_fetch mirrors FETCH's live requests and compares all of each block's metadata.
  - tb_front compares the 72-bit history field.
- **Mutations:**
  - 5 for D-17 added on the unit side (M362–M366).
  - M105 and M112 had lost their TAGE lines and are fixed. M297 had been lost since the FS check went into CSRU last time; found and fixed now.
  - Unit 330 of 330, front 44 of 44 (one added: cprev lost at a restore), core 86 of 86 detected.
- run_core.sh (12 runs), run_coremark.sh, B1, the 28 unit tests and the stand-in test all pass. The OOC wrappers (OOC_FRONT, OOC_FE) follow the new widths, and the lint shows no new warning.

**The difference left**
9–12 % to the model, most of it dispatch stopping for a full ROB (about 166k cycles in g14 -O2 with ideal caches).

UARCH's D-17 is marked "decided 2026-10-31"; recorded in Plan/CORE 5.11 and the READMEs in both languages. This prompt (108) and the English of the previous answer are in PROMPT.md, included in this commit.
<!-- /answer -->

## 109. 2026-11-01 00:30:32 JST

```text
Yes, ROB-full stalls
```

<!-- answer -->
**Claude Code's answer**

A correction first. The "ROB full, dispatch stopped for 166k cycles" I reported before was my counter's mistake. `rob_avail`, `iq_ready`, `lq_avail` and `sq_avail` are 2-bit free counts (0–2), and I read only their bit 0. Counted again correctly, the ROB has no free entry in only 304 cycles, and its average occupancy is 13.6 of 24. Correction notes are in Plan/CORE 5.9–5.11, and what I found is recorded as 5.12, pushed as 0f5ef0a. No RTL changed.

**The correct breakdown (g14 -O2, ideal caches)**
- Dispatch stops in 169k cycles, nearly all for the IQ (no free entry 24k; a pair needing 2 with 1 free 78k) and the LQ (36k / 25k).
- The model stops about as much (IQ 93k, LQ/SQ 61k). So the back end is congested about as in the model.
- Dispatching slot 0 alone when one entry is free was tried in a copy: no effect (±0.1 %), not kept.

**Where the difference is (cycles between commits summed by pc, RTL against the model by function)**
- 180k cycles in all. The largest is matrix_mul_matrix_bitextract +60k, then core_bench_list +27k, core_state_transition +25k, core_bench_state +17k, mergesort +14k.
- 16k of it is start-up and printf, which the model's trace does not hold at all.
- bitextract's inner loop takes 10 cycles an iteration in the RTL, 7.6 in the model.
  - 6 of its 13 instructions (2 each of mulw, sh1add.uw, sraiw) can go to port 0 only.
  - The multiply's result uses port 0's write port, so the IQ does not give port 0 a latency-1 µop in the cycle after a multiply.
  - EX0 is therefore idle 4 cycles in 10, the next iteration's address computation waits, and the IQ fills.

**RTL differences the model did not have (options added to the model)**

| | g14 -O2 | sf+flto | g13 |
|---|---|---|---|
| The multiply's write slot on port 0 (the RTL now) | +1.7 % | +2.6 % | +2.2 % |
| The same slot moved to port 1 | +0.7 % | +0.8 % | +1.4 % |
| Loads / stores commit a cycle later (the RTL now) | +1.4 % | +1.5 % | +1.4 % |

With these 3 (the decode depth included) the model is still 5–8 % faster than the RTL, and in bitextract 0.8 cycle an iteration is left at the second multiply.

**Fixes**
- **A:** the multiply's result is written through port 1's write port, and the slot blocked in the cycle after a multiply moves from port 0 to port 1. ALU1 does only simple operations and ALU0 everything, so blocking ALU1 costs less. About 1–1.8 %, adding about a 2:1 select on port 1's write and bypass.
- **B:** a load's completion comes straight from M, not from the register after M. About 1.4 %, but LSU's M-stage timing may be an issue.

Also, the model's tageref mode had stopped building with D-17's change to tage_ref.h; fixed. This prompt (109) and the English of the previous answer are in PROMPT.md, included in this commit.
<!-- /answer -->

## 110. 2026-11-01 00:57:01 JST

```text
Yes, do A
```

<!-- answer -->
**Claude Code's answer**

Fix A is in: the multiply's result is written through port 1's write port, and the slot kept free in the cycle after a multiply moved to port 1 as well. Pushed to dev as 084525b. CoreMark is 0.5–2.6 % faster, 7.7–9.4 % behind the model. OOO_IQ has not been through Vivado yet.

**Changes**
- **OOO_CORE:** the multiply's result goes into port 1's WB register (the PRF's write port 1 and port 1's bypass). Port 0 keeps only the divider's (MDU) results.
- **OOO_IQ:** in the cycle after a multiply, no µop that writes a register gets port 1; it can still go to port 0.

**A bug found on the way**
- **Symptom:** the MDU and the multiplier still share the ROB's completion port. With the MDU no longer waiting for the multiply's result, both completed in the same cycle and the MDU's completion was lost.
- **Found by:** 10 of the 20 gen_b2 ls programs hung where a `mulw` follows a `mulhu`. arch-test and CoreMark did not show it.
- **Fix:** the MDU again waits for a cycle without the multiply's result. The write ports stay separate.

**CoreMark (cycles; CoreMark/MHz in parentheses)**

| | g14 -O2 | g14 sf+flto | g13 -O2 |
|---|---|---|---|
| OOO_CORE (ideal caches) | 1,882,020 → **1,833,565 (5.45)** | 1,706,123 → **1,698,184 (5.89)** | 1,945,090 → **1,894,227 (5.28)** |
| OOO_CPU (real D$) | 1,907,780 → **1,859,255 (5.38)** | 1,755,555 → **1,746,040 (5.73)** | 1,958,830 → **1,907,485 (5.24)** |
| Model (fusion off) | 1,701,808 (5.88) | 1,562,105 (6.40) | 1,730,925 (5.78) |

Against the model's expectation (−1.0 / −1.8 / −0.8 %), the gain came out larger for g14 -O2 and g13 and smaller for sf+flto.

**Tests**
- **tb_iq:** checks the new rule, and mixes in "ALU µops that write nothing (branches)" to confirm those still go to port 1 in the cycle after a multiply.
- **IQ mutations:** M314, which had lost its line, is fixed and M367–M369 added: 26 of 26 detected. 333 unit mutations in all.
- **Core mutations:** 87 of 87 detected.
  - The "WB mask" mutation added in 5.8 is no longer detected by any test. With the multiply's write on port 1, showing it needs a branch mispredicted on port 0 and the rest all in the same cycle.
  - It is not equivalent, so the RTL guard stays; the mutation is taken out of the campaign with the reason written down.
- run_core.sh (12 runs), run_coremark.sh, the 28 unit tests and the stand-in test all pass, and the lint shows no new warning.

**Next candidate**
Fix B (a load's completion from M) is worth about 1.4 % in the model. It lengthens LSU's M-stage path, so the timing needs checking.

Recorded in Plan/CORE 5.13, the READMEs and UARCH in both languages. This prompt (110) and the English of the previous answer are in PROMPT.md, included in this commit.
<!-- /answer -->

## 111. 2026-11-01 09:49:54 JST

```text
Yes, do B
```

<!-- answer -->
**Claude Code's answer**

Fix B is in: a load's completion goes to the ROB in the same cycle as its register-file write (in M or with a fill), not from the register after M. Loads now commit a cycle earlier (stores already completed from E), and CoreMark is 1.1–1.2 % faster. Pushed to dev as 6b8d6d8. The path now running from M's search to the ROB's done bits has not been measured in Vivado yet.

**Changes**
- **OOO_LSU:** the 4 completion signals (valid, ROB index, exception, replay mark) are combinational. Their content is what the register used to take, a cycle sooner.
- **OOO_CORE:** the commit trace takes a load's value from the register-file write.

**CoreMark (cycles; CoreMark/MHz in parentheses)**

| | g14 -O2 | g14 sf+flto | g13 -O2 |
|---|---|---|---|
| OOO_CORE (ideal caches) | 1,833,565 → **1,813,160 (5.52)** | 1,698,184 → **1,678,934 (5.96)** | 1,894,227 → **1,871,639 (5.34)** |
| OOO_CPU (real D$) | 1,859,255 → **1,837,109 (5.44)** | 1,746,040 → **1,726,134 (5.79)** | 1,907,485 → **1,884,608 (5.31)** |
| Model (fusion off) | 1,701,808 (5.88) | 1,562,105 (6.40) | 1,730,925 (5.78) |

The gain is a little smaller than the model's expectation (about 1.4 %). The gap to the model is 6.5 / 7.5 / 8.1 %. Since CoreMark started (26 %) the gains add up from 5.9 (loads wait for older stores), 5.11 (D-17), 5.13 (the multiply on port 1) and now 5.14.

**Tests**
- **tb_lsu / tb_dcad:** the new completion signals delayed a cycle equal the old register outputs, so the usual "check against the result register" is used as it was. tb_lsu also checks that a completion comes in the same cycle as the register-file write (none for an exception). Both pass on 4 seeds.
- **Mutations:** 4 added on the unit side (M370–M373). LSU and D$-adapter mutations 50 of 50, core mutations 87 of 87 detected.
- run_core.sh (12 runs), run_coremark.sh, the 28 unit tests and the stand-in test all pass, and the lint shows no new warning.
- **A slip on the way:** while a regression was running I briefly reverted the working tree with `git stash` to compare lint warnings. It might have built with the old RTL, so I stopped that regression and ran it again from the start; the results above are from the rerun.

**What I'd like measured in Vivado**
The blocks changed so far that may matter for timing:
- `synth_ooo.bat OOC_LSU`, `synth_ooo.bat OOC_LSUDC`: a load's completion is now combinational. The path into the ROB can only be measured with the whole core (B7).
- `synth_ooo.bat OOO_IQ`: the wait for stores (5.9) and the moved write slot of the multiply (5.13).
- `synth_ooo.bat OOC_FE`: D-17's history shift sits on the path from F0 to the tables' addresses (5.11).
- `synth_ooo.bat OOC_CSRU`: the FS check and the mcountinhibit delay were added (5.7).

Recorded in Plan/CORE 5.14, the READMEs and UARCH in both languages. This prompt (111) and the English of the previous answer are in PROMPT.md, included in this commit.
<!-- /answer -->

## 112. 2026-11-01 10:40:30 JST

```text
I'll run Vivado
```

<!-- answer -->
**Claude Code's answer**

The 5 tops are ready to run in Vivado as they are. I linted them with the same file list as synth_ooo.tcl and pushed, as 79b1ddc, the one wrapper fix found on the way.

**What I fixed**
- OOC_LSUDC's wrapper had a 274-bit input bus whose top bit was not used (a WIDTHTRUNC warning since 2026-10-28). The fields are assigned from the bottom, so it did no harm, but the bus is now 273 bits and the warning is gone.
- No width or pin warning comes from the blocks changed this time. The PINMISSING warnings left (LSU's `rf_*` not connected to outputs, and the like) were there before.

**Commands to run (FPGA/OOO_OOC)**

```bash
synth_ooo.bat OOC_LSU
```
```bash
synth_ooo.bat OOC_LSUDC
```
```bash
synth_ooo.bat OOO_IQ
```
```bash
synth_ooo.bat OOC_FE
```
```bash
synth_ooo.bat OOC_CSRU
```

What each should show:

| Top | Change to look at | Last values |
|---|---|---|
| OOC_LSU / OOC_LSUDC | A load's completion is combinational in M (5.14) | LSU 1,947 LUTs, WNS 6.548 ns / LSUDC 7,681 LUTs, WNS 1.964 ns |
| OOO_IQ | The store-wait bit (5.9), the multiply's write slot moved to port 1 (5.13) | – |
| OOC_FE | D-17's history shift (the path from F0 to the tables' addresses, 5.11) | – |
| OOC_CSRU | The FS check, the mcountinhibit delay (5.7) | slack +0.569 ns (the smallest) |

OOC_LSU's wrapper takes `cmp_ld_*` into output registers, so the new completion path (M's search and the D$ hit → output) is measured as well. The path into the ROB shows only with the whole core (B7).

When the runs are done, ask me to check `output/*/summary.txt`, and I'll compare them with the last values.
<!-- /answer -->

## 113. 2026-11-01 11:14:17 JST

```text
I have finished the Vivado runs. Please check output/*/summary.txt.
```

## 114. 2026-11-01 11:14:42 JST

```text
I have finished the Vivado runs. Please check output/*/summary.txt.
```

<!-- answer -->
**Claude Code's answer**

All five runs meet 50 MHz (a 20 ns period). But two of the changes made for CoreMark cost more than expected: the IQ's timing got tight, and the CSR unit's LUTs grew. The analysis is in Plan/OOC 26.18 and UARCH's budget table, pushed as bfca0db.

| Top | LUTs | Slack (all / reg to reg) | Main change |
|---|---|---|---|
| OOC_LSU | 1,947 → 1,949 | +7.031 ns (last +6.548) | A load completes in M (5.14) |
| OOC_LSUDC | 7,681 → 7,573 | +1.340 ns (last +1.964) | Same (D$ placement −115) |
| OOO_IQ | 1,894 → 1,951 | **+0.360** / +5.884 ns (last +1.165 / +6.605) | Store wait (5.9), the multiply's slot on port 1 (5.13) |
| OOC_FE | 6,254 → 6,622 | **+0.863 ns** (last +1.703) | D-17 (5.11) |
| OOC_CSRU | 2,537 → 2,695 | +1.066 ns (last +0.569) | FS check, mconfigptr, mcountinhibit's delay (5.7) |

**Problem 1: OOO_IQ's slack fell to +0.36 ns**
- The worst path is "store bit → the load's wait (`older & v & st`, a 10-bit AND-OR) → ready → select → `iss_entry` (the payload's read address)".
- I had said it could stay out of the wakeup-select loop, but once it is in the ready term, the logic before the select is deeper.
- **Fix:** keep the wait as a 1-bit register per entry, its next state computed from the cycle's issue and kill. The logic before the select is back to what it was.

**Problem 2: OOC_CSRU +158 LUTs**
- Nearly all of it is holding a write to mcountinhibit until its commit (a 64-bit hold register and a 64-bit selector on CORE_CSR's write data). Compared with Yosys, that part alone is about +180 LUTs / +65 FFs. The FS check is required by the spec and stays.
- **Fix:** write in EX as before. OOO_CSRU keeps the old and new IR bits instead, and a small input to CORE_CSR's minstret add counts the writer's own commit one more (or one less). The counting stays as Spike's and Sail's, with only a few FFs and LUTs.

**The other three**
- **OOC_FE:** of +368 LUTs, TAGE is +229, more than the estimate (about 150). TAGE's paths are not in the top 10; their slack is 1.35 ns or more. The worst path, FBUF's loop (+0.863 ns), did not change; it is placement in a bigger design.
- **OOC_LSU / OOC_LSUDC:** the path of a load completing in M is not the worst one.

**Budget**
These five blocks add +0.6k LUTs; the overrun grows to 4.7k / 6.1k / 7.3k.

Prompts 112–114's English is in PROMPT.md, in the same commit.
<!-- /answer -->

## 115. 2026-11-01 11:22:38 JST

```text
Yes, both
```

<!-- answer -->
**Claude Code's answer**

Both are fixed and pushed as b86e1ae.

**1) OOO_IQ: the load's wait is a register**
- The wait is a 1-bit register per entry, `wtq`. The 10-bit AND-OR in front of the select is gone; the select sees only this bit.
- Its next state is "does an older store stay in the queue next cycle", so the issue sequence is the same, cycle for cycle. tb_iq agrees on 7 seeds with its reference unchanged.
- There is no term for a killed store: the loads younger than it carry the same mask bit and die with it, and nothing is dispatched in a kill cycle (OOO_CTRL's `d_ok`). The first mutation tried was not detected, which showed the term was equivalent.

**2) OOO_CSRU: mcountinhibit written in EX**
- The hold until commit (a 64-bit register and the write-data selector) is gone; it is written in EX like any other CSR.
- As in Spike and Sail, the writing instruction counts under the old IR bit. If it cleared IR, its commit is not counted (`ir_skip`, as for a write to minstret). If it set IR, it is counted although inhibited, through a new CORE_CSR input `instret_force` (the third change from mmRISC-2).

**Size (Yosys, before → after)**

| Top | LUT | FF |
|---|---|---|
| OOO_IQ | 3,118 → 3,119 | 474 → 484 |
| OOC_CSRU | 3,040 → **2,732** | 4,538 → 4,474 |

**Tests**
- The 28 unit tests, tb_csru on 4 seeds, run_core.sh's 12 runs, CoreMark and the stand-in test all pass.
- Mutations: the 41 of the issue queue and the CSR unit and mutate_core.py's 87 all detected; 340 unit mutations in all.
- CoreMark's cycles are unchanged. results/core.txt changed cycles in some runs, not from the RTL: every one of the 246 B2 and B4 programs run alone gives the same cycles as the RTL before.
  - The cause is tb_core: it makes a new model for each program, and Verilator's random initial values continue through the run. With a different number of registers, the models from the second on start with other values in what has no reset (the predictors' tables). This is noted in SIM/CORE/README.

Recorded in Plan/CORE 5.15, Plan/OOC 26.19 and the READMEs (English and Japanese).

**Please rerun Vivado.**

```bash
synth_ooo.bat OOO_IQ
```

```bash
synth_ooo.bat OOC_CSRU
```

Last time OOO_IQ was 1,951 LUTs with +0.360 ns, OOC_CSRU 2,695 LUTs. Expected: OOO_IQ's slack back near its value before 5.9 (+1.165 ns), OOC_CSRU around 2,537 LUTs plus the FS check. When done, ask me to check output/*/summary.txt.
<!-- /answer -->

## 116. 2026-11-01 12:27:22 JST

```text
I have finished the Vivado runs. Please check the results.
```

## 117. 2026-11-01 12:27:35 JST

```text
I have finished the Vivado runs. Please check the results.
```

<!-- answer -->
**Claude Code's answer**

I checked the results. Both meet 50 MHz. The CSR unit came out better than expected. In the IQ the load's wait is off the worst path, but another path of the same shape is now the worst, and the slack barely moved. Recorded in Plan/OOC 26.20 and UARCH's budget table, pushed as 0c0d9d3.

| Top | LUT | Slack (all / reg to reg) |
|---|---|---|
| OOC_CSRU | 2,695 → **2,496** (−199) | +1.066 → **+3.509 ns** |
| OOO_IQ | 1,951 → 1,997 (+46) | +0.360 → **+0.371 ns** / +5.884 → +6.607 ns |

**OOC_CSRU**
- With the FS check kept, it is smaller than before 5.7 (2,537): what had grown was only the write hold.
- The slack widened to +3.5 ns.

**OOO_IQ**
- The load's wait is off the worst path and register to register is back (+6.6 ns).
- The worst path is now "non-speculative bit (`nq`) → `older & v & ns` → ready → select → `iss_src` out": exactly the shape of the load's wait, one term over. The term has been there since 19.4; before 5.9 the same structure gave +1.165 ns, so the difference is placement. Of the 12.6 ns, 10.7 ns are routes.
- +46 LUTs are the wait's next-state logic (Yosys said +1).
- **What can be done:** make the non-speculative term a register per entry too ("an older non-speculative entry stays"), so the select sees only `ns_ok` and that bit. About 10 FFs.
- 50 MHz is met as it is, though. The out-of-context output delay of 6 ns is a guess for the path into the PRF's read in the core; the real margin shows in the whole-core run (B7).

**Budget**
−0.15k (CSR unit −199, issue queue +46); the overrun is now 4.5k / 5.9k / 7.1k.

The English of answer 115 and prompts 116–117 is in PROMPT.md, in this commit.
<!-- /answer -->

## 118. 2026-11-01 12:41:54 JST

```text
Yes, do it
```

<!-- answer -->
**Claude Code's answer**

The non-speculative wait is now a register per entry too, pushed as 4402888.

**Change (Plan/CORE 5.16)**
- The non-speculative term `(older & v & ns) == '0` is a 1-bit register per entry, `wnq` ("an older non-speculative entry stays"), made like the load's wait (5.15).
  - At dispatch it is set when a non-speculative µop stays in the queue or the first of the pair is one.
  - After that it stays set while an older non-speculative µop stays.
  - No term for a killed one, for the same reason as the load's wait.
- No AND-OR across the other entries is left in front of the select: ready takes only the operands, `ns_ok` and the two wait bits.
- The issue sequence is the same, cycle for cycle.

**Size (Yosys)**
OOO_IQ 3,119 → 3,221 LUTs, 484 → 494 FF. Last time the load's wait was +1 LUT in Yosys and +46 in Vivado.

**Tests**
- tb_iq agrees on 7 seeds with its reference unchanged, with the same issue counts.
- Mutations: M230 and M359 follow the new line, M377–M380 added. The 33 of the issue queue and mutate_core.py's 87 all detected; 344 unit mutations in all.
- The 28 unit tests, run_core.sh's 12 runs, CoreMark and the stand-in test all pass. CoreMark's cycles are unchanged.
- results/core.txt's cycles moved again only through tb_core's random initial values: the 246 B2 and B4 programs run alone all give the same cycles as with 5.15.

Recorded in Plan/CORE 5.16, Plan/OOC 26.21 and RTL/CPU/OOO/README (English and Japanese). Answer 117's English and prompt 118 are in PROMPT.md.

**Please rerun Vivado.**

```bash
synth_ooo.bat OOO_IQ
```

Last time 1,997 LUTs, slack +0.371 ns. I'll see whether the worst path has moved to the real wakeup-select loop (an operand's ready → select) or to one like before 5.9. When done, ask me to check output/OOO_IQ/summary.txt.
<!-- /answer -->

## 119. 2026-11-01 13:29:41 JST

```text
Vivado has finished. Please check the results.
```

<!-- answer -->
**Claude Code's answer**

The IQ's slack is back. Recorded in Plan/OOC 26.22, pushed as 0237a98.

| | LUT | FF | Slack (all / reg to reg) |
|---|---|---|---|
| Before 5.9 | 1,894 | 464 | +1.165 / +6.605 ns |
| After 5.15 | 1,997 | 484 | +0.371 / +6.607 ns |
| **After 5.16 (now)** | **1,999** | 494 | **+1.735 / +7.219 ns** |

- **Both waits are off the worst paths.** Only +2 LUTs (Yosys estimated +102).
- The worst path is now the select itself: "an entry's port (`pq`) → request → oldest-first grant → `iss_src` out", 10 levels, 9.4 of 11.3 ns in the routes.
- Register to register, the worst is the wakeup-select loop (`rq` → ready → select → issued tags → `rq`, 11 levels). The issue queue is built around that loop, so the path that should remain is the one that remains.
- The margin is larger than before the store wait (before 5.9).
- The budget stays as in 26.20; the overrun is 4.5k / 5.9k / 7.1k.

So the worst slack left among the per-block runs is OOC_FE's fetch-buffer loop (+0.863 ns), then the LSU with the D$ (+1.340 ns), then the issue queue (+1.735 ns). Plan/CORE section 6's timing entry is updated to these values.

Answer 118's English and prompt 119 are in PROMPT.md, in this commit.
<!-- /answer -->

## 120. 2026-11-01 17:10:58 JST

```text
Please propose the next steps to go on with.
```

<!-- answer -->
**Claude Code's answer**

From where things stand, I propose this order toward G1.

**Where things stand**
- B0 to B4 are done. B6 is partly there: CoreMark passes in lock-step with Spike.
- **Performance:** 6.5 % / 7.5 % / 8.1 % behind the model (fusion off). G1's targets 6.243 / 6.680 / 6.066 are the model with fusion, so they cannot be reached without fusion.
- **Size:** from the sum of the blocks, 4.5k / 5.9k / 7.1k LUTs over budget, about 96 % of the device: the biggest risk.
- **Not done yet:** B5 (fusion on, interrupts), B7 (the whole core in Vivado), the real I$ (CoreMark runs with an ideal I$ now).

**Proposal 1: B7, the whole core out of context (first, in parallel)**
- An OOC_WRAP for OOO_CORE (or OOO_CPU with the D$) and a synth_ooo.bat top. Little work on my side; Vivado runs on your Windows machine while I go on with proposal 2.
- What it shows: whether the overrun is as estimated (a whole core out of context counts as on the chip), and the real paths between blocks, e.g. `iss_src` → the PRF's read, or the LSU's completion → the ROB, which per-block runs measure only with guessed I/O delays.
- If the overrun is real, the reserve levers (L10, B4 / B5 reductions) need deciding early, and further performance changes can be chosen with size in view.

**Proposal 2: B5, fusion on (kind by kind)**
- OOO_FUSE is already wired with fusion off. Turn it on kind by kind, each time passing the B4 suite and CoreMark in lock-step (first halves checked with `rd_skip`).
- In the model fusion is worth about 6 % (5.876 → 6.243). This is needed to compare with G1's targets.
- Interrupts (a timer model) come in B5's second half: not for CoreMark, but needed for Phase 1's correctness.

**Proposal 3: the real I$ (finishing B6)**
Widen mmRISC-2's ICACHE to 16 bytes and connect it to OOO_CPU. CoreMark should have few I$ misses, but "within ±5 % with the real caches" is G1's criterion.

**Proposal 4: the remaining performance gap**
If the gap is still above 5 % after fusion, look function by function as in 5.12: candidates are bitextract's second multiply, `core_bench_list`, `core_state_transition`.

My recommendation: **write B7's wrapper first and have you run Vivado, and meanwhile go on with B5's fusion.**

Prompt 120 is logged in PROMPT.md but not committed yet; it goes in with the next work.
<!-- /answer -->

## 121. 2026-11-01 17:16:35 JST

```text
Yes, B7 then B5
```

<!-- answer -->
**Claude Code's answer**

B7 is ready, and the model has decided how to go on with B5.

**B7: the whole core out of context (48d30d2)**
- The new top `OOO_CPU` is OOO_CORE with OOO_DCAD and the D$, the core as it will go into the chip. It is synthesized with its own ports (the I$ port, AXI4, AXI4-Lite) and the 30 % I/O delay, the same conditions as mmRISC-2's calibration (Plan/OOC 25, ratio 1.00). The simulation ports go away without defines such as `OOO_TRACE`.
- summary.txt gives, besides the usual numbers, the 20 worst paths between flip-flops by endpoint (100 in timing_paths.rpt). The paths between the blocks are seen here for the first time without guessed I/O delays.
- **Checked beforehand:**
  - lint (`-Wall`): 27 warnings, all known. OOO_CORE's 3 UNOPTFLAT are Verilator grouping always blocks; bit by bit there is no loop.
  - Yosys: 47,525 LUT cells + 2,848 LUT RAM, 18,003 FF. From the ratios on the blocks so far, about 33k to 36k in Vivado. The expectation summed from the blocks (33.5k to 34.6k) is in Plan/OOC 27.1.

**Please run Vivado (it takes long).**

```bash
synth_ooo.bat OOO_CPU
```

**B5: the fusion kinds CoreMark uses (1146615, Plan/CORE 5.18)**
With the model in the core's configuration, each fusion kind on alone against fusion off (the model has a new `fuse_kinds` option):

| Kind | g14 -O2 | g14 sf+lto | g13 |
|---|---|---|---|
| All of level 2 | −3.30 % | −2.50 % | −3.15 % |
| ALU + branch | −2.34 % | −2.23 % | −2.41 % |
| ALU + load | −0.96 % | −0.25 % | −0.55 % |
| auipc + x | 33 pairs, 0 | 5 pairs, 0 | 33 pairs, 0 |
| lui+addi, slli+srli, load pairs, store pairs | 0 | 0 | 0 |

- **CoreMark has only two fusion kinds, ALU + branch and ALU + load: 99.98 % of the pairs.** Load and store pairs do not pass the SRC2 / W1 limits.
- ALU + branch is worth the most, and almost everything for it is there: OOO_ALU2 has the fused compare, and the ROB and OOO_TRAP handle fused pairs. OOO_CORE only ties them to constants now.
- ALU + load is worth about a third of that and needs an ALU operation in the LSU.
- The model with fusion gives 6.076 / 6.566 / 5.965 CoreMark/MHz. Section 6's G1 targets (6.243 / 6.680 / 6.066) were made before stores issued with their data (5.8), so these are lower. Whether to bring the targets to these values needs deciding separately.

My recommendation: **as B5a, turn on ALU + branch only, and leave the kinds CoreMark does not use off in OOO_FUSE.** ALU + load (B5b) to be decided after B5a's results.

Prompt 121 is logged in PROMPT.md, in the B7 commit.
<!-- /answer -->

## 122. 2026-11-01 17:36:06 JST

```text
Yes, ALU + branch
```

<!-- answer -->
**Claude Code's answer**

ALU + branch fusion (B5a) is in, pushed as 434d327. It works correctly, but CoreMark is hardly faster.

**Implementation (Plan/CORE 5.19)**
- OOO_FUSE has a kind mask `KINDS`; the core turns on ALU + branch only.
- A pair is one µop: the ALU half's operation, rd and sources, with the fused compare in OOO_ALU2 and the branch's offset, prediction and checkpoint. The ROB counts it as two instructions.
- Found by the tests and fixed:
  - `or s1, s1, s1` + a branch (br-1): the branch's other operand has no place. An operation reading one register twice is not paired.
  - `mv a0, a0` + `beq a7, a0` (br-10): an x0 the ALU half reads becomes the constant 0, which frees that side, and a7 goes there.
- A pair across two FTQ blocks works by reading the pc array one block back. The filter added first ("not paired when the ALU half crosses a line") was for a case that cannot happen. A mutation that no test detected showed it, and the filter is gone.
- tb_core checks a pair's resolution against its branch, and every resolution's pc against the pc at dispatch.

**Tests**
run_core.sh's 12 runs, CoreMark, the 28 unit tests and the stand-in test all pass, with no new lint warning. Core mutations: all 99 detected, 12 of them for B5a. OOO_FUSE's 8 unit mutations detected too.

**Result: about a seventh of the model's gain**

| Cycles | g14 -O2 | g14 sf+lto | g13 |
|---|---|---|---|
| OOO_CORE (the model's caches) | 1,813,160 → 1,807,119 (−0.33 %) | 1,678,934 → 1,668,660 (−0.61 %) | 1,871,639 → 1,866,911 (−0.25 %) |
| Model (ALU + branch) | −2.34 % | −2.23 % | −2.41 % |

- The core makes 74 % / 86 % / 63 % of the model's pairs; the rest are split at D2's group boundary.
- The cause of the small gain is D1b: its group register takes the next group only when D2 has emptied it. Taking "a pair + one instruction" out of 4, the last instruction goes alone the next cycle. Counted, the cycles dispatching one µop only grow from 115,938 to 180,453, nearly cancelling what fusion saves.
- To get the gain, D2 must take µops across the group boundary: a change touching D1b / D2's timing (Plan/OOC 26.8).

**B7's result is in too**
The Vivado run is of the RTL of 48d30d2, before B5a. Not recorded or analyzed in detail yet.
- **Size:** OOO_CPU is 35,961 LUTs, a little above the estimate from the blocks (33.5k to 34.6k): the estimate roughly holds.
- **Timing:** WNS **−5.716 ns** (46 levels), not meeting 50 MHz. The path is "port 1's WB (bypass) → ALU1's branch compare → misprediction → the ROB's restore choice (oldest misprediction) → OOO_TRAP's tval keep-or-drop (`tv_d`), and the ROB's exception bits": a path across blocks that the per-block runs could not see. Applying the restore to TRAP and the ROB a cycle later is a candidate fix.

Prompt 122 is logged in PROMPT.md, in this commit.
<!-- /answer -->

## 123. 2026-11-01 19:33:02 JST

```text
Yes, analyze B7
```

<!-- answer -->
**Claude Code's answer**

I analyzed B7's first run. Both size and timing are tighter than estimated from the per-block runs. Recorded in Plan/OOC 27.2–27.3 and UARCH's budget table, pushed as cc5f9c1 (the run is of the RTL before B5a).

**Size: the OoO engine is 3.2k larger**

| | LUT |
|---|---|
| OOO_CPU in all | 35,961 (FF 17,830) |
| D$ | 6,282 (estimate about 5.2k) |
| CORE_CSR | 556 (alone 2,496) |
| CORE_MDU | 2,945 |
| **OoO engine** (u_core − CSR − MDU + adapter) | **26,178** (budget middle 23.0k, sum of the blocks about 21.5k) |

- **CORE_CSR is small because Phase 1 leaves its PMP, translation and debug outputs open.** Vivado removes what only feeds them. The chip budget keeps mmRISC-2's 4,750.
- **The 4.7k over the blocks' sum is OOO_CORE's own logic:** D2, the DS payload, each port's RR / EX (bypass, pc, branch resolution, port 0's result select), which no per-block run contained. Vivado spreads it into the child instances (port 0's EX stage has 4,223 LUTs, for one), so only sums compare.
- Over budget by **8.3k / 9.1k / 9.8k**: the whole chip about 64k LUTs, more than the device (63,400). After timing is closed, the reserve levers (L10, B4 / B5) and the core's own logic are what to cut.

**Timing: WNS −5.716 ns, 15,202 failing endpoints**
The 100 worst all start at port 1's WB register.

| Along the worst path | Arrives |
|---|---|
| WB → bypass → ALU1's operand | 6.1 ns |
| branch compare → `take_branch` | 10.5 ns |
| misprediction | 13.4 ns |
| the ROB's oldest misprediction (`restore_rob`) | 15.8 ns |
| OOO_TRAP's tval keep or drop | 26.2 ns |

- **The cause: a misprediction found in EX is used as the restore by every block in the same cycle** (OOO_CTRL's kill, renaming, LSU, FTQ, ROB, TRAP). The per-block runs saw it as an input with 30 % of the period; really it arrives at 15.8 ns, and the TRAP tval, the ROB's exception bits and the LSU's kill into the D$ and the PRF do not fit in the 4 ns left.
- **Proposal A (recommended):** put the branch resolution through a register, and restore / kill / redirect a cycle later.
  - It costs a cycle per misprediction: +0.21 to 0.26 % in the model.
  - Two things are needed: in the cycle between, the mispredicted branch and the µops younger than it must not commit; the younger µops of that cycle move one stage on and are killed there by their masks, as now.
  - The fused compare makes the path longer still, so it is needed for B5a as well.
- **Proposal B:** register each slow consumer (TRAP, ROB, LSU). Smaller steps, but every consumer must tolerate a late kill, and the same signal into another block would just become the next worst path.
- All 100 share one start, so what is behind them is not seen yet. For the next run, synth_ooo.tcl now reports the worst path into and out of each OOO_CPU block.

Prompt 123 is logged in PROMPT.md, in this commit.
<!-- /answer -->

## 124. 2026-11-01 19:41:20 JST

```text
Yes, do A
```

## 125. 2026-11-01 22:09:12 JST

```text
Please try again.
```

<!-- answer -->
**Claude Code's answer**

Proposal A (the branch resolution through a register) is in, pushed as 089d31f. The CoreMark cost stays at about +0.4 %.

**Change (Plan/CORE 5.20)**
- Everything EX decides about a branch goes into a register at the end of EX and acts a cycle later: `br_*` (misprediction, checkpoint, next pc, ...), `rs_*` (the predictors' training), `bt_*` (the BTB's write). The restore, kill and redirect are a cycle later too. A branch killed or flushed as it leaves EX is dropped.
- **Commit:** a mispredicted branch completes in the cycle of its restore (the ROB's completion ports 6 / 7 added). In the cycle between, neither it nor any younger µop commits. A branch resolved as predicted completes in EX as before.
- **The checkpoint clear (`clr`) stays in EX** (OOO_CTRL has new inputs `cl_valid` / `cl_ckpt`).
  - First the clear was a cycle later too, which made CoreMark 1.8 to 2.2 % slower.
  - A trial build with 8 checkpoints took the loss away, showing the cause: every branch held its checkpoint a cycle longer.
  - Clearing early is safe: even if the checkpoint of a branch killed the next cycle is freed first, renaming is stopped in that cycle, and the younger µops carry the restoring branch's bit as well.

**CoreMark (cycles)**

| | g14 -O2 | g14 sf+lto | g13 |
|---|---|---|---|
| OOO_CORE | 1,807,119 → 1,813,605 (+0.36 %) | 1,668,660 → 1,675,783 (+0.43 %) | 1,866,911 → 1,873,955 (+0.38 %) |
| Model (a cycle more per misprediction) | +0.26 % | +0.21 % | +0.25 % |

**Tests**
- run_core.sh's 12 runs, CoreMark and the 28 unit tests all pass, with no new lint warning.
- Core mutations: all 103 detected (4 new). OOO_CTRL's 18 unit mutations all detected.
- OOO_CTRL's per-block harness (OOC_CTRL) has its input bus widened to 249 bits.

**Please rerun Vivado.**

```bash
synth_ooo.bat OOO_CPU
```

This run includes B5a's fusion too. What remains in EX's cycle is "bypass → compare → misprediction (13.4 ns last time) → register", the `clr` (into the masks' flip-flops) and the done bit's write enable, so last time's −5.7 ns path should be gone. summary.txt now also gives the worst path into and out of each block, so what is behind will show. When it finishes, ask me to check the results.

Prompts 124 and 125 are logged in PROMPT.md, in this commit.
<!-- /answer -->

## 126. 2026-11-01 23:28:50 JST

```text
The Vivado rerun has finished. Please check the results.
```

<!-- answer -->
**Claude Code's answer**

I checked the results. 5.20, the branch resolution through a register, worked, but the fused compare that came in with this run (B5a) does not fit in a cycle, and WNS got worse. Recorded in Plan/OOC 27.5 and UARCH's budget table, pushed as daa25c6.

| | 1st run | **2nd run (with B5a and 5.20)** |
|---|---|---|
| OOO_CPU | 35,961 LUTs | **38,071 LUTs** |
| OoO engine | 26,178 | **28,152** |
| WNS | −5.716 ns | **−6.442 ns** |
| Failing endpoints | 15,202 | **3,400** |
| TNS | −22,896 ns | −6,735 ns |

**5.20 worked**
The class of paths through the restore into TRAP and the ROB is gone. The failing endpoints fell to a fifth and TNS to about 30 %.

**WNS got worse because of B5a's fused compare**
The new worst path (58 levels):

| Along the path | Arrives |
|---|---|
| WB → bypass → ALU0's result | 14.5 ns |
| fused compare (`take_branch`) | 18.3 ns |
| misprediction | 21.4 ns |
| the clr out of EX | 23.9 ns |
| the masks of the issue queue and others | 27.4 ns |

The ALU operation followed by the compare in one cycle alone exceeds the 20 ns period. An unfused branch finishes its compare at about 10.5 ns.

**The paths behind it (newly visible in the per-block report)**

| Class | Slack |
|---|---|
| D2: group → fusion → renaming → DS register | −4.05 ns |
| the completion's exception into the ROB's entries (a load completing in M from the D$, the CSRs) | −3.05 ns |
| a load's data into the register file (from the D$'s forwarding, 5.14) | −2.29 ns |
| OOO_TRAP (from the privilege input) | −1.30 ns |
| the fetch buffer's loop | −0.95 ns |

**Size**
+2.1k on the first run. Yosys with and without fusion puts fusion at about 0.5k in Vivado; the rest is the ROB with eight completion ports (2,576 → 3,195) and D2's added logic. The overrun is now 10.3k / 11.1k / 11.8k.

**Proposals**
1. First turn ALU + branch fusion off (`KINDS` 0, the RTL kept). While D1b refills only when empty it is worth only −0.3 to 0.6 %, yet costs about 0.5k LUTs and its compare does not fit. Bring it back when the compare moves to the cycle after EX or D2's refill is fixed.
2. Then the paths in the table above in order: D2's path, the completion's exception (through a register, as the misprediction), a load's data (with 5.14's completion in M, the data could be a cycle after the completion), TRAP's privilege input.

Prompt 126 is logged in PROMPT.md, in this commit.
<!-- /answer -->

## 127. 2026-11-01 23:39:26 JST

```text
Yes, turn it off
```

<!-- answer -->
**Claude Code's answer**

ALU + branch fusion is off, pushed as 7d4a8fa.

**Change (Plan/CORE 5.21)**
- The core's OOO_FUSE has `KINDS` 0. No pair forms, and the pairs' logic (its fields become constants) is removed by synthesis.
- The RTL stays. It comes back when the fused compare moves to the cycle after EX (the resolution register of 5.20) or D2's refill is fixed.
- B5a's 12 core mutations cannot be detected while no pair forms, so they are in `MUT_B5A`; with `KINDS` back at 8'h80 they run with `B5A=1`.

**CoreMark (cycles)**

| | g14 -O2 | g14 sf+lto | g13 |
|---|---|---|---|
| OOO_CORE (5.20 → now) | 1,813,605 → 1,817,188 | 1,675,783 → 1,688,978 | 1,873,955 → 1,881,282 |
| Against 5.14 (no fusion, resolved in EX) | +0.22 % | +0.60 % | +0.52 % |
| OOO_CPU (the real D$) | 1,846,314 | 1,731,810 | 1,893,730 |

**Tests**
run_core.sh's 12 runs and CoreMark pass; all 91 core mutations detected.

**Please rerun Vivado.**

```bash
synth_ooo.bat OOO_CPU
```

Expected: the fused compare's path gone (an unfused branch's misprediction at about 13.4 ns), about 0.5k fewer LUTs, and the worst paths moving to the classes seen behind it last time (D2 −4.05 ns, the completion's exception into the ROB −3.05 ns, a load's data into the register file −2.29 ns, TRAP −1.30 ns, the fetch buffer −0.95 ns). When done, ask me to check the results.

Prompt 127 is logged in PROMPT.md, in this commit.
<!-- /answer -->

## 128. 2026-11-02 00:44:23 JST

```text
Vivado has finished. Please check the results.
```

<!-- answer -->
**Claude Code's answer**

I checked the results. With fusion off, the fused compare's path was still in the circuit. WNS is −7.362 ns. Recorded in Plan/OOC 27.7 and UARCH's budget table, pushed as 7fb17c9.

| | 2nd run | **3rd run (fusion off)** |
|---|---|---|
| OOO_CPU | 38,071 LUTs | **37,421 LUTs** (−650) |
| OoO engine | 28,152 | **27,485** |
| WNS | −6.442 ns | **−7.362 ns** |
| Failing endpoints | 3,400 | 2,596 |
| TNS | −6,735 ns | −3,707 ns |

**Why the fused compare remains**
- The worst path (63 levels):
  - WB → ALU0's adder → the compare's carry chain (`take_branch` 19.4 ns) → misprediction (21.9 ns)
  - → the clr out of EX (24.4 ns) → the issue queue's `iss_bm` → RR's valid, MDUP (28.3 ns)
- With `KINDS` 0 the pairs' fields are constants at D2, but the µop record goes through OOO_IQPL's LUT RAM, so Vivado cannot tell that `fused` is always 0. The "compare with the ALU's result" path stays in EX.
- D2's class of paths is gone (renaming −0.85 ns, DS register +1.01 ns): D2's delay was mostly fusion's fields.

**The clr reaches the issue queue's select output**
OOO_IQ gives `iss_bm` as `bm & ~clr`, but every receiver (the RR stages, MDUP) applies `& ~clr` again as it registers, and the kill compare does not need it (a checkpoint being cleared is never the one restored). That `~clr` pulls EX's clr into the select's output path.

**Proposals (both small)**
1. Gate EX's fused path with the fusion parameter: with `KINDS` 0, `fused` is a constant and the compare reads s1 / s2 alone (about 10.5 ns).
2. Take `~clr` out of `iss_bm`.

**What to fix after that**

| Class | Slack |
|---|---|
| the CSR unit's result into the register file | −2.68 ns |
| a load's data into the register file (5.14's completion in M) | −2.40 ns |
| the privilege level into TRAP / D$ / LSU | −2.10 / −1.60 / −0.96 ns |
| the fetch buffer's loop | −0.14 ns |

Size went down by only 650 LUTs (part of fusion's logic remains). The overrun is 9.6k / 10.4k / 11.1k.

Prompt 128 is logged in PROMPT.md, in this commit.
<!-- /answer -->

## 129. 2026-11-02 00:48:35 JST

```text
Yes, both
```

<!-- answer -->
**Claude Code's answer**

Both are fixed, pushed as 289cc2a.

**1) The fused path gated by the core's parameter**
- OOO_CORE has `FUSE_KINDS` (OOO_FUSE's `KINDS`) and `FUSE_AB` (its ALU + branch bit). Every use of a pair after D2 is gated by `FUSE_AB`: the fused compare's `br_fused`, the next pc and target after the ALU half, the ROB's `disp_fused` and length, the trace's pair.
- With fusion off, `fused` is a constant and EX's compare reads s1 / s2 alone.
- Yosys: OOO_CPU 49,106 → 46,768 LUT cells (−2,338). The fused compare, its selects and the pair's adders were larger than expected.

**2) `~clr` out of the issue queue's `iss_bm`**
- The issued µop's mask is the entry's as it is. Every receiver applies `& ~clr` as it registers it or only compares it with kill, so behavior is unchanged.
- The clr from EX no longer enters the select's output path.
- tb_iq now expects "the mask before that cycle's clr". Two unit mutations added (M381, M381b).

**Tests**
- CoreMark's cycles are exactly unchanged, as expected for two changes that do not alter what the core does.
- run_core.sh and the 28 unit tests (tb_iq on 7 seeds) pass, with no new lint warning.
- Core mutations: all 91 detected; unit mutations: 346 detected. The B5a mutations set aside follow the gated lines.

**Please rerun Vivado.**

```bash
synth_ooo.bat OOO_CPU
```

Expected: an unfused branch's misprediction at about 13.4 ns, with the clr after it only going into the masks' flip-flops; about 1.5k fewer LUTs; the worst paths moving to the classes seen behind last time (the CSR result and a load's data into the register file, the privilege level, the fetch buffer). When done, ask me to check the results.

Prompt 129 is logged in PROMPT.md, in this commit.
<!-- /answer -->

## 130. 2026-11-02 01:51:38 JST

```text
The Vivado rerun has finished.
```

<!-- answer -->
**Claude Code's answer**

**The whole core meets 50 MHz.** WNS is +0.159 ns with no failing endpoint. This is the first time a whole-core out-of-context run has closed timing (mmRISC-2's core had +0.002 ns under the same conditions). Recorded in Plan/OOC 27.9 and UARCH's budget table, pushed as cfac2ee.

| | 1st run | 3rd run | **4th run** |
|---|---|---|---|
| OOO_CPU | 35,961 LUTs | 37,421 LUTs | **36,445 LUTs** |
| OoO engine | 26,178 | 27,485 | **27,042** |
| WNS | −5.716 ns | −7.362 ns | **+0.159 ns** |
| Failing endpoints | 15,202 | 2,596 | **0** |

**Paths with little margin**
- **+0.159 ns:** CORE_CSR's privilege level (`priv_r`) → the checks of a completing µop (CSR legality, ECALL's cause) → the write enables of the ROB's exception and cause bits (25 levels). All of the 20 worst are of this kind.
- **+0.79 to 0.98 ns:** EX's compare → the clr from EX → OOO_CTRL's checkpoint masks (34 levels).
- **+1.13 ns:** the issue queue.
- **+1.42 ns:** the fetch buffer's loop.
- Nothing else is below +1.5 ns.

**Size is what is left for G1**
- Over budget by 9.1k / 9.9k / 10.6k. The whole chip is about 62k LUTs in the middle estimate (the 52k ceiling + 9.9k), 98 % of the device. About 80 % is what routes, so it does not fit as it is.
- The "about 64k" of the earlier analysis (27.2) was miscalculated; with the same "ceiling + overrun" it is about 61k, corrected too (f770b71).
- Candidates to cut:
  - **Reserve levers:** L10, B4 / B5.
  - **The core's own logic:** about 4.7k that was in no per-block run, as the first analysis showed.
  - **ROB:** 3,717 LUTs with eight completion ports; the mispredicted branches' two could share EX's.
  - **D$:** 6,046 LUTs.
  - **Front end:** 7,831 LUTs.

Prompt 130 is logged in PROMPT.md, in this commit.
<!-- /answer -->

## 131. 2026-11-02 20:41:54 JST

```text
Thank you for all this study. Here I want to make an important change of plan.

(1) The FPGA's logic capacity is short now, and reducing logic for it keeps us from the performance we want. If this goes on, working hard on a superscalar out-of-order design loses its meaning, I think. So I want to use a larger FPGA.

(2) The FPGA chip to use now is the Xilinx XC7A200T-1SBG484C, twice the size of the XC7A100T designed for so far. The FPGA board changes to the Digilent Nexys Video. The technical information on that FPGA and board is in Ref in the local repository.
Do not push this Ref to the remote repository.

(3) For logic at the size of the XC7A200T, review the micro-architecture anew so that, as a CPU core, it comfortably exceeds 6.0 CoreMark/MHz with -O2.

(4) The FPGA board changes, but in the end I want BusyBox and Debian 13 to boot from a micro SD card, and Ethernet to connect. The micro SD card should work plugged directly into socket J3 on the board, without a PMOD. Ethernet's PHY chip changes to the RTL8211E. The JTAG/cJTAG debug interface should be brought out on the board's PMOD connector JA as before. Consider the switches and LEDs following the previous use. Let us consider 50 MHz as before for the operating frequency.

(5) First, sort out what has to be done for this change of plan, and put the order of work together. I think it divides broadly into these 3 steps:
- Review the architecture and RTL of the CPU core and related functions, and reach the performance.
- Review the peripheral logic and fit it to the new FPGA board.
- Prepare Linux (BusyBox and Debian) and boot it.

(6) With this change of plan, also make a large review of the documents as a whole.

(7) Point out any problems or concerns. In particular, I want to know any concerns about the new FPGA board early, to go ahead with the purchase.
```

<!-- answer -->
**Claude Code's answer**

I sorted out the order of work and the concerns for the change of plan, and rewrote the documents (pushed as d90ef38). `Ref/` is in `.gitignore`, and I confirmed it is not on the remote. All the numbers are from the model or estimates; the RTL's function has not changed, and nothing has been tried on the board.

**Conclusion: I propose 3-wide.** Comparing configurations in the model set to today's core (g14 `-O2`; the RTL value is from today's RTL being about 0.94 of the model):

| Configuration | Model | RTL expected |
|---|---|---|
| Today's core (2-wide) | 5.805 | 5.50 (measured) |
| 2-wide, everything but fusion | 6.07 | 5.7 |
| 2-wide, everything with fusion | 6.37 | 6.0 |
| **3-wide proposal** | **7.17** | **about 6.7** |

- **The limit of 2-wide:** larger ROB and IQ hardly help; it cannot reach "comfortably above 6.0".
- **The proposal:** 3 full ALUs + LSU, 4 issues, IQ 16, ROB 32, LQ / SQ 12, 8 checkpoints, TAGE M.
- **Size:** about 84k LUTs for the whole chip, 62 % of 134,600 (the ceiling is 80 %). The blocks from mmRISC-2 can stay at full size.
- **The limit is now timing:** the same -1 speed grade; about twice the logic but not faster, and today's 2-wide core has only +0.159 ns.

**Order of work (`Doc/STRATEGY.md` section 5)**
1. **The core:** freeze the configuration with the decode group's boundary in the model; a queue between decode and rename; the width as a parameter (first 2-wide with no cycle changed, then 3-wide); the real I$ / L2; MMU, FPU, interrupts, debug. Gates: RTL `-O2` ≥ 6.5 with real caches, Linux booting in simulation.
2. **The board (in parallel when it arrives):** first mmRISC-2, known to work, for DDR3, SD on J3, Ethernet, JTAG on JA, then mmRISC-3. This differs from your order (board after core), and I recommend it because it separates the board's problems from the new core's.
3. **Linux:** OpenSBI, device tree, BusyBox, Debian 13, Ethernet. Gates: the 120-minute stress test, `-O2` above 6.0 on the board under Linux (working target 6.2).

The switches, LEDs and JA assignments are in `Doc/BOARD.md` sections 7 and 8. SW2, SW3 and JA's positions stay; with no RGB LEDs, the status moves to LD0 to LD3.

**To check before ordering**

| # | Concern | What to do |
|---|---|---|
| 1 | **Lead time:** 11 weeks, or a 70-week factory lead time, are listed | Check stock with Japanese distributors |
| 2 | **Power:** 12 V, at least 3 A, not USB; distributors list a supply with US / EU plugs | Check it is in the box and rated for 100 V |
| 3 | **The other end of Ethernet:** LiteEth's RGMII is 1 Gb/s only | A 1000BASE-T port is needed (check your setup; a small gigabit switch solves it) |
| 4 | **Cooling:** I could not confirm a heat sink from the documents | Ask the seller (there are solder points for a fan) |
| 5 | **microSD position:** J3 is on the underside | The board is lifted to change cards; stand-offs help |

The free Vivado ML Standard covers the XC7A200T; no licence to buy.

**Design concerns**
- **DDR3 (the most important):** mmRISC-2 ran DDR3-400, below JEDEC's minimum. The Nexys Video has 4 possible DDR3 parts, and the same is not guaranteed on all. I recommend LiteDRAM at 100 MHz (DDR3-800) with the CPU staying at 50 MHz.
- **Switch and button voltage:** VADJ defaults to 1.2 V, but LiteX's platform says `LVCMOS25`, which would read a high as low. `LVCMOS12` it is.
- **SD:** `SD_RESET` must be low to power the slot. LiteSDCard handles it.
- **JTAG:** JA3 (AB20) is a configuration dual-purpose pin, but an output, which suits TDO. The 200 Ω series resistor (for below 10 MHz) is within TCK's 10 MHz too.
- **Risks of 3-wide:** whether it closes at 50 MHz, and whether the RTL falls further behind the model. Fusion stays off for now. Measured at each step, with the stores' split and 2 LSU ports in reserve.

**Documents**
- New: `Doc/BOARD`, `Plan/model/g200t.sh`
- Rewritten: `Doc/STRATEGY`, `README`
- Revised: `Doc/UARCH` (section 0 and 4.5), `Plan/CORE`, `Plan/OOC`
- Kept as history: the old strategy moved to `Plan/STRATEGY_A100T`; `Plan/REDUCE` and `Plan/ISSUES` of the Arty era say so at the top.

`synth_ooo.tcl` now targets the XC7A200T. **Even before the board arrives**, this shows the build time and memory on the larger device:

```bash
synth_ooo.bat OOO_CPU
```

**To decide (`Doc/STRATEGY.md` section 7)**, my recommendations: 3-wide; 6.0 measured on the board under Linux as before; the board brought up first with mmRISC-2; LiteDRAM at 100 MHz; Ethernet 1 Gb/s only; fusion stays off.

Prompt 131 is logged in PROMPT.md, in this commit.
<!-- /answer -->

## 132. 2026-11-02 21:02:12 JST

```text
With this FPGA's size, can it be extended from 2 issues to 4 issues?
Also, LiteX seems to support the Nexys Video board, so please consider making use of those resources too.
```

<!-- answer -->
**Claude Code's answer**

**By area alone, 4-wide also fits on the XC7A200T. But 4-wide alone hardly speeds things up, and the real question is whether 50 MHz holds.** LiteX supports the Nexys Video, so it becomes the base on the board's side. Recorded in `Doc/STRATEGY` 4.1 and `Doc/BOARD` sections 2 to 4, pushed as dff98d9.

**On 4-wide (4-issue)**
A note on terms: today's core renames 2 and issues 3 a cycle (2 ALUs + LSU). The earlier proposal **already issues 4** (3 ALUs + LSU) and renames 3. Rename and dispatch width matter more than issues: 4 issues with 2 dispatched stays at 6.04. "4-wide" below means 4 renamed, dispatched and committed.

| Configuration | Model `-O2` | RTL expected | Chip LUTs (estimate) | Needs besides the width |
|---|---|---|---|---|
| **3-wide (proposal)** | **7.17** | **6.7** | 84k, 62 % | |
| 3-wide + 2 LSU ports | 7.46 | 7.0 | 92k, 68 % | D$ with 2 ports |
| 4-wide (3 ALUs + LSU, the proposal's sizes) | 7.22 | 6.8 | 88k, 65 % | Almost no gain |
| 4-wide (4 ALUs + LSU, IQ 24, ROB 48) | 7.45 | 7.0 | 96k, 71 % | Fetch limits it |
| 4-wide (3 ALUs + 2 LSU) | 7.75 | 7.3 | 102k, 76 % | D$ with 2 ports |
| 4-wide (4 ALUs + LSU, 6 decoded, 32-byte fetch) | 7.97 | 7.5 | 105k, 78 % | I$ 32 bytes wide |
| 4-wide (4 ALUs + 2 LSU, 6 decoded, 32-byte fetch) | 8.60 | 8.1 | 115k, **85 %** | Both; over the 80 % |

- **Area:** fits up to the ceiling of about 107k; the full version exceeds it. The 4-wide estimates are rougher than 3-wide's.
- **Effect:** 4-wide alone gives +0.7 to 3.8 %. It pays only with a wider fetch and a second LSU port, each a large piece of work.
- **Timing (unmeasured):** rename's dependence checks in a cycle go from 1 to 6, the bypass from 3 sources to 6, select from 3 ports to 5 or 6. Today's 2-wide has only +0.159 ns.

**I recommend building 3-wide first.** It reaches the goal with a margin, and with the width as a parameter the way to 4-wide stays open. After gate S1-B (RTL `-O2` ≥ 6.5 with real caches), in order of measured effect: 2 LSU ports (+4 %), then 4-wide.

This shows the timing of a 24-entry issue queue right away (with today's 3 ports):

```bash
synth_ooo.bat OOO_IQ 20.0 1 N=24
```

**Making use of LiteX**
With the local LiteX, the stock target with Rocket, SD and Ethernet generated its Verilog, constraints and Vivado script (generation only; no Vivado, no board). The memory map is mmRISC-2's, main RAM 512 MiB from 0x8000_0000.

**This changes the plan in two points.**
1. **A first check (step 2.0):** the stock SoC (Rocket) as it is, to check BIOS, memory test, SD and TFTP, and as a Linux reference. The Vivado run needs no board. The order is stock SoC → mmRISC-2 → mmRISC-3.
2. **The DDR3 recommendation changes:** last time LiteDRAM alone at 100 MHz. Now **all of LiteX at its default 100 MHz (DDR3-800), the CPU alone at 50 MHz**, using LiteX's AXI clock crossings in the CPU's wrapper. The stock target is used almost as it is, and the new logic is in one file. Peripherals at 100 MHz and the crossing's DRAM latency are to be measured.

**Other parts available:** `xadc.py` (temperature and voltage, useful for the cooling concern); `spiflash4x` + LiteSPI (boot from flash); `i2c` (MAC address from the EEPROM); `icap.py` (reconfiguring from software); `fan` + `pwm.py` (if a fan is fitted).

**Not used as they are:** `LVCMOS25` on switches and buttons (to `LVCMOS12`); `--eth-dynamic-ip` (tried: it conflicts with the default `eth_ip`, and the target has no `--eth-dhcp`; the Arty's is added to our target); `LedChaser` taking all LEDs; SD pins without timing constraints.

The list is in `Doc/BOARD.md` section 2.

Prompt 132 is logged in PROMPT.md, in this commit.
<!-- /answer -->

## 133. 2026-11-02 21:21:41 JST

```text
Is aiming for 100 MHz on the CPU core a large risk?
```

<!-- answer -->
**Claude Code's answer**

**Yes, the risk is large. And not only technically: it conflicts with the goal of "-O2 above 6.0 CoreMark/MHz" itself.** 100 MHz needs a longer pipeline; performance per second rises, but CoreMark/MHz falls below 6.0.

The 3-wide proposal with a longer pipeline in the model (g14 `-O2`; the stage counts are estimates from measured paths):

| Clock | Pipeline | Model /MHz | RTL expected /MHz | CoreMark/s |
|---|---|---|---|---|
| **50 MHz** | The proposal | **7.17** | **6.7** | **337** |
| 66.7 MHz | Decode +1, redirect +1, load 3, mul 3 | 6.28 | 5.9 | 394 |
| 100 MHz (best) | Fetch, decode, RR +1, load 3, mul 4 | 6.01 | 5.65 | 565 |
| 100 MHz (likely) | + fetch +1, load 4 | 5.35 | 5.0 | 503 |
| 100 MHz (worst) | + ALU 2 cycles | 4.33 | 4.1 | 407 |

**Why the risk is large**
- **The period must halve.** The whole core is 19.8 ns today, 82 % of it routes. Alone: the full ALU 18.5 ns, the front end 19.1, the LSU with D$ 18.7, the CSR unit 16.5, the issue-queue loop 12.8 (10 entries). Almost no large block is under 10 ns. These are at a 20 ns target, so what Vivado did not squeeze may shorten; 3-wide makes them harder.
- **mmRISC-2's assets are 50 MHz designs.** Its CPU_CORE has only +0.002 ns at 50 MHz. The premise of reusing the caches, MMU, FPU, CSR, L2 goes; they need new pipelines and verification.
- **The loop that decides IPC is at stake.** If "bypass + add + wakeup-select" does not fit in 10 ns and the ALU takes 2 cycles, that alone costs 23 %.
- **Outside examples are not easy either.** NaxRiscv, built for Fmax, gives 5.02 CoreMark/MHz at 155 MHz on the fastest-grade Artix-7 (RV32, about 13k LUTs). Ours is the slowest grade, RV64, about 3 times the size.

**Recommendation**
**Keep 50 MHz as the target.** The CPU's clock is separate from LiteX's (`Doc/BOARD.md` section 4), so raising it later is just the MMCM's setting. Measure Fmax at each step, and once Linux runs, raise it as far as it closes without changing the pipeline. CoreMark/MHz is basically kept (the DRAM latency grows in cycles; that part is measured).

**If what matters is performance per second (CoreMark/s) rather than CoreMark/MHz, that is different.** As the table shows, 100 MHz could reach up to 1.7 times 50 MHz. Then all of step 1's design changes, so it should be decided now.

Recorded in `Doc/STRATEGY.md` 4.2, the model's results in `Plan/model/results/g200t.txt`. The model has a new `lat_alu` option for the ALU's latency. Pushed as 7bcf0b6; prompt 133 is logged in PROMPT.md.
<!-- /answer -->

## 134. 2026-11-02 21:29:10 JST

```text
It is challenging, but I want to design aiming for 4-issues at 100 MHz. Please review the micro-architecture.
```

<!-- answer -->
**Claude Code's answer**

I redesigned the micro-architecture for 4-issue at 100 MHz (pushed as c16b57c). **In the model `-O2` gives 6.90 CoreMark/MHz, in RTL about 6.5 is expected, so about 650 CoreMark/s**, which reaches the goal of 6.0. These numbers are a model and estimates; 10 ns is yet to be measured. The core's RTL function has not changed (only a `FUSED` parameter in the OOC wrapper).

#### The proposed configuration
I read "4-issue" as **4 renamed and 4 issued a cycle**. With rename left at 3, the 100 MHz pipeline stays at 5.85, below the goal.

| Item | Today | Proposal |
|---|---|---|
| Clock | 50 MHz | **100 MHz** |
| Fetch, decode | 16 B, 4 instructions | **32 B, 6 instructions**, with a decoded-instruction queue |
| Rename, dispatch, commit | 2 | **4** |
| Scheduler | Unified 10, 3 issues | **ALU queues 8 × 3, memory queue 12: 4 issues** |
| ALU | 1 full + 1 limited | **3 full** |
| ROB / LQ, SQ / checkpoints | 24 / 8 / 6 | **48 / 16 / 12** |
| Load-use / multiply | 2 / 2 cycles | **3 / 4 cycles** |
| Store | Issued with its data | **Split into address and data** |
| Predictor | TAGE S, uBTB 8 | **TAGE M, uBTB 16** |

The pipeline is about 4 stages longer (stage by stage in `Doc/STRATEGY.md` 4.3). Fusion stays off.

#### The design's thinking
- **Distributed schedulers.** A unified queue of 24 is 1.7 % better, but its wakeup-select loop cannot be expected to fit in 10 ns.
- **mmRISC-2's assets are kept in half-rate islands.** The FPU, division and `mulh`, CSRs, the page-table walker, L2 and debug run at 50 MHz from the same MMCM. Only the L1 hit paths are redone.
- **At the same 100 MHz as LiteX.** The memory bus needs no clock crossing.

#### Size
About 98k LUTs for the chip (73 %). **At 100 MHz the ceiling is taken as 75 %**, so the margin is small; a second LSU port or a fourth ALU only if timing and the ceiling allow. The engine's 59k or so is a rough value with nothing measured yet, more than twice today's 27.0k.

#### The five loops that decide it
| Loop | If it fails |
|---|---|
| Wakeup + select (1 cycle) | **−20 %** (ALU 2 cycles, a redesign) |
| Bypass + ALU (1 cycle) | **−20 %** |
| Load (load-use 3) | −7.9 % at 4, −15 % at 5 |
| Rename of 4 (2 stages) | about −1 % |
| Fetch buffer's boundaries (1 stage) | about −1 % |

The first two are life or death. All measurements so far have a 20 ns target, so the real limit at 10 ns is not known yet.

#### An honest view of the risk
- **The work is close to a new core.** Every stage, block and test changes, and part of the RTL so far remains. Knowledge and the verification environment carry over.
- **If 100 MHz does not close, the clock comes down.** Without changing the pipeline, 90 MHz gives 585 and 75 MHz 488 CoreMark/s (337 for 3-wide at 50 MHz).
- **Measurement decides whether to go on (gate S1-A).** The lower the clock, the less this deep pipeline pays, so going back to 75 MHz, or 50 MHz and 3-wide, is decided there.

#### What I would like next
Before the rework, measure today's blocks on the XC7A200T at a 10 ns target (step 1.0). It needs no RTL change and no board.

```bash
synth_ooo.bat t100
```

Results go to `output/<top>_T10` (20 ns results are not overwritten). The ALU is measured without the fused compare (`FUSED=0`). The bat's new branch has not been run yet, so tell me if an error appears, and ask me to check when it ends. With that result I go on to harnesses of the new loops alone (step 1.1).

Recorded in `Doc/STRATEGY.md` (rewritten), `Doc/UARCH.md` sections 0 and 4.5, `Plan/model/g100.sh`. `Doc/BOARD.md` and the README follow. The model has options for distributed schedulers and 2-cycle ALU operations. Prompt 134 is logged in PROMPT.md.
<!-- /answer -->

## 135. 2026-11-02 22:40:54 JST

```text
synth_ooo.bat t100 has finished.
Yes, "4-issue" is 4 renamed and 4 issued.
```

<!-- answer -->
**Claude Code's answer**

I checked the results of `synth_ooo.bat t100`. **Nothing measured refutes 100 MHz, but nothing proves it either**: what was measured is today's 2-wide blocks, not the new design. "4-issue = 4 renamed + 4 issued" is now recorded as confirmed in the documents.

#### Results (XC7A200T, 10 ns target)

| Block | Loop | Register-to-register slack | Path (at the 20 ns target) | In the new design |
|---|---|---|---|---|
| Full ALU | 2 | **−0.66 ns** | 10.6 ns (18.5) | Rare operations in 2 cycles |
| ALU1's functions only | 2 | +2.34 ns | 7.7 ns | A guide to the room for the above |
| Issue queue (10 entries, 3 ports) | 1 | **−1.95 ns** | 11.8 ns (12.8) | Queues of 8 with one select |
| LSU + D$ | 3 | **−2.66 ns** | 12.6 ns (18.7) | Split into M1 / M2 |
| Rename (2 µops) | 4 | +1.04 ns | 8.6 ns (11.7) | 4 µops in 2 stages (not measured) |
| Fetch buffer | 5 | **−3.31 ns** | 13.3 ns (16.9) | Split the stage |
| uBTB (8 entries) | **6 (new)** | **−2.04 ns** | 11.9 ns (12.9) | 16 entries wanted |
| Whole front end | | **−4.79 ns** | 14.3 ns (19.1) | More stages |
| Decode | | +0.36 ns | 9.0 ns (12.1) | Grows to 6 instructions |
| ROB (2 wide) | | +1.03 ns | 9.0 ns | Grows to 4 wide |

#### What it says
- **The good news:** the 20 ns results were far from the limit. The full ALU above all went from 18.5 ns to 10.6 ns, 0.66 ns short.
- **The biggest worry is the issue queue.** It only went from 12.8 ns to 11.8 ns, with 83 % of the path in routes. If this loop does not fit it costs −20 %, so it is measured first.
- **The uBTB is a new worry.** It is 2 ns short even at 8 entries, half of the proposal's. I added an option to the model that puts a 1-cycle bubble on each taken branch.

| uBTB | Model CoreMark/MHz | Against the proposal (6.901) |
|---|---|---|
| 16 entries, bubble | 6.435 | **−6.8 %** |
| 8 entries, no bubble | 6.660 | −3.5 % |
| 4 entries, no bubble | 6.400 | −7.3 % |

  The bubble's loss is close to that of a load-use of 4 (−7.9 %), so the deciding loops went from five to six.

#### Cautions
- **Alone is not the whole chip.** At 20 ns too, the whole core was about 1 ns slower than its worst block.
- **A tighter target costs area.** The blocks that miss grew 5 to 15 % (uBTB +15 %, fetch buffer +11 %, front end +10 %). The engine's estimate of about 59k (52k to 66k) must absorb that inside the 75 % ceiling.

#### Next
Gate S1-A cannot be judged yet. Next is step 1.1, harnesses of the new loops alone, in this order:

1. The queue of 8 with its wakeups
2. The ALU with the new bypass sources
3. A uBTB of 16
4. M1 / M2 with block RAM
5. Rename of 4 µops
6. The split fetch buffer

When the first harness is ready I will ask you for a Vivado run again.

Recorded in `Plan/OOC.md` 28.1 and `Doc/STRATEGY.md` 4.3, 4.5, 5, 7 (both with Japanese versions). The model's results are in `Plan/model/results/g100.txt`. Pushed as bcb313d; I confirmed Ref is not on the remote.
<!-- /answer -->

## 136. 2026-11-02 22:53:27 JST

```text
I want to keep the 100 MHz target and CoreMark/MHz as far as possible.
Please build the queue-of-8 harness.
```

<!-- answer -->
**Claude Code's answer**

I built the queue-of-8 harness `OOC_SCHED` and pushed it (b711731, a383236). **The model gives 6.870 CoreMark/MHz, within −0.4 % of the proposal's 6.901.** Timing and size are still expectations until the Vivado run.

#### The method
Rather than shrink today's issue queue's worst path (11 levels) to 8 entries, I took the tags out of the loop with a **dependency matrix**. I wrote `OOO_SCHED`, the first step of the RTL for the new core (ALU queues 8 entries × 3, memory queue 12). A wakeup crosses queues, so the 4 are measured together.

| | Today's `OOO_IQ` | `OOO_SCHED` |
|---|---|---|
| Selects in the loop | 2, chained | 1 |
| Wakeup | Tag compared with every source | One column of wait bits cleared |
| Tag compare | Every cycle, in the loop | Once, at dispatch |
| Read at the grant | Sources, destination, mask | Nothing (a cycle later, from a register) |
| Levels | 11 | **6 to 8 (expected)** |

So as not to assume what the matrix buys, a tag-compare version with the same cycles (`MATRIX=0`) is measured with it.

#### The effect on CoreMark/MHz
What building it requires went into the model (`-O2`).

| Condition | Result |
|---|---|
| A µop of latency 2 or more keeps its entry until its column clears | 6.908 (no loss) |
| 2 writes a queue | 6.895 (6.816 with 1, so 2 is taken) |
| **All, with the real steering (by how full the queues were in the last cycle)** | **6.870 / 7.378 / 6.644 (`-O2` / most optimization / g13)** |

With RTL at about 0.94 of the model as usual, that is about 6.46, above the gate's 6.3. Queues of 10 give only +0.3 %, so 8 stays.

#### Verification
- **Tests:** both versions against an independent reference for 400,000 cycles, no mismatch. About 330,000 back-to-back issues, 77 % across queues. The cycles of the two versions are identical.
- **Bug injection:** all 60 detected (M382 to M443). Three things were found and fixed on the way:
  - A branch of the age matrix that cannot happen (removed)
  - Fields the test bench never varied (stimulus added)
  - `mutate.py` counting a mutation that does not compile as "detected" (now shown as NOT APPLIED)

#### Request
Please run this on the Windows side:

```bash
synth_ooo.bat sched
```

Results go to `output/OOC_SCHED_T10_MATRIX1` and `_MATRIX0`. It is a new harness, not yet through Vivado once, so tell me if an error appears.

The worst path may be dispatch (`disp`) rather than the loop itself: steering, the choice of a free entry, dependences in a group and the write all fall in one stage. Then dispatch can take a stage (6.842 in the model, −0.4 %).

#### A point to confirm
The existing 346 + 91 mutations may also include some where a build failure was counted as detected. If needed I rerun them all to check.

Recorded in `Plan/OOC.md` 28.2 and `Doc/STRATEGY.md` (both with Japanese versions), the RTL in `OOO_SCHED.sv`. The core is still `OOO_IQ`; the existing core's behaviour is unchanged.
<!-- /answer -->

## 137. 2026-11-03 00:12:05 JST

```text
Yes, recheck
```

<!-- answer -->
**Claude Code's answer**

The result of the recheck: **no mutation that failed to build had been counted as detected.** The `synth_ooo.bat sched` results that had arrived, however, are hard: the worst path is dispatch, and the size is about twice my estimate.

#### The recheck of the bug injections
- **Unit (`mutate.py`):** with failed builds excluded, the whole list was run again: all 406 detected, no failed build, none not applied. The older 346 were all real detections.
- **Core (`mutate_core.py`):** it already counts a failed build apart as `BUILD FAILED`, so it has no such problem and was not rerun. Its existing result is 91 of 91 detected.

#### The first results of `OOC_SCHED` (target 10 ns)

| Version | LUTs | Register-to-register slack | Levels | Worst path |
|---|---|---|---|---|
| Dependency matrix | **7,969** | **−10.34 ns** | 24 | 20.3 ns (route 83 %), `oc` → `rv` |
| Tag compare | 9,186 | −8.06 ns | 18 | 18.0 ns (route 85 %), `oc` → `rv` |

- **The worst path is dispatch.** All ten worst paths of the matrix begin at `oc` (an entry's occupied bit). The free-count test, the sequential decision over 4 slots, the choice of entry, dependences within a group and the write all fall in one stage, and that does not fit.
- **The wakeup-select loop's own slack is still unknown.** The class report after place and route stopped on an error in my Tcl (a list of more than 500 cells, and cell names that did not match).
- **The size estimate was wrong too.** I estimated 3.5k to 4.5k without the payload; the measurement is 7,969 LUTs, above the budget of 6.5k with the payload. I most underrated the tag compare at dispatch and the muxes from slots to ports.

#### Next
Whatever the loop gives, dispatch is to be redesigned:

1. Steering and the choice of entries in a stage of their own, without the sequential decision per slot (one more stage costs −0.4 % in the model).
2. The producer's entry from a table by tag rather than a compare against 36 entries.

Which of matrix and tags to keep I would rather decide with the loop's slack in view. The corrected Tcl only reads the finished runs' checkpoints, with no new place and route.

```bash
synth_ooo.bat schedrpt
```

Results go to `summary_loop.txt` in `output/OOC_SCHED_T10_MATRIX1` and `_MATRIX0`. This branch of the bat has not been run yet either, so tell me if an error appears.

Recorded in `Plan/OOC.md` 28.3 (with a Japanese version), pushed as 7b71d06. Ref is not on the remote.
<!-- /answer -->

## 138. 2026-11-03 01:02:25 JST

```text
Schedrpt finished
```

<!-- answer -->
**Claude Code's answer**

I checked the results per class. **The dependency matrix's loop came down to 7 levels, so the matrix stays.** Whether it fits in 10 ns is not proven yet, however: with dispatch as the worst path the loop cannot be measured properly.

#### Results per class (slack in ns, levels)

| Class | Dependency matrix | Tag compare |
|---|---|---|
| **`loop`**: request → grant → request | **−2.43, 7 levels** | **−4.90, 18 levels** |
| `wake`: request → wait cell / ready bit | −0.93, 4 levels | −4.28, 15 levels |
| `free`: occupied bits → the block | −10.34, 24 levels | −8.06, 18 levels |
| `steer`: the queue order → the block | −8.75, 22 levels | −7.27, 17 levels |
| `disp`: the slots' registers → the block | −8.61, 22 levels | −7.25, 17 levels |
| `kill`: kill and clr → the block | −1.13, 6 levels | −1.18, 8 levels |
| `issue`: the grants' registers → out | +2.32, 4 levels | +3.31, 4 levels |

#### What it says
- **The levels are as expected.** Today's `OOO_IQ` has 11, tag compare at this size 18, the matrix 7. The tag version's 18 include the dispatch snoop, but in logic delay alone the matrix has 1.39 ns against 2.69 ns.
- **I take −2.43 ns not to be the loop's limit.** Of the 12.37 ns path, 10.99 ns is route, 5.25 ns of it one net, a column's clear (fan-out 38). With dispatch 8 ns worse, Vivado does not get round to improving the loop, I think. That is a guess, to be confirmed by measuring after dispatch is fixed.
- **Dispatch misses by more than 8 ns from all three of its starting points.** Steering and the write do not fit in one stage, and I take this to be the main cause of the size too (7,969 LUTs), though with one module the breakdown is not available yet.

#### Next (redesigning dispatch)
1. **Split it.** Steering and the choice of entries in a stage of their own, deciding from registered free information without a sequential decision per slot. The model's loss is −0.4 % for one more stage (6.842).
2. **Fewer tag compares.** Replace the compare against 36 entries (8 sources' worth) with a table by tag or the like, deciding by comparing areas.
3. **Dispatch as a module of its own**, so that the report per block shows what dispatch and the matrix each cost.

Then a further `synth_ooo.bat sched` will show whether the loop fits in 10 ns and the size in the budget of 6.5k.

Recorded in `Plan/OOC.md` 28.3 (with a Japanese version), pushed as 2c6bc0e.
<!-- /answer -->

## 139. 2026-11-03 01:15:31 JST

```text
Yes, redesign dispatch
```

<!-- answer -->
**Claude Code's answer**

Dispatch is redesigned and pushed (3087363). **The model gives 6.829 CoreMark/MHz, −1.0 % against the proposal's 6.901.** It is −0.6 % against the last 6.870, but at the usual 0.94 of the model the RTL would give about 6.42, above gate S1-B's 6.3. Timing and size are to be confirmed by the next Vivado run.

#### What changed
Dispatch is now a module of its own, `OOO_SDISP`, so that the size can be read per block.

| What was in one stage | Now |
|---|---|
| Occupied bits → free entries → go | The first free entry of each bank, chosen the cycle before, **in registers** |
| Slots' decisions in sequence | A slot's bank does not depend on whether older slots go |
| A mux of 4 slots at each entry | **A queue is 2 banks (even and odd entries), one write each**: no mux at the entry |
| Tag compare through to `rv` in one stage | **S1:** up to the tag compare, then a register. **S2:** port select, wait cell, row, `rv` |

#### CoreMark/MHz (model)
| Step | `-O2` / most optimization / g13 |
|---|---|
| The last version | 6.870 / 7.378 / 6.644 |
| Banks | 6.866 / 7.386 / 6.645 (no loss) |
| **As built** (a freed entry reused a cycle later, the queue order from 2 cycles before) | **6.829 / 7.320 / 6.604** |
| For reference: reuse 2 cycles later | 6.789 (why the grant stays in the free-entry path) |
| For reference: queues of 10 | 6.862 (+0.5 % for 1.36 times the wait cells: not taken) |

#### What changed from the last proposal
- **The table by tag is dropped.** Worked out, with a way to tell stale entries it costs about what the tag compare does (288 compares), and it would bind the free list to banks.
- **The tag-compare version is out of the RTL.** Its results stay in `output/OOC_SCHED_T10_MATRIX0`.

#### Assumptions and what is not verified
- **No stage is added, by assumption.** S1 runs alongside renaming's R2 and S2 is the existing DS. Whether rename of 4 can share go is for loop 4's harness; if not, a stage more gives 6.801.
- **The size estimate is about 5k LUTs.** The last estimate was off by 2, so a direction only.

#### Verification
- **Tests:** steering, banks and free entries against the reference model, 3 seeds, no mismatch.
- **Bug injection:** 93, all detected (M382 to M477, replacing the last list). The first round found 3 redundant conditions (removed), a flush with slots valid that the bench never drove (added) and 1 mutation that did not compile (fixed).

#### Request
Please run this on the Windows side; the results go to `output/OOC_SCHED_T10`.

`synth_ooo.bat sched`

What to read: 1) whether `loop` fits in 10 ns (its real value, out of dispatch's shadow); 2) the classes `s1`, `s2`, `ff`; 3) `u_disp` and the total LUTs (budget 6.5k with the payload).

Recorded in `Plan/OOC.md` 28.4 (with a Japanese version); the RTL is `OOO_SDISP.sv` and `OOO_SCHED.sv`. The core still uses `OOO_IQ`.
<!-- /answer -->

## 140. 2026-11-03 13:28:04 JST

```text
Sched finished
```

<!-- answer -->
**Claude Code's answer**

**`OOC_SCHED` meets 10 ns: register to register +0.056 ns, 5,353 LUTs.** A great improvement on the last −10.3 ns and 7,969 LUTs, and loop 1 is within reach of gate S1-A. But this is the block alone, without the payload or a core around it. Recorded and pushed (4a2c9ab).

| | First run | This run |
|---|---|---|
| Physical LUTs | 7,969 | **5,353** (−33 %; my estimate was about 5k) |
| Register to register | −10.336 ns, 24 levels | **+0.056 ns, 9 levels** |
| `loop` (request → grant → request) | −2.429, 7 levels | +0.208, 9 levels |
| `wake` (request → wait cell) | −0.927, 4 levels | +2.036, 5 levels |
| `s1` (the slots' registers → the block) | −8.612, 22 levels | +0.233, 9 levels |
| `ff` (free entries, queue order → the block) | −8.752, 22 levels (then `steer`) | +0.329, 9 levels |
| `s2` (S2's registers → the block) | not separate | +1.032, 7 levels |
| `free` (a request → the first free entries) | defined differently, no comparison | +1.909, 9 levels |
| `kill` (kill, clr → the block) | −1.126, 6 levels | +2.747, 4 levels |
| `issue` (the grants' registers → out) | +2.321, 4 levels | +4.504, 4 levels |

As guessed last time, the problem was dispatch. The dependency matrix stays.

#### Two corrections
- **`u_disp`'s figure is not the size of dispatch.** I said last time that this would show it apart, but its 4,825 LUTs include the matrix's logic: the wait cells alone need 1,296 LUTs and the rest of `u_sched` has only 531. Synthesis rebuilds the hierarchy, so only the total means anything. No decision depends on the breakdown now, so I do not ask for a run to separate it.
- **The worst path was in none of the classes I had defined.** It runs from the non-speculative flag `nsf` through the request and grant back to `rv`. `report_sched.tcl` now has a class `guard` (from the next run).

#### What is not confirmed
- **The real margin is still unknown.** Vivado stopped improving once the target was met. 84 % of the worst path is route, with only 1.57 ns of logic. The core needs this margin to keep 10 ns.
- **The payload is not in.** About 1.1k LUTs remain of the budget of 6.5k. With one writer per bank it should be possible as LUT RAM, but it is not designed yet.
- **Whether go can be shared with rename of 4 is not confirmed.** `s1` is at +0.233 ns now, and what rename adds before go comes out of it. A stage more takes the model from 6.829 to 6.801.
- **The other 5 loops are not measured with their new design.**

#### Request
To measure the margin I added a run asking for 8.5 ns. Please run it on the Windows side; the results go to `output/OOC_SCHED_T8.5`.

`synth_ooo.bat sched85`

What to read: how near it gets to 8.5 ns, and the slacks of `guard` and `loop`.

Loop 2 (bypass + ALU) can proceed alongside this run. I will not edit `synth_ooo.bat` while it runs.

Recorded in `Plan/OOC.md` 28.5 (Japanese in `Plan/OOC_J.md`); `Doc/STRATEGY.md` 4.5 and 5 updated.
<!-- /answer -->

## 141. 2026-11-03 13:58:24 JST

```text
Yes, loop 2
```

<!-- answer -->
**Claude Code's answer**

Loop 2 (bypass + ALU) is built in the new design and pushed (250f9f7). **The model is 6.823 CoreMark/MHz, −0.1 % from 6.829 after the dispatch redesign.** The tests pass and all 78 injected bugs are detected. Timing and size are unmeasured; the next Vivado run will tell.

#### The result of `sched85` (the run you did first)
`OOC_SCHED` against 8.5 ns: **WNS −0.776 ns, so about 9.3 ns**, about 0.7 ns in hand. At the 50 MHz (20 ns) target the core ran about 1 ns slower than its worst block, so this is not comfortable. The paths are close together (`loop` −0.776, `ff` −0.742, `guard` −0.702, `s1` −0.633), so no single fix settles it; reread at step 1.6.

#### Which operations stay in 1 cycle
With a class per operation in the trace, what CoreMark uses is narrow. This replaces the assumed "rare operations". Taking counts, `rev8`, `orc.b`, rotates, min / max, `bset` / `bclr` / `binv`, `bext`, shifts by a register to 2 cycles on queue 0, and `jalr` to queue 0, gives 6.823 / 7.315 / 6.599 (rv64gc 5.898); the −0.1 % is all from `jalr`. `slli` stays as the first lever if timing is short: no loss in CoreMark with Zb, but −5.7 % on rv64gc, Debian's default. These are CoreMark's numbers; other programs will see the 2-cycle operations.

#### What was built
`OOO_ALUF` (shifts by an immediate only, left by the same funnel), `OOO_EXU` (pc and immediates into the operand register in RR2, EX's mux of 5, decoded controls, 3 registers per result, `OOO_ALU` for the 2-cycle operations), `OOO_PRF2` (LVT in RR1, banks in RR2), and the harness `OOC_EXU`, which includes the 80 × 64 register file with 4 writes and 8 reads.

#### Verification
`tb_exu`: 1.5 million cycles through each of the 3 source paths; it found a real bug in the first version (a µop flushed in RR2 left its result to be ORed onto port 0), fixed. `tb_prf2`: no mismatch. Bug injection M478 to M556: 78 of 78 detected; one that did not build was fixed and detected, one equivalent was removed.

#### Not verified
Not yet through Vivado. No size estimate given; the register file should be the largest part. The harness leaves out the SQ, what is behind the multiplier and MDU, M2's delay before `ld_d`, and branch masks.

#### Request
Please run `synth_ooo.bat exu`; results in `output/OOC_EXU_T10`. Read `loop` first, then `sel`, `ctl`, `oper`, then `rf`, `lvt`, `tags`, `snoop`, `write`, and the total LUTs.
<!-- /answer -->

## 142. 2026-11-03 15:49:27 JST

```text
exu has finished.
```

<!-- answer -->
**Claude Code's answer**

**`OOC_EXU`'s first result is WNS −0.356 ns at 10 ns (about 10.4 ns), 15,731 LUTs.** The main cause of the delay was the levels behind the adder, so I rebuilt the RTL without changing the model and pushed it (9f96fdb, dd47a12). Timing and size of the rebuilt RTL are not measured yet.

#### Result
`loop` −0.356 (14 levels, port 1 to port 0, through `addw`'s sign extension); `rare` −0.338 (9 levels, through `OOO_ALU`, 8.65 ns of routes); `sel` −0.188; `oper` −0.037; `write` +0.035 (fan-out 654, 9.4 ns of route alone); `tags` +0.438; `lvt`, `ctl`, `rf`, `flag`, `snoop` +1.057, +1.288, +1.374, +1.518, +2.772.

Size: `OOO_EXU` 7,703, `OOO_PRF2` 8,027; 1.1k over the 14.6k of `Doc/UARCH.md`, all of it the register file. Of the worst path's 10.2 ns, 4.3 ns are after `sum[31]`. A 64-bit add is not the limit: the whole carry chain still has +2.05 ns to the flags.

#### Changes (the model stays 6.823)
1. The ALU's last level is one LUT per bit: 1 LUT from the sum to the register, 2 for a word's sign (was 4).
2. Port 0's other results go in earlier, inside the ALU, so its extra LUT after the ALU is gone.
3. Tag and valid are kept apart for comparisons and for the write.
4. The register file's banks are 64 + 16, not one memory of 80: LUT RAM expected from 5,504 to about 4,160.

`rare` itself unchanged; if the next run shows it is real, a longer latency on queue 0 is the cheap answer, at no cost in CoreMark but seen by other programs. Not done.

#### Verification
Benches `tb_exu`, `tb_prf2`, `tb_alu2` PASS. `-Wall` clean on the changed modules and harness lines. Bug injection M478 to M571: 92 of 92 detected.

**Correction:** commit 9f96fdb's record said "all 93 detected", which was wrong: M524 came back undetected and the same command had already pushed before I read it. M524 (`rv` not cleared by a flush) is equivalent in today's structure, since `rv` only gates comparisons and no µop reads a flushed tag. It was removed and the record corrected in dd47a12. The write's clear is M570, detected.

#### Request
Please run `synth_ooo.bat exu9`; results in `output/OOC_EXU_T9`. 9 ns because at 10 ns improvement stops once met, and the core adds about 1 ns; the target, as for the scheduler, is about 9.3 ns. Read `loop`, `rare`, `tags`, `write` and the total LUTs.
<!-- /answer -->

## 143. 2026-11-03 16:11:33 JST

```text
exu9 has finished.
```

<!-- answer -->
**Claude Code's answer**

`OOC_EXU` at 9 ns reached **WNS −1.674 ns (about 10.7 ns), 13,207 LUTs**: still 1.4 ns from the target of about 9.3 ns. I rebuilt the 3 slowest parts and pushed them (5275859). Timing and size of the rebuilt RTL are not measured yet.

#### Result
`rare` −1.674 (min / max compare, then a select of fan-out 64); `sel` −1.285 and `loop` −1.120 (`sraiw`'s sign through the funnel, then a fan-out of 96); `oper` −1.122; `write` −0.896 (write address, no logic, 9.2 ns of route); `tags` −0.207; `ctl` +0.117; `flag` +0.324.

`rare` was real; the 64-bit add reaches the flags at 8.7 ns, so the shifter is what is long, not the adder. LUT RAM came out at exactly 4,160, `OOO_PRF2` from 8,027 to 5,661, together with `OOO_EXU` 1.4k under `Doc/UARCH.md`'s 14.6k.

#### Changes
1. The shifter is a rotation and a mask, with the fill not going through the rotation. No change in the model.
2. `slt`: from 3 LUTs after the carry out to 1.
3. New `OOO_ALUR` for the slow operations in 2 stages, **latency 3 instead of 2**. Queue 0 gets a latency-3 field in `OOO_SCHED`.
4. Each read port has its own write address, 9 sets with the LVT's, 288 FF more.

#### A point for you to decide
Latency 3 costs nothing in CoreMark (6.823 / 7.315 / 6.599, rv64gc 5.898), as those operations do not run there. **In other programs shifts by a register and so on take 3 cycles**, and the model cannot say how much that matters. I put it in following the priority on 100 MHz and CoreMark; it can be revisited when Linux runs.

#### Verification
`tb_exu`, `tb_prf2`, `tb_sched` PASS. `-Wall` clean. Bug injection: all of `OOO_SCHED`'s and M478 to M609, 185 of 185 detected, every line read. One bench gap fixed: M530 (a flushed `jalr` leaves its link) was only ever detected by chance; the RTL was right.

#### Request
Please run `synth_ooo.bat exu9` and then `synth_ooo.bat sched85`, since `OOO_SCHED` changed too. If `loop` is still short the next lever is Zba's change of `a`; `slli` out of EX is now worth less.
<!-- /answer -->

## 144. 2026-11-03 17:38:39 JST

```text
exu9 and sched85 have finished.
```

<!-- answer -->
**Claude Code's answer**

**Loop 2 (bypass + ALU) meets its target.** `OOC_EXU` at 9 ns: WNS −0.163 ns (about 9.2 ns), 12,472 LUTs, model still 6.823. `OOC_SCHED`, on the other hand, went from about 9.3 ns to about 9.9 ns after a change of 8 FF. I read most of that as placement noise but cannot prove it yet, so I asked for 2 more runs.

#### `OOC_EXU` (1.5 ns better than the 10.7 ns before)
`sel` −0.163, `loop` −0.156 (15 levels: selection, `a`, Zba's LUT, carry, `slt`, bit 0); `oper` +0.023; `write` +0.375 (now the data, not the address); `tags` +0.814; `flag` +0.906; `rare1` +0.962; `rare` +1.177; `lvt`, `ctl`, `rf`, `snoop` +0.989, +1.177, +1.937, +2.264.

None of the prepared levers was needed: `slli`, Zba, `srli` stay in 1 cycle. `OOO_EXU` 5,971 (of which `OOO_ALUR` 1,178), `OOO_PRF2` 6,500, 2.1k under the 14.6k estimate, though the harness has no multiplier or resolution. Still one block alone: the core will make it slower.

#### `OOC_SCHED`
`s1` −1.400, `ff` −1.310, `guard` −1.239, `loop` −0.997, `free` +1.440 (was −0.223); 5,868 LUTs (was 5,397). The worst paths end in the memory queue, which the change does not touch, and `free` improved with nothing done for it. If that is noise, the 9.3 was one sample too.

#### Change
`wa` removed from `rv`'s inputs: `!wa` is redundant, as a free entry has no `v`. A temporary check never fired, `tb_sched`'s output is byte for byte the same, all 95 mutations of the scheduler are detected.

#### Request
`synth_ooo.bat sched85` and `sched86`, same RTL. Both about 9.3: latency 3 stays. Both near 9.9: latency 4 on queue 0. Far apart: the spread itself is the answer, and the gate needs several runs.
<!-- /answer -->

## 145. 2026-11-03 18:57:07 JST

```text
Done.
```

<!-- answer -->
**Claude Code's answer**

**`OOC_SCHED` reached 9.31 ns and 9.57 ns on 2 placements of one netlist. Latency 3 stays.** Loops 1 and 2, the life-or-death ones, both reach 10 ns as blocks alone. The model stays 6.823 (27ad7ba).

Classes at 8.5 / 8.6 ns: `s1` −0.810 / −0.973, `ff` −0.589 / −0.745, `guard` −0.272 / −0.572, `loop` −0.179 / −0.504, `kill` +0.120 / −0.056, `s2` +0.530 / −0.058; 5,692 / 5,716 LUTs.

#### What it says
- The spread of placement alone is 0.26 ns: synthesis gave the same netlist in both. Differences under about 0.3 ns between single runs mean nothing.
- The `rv` change did what it was for: `loop` is at 8.7 and 9.1 ns; the worst endpoints moved to `aq`, `ff`, `oc`, written by dispatch's first phase.
- Latency 3 costs under 0.3 ns if anything.

**Correction:** I said most of the 9.9 ns was placement noise. That is not borne out: 0.26 ns does not explain 0.6 ns. The rest is either the change or a worse netlist from synthesis; with `rv` changed in the same step they cannot be separated.

#### Where it stands
Scheduler 9.3 to 9.6 ns, EX 9.2 ns (one placement): 0.4 to 0.8 ns in hand, and the core added about 1 ns at 20 ns. Within reach for gate S1-A, not comfortable for the chip; read again at step 1.6. The scheduler's limit is dispatch's first phase, which shares its cycle with rename of 4, so loop 4 decides how far to take it. Noted, not taken: the age bits `aq` can update from `w2` a cycle later, but `ff`, `oc` are about 0.03 ns behind, so a run could not show it.

#### Next
Loop 6, the uBTB of 16: −6.8 % in the model if it fails; today's is −2.04 ns at 8 entries.
<!-- /answer -->

## 146. 2026-11-03 19:00:28 JST

```text
Yes, uBTB
```

<!-- answer -->
**Claude Code's answer**

I built loop 6's uBTB as a new design, `OOO_UBTB2`, and pushed it (338ad20). **Not 16 entries but 3 ways of 32 sets in LUT RAM (96 entries). If the timing holds, the model goes from 6.823 to 6.889 (+1.0 %).** Timing and size are not measured yet.

#### What the model says
The model's uBTB was ideal: all in one set, LRU. I measured again with sets and round robin, as a real design has them.

| uBTB | `-O2` | most optimization | g13 | rv64gc |
|---|---|---|---|---|
| 16, one set, LRU (the proposal so far) | 6.823 | 7.315 | 6.599 | 5.898 |
| 16, one set, round robin | 6.794 | 7.326 | 6.589 | 5.896 |
| 16, 4 sets of 4 | 6.797 | 7.312 | 6.531 | 5.890 |
| 48, 16 sets of 3 | 6.879 | 7.414 | 6.618 | 5.910 |
| **96, 32 sets of 3** | **6.889** | **7.416** | **6.650** | **5.917** |
| 128, 32 sets of 4 | 6.905 | 7.422 | 6.654 | 5.921 |
| 2,048, LRU (for scale) | 6.915 | 7.427 | 6.667 | 5.928 |

- **Reading:** sets cost almost nothing, and capacity is worth more than associativity. In LUT RAM a depth of 32 costs the same as 16, hence 3 ways of 32 sets.
- **Optimism in the figures:** the model has exact tags and immediate training. The real ones will be lower.

#### The design
Today's 8 entries take 12 levels and 11.9 ns: all tags compared, parcel priority, the entry's choice, the AND-OR of all targets in series, each growing with the entries.

- **Only 3 compares:** distributed RAM is read by set, so 3 tag compares instead of 16, and the target's AND-OR has 3 inputs.
- **Order in the block:** 3 bits per set say which way comes first, computed at the write. No parcel compares or priority in the path; `sel` is one LUT.
- **Tag:** no longer folded, removing the first LUT of today's path.
- **Predicted taken:** one bit in the RAM, computed when the counter changes.
- **Next address:** redirect, stall, the stack's top and the sequential address are handled before the last LUT; only the target's way is late.
- **Reset:** none for the table, only its initial state. A stale entry is a misprediction checked at F2.

Counted, 7 to 8 levels are expected. The size is unknown until the run: about 180 LUTs of RAM by counting, plus logic; today's 8 entries are 567 LUTs, 505 FF.

#### Verification
- **Bench `tb_ubtb2`:** 800,000 cycles against a reference table of 3 ways, 32 sets, no mismatch: 510,000 predicted taken, 55,000 returns, 220,000 multiple hits, 240,000 fills, with tag aliases mixed in.
- **Bug injection:** M610 to M645, all 36 detected. Every line was checked before the commit.
- **Lint:** `-Wall` has no warnings on the block's and the harness's lines.
- **Model table:** no earlier row changed.

#### Not confirmed
**This run measures the loop alone, not joining it to the core.** `OOO_UBTB2` assumes `redirect`, `redirect_pc`, `stall`, `ras_top` come from registers.

The harness does that, but today's `OOO_FETCH` drives them from logic (`be_redirect || ovr`, `!acc`). A registered `stall` is a cycle late, so it may cost. I will design it with step 1.4's 32-byte fetch.

#### Request
Please run the following on Windows. It asks for 9 ns for the same reason as loop 2. The results go to `output/OOC_UBTB2_T9`.

```bash
synth_ooo.bat ubtb
```

To read: `idx` (the main path from the index through the RAM), `tag`, `in`, `out`, `upd`, and the total LUTs. If short, the levers in order: 16 sets (same size, −0.1 %), a shorter tag, fan-outs.

The record is section 28.11 of `Plan/OOC.md` (Japanese `Plan/OOC_J.md`). `Doc/STRATEGY.md` 4.2, 4.5, 5 (and Japanese) are updated too. The RTL is `OOO_UBTB2.sv`.
<!-- /answer -->

## 147. 2026-11-03 20:17:40 JST

```text
ubtb has finished. Please check it.
```

<!-- answer -->
**Claude Code's answer**

**`OOC_UBTB2` meets 9 ns (WNS +0.124 ns, about 8.9 ns reached). 96 entries stay, and none of the levers is used.** For this block alone, the model's 6.889 / 7.416 / 6.650 / 5.917 stands. The record is pushed (7076ffb), with 0 `Ref/` files on the remote.

#### Against today's uBTB
Twelve times the entries, and smaller and faster than today's 8.

| | `OOO_UBTB`, 8 entries (10 ns asked) | `OOO_UBTB2`, 96 entries (9 ns asked) |
|---|---|---|
| Slack | −2.037 ns | **+0.124 ns** |
| Levels of the worst path | 12 | 8 |
| LUTs after routing | 567 | **378** (190 logic + 188 LUT RAM) |
| FF | 506 | 53 (and 184 of the harness) |

#### By path

| Class | Slack | Reached | Levels |
|---|---|---|---|
| `upd` (the update) | +0.124 | 8.88 ns | 8 |
| **`idx` (the loop)** | **+0.361** | **8.64 ns** | 8 |
| `tag` | +1.278 | 7.72 ns | 7 |
| `out` | +1.897 | 7.10 ns | 7 |
| `in` (from a redirect) | +4.231 | 4.77 ns | 1 |

#### What it says
- **As estimated:** 8 levels against 7 to 8 expected, 188 LUTs of RAM against about 180.
- **8.88 ns is not the limit:** Vivado stops improving once the target is met, so it could be faster. It is within the block's 9.3 ns even with the placement spread of 0.26 ns, so no rerun at a tighter period is needed.
- **The worst path is the update, not the loop:** `s_up`'s index with a fan-out of 313, through the compare into the set's order bits. If it ever matters the update can take 2 cycles, at the cost of training a cycle later. Not needed now.
- **The loop is as designed:** `pi_q` → RAM → compare → `hit` → `sel` → target → last LUT, nothing else in it.

#### The earlier worry, updated
The joining may be easier than I feared. `in` has 4.2 ns to spare at 9 ns, so some logic could stand in front of `redirect` and `stall`.

- **Probably fine:** `be_redirect` and `acc`.
- **To watch:** `ovr`, the compare at F2.
- **Not measured:** this run had no logic there, so this is an estimate. Step 1.4 measures it.

#### Where it stands (all blocks alone)

| Loop | Block | Reached |
|---|---|---|
| 1 | `OOC_SCHED` | 9.3 and 9.6 ns (`loop` 8.7 and 9.1) |
| 2 | `OOC_EXU` | 9.2 ns |
| 6 | `OOC_UBTB2` | 8.9 ns (`idx` 8.6) |

The core added about 1 ns at 20 ns, so all 3 are within reach of 10 ns, though loop 1's margin remains small.

Left in step 1.1: M1 / M2 with block RAM (loop 3), rename of 4 (loop 4), the fetch buffer split (loop 5). I recommend loop 3 next, in order: failing it means a load-use of 4 or 5, −7.9 % to −15 %, the largest loss among those left.

The record is section 28.12 of `Plan/OOC.md` (Japanese `Plan/OOC_J.md`); `Doc/STRATEGY.md` 4.2, 4.5, 5 (Japanese `Doc/STRATEGY_J.md`) are updated too.
<!-- /answer -->

## 148. 2026-11-03 20:58:33 JST

```text
Yes, loop 3
```

<!-- answer -->
**Claude Code's answer**

I built loop 3 as a new design, `OOO_LSU2`, and pushed it (df5dae9). Timing is not measured yet. **While building it I found the model about 2.4 % optimistic. You need to decide how stores go.**

#### The model's error: what splitting stores assumed
The proposal's split stores (+3.8 %) assumed that a load finding a store without its data just waits for the data.

But `OOO_SCHED` wakes dependents at a fixed time, with no cancel, so that load can only replay at its commit. In CoreMark this happens about once in 270 instructions.

| A store's data | `-O2` | most optimization | g13 | rv64gc |
|---|---|---|---|---|
| Model so far (no replays) | 6.889 | 7.416 | 6.650 | 5.917 |
| The same with replays | **5.767** | 6.199 | 5.614 | 4.984 |
| Not split | 6.320 | 6.903 | 6.129 | 5.568 |
| A µop, replays, no wait table | 5.588 | 6.041 | 5.435 | 4.939 |
| **Proposed: the data a µop on queue 2, a wait table of 64 bits** | **6.726** | **7.234** | **6.484** | **5.797** |

- **What is in it:** the data as a µop costs −1.5 %, the wait table −0.6 %, queue 2 alone −0.2 %.
- **The wait table:** a load that replayed waits for older stores' data from then on. As in the Alpha 21264. Replays go from about 11,000 to 11. 64 bits take one LUT.
- **Against the targets:** RTL about 6.32 at × 0.94. Just over the gate's 6.3, under step 1.2's "model ≥ 6.8".
- **Work left:** stores cracked in 2 µops, `OOO_SDISP` changed. Loop 1 needs another run, and the way from queue 2 to the SQ is to come.

Given the aim of keeping CoreMark/MHz, I recommend this.

#### What I built
RR2, E, M1, M2, M3, load-use 3 cycles, D$ still 16 KB.

- **Alignment in M1:** in each way, before the way is known. M2 is a tag compare and a 5-input AND-OR, 4 ways + SQ.
- **SQ:** searched in M1 by the page offset alone, the physical tag checked in M2. Its data in LUT RAM, 88 LUTs by estimate in place of 1,024 FF.
- **No waiting for the hit:** `ld_nv` goes out whatever the hit.
- **Tries:** through RR2 in free cycles, so no mux in E and no fill path.
- **Drain:** a pipeline of its own on the second copy of the tags, so loads and stores never wait for each other.
- **DTLB:** 32 sets of 2 ways in LUT RAM, 2 compares.

#### Verification
- **Bench `tb_lsu2`:** 600,000 cycles each physical and translated, every load's value against program order, no mismatch.
- **Design faults it found:**
  - A try dropped by a recovery cleared its wait, and the load was lost.
  - Tries by number starved a store.
- **Bug injection:** M650 to M706, all 48 detected, every line read. Those missed along the way were handled by closing a bench gap, removing unneeded logic from the RTL, or dropping those that change only the time.
- **Lint:** `-Wall` clean on the block's and harness's lines.

#### Not confirmed
- **`done_id`:** trying the µop just answered first is not proved. Without it the bench stopped once, but I could not reproduce that on purpose, so it has no mutation. It stays as a guard against a livelock.
- **Not in the harness:**
  - the miss handler (ports only)
  - what is not cacheable, AMO, LR, SC
  - the victim's read
  - PMP with translation off
  - the fan-out of the result registers' other sinks

#### Request
Whatever you decide on stores, please run the following on Windows. The load path is the same either way. Results go to `output/OOC_LSU2_T9`.

```bash
synth_ooo.bat lsu2
```

To read: `e_ram`, `dat`, `cam`, `hit`, `fwd`, then the rest and the total LUTs. Today's `OOC_LSUDC` was −2.66 ns in one stage, 7,989 LUTs with the miss logic.

The record is section 28.13 of `Plan/OOC.md` (Japanese `Plan/OOC_J.md`), the model's table `g100.txt`. `Doc/STRATEGY.md` 4.2 (and Japanese) marks stores as awaiting the author.
<!-- /answer -->

## 149. 2026-11-03 22:17:57 JST

```text
tsu2 [lsu2] has finished. I accept the store proposal.
```

<!-- answer -->
**Claude Code's answer**

**`OOC_LSU2` meets 9 ns (WNS +0.898 ns, about 8.1 ns reached), the widest margin of the loops so far.** The store proposal is recorded and in the scheduler, pushed (a59f9fc). The scheduler's timing has to be measured again.

#### Loop 3 (I read "`tsu2`" as `lsu2`)

| Class | Slack | Reached | Levels |
|---|---|---|---|
| **The tags to the result** | **+0.898** | **8.10 ns** | 7 |
| `hit` (the physical tag to the result) | +1.344 | 7.66 ns | 7 |
| `cam` (the search of the SQ) | +1.363 | 7.64 ns | 6 |
| `fwd` (the SQ's data to the result) | +1.513 | 7.49 ns | 5 |
| `drain` | +1.673 | 7.33 ns | 6 |
| `tlb` | +2.094 | 6.91 ns | 5 |
| `e_ram` (EX's mux, the adder, the arrays' address) | +2.124 | 6.88 ns | 5 |
| `dat` (the data to a way's alignment) | +2.513 | 6.49 ns | 3 |

- **Size:** 2,053 LUTs (with 248 LUT RAM), 1,335 FF (and 1,346 of the harness), 4 RAMB36 and 8 RAMB18.
- **Against today's:** `OOC_LSUDC` is −2.657 ns at 10 ns, 7,989 LUTs, but with the miss logic (5,460 LUTs in `DCACHE`), so the sizes do not compare directly.
- **Levels:** about as counted.
- **No rerun needed:** 8.1 ns is a ceiling, well inside the 9.3 ns aimed at.
- **The `tag` report:** it said "no cells", as Vivado moved `m2_t` into the block RAM's output register. Same cycles. `report_lsu2.tcl` is corrected.
- **Not in yet:** the miss handler, what is not cacheable, the other sinks of EX's mux and `ld_d`, `sd_data` straight from EX's mux. What they cost is not known.

#### The stores decision
Reflected in `Doc/STRATEGY.md`. The model is 6.726 / 7.234 / 6.484 / 5.797, RTL about 6.32, 632 CoreMark/s.

**Two points bear on the targets.**
- **Gate S1-B (RTL ≥ 6.3):** only 0.02 in hand.
- **Step 1.2 (model ≥ 6.8):** no longer met. I did not change the figure, only noted 6.73. Changing it is the author's call.

#### The scheduler's change
`OOO_SCHED` and `OOO_SDISP` have a kind for queue 2 alone (`disp_kind` 3), the data µop's mark (`disp_sd`), and marked loads (`disp_wl`). The row's cells exist already, so the loop itself does not grow.

But the new terms are in dispatch's S1, the limit of `OOC_SCHED`, so it has to be measured again.

- **Bench `tb_sched`:** 443,860 issued, 28,355 data µops, a marked load held by one 20,545 times, no mismatch.
- **Bug injection:** all 102 of `OOO_SCHED` and `OOO_SDISP` detected, every line read. M710 to M716 are new; M445, whose text changed, was fixed and run again.
- **Lint:** `-Wall` clean on blocks and harness.

The crack into 2 µops at decode, the wait table itself and the way from queue 2 to the SQ are not built yet; they come with steps 1.3 and 1.4.

#### Request
Please run the following on Windows. The results overwrite `output/OOC_SCHED_T8.5`; the last ones stay in git.

```bash
synth_ooo.bat sched85
```

To compare with the last 9.31 ns (`loop` 8.7 ns); up to 0.26 ns is placement's spread. If that holds, next is loop 4 (rename of 4), which the store's 2 µops bear on too.

The record is section 28.14 of `Plan/OOC.md` (Japanese `Plan/OOC_J.md`).
<!-- /answer -->

## 150. 2026-11-03 23:00:59 JST

```text
sched85 has finished.
```

<!-- answer -->
**Claude Code's answer**

**With the data µop in, `OOC_SCHED`'s timing is no worse (WNS −0.563 ns, about 9.06 ns reached).** The store proposal holds in loop 1 too, and the model's 6.726 is the value of the design as it stands. The record is pushed (8f99928).

| Class | With the data µop (8.5 ns) | Before (8.5 ns) | Before (8.6 ns) |
|---|---|---|---|
| **Reached** | **9.06 ns** | 9.31 ns | 9.57 ns |
| `s1` | −0.563 | −0.810 | −0.973 |
| `guard` | −0.560 | −0.272 | −0.572 |
| `ff` | −0.467 | −0.589 | −0.745 |
| `loop` | **−0.186** | −0.179 | −0.504 |
| `kill` | +0.200 | +0.120 | −0.056 |
| `s2` | +0.279 | +0.530 | −0.058 |
| LUTs after routing | 5,707 | 5,692 | 5,716 |

- **Cost:** only 15 LUTs and 5 FF in the block.
- **Not an improvement:** the 0.25 ns between 9.06 and 9.31 is within placement's spread of 0.26 ns. It is another netlist too, and `guard` got 0.29 ns worse.
- **Loop 1 now:** still 9.1 to 9.6 ns, `loop` itself 8.7 to 9.1 ns.
- **The worst path:** still dispatch's S1 into the age bits. The lever noted in 28.10 (updating the age bits from `w2`) is still unused.

#### Where it stands (all blocks alone)

| Loop | Block | Reached |
|---|---|---|
| 1 | `OOC_SCHED` | 9.1 to 9.6 ns (`loop` 8.7 to 9.1) |
| 2 | `OOC_EXU` | 9.2 ns |
| 3 | `OOC_LSU2` | 8.1 ns |
| 6 | `OOC_UBTB2` | 8.9 ns |
| 4 | Rename of 4 | not started |
| 5 | The fetch buffer split | not started |

The core added about 1 ns at 20 ns, so all 4 are within reach of 10 ns. Loops 1 and 2 have the smallest margin.

I recommend loop 4 next. The store's 2 µops bear on rename's width, so they can be designed together. Today's `OOC_RENAME` has +1.04 ns at 10 ns with 2 µops, and 4 µops have not been measured.

The record is section 28.15 of `Plan/OOC.md` (Japanese `Plan/OOC_J.md`).
<!-- /answer -->

## 151. 2026-11-03 23:11:08 JST

```text
Yes, loop 4
```

<!-- answer -->
**Claude Code's answer**

I built loop 4 as a new design, `OOO_RENAME2`, and pushed it (20b579b): 4 µops renamed in 2 stages. **The model is 6.722, about the same as the 6.726 before.** Timing is not measured yet.

#### Where the design starts
`OOO_SDISP`'s S1 is in R2 and compares the physical sources and new registers from registers, so these must be known at the end of R1. So R1 does all of renaming, and R2 is little but registers.

| Item | Choice | Why |
|---|---|---|
| R1 | RAT read, dependences among the 4, new registers, RAT write | 5 levels by count |
| R2 | What S1 does not take stays in its slot; R1 moves when it is empty | No mux of 4 on about 170 bits |
| Busy bits | None | `OOO_SDISP` compares |
| Free list | A ring of 64 places for 48 registers, 4 banks of LUT RAM | A group needs one port a bank; about 32 LUTs by estimate |
| Checkpoints | LUT RAM, 269 bits × 12, at most 2 a group | About 360 LUTs and a read mux in place of 3,200 FF and a mux of 12 |
| Restore | 2 cycles (the RAT, then undoing the group's younger µops) | No mux added on the RAT; the front end is at least 8 stages behind, so no loss |

#### The model (checkpoints a cycle)

| A cycle | `-O2` | most optimization | g13 | rv64gc |
|---|---|---|---|---|
| Any number | 6.726 | 7.234 | 6.484 | 5.797 |
| **2 (chosen)** | **6.722** | **7.234** | **6.487** | **5.797** |
| 1 | 6.697 | 7.182 | 6.438 | 5.731 |
| A checkpoint ends its group | 6.543 | 7.074 | 6.322 | 5.685 |
| Any number, rename in 3 stages | 6.698 | 7.203 | 6.459 | 5.777 |

- **Why:** the simplest, ending the group, costs −2.7 %. 1 costs −0.4 % and puts RTL at 6.295, under the gate's 6.3.
- **Value now:** with 2, RTL about 6.32.
- **Lever if short:** rename in 3 stages, −0.4 %.
- **Not in the model:** a group waits when fewer than 8 registers are free. It should happen only with nearly all the ROB writing, but it is not measured.

#### The change in `OOO_SDISP`
What stays in R2 leaves gaps in the slots, so slots may be not valid among valid ones.

That adds inputs to S1, the limit of `OOC_SCHED`, so **`sched85` has to run again**.

#### Verification
- **Bench `tb_rename2`:** 800,000 cycles against its own reference, no mismatch: 605,485 µops, 45,921 groups with 2 checkpoints, 33,116 restores (9,832 at the earliest cycle), 170,063 cycles short of registers.
- **Design faults found:**
  - The next id after 2 checkpoints came from the first.
  - `restore_id + 1`, as in today's `OOO_RENAME`, left a hole and open ids were reused. The restored id now goes next.
- **`tb_sched`:** 76,494 gaps among the slots, no mismatch.
- **Bug injection:** all 30 of `rename2` and 105 of `sched` detected, every line read. M734 was equivalent and removed; M751 showed an enable not needed, removed from the RTL.
- **Lint:** `-Wall` clean on blocks and harness.

#### Not confirmed
- **When `disp_go` arrives:** the harness has 55 % of the period, an estimate from S1's worst path, not a measurement.
- **Not in:** ROB entries, branch masks, the decoded queue before it.
- **`arat`:** still in FF (224), to change if size calls for it.

#### Request
Please run these 2 on Windows. Results go to `output/OOC_RENAME2_T9` and `output/OOC_SCHED_T8.5`.

```bash
synth_ooo.bat ren2
```

```bash
synth_ooo.bat sched85
```

To read:
- **`ren2`:** `go` first (S1 to the state), then `r1`, `read`, `tag`, `rat`, `ck`, `rest`, `cmt` and the total LUTs.
- **`sched85`:** against the last 9.06 ns; up to 0.26 ns is placement's spread.

The record is section 28.16 of `Plan/OOC.md` (Japanese `Plan/OOC_J.md`). Step 1.2's "model ≥ 6.8" is unchanged, with a note "6.72 as built, the author's to change".
<!-- /answer -->

## 152. 2026-11-04 22:09:31 JST

```text
Both finished
```

## 153. 2026-11-04 22:44:12 JST

```text
Try again
```

<!-- answer -->
**Claude Code's answer**

**The 2 results showed a problem, so I redesigned dispatch (ee23252).** `OOC_RENAME2` itself nearly fits, but `disp_go` is later than I estimated, and S1 had got worse, to about 9.95 ns. So steering moved a cycle ahead. Simulation passes; it is not measured in Vivado yet.

#### `ren2` (9 ns asked)
Register to register +0.909 ns (8.09 ns), 3,146 LUTs, 679 FF in the block. Today's 2-µop one is 2,657 LUTs, so widening to 4 µops costs 18 %.

| Class | Slack | Reached | Levels |
|---|---|---|---|
| **`go` (port to state)** | **−0.092** | 4.83 ns after the port | 5 |
| `rat` | +0.909 | 8.09 ns | 5 |
| `rest` | +1.347 | 7.65 ns | 3 |
| `ck` | +1.728 | 7.27 ns | 3 |
| `r1` | +2.359 | 6.64 ns | 5 |
| `read` | +2.580 | 6.42 ns | 5 |
| `tag` | +2.624 | 6.38 ns | 4 |

#### `sched85`: worse, about 9.95 ns
0.89 ns later than the last 9.06 ns, more than placement's spread of 0.26 ns. The cause is `disp_valid` added to the steering last time, to handle gaps in R2.

**My estimate was wrong too.** `disp_go[3]` comes at 70 to 80 % of the period, not 55 %. With the 4.83 ns behind it, `adv` would take about 11 ns and not fit 100 MHz.

#### The answer: steering a cycle ahead
In the cycle before S1, each slot's queue and how many go before it there are chosen into registers (`sq`, `sr`).

- **S1:** the bank is 1 or 2 LUTs from those and the room.
- **`disp_go`:** about 3 levels from registers, by estimate.
- **`wa`:** S1's worst path gets shorter by as much.

| Steering | `-O2` | most optimization | g13 | rv64gc |
|---|---|---|---|---|
| The order 2 old, in S1 (last time) | 6.722 | 7.234 | 6.487 | 5.797 |
| **The order 3 old, chosen again every cycle (chosen)** | **6.709** | **7.229** | **6.465** | **5.757** |
| Queues fixed at R1, not chosen again | 6.502 | 7.002 | 6.261 | 5.597 |

Fixing costs −3 %, so it is chosen again every cycle: a µop stuck on a full queue can move to an emptier one the next cycle.

#### What it does to the targets
**The model is 6.709, RTL at × 0.94 about 6.31, 631 CoreMark/s. Only 0.01 over gate S1-B's 6.3.** If the RTL falls below the model from here, the gate is missed. A lever if short is queues of 10 (6.767 under other conditions), with the effect on loop 1 to measure.

#### Verification
- **Bench `tb_sched`:** 421,091 issued, 76,109 slots not valid among valid, no mismatch.
- **Bug injection:** all 106 of `OOO_SCHED` and `OOO_SDISP` detected, every line read. M778 was equivalent and removed.
- **The last fix:** a type only, for a lint warning; the bench and 5 steering mutations rerun, not all.
- **Lint:** `-Wall` clean on blocks and harness.

#### Not confirmed
- **Choosing again:** the mux `s0_*` is on R2's side and the bench's groups do not stay, so it is not tested until R2 is joined. The harness has it for timing only.
- **`disp_go`'s delay:** 45 % of the period now in `OOC_RENAME2`, also an estimate, to be checked by this `go`.

#### Request
Please run these 2 on Windows, in this order; `sched85`'s `go` checks what `ren2` assumes.

```bash
synth_ooo.bat sched85
```

```bash
synth_ooo.bat ren2
```

To read:
- **`sched85`:** first the new class `go`, whether it is within 45 % of the period; then `s1`, `ff`, `loop` against 9.06 ns.
- **`ren2`:** `go`'s slack and the total.

The record is section 28.17 of `Plan/OOC.md` (Japanese `Plan/OOC_J.md`).
<!-- /answer -->

## 154. 2026-11-04 23:19:50 JST

```text
Both finished
```

<!-- answer -->
**Claude Code's answer**

**Steering a cycle ahead worked. `OOC_SCHED` reaches about 8.91 ns, under 9 ns for the first time, and loops 1 and 4 both hold with no lever used.** The model stays 6.709. The record is pushed (6310715).

#### `sched85` (8.5 ns asked)

| Class | This run | With gaps in S1 | Before gaps |
|---|---|---|---|
| **Reached** | **8.91 ns** | 9.95 ns | 9.06 ns |
| `guard` | **−0.402** | −0.943 | −0.560 |
| `loop` | −0.136 | −0.767 | −0.186 |
| `ff` | +0.001 | −1.290 | −0.467 |
| `s1` | **+0.232** | −1.450 | −0.563 |
| LUTs after routing | 5,710 | 5,808 | 5,707 |

- **What really worked:** the overall 0.15 ns (9.06 to 8.91) is within placement's spread, but `s1`'s 0.8 ns is real. Dispatch is no longer the limit.
- **The limit now:** the loop itself, `guard` 8.90 ns, `loop` 8.64 ns.
- **Harness:** it now includes R2, so this is closer to the real core than before.
- **A path to watch:** `ahead` (the next cycle's steering) has 14 levels and stopped at +0.001 ns. Its margin is unknown; to check when joined to the core.

#### When `disp_go` comes: my estimate was off again
The new class `go` measures about 4.9 ns (58 % of the period), 5 levels. More than the 3 I counted, and the 45 % (4.05 ns) I gave `ren2` last time was too early.

So this `ren2` (WNS +0.289 ns) is optimistic. The block's RTL is the same, so **the one to go by is the earlier run at 55 % (4.95 ns), −0.092 ns, about 9.1 ns.** No rerun needed. The delay in `synth_ooo.tcl` is back at 55 %.

The `go` path had time to spare and was not optimized. It may be faster, but that is not confirmed.

#### Where it stands (all blocks alone)

| Loop | Block | Reached |
|---|---|---|
| 1 | `OOC_SCHED` | 8.9 ns (`loop` 8.6) |
| 2 | `OOC_EXU` | 9.2 ns |
| 3 | `OOC_LSU2` | 8.1 ns |
| 4 | `OOC_RENAME2` | 9.1 ns (register to register about 8.1) |
| 6 | `OOC_UBTB2` | 8.9 ns |
| 5 | The fetch buffer split | not started (today's −3.31 ns at 10 ns) |

The core added about 1 ns at 20 ns, so all 5 are within reach of 10 ns. What joins the blocks is not measured yet.

#### Against the targets
The model is 6.709 / 7.229 / 6.465 / 5.757, RTL about 6.31, 631 CoreMark/s, still 0.01 over gate S1-B's 6.3. Step 1.2's "model ≥ 6.8" is still not met. Whether to change that is the author's call.

#### Next
Only loop 5 is left in step 1.1, then gate S1-A can be decided. Today's fetch buffer had the largest shortfall of the 6 loops (−3.31 ns at 10 ns), so I recommend it next.

The record is section 28.18 of `Plan/OOC.md` (Japanese `Plan/OOC_J.md`).
<!-- /answer -->

## 155. 2026-11-04 23:22:49 JST

```text
Yes, loop 5
```

<!-- answer -->
**Claude Code's answer**

I built loop 5 as a new design, `OOO_FBUF2`, and pushed it (7fc3707). **All six loops now exist.** Its timing is not measured yet. The model is 6.707, and in RTL terms the gate's margin is nearly gone.

#### The design
Today's `OOO_FBUF` is slow for a 15-level loop: head parcel, a window of 8 parcels, the lengths one after another, the count taken, head parcel (−3.31 ns at 10 ns). So **nothing in the loop looks at an instruction any more.**

| Item | Choice | Why |
|---|---|---|
| Boundaries | From F3's predecode (`in_st`) | The chain of lengths leaves |
| F4 | A table of the block's instructions (where, how many) | About 8 levels from registers, by count |
| D1 | The head is an instruction: a count down and a counter per slot | **The loop is 3 levels by count** |
| One block a cycle | What is left of a block goes alone | No second block or window in any path |
| Across 2 blocks | The first half kept in the next block's place 0 | One input more on the slots' mux |
| Rare classes | A block with any gives 1 instruction a cycle | Rare stays out of the count |

#### The model

| Decode | `-O2` | most optimization | g13 | rv64gc |
|---|---|---|---|---|
| 6 across blocks (last time) | 6.709 | 7.229 | 6.465 | 5.757 |
| **One block a cycle (chosen)** | **6.707** | **7.226** | **6.460** | **5.755** |
| 6 across blocks, decode a stage more | 6.681 | 7.198 | 6.440 | 5.738 |

One block costs next to nothing, as a block seldom has more than 6.

**Against the targets:** RTL at × 0.94 about 6.305, 630 CoreMark/s, 0.005 over gate S1-B's 6.3. That 0.94 was measured on today's core and may not hold for the new one. It may well fall under 6.3 in the real thing, so gate S1-A needs a decision.

#### Verification
- **Bench `tb_fbuf2`:** 2 million cycles against the program given, no mismatch: 706,068 blocks, 2,911,760 instructions, 141,020 across 2 blocks, 294,573 cycles with 6.
- **Bug injection:** 31 of M780 to M811 all detected, every line read. M801 was equivalent and removed.
- **Lint:** `-Wall` clean on block and harness.

#### Not confirmed
- **Size:** the slots' muxes of 17 are about 1,150 LUTs by estimate, larger than today's 1,115 in all.
- **`in_st`:** from a register in the harness. Whether `OOO_PREDEC` gives 16 parcels' worth by F3's end is not measured.
- **Rare's cost:** 1 instruction a cycle is not in the model. It tells in FP-heavy code.
- **Not in:** `OOO_FETCH` at 32 bytes, the FTQ, decode of 6, the decoded queue with the store's crack (step 1.4).

#### Request
Please run the following on Windows. Results go to `output/OOC_FBUF2_T9`.

```bash
synth_ooo.bat fbuf2
```

To read: `loop`, `slot`, `tab`, `rare`, `load`, `ram` and the total LUTs. Levers if short: the slots' positions read a cycle ahead, `tab` across F3 and F4.

When it is done all 6 are in, and gate S1-A comes next. Besides the blocks' figures, you will need to decide on the thin 0.94 and step 1.2's "model ≥ 6.8" there.

The record is section 28.19 of `Plan/OOC.md` (Japanese `Plan/OOC_J.md`).
<!-- /answer -->

## 156. 2026-11-04 23:46:45 JST

```text
fbuf2 finished
```

<!-- answer -->
**Claude Code's answer**

**`OOC_FBUF2` meets 9 ns (WNS +0.352 ns, about 8.65 ns reached). All 6 loops now fit under 9.2 ns alone, so gate S1-A can be decided.** Please decide. The record is pushed (97f0a46).

#### `fbuf2`

| Class | Slack | Reached | Levels |
|---|---|---|---|
| Worst (an empty block's test to the RAM's write enable) | +0.352 | 8.65 ns | 5 |
| `tab` | +0.541 | 8.46 ns | 5 |
| `slot` | +1.015 | 7.99 ns | 7 |
| **`loop` (the head's loop)** | **+3.505** | **5.50 ns** | 2 |

2,003 LUTs, 458 FF in the block. Larger than today's 1,115 LUTs for 4 slots, but the 15-level loop is 2 levels now and no longer the limit.

#### All 6 loops (each alone)

| Loop | Block | Reached | LUTs | Today's (slack at 10 ns) |
|---|---|---|---|---|
| 1 Wakeup + select | `OOC_SCHED` | **8.91 ns** (`loop` 8.64) | 5,710 | −1.95 |
| 2 Bypass + ALU | `OOC_EXU` | **9.16 ns** | 12,472 | −0.66 |
| 3 M1 + M2 | `OOC_LSU2` | **8.10 ns** | 2,053 | −2.66 |
| 4 Rename of 4 | `OOC_RENAME2` | **9.09 ns** | 3,143 | +1.04 (2 µops) |
| 5 Fetch buffer | `OOC_FBUF2` | **8.65 ns** | 2,003 | −3.31 |
| 6 uBTB | `OOC_UBTB2` | **8.88 ns** | 378 | −2.04 (8 entries) |

#### For gate S1-A
- **For going on:** all 6 under 9.2 ns, with none of the loops' fallbacks used (such as a load-use of 4).
- **Timing's margin is thin:** the core added about 1 ns, so loops 2 and 4 would be about 10.2 and 10.1 ns, loop 1 about 9.9. Within reach, no margin. That 1 ns itself was measured once, on another design at 50 MHz.
- **The joins are not measured:** the largest worry is `OOC_FE`, −4.79 ns today, the worst of all, and not one of the 6. Then the FTQ, decode of 6, the decoded queue, the ROB at 4 wide, the miss handler.
- **CoreMark/MHz has no margin either:** the model fell from 6.90 to 6.707 as the blocks were built. At × 0.94 about 6.305, about gate S1-B's 6.3. For the goal above 6.0 alone, × 0.895 is enough.

#### My recommendation: go
With these conditions:

1. **Configuration:** frozen as in 28.13 to 28.19.
2. **Step 1.2:** "model ≥ 6.8" changed to "≥ 6.7"; it cannot be met as it is.
3. **Gate S1-B's 6.3:** kept as a working target; the goal above 6.0 judged apart if it is missed.
4. **The fallback to 90 MHz:** stays open with no change of pipeline (567 CoreMark/s), to decide at step 1.6 with the whole core measured.
5. **Next:** by the table it is step 1.2, but first measure the largest unknown, `OOC_FE` (32-byte fetch). If that does not fit, the other results lose their meaning.

With "Not yet", `OOC_FE` alone is measured before freezing. The next work is the same either way; the difference is whether the configuration is frozen now.

The record is section 28.20 of `Plan/OOC.md` (Japanese `Plan/OOC_J.md`).
<!-- /answer -->

## 157. 2026-11-04 23:55:19 JST

```text
Not yet
```

<!-- answer -->
**Claude Code's answer**

I built F3 and F4 as a new block, `OOO_FDEC`, and pushed it with `OOC_FE2`, a harness joining them to F0 and the fetch buffer (4d8e2d6). Simulation passes; timing is not measured yet. **While building it I found the override comes a stage later than the proposal. The model falls to 6.656, RTL about 6.26, under gate S1-B's 6.3.**

#### What I found: the override does not fit in F3
The proposal did predecode, TAGE's decision and the override all in F3. With 16 parcels that is about 18 levels by count, not one cycle. Today's, with 8 parcels and the same chain, is the −4.79 ns path itself. So 2 stages:

| Stage | What | Aim |
|---|---|---|
| F3 | Boundaries, kinds, 16 targets, each compared with where fetch went on | Nothing waits for a decision |
| F4 | Prediction, the first taken, right or wrong from the compares made, the next address | About 8 levels by estimate; F0's last LUT has room |
| Buffer | `in_st` runs past a taken transfer; the late `in_first` only cuts the count | `OOO_FBUF2`'s table does not wait for the decision |
| Stack | Read in F4, moved at its end, the call's address with no adder | Removes the push that was today's worst path |

| Override | `-O2` | most optimization | g13 | rv64gc |
|---|---|---|---|---|
| `override_at` 3 (proposal) | 6.707 | 7.226 | 6.460 | 5.755 |
| **`override_at` 4 (from F4; this design)** | **6.656** | **7.182** | **6.415** | **5.733** |
| `override_at` 5 (F4's decision in a register) | 6.574 | 7.114 | 6.352 | 5.693 |

#### What it does to the targets
- **This design:** RTL at × 0.94 about 6.26, 626 CoreMark/s. 0.04 under gate S1-B's 6.3, above the goal of 6.0.
- **If F4 does not fit:** model 6.574, RTL about 6.18.
- **Margin:** 6.0 needs × 0.90. The difference from today's 0.94 is what is left.

#### Verification
- **Bench `tb_fdec`:** 600,000 cycles against a reference written apart, no mismatch: 352,823 blocks, 194,335 overrides, 17,211 instructions finished in the next block.
- **`tb_fbuf2`:** no mismatch with the late cut (`in_first`).
- **Bug injection:** all 30 of `fdec` and 35 of `fbuf2` detected, every line read. M828, M840, M841 got through at first, so the bench was fixed.
- **Lint:** `-Wall` clean on blocks and harness.

#### Not confirmed
This run answers for today's worst path, not all of `OOC_FE`. Not in the harness:

- The arrays and tag compares of F1 and F2, the I$
- TAGE M itself and its update
- The FTQ
- The requests in flight and the credit

#### Request
Please run the following on Windows. Results go to `output/OOC_FE2_T9`.

```bash
synth_ooo.bat fe2
```

To read: `ovr` (F4's override into F0), `f3`, `cut`, `ras`, `ubup`, `tab`, `loop`, `slot`, `dloop` and the total LUTs. Levers if short: `cnt` into F4, F4's decision in a register (6.574).

When it is done we return to gate S1-A, where you will also need to decide whether to lower gate S1-B's 6.3.

The record is section 28.21 of `Plan/OOC.md` (Japanese `Plan/OOC_J.md`).
<!-- /answer -->

## 158. 2026-11-05 00:32:23 JST

```text
fe2 finished
```

<!-- answer -->
**Claude Code's answer**

**`OOC_FE2` reached about 9.85 ns (WNS −0.849 ns, 5,095 LUTs). That is 5 ns off today's `OOC_FE` of about 14.8 ns, and the path worried about most is gone.** But the core adds about 1 ns, so it is not enough. I made 2 changes that shorten it without costing CoreMark and pushed them (7fc095f). Please measure again.

(An interim message said "S1 is about 9.85 ns in `fe2`"; the figure is for `OOC_FE2` as a whole.)

#### `fe2` (9 ns asked)

| Class | Slack | Reached | Levels |
|---|---|---|---|
| **`ovr` (F4's choice into F0)** | **−0.849** | 9.85 ns | 12 |
| `loop` (F0's own) | −0.817 | 9.82 ns | 9 |
| `f3` (the block to F4's registers) | −0.726 | 9.73 ns | 19 |
| `cut` (F4's choice into the buffer's table) | −0.531 | 9.53 ns | 11 |
| `ras` | −0.378 | 9.38 ns | 8 |
| `ubup` | −0.101 | 9.10 ns | 10 |
| `tab` | +0.381 | 8.62 ns | 8 |
| `slot` | +0.734 | 8.27 ns | 6 |
| `dloop` | +2.992 | 6.01 ns | 2 |

- **`ovr`:** F4's path fits in a cycle, at 12 levels against about 8 estimated.
- **`loop`:** 8.64 ns alone, the same logic. I read it as the effect of placement with the rest; the next run will tell.
- **`f3`:** most of its 19 levels are the boundaries' chain in front of the target compares.

#### The 2 changes

| Change | What | Effect |
|---|---|---|
| A target's form from the bits alone | 32-bit if the parcel before looks like a branch or a jal | The chain leaves the adders and compares |
| A `first_s` for the compare alone | "Right or not" per parcel in a register, a copy of `first` for the compare | By count 2 levels less to `ovr`, away from the fan-out of 55 |

The first gets a target wrong when a 32-bit instruction's second half happens to look like a branch and a 16-bit transfer follows it. Behaviour stays correct: the back end finds it as a misprediction. **The 4 CoreMark builds have 5 such places, none of which runs: 0 in 12.7 million instructions.** So the model stays 6.656. It may occur in other programs.

#### Verification
- **Bench `tb_fdec`:** against a reference with the same rule, no mismatch (352,822 blocks, 194,336 overrides).
- **Bug injection:** all 34 of `fdec` detected, every line read. M850 to M853 are new.
- **Lint:** `-Wall` clean on blocks and harness.

#### Request
Please run the following on Windows. It overwrites `output/OOC_FE2_T9`; this run's results stay in git.

```bash
synth_ooo.bat fe2
```

To compare with the table: `ovr`, `f3`, `loop`, `cut`, above all whether `loop` returns to its value alone.

If it comes down to about 9.3 ns, gate S1-A has what it needs. If not, the next levers are `cnt` into F4 and F4's decision in a register (model 6.574, RTL about 6.18).

The record is section 28.22 of `Plan/OOC.md` (Japanese `Plan/OOC_J.md`).
<!-- /answer -->

## 159. 2026-11-05 00:47:48 JST

```text
fe2 finished
```

<!-- answer -->
**Claude Code's answer**

**`OOC_FE2` is now about 9.5 ns in substance, well down from about 14.8 ns today. But by the sums the whole core would be about 95 MHz, so 100 MHz is not secured.** I still recommend going on. The record is pushed (543b917).

#### `fe2` (9 ns asked)

| Class | This run | Last run | Levels |
|---|---|---|---|
| The path to the history bits | −0.820 | − | 12 |
| **`ovr`** | **−0.518** (9.52 ns) | −0.849 | 13 |
| **`f3`** | **−0.503** (9.50 ns) | −0.726 | 10 |
| `tab` | −0.212 (9.21 ns) | +0.381 | 10 |
| `loop` | −0.139 (9.14 ns) | −0.817 | 9 |
| `cut` | −0.126 (9.13 ns) | −0.531 | 10 |
| `slot` | +0.725 (8.28 ns) | +0.734 | 6 |

- **The 2 changes:** `f3` went from 19 levels to 10, LUTs down by 211 to 4,884, `loop` back by 0.68 ns.
- **The worst path (WNS −0.820):** to the history bits, which need no hurry in F4. Moved a cycle on. Simulated, not measured in Vivado after that; it touches no other path, so I skipped a rerun.
- **In substance:** without the history bits, the worst is `ovr` at about 9.5 ns.

#### An error of procedure
I committed bc7940a before seeing the bug injection's result. My edit had given 2 mutations one id and lost one's text. Fixed and rerun, both detected; `fdec` is all 34 detected. Noted in 543b917 and section 28.23.

#### For gate S1-A

| Block | Alone | With about 1 ns for the core |
|---|---|---|
| F0 to D1 (`OOC_FE2`) | 9.5 ns | 10.5 ns |
| Loop 2 (`OOC_EXU`) | 9.2 ns | 10.2 ns |
| Loop 4 (`OOC_RENAME2`) | 9.1 ns | 10.1 ns |
| Loop 1 (`OOC_SCHED`) | 8.9 ns | 9.9 ns |
| Loop 3 (`OOC_LSU2`) | 8.1 ns | 9.1 ns |

The model is 6.656 / 7.182 / 6.415 / 5.733, RTL about 6.26.

| The whole core at | CoreMark/s | Against the 50 MHz design (337) |
|---|---|---|
| 100 MHz | 626 | 1.9 times |
| 95 MHz | 595 | 1.8 times |
| 90 MHz | 563 | 1.7 times |
| 75 MHz | 470 | 1.4 times |

**The hard part:** 595 at 95 MHz just misses the goal of 600 CoreMark/s. The +1 ns was measured once, on another design at 50 MHz, and TAGE M, the I$, the FTQ, the ROB and the decoded queue are not measured.

#### My recommendation: go
Above about 54 MHz this configuration beats the 50 MHz design, and nothing so far argues for another. With:

1. **Freezing** the configuration of 28.13 to 28.23.
2. **Step 1.2:** "model ≥ 6.8" to **≥ 6.6**.
3. **Gate S1-B:** "RTL ≥ 6.3" to **≥ 6.2**; the goal above 6.0 stays.
4. **Levers left**, each measured if needed:
   - queues of 10 (+0.5 %)
   - F4's decision in a register (−1.2 %)
   - rename in 3 stages (−0.4 %)
   - a lower clock with no change of pipeline

"Go" changes these 2 figures as proposed; tell me if you want others. With "Not yet", tell me what to measure next.

The record is section 28.23 of `Plan/OOC.md` (Japanese `Plan/OOC_J.md`).
<!-- /answer -->

## 160. 2026-11-05 01:00:42 JST

```text
I want to keep 100 MHz as the target as far as possible. On that basis, let us go ahead with the proposal.
```

<!-- answer -->
**Claude Code's answer**

Gate S1-A is recorded as "go" and the configuration frozen. **100 MHz stays the target.** Pushed (a49eb1c).

#### What was decided

| Item | Decision |
|---|---|
| Configuration | Frozen as in 28.13 to 28.23 (model 6.656 / 7.182 / 6.415 / 5.733) |
| Clock | **100 MHz stays the target**; lowering it is the last resort |
| Goal | `-O2` above 6.0 CoreMark/MHz, above 600 CoreMark/s (unchanged) |
| Step 1.2 | "Model ≥ 6.6": met at 6.656, done |
| Gate S1-B | "RTL ≥ 6.2" |
| Working target | RTL 6.2, board 6.1 |

#### What changes to keep 100 MHz
**A lever that costs CoreMark/MHz is used only when a measurement of the whole core shows it is needed.** Queues of 10 are treated the same, as they may hurt loop 1.

That needs measuring the whole early. The least certain number now is the "about 1 ns" the core adds, measured once, on another design at 50 MHz. At 0.5 ns 100 MHz is reached; at 1.5 ns it recedes. So `Doc/STRATEGY.md` now has step 1.6's `OOO_CPU` measured from the start of step 1.3.

#### Next: step 1.3
Today's 2-wide core moves to the new pipeline first, with no change of width.

- **Stages added:** fetch 5, decode and rename 5, select to EX 3, load-use 3 cycles. No new function.
- **Checks:** lock-step, cycles against the model, and `OOO_CPU` measured at each stage.
- **The blocks built:** joined from step 1.4 on. New slow paths that the joining shows are dealt with then.

The record is section 28.24 of `Plan/OOC.md` (Japanese `Plan/OOC_J.md`).
<!-- /answer -->

## 161. 2026-11-05 01:04:00 JST

```text
Yes, step 1.3
```

<!-- answer -->
**Claude Code's answer**

Step 1.3 has begun. The first stage, RR1, is in the core, select to EX is 3 cycles. All the lock-step tests pass first time; pushed (467a817).

#### The plan for step 1.3
Today's 2-wide core moves to the new pipeline a stage at a time, width unchanged, with the tests passing each time.

| # | What | Change | Status |
|---|---|---|---|
| A | RR1 (select to EX 3 cycles) | `iss_to_ex` 2 to 3 | **Done** |
| B | Load-use 3 cycles (E, M1, M2, today's D$) | `lat_load` 2 to 3 | Next |
| C | Multiply 4 cycles | `lat_mul` 2 to 4 | |
| D | Decode and rename 5 stages | `dec_depth` 3 to 5 | |
| E | Fetch 5 stages (override at F4) | `fe_depth`, `override_at` | |
| F | The redirect 6 stages after EX | `redirect` 3 to 6 | |

#### A's result

| `g14 -O2`, cycles | Before | After | Increase |
|---|---|---|---|
| RTL | 1,817,188 | 1,857,214 | +2.20 % |
| Model (`iss_to_ex` 2 to 3) | 1,722,666 | 1,756,596 | +1.97 % |
| Model / RTL (what × 0.94 comes from) | 0.948 | 0.946 | |

- **Against the model:** cycles grow about the same, and the ratio barely moves.
- **Lock-step:** all of `run_core.sh` (60, 96, 186, 127 programs on both tops) and CoreMark on 4 configurations, 3 builds each: 0 failures.
- **Bug injection:** `mutate_core.py` not run. Only a stage was added; it comes together at the end of step 1.3.

#### Request: the whole core at a 10 ns target
A new run, `cpu10`, measures for the first time at the 100 MHz target what the core adds. Until now there is only the one figure at 20 ns.

```bash
synth_ooo.bat cpu10
```

Results go to `output/OOO_CPU_T10`. Today's core will miss 10 ns by far, which does not matter: against each block's value alone in 28.1, **how much does each block grow in the core?** Under about 1 ns brings 100 MHz nearer; over it calls for the levers early.

This answer went into `Doc/PROMPT.md` in a short form first; next turn it is replaced by this translation.

The record is section 28.25 of `Plan/OOC.md` (Japanese `Plan/OOC_J.md`).
<!-- /answer -->

## 162. 2026-11-05 01:37:09 JST

```text
cpu10 finished
```

<!-- answer -->
**Claude Code's answer**

**`OOO_CPU` at a 10 ns target reached about 18.8 ns (WNS −8.824 ns, 37,240 LUTs). But what I wanted to know, how much building into the core adds, could not be measured**, because the limit lay in paths between blocks, not inside them. The record is pushed (c63201c).

#### The limit is in the paths between blocks

| Worst slack | Levels | Path |
|---|---|---|
| −8.82 | 23 | ROB head exception → flush → go of `OOO_CTRL` → dispatch valid → tval read → `OOO_TRAP` |
| −7.91 | 35 | WB result → bypass → ALU → misprediction → ROB done bit |
| −7.80 | 35 | EX → ALU → misprediction → ROB done bit |
| −7.69 | 25 | `rob_insn` → `OOO_CSRU` |
| −7.65 | 35 | LSU bypass and address → ROB done bit |
| −7.60 | 34 | ALU1's EX to the other ports' stages, the queues, `OOO_CTRL`, `OOO_MDUP` |
| −6.17 | 16 | The fetch buffer loop (alone −3.31) |
| −6.02 | 15 | Fetch itself (`OOC_FE` alone −4.79) |

- **"About 1 ns" is still unknown:** only the fetch buffer (+2.86 ns) and fetch (+1.2 ns) compare with their runs alone. Vivado does not optimize paths behind worse ones, so those two are upper bounds.
- **The 6 loops were not all of it:** these joins are not among the loops I have been measuring. They are not limits in principle, just decisions taken in the same cycle that could wait a cycle. Cutting them was not in the plan of step 1.3, though.

#### Proposal: cut 4 first

| # | What is cut | Expected |
|---|---|---|
| A2a | The ROB head's exception goes into a register before the flush | The −8.82 path goes. A trap is a cycle later |
| A2b | A branch's completion comes from the registered resolution | The −7.9 family goes |
| A2c | The LSU's completion comes from a register (`OOO_LSU2` has this form already) | −7.65 goes |
| A2d | `rob_insn` is read a stage before the CSR | −7.69 goes |

#### The cost in CoreMark (model)

| | `-O2` | Max optimization | g13 | rv64gc |
|---|---|---|---|---|
| The design now | 6.656 | 7.182 | 6.415 | 5.733 |
| All results' done a cycle later | 6.624 | 7.156 | 6.384 | 5.710 |
| The redirect a cycle later | 6.643 | 7.166 | 6.403 | 5.724 |

Only a branch's done needs the misprediction decision; other results come from registers. The proposal delays only a branch's completion, so the cost should be below the −0.5 % of the second row. The actual value will be checked in RTL cycles after the cuts.

A trap a cycle later should cost next to nothing in CoreMark. In Linux, with interrupts and exceptions more frequent, the effect is not checked.

#### What comes next
After the 4 cuts, `cpu10` runs again. Each cut shows the next path, so this takes a few rounds. Only then is it known how much building into the core adds.

I recommend this before stage B (load-use 3 cycles): if these paths remain, adding a stage tells nothing from the measurement.

The record is section 28.26 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)).
<!-- /answer -->

## 163. 2026-11-05 17:47:17 JST

```text
I want to change direction again here.
Aiming at 100 MHz on this FPGA seems difficult.
This time CoreMark/MHz maximization takes priority, so I will not insist on the operating frequency.

What is a realistic operating frequency for the CPU?
There are interfaces such as DDR3 and Ethernet, so I think it also depends on the operating
frequencies of those peripherals.
Please propose an operating frequency for each system block.
```

<!-- answer -->
**Claude Code's answer**

**For the CPU I propose 50 MHz. The peripherals stay as now planned, LiteX at 100 MHz, and neither DDR3 nor Ethernet limits the CPU's clock.** But the 50 MHz operation of the wide configuration compared here has not been measured. Only today's 2-wide core has: WNS +0.159 ns at a 20 ns target, about 18.8 ns at a 10 ns target.

## What decides the CPU's clock
What moves CoreMark/MHz is load-use; the other stages move it little (model, `-O2`, the 50 MHz configuration below).

| Change | CoreMark/MHz |
|---|---|
| **Load-use 2 → 3** | **−12 %** |
| Multiply 2 → 3 | −1.6 % |
| A register-read stage more | −1.0 % |
| A fetch or a decode stage more | −0.26 % each |
| Decode and redirect a stage shorter each | +0.5 % |

So the answer is **the highest clock that keeps load-use 2 and ALU 1 cycle**. Today's LSU takes about 12.7 ns for its load stage alone, and the routes between blocks add to that.

## The candidate clocks
Every row is one configuration: 4 renamed, 6 decoded, 32-byte fetch, 4 ALUs + 2 LSUs (6 issues), stores split, uBTB 96. RTL is assumed to be the model × 0.94, today's ratio.

| CPU | Pipeline | Model | RTL estimate | CoreMark/s | Feasibility |
|---|---|---|---|---|---|
| 33.3 MHz | **Load-use 1** (block RAM read on the falling edge) | 9.74 | 9.2 | 305 | A structural change, not measured |
| 40 MHz | Shorter than 50 MHz | 8.95 | 8.4 | 336 | Almost nothing gained by going down to 40 MHz |
| **50 MHz** | **Load-use 2, multiply 2** | **8.90** | **8.4** | **418** | **The main candidate**, the same stages as today's core |
| 66.7 MHz | Load-use 2, each stage +1 | 8.63 | 8.1 | 541 | Possible if the paths between blocks are cut |
| 66.7 MHz | Load-use 3 | 7.83 | 7.4 | 491 | Load-use costs a lot |
| 100 MHz | Deep pipeline | 7.39 | 6.9 | 695 | Given up this time |

With maximum optimization, the 50 MHz configuration gives 9.76 in the model. Today's core measures 5.50, so the step is large.

## The clock of each block

| Block | Clock | Why |
|---|---|---|
| The whole core (fetch to ROB), L1 | **50 MHz** | As above |
| FPU, MDU, CSR, PTW / PMP | **50 MHz** | The CPU's own clock, so no half-rate islands |
| L2, debug, CLINT, PLIC | **50 MHz** | The same. `mtime` by a divider of 100, 500 kHz as before |
| LiteX `sys` (LiteDRAM, CSR, UART, SD logic, LiteEth's bus side) | **100 MHz** | Needed for DDR3-800, LiteX's default on this board |
| DDR3 PHY `sys4x`, `sys4x_dqs` | **400 MHz** (`dqs` at 90°) | 800 MT/s is the board's specified value |
| IDELAYCTRL | **200 MHz** | For DDR3 and RGMII's receive delay |
| Ethernet RGMII | **125 MHz** | `LiteEthPHYRGMII` is 1 Gb/s only, from the PHY's receive clock |
| microSD | **Starts at 25 MHz, up to 50 MHz** | LiteSDCard's divider; 3.3 V only |
| JTAG / cJTAG (Pmod JA) | **Up to 10 MHz** (asynchronous) | The limit of JA's 200 Ω series resistors |

- **An MMCM setting, as an example:** from a VCO of 800 MHz, 100 MHz (/8), 400 MHz (/2), 200 MHz (/4), 50 MHz (/16). Not checked in Vivado.
- **The crossing on the bus:** 50 / 100 MHz between the CPU and LiteX, with `AXIClockDomainCrossing` and `AXILiteClockDomainCrossing`, as in mmRISC-2's bring-up plan.

## How it depends on the peripherals
- **DDR3:** JEDEC's lower limit of 303 MHz and the 1:4 ratio need LiteX at about 76 MHz or above; 800 MT/s as the upper limit gives 100 MHz at most. So 100 MHz.
- **Ethernet and SD:** both are complete on LiteX's side. Under Linux, though, the transfer rate is capped by the CPU's copy, which has not been estimated.
- **CoreMark:** the crossing's delay counts only on a cache miss, so the effect should be small. This is checked under Linux.

## Unchecked points and risks
- **6 issues at 50 MHz:** the register file with 12 reads and 6 writes and the 6 bypass sources have not been synthesized.
- **LUTs:** the estimate of about 98k is for the 100 MHz 4-issue design, and is to be redone. If 2 LSU ports and 4 ALUs do not fit, the configuration comes down: 4 ALUs + 1 LSU 8.49, 3 ALUs + 2 LSUs 8.63.
- **The × 0.94 ratio:** not checked for the wide configuration.

## What needs your decision
- **I recommend 50 MHz:** it keeps load-use 2, and needs no half-rate islands or their crossings.
- **Where 33.3 MHz stands:** by CoreMark/MHz alone, load-use 1 at 33.3 MHz is the highest, 9.74 (+9.5 % on 50 MHz). But CoreMark/s falls 27 %, Linux is slower, and block RAM read on the falling edge needs verification of its own. It depends on how far CoreMark/MHz is to be put first.
- **66.7 MHz:** not a goal; a candidate to go up to once 50 MHz is complete and the margin measured. CoreMark/MHz −3 %, CoreMark/s +29 %.

Once decided, I go on to 2 things:
- rewriting the goal, the configuration and the gates of `Doc/STRATEGY`;
- sorting the RR1 stage now in the core and the blocks built for 100 MHz (reuse or stop).

This comparison is not yet recorded in the documents. The addition to `Doc/PROMPT.md` is not committed yet, and goes with the next commit.
<!-- /answer -->

## 164. 2026-11-05 17:59:40 JST

```text
Proceed with 50 MHz
```

## 165. 2026-11-05 18:03:16 JST

```text
Try again
```

## 166. 2026-11-05 18:08:53 JST

```text
Please try again
```

<!-- answer -->
**Claude Code's answer**

**I rewrote the plan for the CPU at 50 MHz and LiteX at 100 MHz, and took RR1 out of the core. It is pushed (9dc2447; 0 Ref on origin/dev). But a number I gave last time was wrong: at 50 MHz the value is 8.68, not 8.90.** The choice of 50 MHz does not change.

## The correction
Last time's comparison assumed stores split in 2 µops with no replays, the same mistake I took back in 28.13. With replays the split falls to −8.4 % (7.95), so **stores stay one µop, as in today's core**.

| Configuration (`-O2`) | Before | Corrected | RTL estimate | CoreMark/s |
|---|---|---|---|---|
| 33.3 MHz, load-use 1 | 9.74 | 9.66 | 9.1 | 302 |
| **50 MHz (chosen)** | **8.90** | **8.68** | **8.2** | **408** |
| 66.7 MHz, load-use 2 | 8.63 | 8.21 | 7.7 | 515 |
| 100 MHz | 7.39 | 7.00 | 6.6 | 658 |
| 50 MHz, 4 ALUs + 1 LSU | 8.49 | 7.98 | | |
| 50 MHz, 3 ALUs + 2 LSUs | 8.63 | 8.37 | | |

- **Why 66.7 MHz fell so far:** besides the stores, the condition now delays the override with the added fetch stage. Against 50 MHz: −5.4 % CoreMark/MHz, +26 % CoreMark/s.
- **Against 33.3 MHz:** +11 % CoreMark/MHz, −26 % CoreMark/s.
- **RTL estimate:** the model × 0.94, not checked for this width.
- **Others:** the 50 MHz configuration gives 9.48 at maximum optimization, 7.40 on rv64gc.

## The configuration decided
4 renamed, 6 decoded, 32-byte fetch, 4 ALUs + 2 LSUs with 6 issues, a unified queue of 24, ROB 48, LQ / SQ 16, 12 checkpoints, TAGE M, uBTB 96, today's depth.

## What was done
- **Documents:** `Doc/STRATEGY`, `Doc/BOARD`, `README` in both languages; a note in `Doc/UARCH` making the sections concerned history. The 100 MHz plan stays as `Plan/STRATEGY_100MHz`. The half-rate islands go; each block's clock is in section 4.4 of STRATEGY.
- **RR1 removed:** CoreMark `-O2` 1,817,188 cycles, exactly as before RR1 (1,857,214 with it). `run_core.sh` 0 failures, `run_coremark.sh` PASS.
- **Model:** `Plan/model/g50.sh` and `results/g50.txt`. The record is section 29 of `Plan/OOC`.

## What becomes of the blocks built for 100 MHz
All stay in the tree with their benches (section 4.6 of STRATEGY).

| What | Blocks |
|---|---|
| Used | `OOO_UBTB2`, `OOO_RENAME2`, `OOO_FDEC`, `OOO_ALUF` |
| The starting point | `OOO_FBUF2` |
| Its functions only | `OOO_ALUR` |
| Kept as the fallback | `OOO_SCHED`, `OOO_SDISP` |
| Not used | `OOO_EXU`, `OOO_PRF2`, `OOO_LSU2`, `OOO_DCH`, `OOO_DTLB2` |

## Unchecked points and risks
- **LUTs are the largest risk:** the estimate of about 109k (81 %) is a little over the ceiling of 107.7k (80 %) taken for 50 MHz. Nothing of it is measured. It is measured at gate S1-A, and if it does not fit the fallbacks with known prices come in (3 ALUs −3.5 %, distributed queues −2.4 %).
- **Closing at 20 ns is not measured:** above all the unified 24 with 6 selects and the register file of 12 reads and 6 writes.
- **Rows of the model that did not end:** distributed queues with `steer=3` and 2 LSU ports did not end in 150 s. The cause was not looked into; if loop 1 takes the distributed fallback, the model is looked at first.
- **The working targets are my proposal:** RTL 8.0, board 7.8. Say if they should change.

## The next step
Step 1.1 measures the six loops at a 20 ns target in order. First the unified 24 with 6 selects: it matters most to CoreMark/MHz and takes many LUTs. I prepare the harness, and you run Vivado.
<!-- /answer -->

## 167. 2026-11-05 19:23:12 JST

```text
Yes, from the unified queue
```

<!-- answer -->
**Claude Code's answer**

**The unified queue `OOO_IQ2` and its harness are done and pushed (2e9bc3a; 0 Ref on origin/dev). Simulation passes, but timing and LUTs are not measured yet.** Please run the following on Windows; the results go to `output\OOC_IQ2_T15`.

```bash
synth_ooo.bat iq2
```

## What was made
- **Structure:** unified, 24 entries, 4 µops in, 6 ports, tag compare as in `OOO_IQ`. The straightforward design is measured before anything cleverer.
- **Order of selection:** the ALU ports select in the order 3, 2, 1, then port 0 from what is left. The LSU ports: port 5, then port 4 from what is left. The longest path is "4 stages of select, the tag's AND-OR, 9 compares".
- **Simplifications:** free entries come from the top of each of 4 banks. An age row does not depend on the result of the select.

## The price, checked in the model
The model treated every port as able to run anything. With the RTL's limits:

| Limit | `-O2` |
|---|---|
| None | 8.677 |
| A store only on LSU 0 | 8.669 |
| Multiply, divide, system, slow operations only on ALU 0 | 8.664 |
| ... a multiply takes port 1's write slot | 8.652 |
| 4 banks of 6 | 8.667 |
| **All (as built)** | **8.633** |

All together only −0.5 %. Maximum optimization 9.445, rv64gc 7.391. The register file can come down to 11 reads and 6 writes (port 5 needs one source, and a multiply uses an existing write slot).

## Verification
- **Bench `tb_iq2`:** 400,000 cycles, 532,542 µops, 0 mismatches. All 6 ports at once in 2,734 cycles; the queue full (95,133 cycles) and banks short (136,842 cycles) were passed through.
- **Bug injection:** M860 to M898, all 39 detected, read before the commit.
- **Lint:** no warnings at `-Wall` on `OOO_IQ2` and the harness's lines.

## What to look at in the measurement
The target is 20 ns, but this runs at 15 ns: Vivado stops when a target is met, and knowing the margin for the joins needs a harder target. In `summary_loop.txt`, the `loop` line decides as follows; these limits are my judgement before any measurement.

| `loop` reaches | Reading |
|---|---|
| About 15 ns or less | Room for the joins: unified 24 stays |
| 15 to 18 ns | Unified 24 possible: look at the paths before deciding |
| Above 18 ns | No margin: first a dependency matrix or a shorter chain of selects, then `OOO_SCHED` (−2.4 %) |

The payload is not in this measurement. `OOO_IQPL` with 4 writes and 6 reads is made after seeing this loop, so the LUTs grow by that much yet.

The record is section 29.1 of [Plan/OOC.md](Plan/OOC.md) (Japanese: [Plan/OOC_J.md](Plan/OOC_J.md)).
<!-- /answer -->

## 168. 2026-11-05 19:55:25 JST

```text
iq2 finished
```

<!-- answer -->
**Claude Code's answer**

**The first `OOC_IQ2` reached about 21.1 ns at a 15 ns target, 9,968 LUTs (WNS −6.138 ns, no payload).** Over both the 18 ns limit and 20 ns. The cause was the chain of selects, so I changed how the ALU ports select and pushed it (b8f03ad; 0 Ref on origin/dev). The new version's timing is not measured yet.

## Why it was slow
The worst `loop` path (19 levels, 86 % routes):

| Part | ns |
|---|---|
| Ready bit and first select (port 3) | 5.9 |
| Second select (port 2) | 5.4 |
| Third select | 4.1 |
| **The chain of selects** | **15.4 (73 %)** |
| The tag's AND-OR | 2.5 |
| Compare, ready bit | 3.2 |

Last time I wrote that above 18 ns comes first a dependency matrix or a shorter chain; a dependency matrix takes off only part of the last 5.7 ns. So the chain went.

## What changed
- **Select by rank:** every any-ALU µop counts the ready any-ALU µops older than it, saturating at 4. Rank 0 goes to port 3, 1 to port 2, 2 to port 1, 3 to port 0, so the ports no longer depend on each other. An ALU0-only µop goes on port 0 when at most 3 any-ALU µops are older.
- **LSU ports:** ports 5, 4 stay a chain of 2: a load's wakeup comes a cycle later, off the loop.
- **LUTs:** the mux of about 44 bits choosing the writing slot went from each of 24 entries to each of 4 banks, as the queue alone had passed the 9k estimated with its payload. Counting the rank adds some back.

## The price
A µop that a write slot holds back keeps its rank, so its port is empty that cycle. This is in the cycle after a multiply or with `p0_hold`, and with 3 or more any-ALU µops ready. It is not in the model; I expect it small, but it is not measured.

## Verification
- **Bench:** `tb_iq2` 0 mismatches, with the new rule for port 0 as its reference; it also dispatches in a flush now.
- **Bug injection:** M860 to M908 on the final RTL, all 49 detected, read before the commit.
- **A redundant condition found:** on the way 1 (`!flush` at a bank's write) went undetected; it turned out to be logically unnecessary and was removed.
- **My mistake:** `grep -v " DETECTED "` also hid the `NOT DETECTED` line. I ran it again keeping every line, and found which one.

## The next measurement
Please run the following on Windows. The first result stays in `output/OOC_IQ2_T15_chain`, so the new one goes to `OOC_IQ2_T15`.

```bash
synth_ooo.bat iq2
```

My estimate is 13 to 15 ns (select about 7 ns, tags 5.7 ns), also before any measurement. Last time's table of readings stands.

The record is section 29.2 of [Plan/OOC.md](Plan/OOC.md) (Japanese: [Plan/OOC_J.md](Plan/OOC_J.md)).
<!-- /answer -->

## 169. 2026-11-05 20:35:51 JST

```text
iq2 finished
```

<!-- answer -->
**Claude Code's answer**

**`OOC_IQ2` by rank reached about 15.6 ns at a 15 ns target (WNS −0.619 ns), 8,888 LUTs (no payload).** 5.5 ns faster and 1,080 LUTs fewer than the chain. The unified queue of 24 goes on as it is. The record is pushed (0895bd5; 0 Ref on origin/dev).

## The main paths (15 ns target)

| Class | The chain | Now | Reached |
|---|---|---|---|
| `loop` | −6.097 | **−0.619** | 15.6 ns |
| `guard` | −6.138 | −0.610 | 15.6 ns |
| `wait` | −5.444 | −0.508 | 15.5 ns |
| `free` | −5.776 | −0.153 | 15.2 ns |
| `issue` | −3.480 | +0.141 | 14.9 ns |
| `wk` | −2.836 | +2.658 | 12.3 ns |

The worst path: 2.6 ns to ready, 8.8 ns from rank and grant to the issued tag, 1.7 ns for the tag of fan-out 57, 3.4 ns compare. A little above the estimate of 13 to 15 ns.

## The judgement
- **Margin:** about 4.4 ns against 20 ns, for what building into the core adds. How much that is cannot be told alone, and is measured when blocks join.
- **A price not measured:** the port left empty when a write slot holds a µop back is not in the model.

## The LUT estimate went up
The queue itself 8.9k and the payload estimated at 2.1k (not built) make 11k, over the 9k taken. So the chip's estimate is **about 111k (82 %), over the ceiling of 80 % (107.7k)**. Only the queue is measured; the rest stays an estimate. The numbers in `Doc/STRATEGY`, `Doc/BOARD`, `README` are updated.

## The next step
Most of the LUTs still unknown are decided by loop 2 (register file of 6 writes and 11 reads, bypass, 4 ALUs). Cutting LUTs now, with no measurement of the largest part, may cut the wrong thing. So I recommend **measuring loop 2 first**.

The record is section 29.3 of [Plan/OOC.md](Plan/OOC.md) (Japanese: [Plan/OOC_J.md](Plan/OOC_J.md)).
<!-- /answer -->

## 170. 2026-11-05 20:40:36 JST

```text
Yes, loop 2
```

<!-- answer -->
**Claude Code's answer**

**`OOO_EXU2` for loop 2 and its harness are done and pushed (979d783; 0 Ref on origin/dev). Simulation passes, but timing and LUTs are not measured yet.** Please run the following on Windows; the results go to `output\OOC_EXU2_T15`.

```bash
synth_ooo.bat exu2
```

## What was made
Stages RR and EX: 4 ALU ports, 2 memory ports, 6 results. The register file is `OOO_PRF`, 80 registers, 6 writes, 11 reads.

From `OOO_EXU`, for 100 MHz, what 20 ns allows was simplified:

| Change | Effect |
|---|---|
| **The bypass from 2 stages to 1** | A result goes into the register file at the same edge as `r_ex`, so RR's second mux and the copies of results go. The model's bypass is the same, so no cost in cycles |
| The register file read in RR, in 1 stage | No need for `OOO_PRF2`'s read in 2 stages |
| Slow operations on port 0 in 1 cycle | `OOO_ALUR` with `STAGE2` = 0: the cost of latency 3 goes |
| An address out in EX, combinational | For block RAM read at the end of EX: load-use 2 needs it |

A jalr runs only on port 0. The model stays at 8.633: no cost visible at this precision.

## Verification
- **Bench `tb_exu2`:** 1,000,000 cycles, 2.7 million results against a reference written from the RISC-V specification, 0 mismatches. Sources about half through EX's mux, half from the register file.
- **Bug injection:** M910 to M952, all 43 detected, read before the commit.
- **Others:** `tb_exu` still passes with the parameter on `OOO_ALUR`.
- **Lint:** no warnings at `-Wall` on `OOO_EXU2` and the harness's lines.

## What to look at in the measurement
My estimates, both before measuring:

- **Timing:** 11 to 14 ns. `OOO_EXU` reached 9.2 ns a stage with 5 results, so I do not expect the limit here.
- **LUTs:** 20k to 25k. STRATEGY's estimate has 21k for the register file and the ALU ports. Above 25k, first look at using the register file twice on the 100 MHz clock.

This harness's result is a little optimistic against the core. A load's data comes from a register, where in the core it comes late in M (measured in loop 3). An address also goes to a register, where in the core it goes on to block RAM.

The record is section 29.4 of [Plan/OOC.md](Plan/OOC.md) (Japanese: [Plan/OOC_J.md](Plan/OOC_J.md)).
<!-- /answer -->

## 171. 2026-11-05 21:02:59 JST

```text
exu2 finished
```

<!-- answer -->
**Claude Code's answer**

**`OOC_EXU2` met 15 ns (WNS +0.104 ns). Loop 2 is not the timing limit. But of its 22,972 LUTs, 15,622 are the register file, about twice my estimate of 8k.** I fixed what can go at no cost in cycles and pushed it (5410e33; 0 Ref on origin/dev). Please measure again.

```bash
synth_ooo.bat exu2
```

## The result

| Part | Measured LUTs | Estimate |
|---|---|---|
| Register file (80 registers, 6 writes, 11 reads) | **15,622** | 8k |
| ALU ports and bypass (with `OOO_ALUR`'s 1,130) | 7,351 | 13k |
| Total | **22,972** | 21k |

- **Timing:** Vivado stops when a target is met, so 15 ns is an upper bound; about 5 ns to spare against 20 ns.
- **The worst path:** a write address, 14.7 ns, no logic level, 97 % route. The worst `loop` is 13.8 ns, through min / max's comparison, not on a path CoreMark's operations use.

## Why the register file is large
11 reads need 4 RAM64M a bit (16 LUTs). And as 80 registers go above 64, Vivado made another 64-entry array for the 16 above. So half of the RAM was there for only 16 registers (384 bits × 30 ≒ 11.5k, as measured).

## The change
What is above 64 is now a separate array. The 16 above fit RAM32M, so 16 LUTs a bit become 8.

- **Estimate:** about −2.8k LUTs, about 20.2k in all (not measured).
- **Cycles:** no cost. Today's core with 64 registers is unchanged.

## Fewer registers (not taken now)
I added a limit on physical registers to the model.

| Registers | `-O2` | Against 80 |
|---|---|---|
| 80 | 8.633 | |
| 72 | 8.587 | −0.5 % |
| 64 | 8.425 | −2.4 % |
| 56 | 8.146 | −5.6 % |

64 would save about 5.7k LUTs of RAM, but CoreMark/MHz comes first. It stays as a fallback if the LUTs do not fit.

## Verification
- **A shortfall of the bench fixed:** in bug injection on the new code, "a write without `we`" went undetected, because `tb_prf` drove only address 0 on a port not writing. It now drives any address.
- **Bug injection:** 5 on `OOO_PRF` (M8, M9, M953 to M955), all detected. "A write to x0" is logically equivalent, as register 0 always reads as 0, and was left out.

## The LUT estimate
The chip's estimate (about 111k, 82 %) is updated after seeing this new measurement. If the split goes as estimated it hardly changes, and stays over the ceiling of 80 %.

The first result stays in `output/OOC_EXU2_T15_first`. The record is section 29.5 of [Plan/OOC.md](Plan/OOC.md) (Japanese: [Plan/OOC_J.md](Plan/OOC_J.md)).
<!-- /answer -->

## 172. 2026-11-05 21:23:47 JST

```text
exu2 finished
```

<!-- answer -->
**Claude Code's answer**

**`OOC_EXU2` met 15 ns (WNS +0.163 ns) and came down to 20,332 LUTs.** The split took off 2,640 LUTs, close to the estimate of about 2.8k. Loop 2 is done alone. The record is pushed (0ade83d; 0 Ref on origin/dev).

| Part | Before the split | After |
|---|---|---|
| Register file | 15,622 | **12,839** |
| ALU ports and bypass | 7,351 | 7,494 |
| Total | 22,972 | **20,332** |

Timing hardly changes (`sel` +0.969, `loop` +1.093). About 5 ns to spare against 20 ns, for joining blocks and a load's late data. The class `write` found no cells because the arrays have new names; `report_exu2.tcl` is corrected for the next run.

## The LUT estimate
The chip's estimate is about 110k (82 %), **still 2.2k over the ceiling of 80 %**. Only the queue itself (8.9k) and loop 2 (20.3k) are measured. The queue's payload, the front end, renaming, the ROB and the LSU are still estimates.

What can be used if it does not fit:

| Means | LUTs | CoreMark/MHz |
|---|---|---|
| 64 registers | −5.7k or more | −2.4 % |
| 3 ALUs | Not measured | −3.5 % |
| The register file used twice at 100 MHz | Not looked at | No loss expected (not checked) |

## The next step
Next is loop 3 (2 load ports, load-use 2). There is a new problem here. The D$'s block RAM has only 2 ports, and 2 loads use both. So **a store's drain and a fill have to take a port from a load**.

The model does not count this contention yet, so today's 8.63 may be a little high. I first put this limit in the model and check the price, then make the RTL. I recommend measuring through loop 3 and deciding on LUTs together, rather than cutting now.

The record is section 29.6 of [Plan/OOC.md](Plan/OOC.md) (Japanese: [Plan/OOC_J.md](Plan/OOC_J.md)).
<!-- /answer -->

## 173. 2026-11-05 21:56:59 JST

```text
Yes, loop 3
```

<!-- answer -->
**Claude Code's answer**

**`OOO_LSU3` and `OOO_DCH2` for loop 3 and the harness are done and pushed (348e7cb; 0 Ref on origin/dev). Simulation passes, but timing and LUTs are not measured yet.** Please run the following on Windows; the results go to `output\OOC_LSU3_T15`.

```bash
synth_ooo.bat lsu3
```

## A correction to last time
Last time I wrote that a store's drain and a fill take a port from a load, so the model comes first. That was not needed. **With a copy of the D$'s arrays for each load port**, a load does not wait for a drain or a fill. Block RAM takes about 14 of 365 tiles (estimated), and uses no LUTs. The model's 8.63 stands.

I also changed section 4.6 of STRATEGY, which said "add a second port to today's `OOO_LSU`". Today's `OOO_LSU` is one port on mmRISC-2's D$, so `OOO_LSU2` is the starting point.

## What was made
| Stage | Work |
|---|---|
| E | The address (from `OOO_EXU2`), block RAM read at the end of the stage, a store's data |
| M | Data aligned, tags compared, DTLB, SQ search, the result chosen (`OOO_LSU2`'s M1 and M2 in one stage) |
| W | Complete, wait, miss or walk |

- **Ports:** port 0 handles loads, stores and tries; port 1 only loads.
- **Stores:** one µop, so a load never meets a store without its data.
- **Made simpler by bug injection:** "port 1 never misses" went undetected. Looking into it, a try on port 0 comes to the same. So only port 0 asks for lines and walks. A miss is some cycles slower; this is not in the model.

## Verification
- **Bench `tb_lsu3`:** physical and translated, 600,000 cycles each.
- **Bug injection:** all 51 detected on the final RTL and bench, every line read.
- **Left out of it:** "a try keeps what it was" is equivalent; "a store written lets nobody go" differs only in cycles; the code of M1000 to M1004 is gone.
- **A fault found:** at first `miss_id` also served walks, and 4 pages in a set of the DTLB went round for ever. A separate `walk_id` fixed it.
- **For what was undetected:** checks added to the bench, such as a store not writing a register, and a load that has its result not asking for a line.

There was a mistake of mine too. The bench's new phase did not issue stores left from before, so it failed even with no mutation, and "all 5 detected" then meant nothing. I checked that the unmutated run passes, then ran everything again.

## What to look at in the measurement
My estimates, both before measuring:

- **Timing:** about 14 to 17 ns for stage M. `OOO_LSU2` was 8.1 ns a stage. I expect the SQ's search to be the longest.
- **LUTs:** 4k to 5k. The miss logic is not there yet, so this is not the whole LSU (the budget is 9k with it).

Above 17 ns, I would first try the search and forward by one-hot AND-OR in place of an index. The path writing a load's result into the register file is not in this measurement; it comes on top in the core.

The record is section 29.7 of [Plan/OOC.md](Plan/OOC.md) (Japanese: [Plan/OOC_J.md](Plan/OOC_J.md)).
<!-- /answer -->

## 174. 2026-11-05 22:51:03 JST

```text
lsu3 finished
```

<!-- answer -->
**Claude Code's answer**

**`OOC_LSU3` met 15 ns (WNS +0.914 ns, about 14.1 ns), 3,326 LUTs, 14 tiles of block RAM. Load-use 2 with 2 load ports holds.** The part that matters most to CoreMark/MHz is now secured. The record is pushed (95932cf; 0 Ref on origin/dev).

## The result
At the low end of the estimated 14 to 17 ns, and LUTs below the 4k to 5k estimated. The miss logic is not in yet, though.

| Class | Slack at 15 ns | Reached |
|---|---|---|
| `cam` (search, forward, to the result) | +0.914 | 14.1 ns |
| `ok` (into what came of it) | +1.703 | 13.3 ns |
| `tlb` (DTLB, tags compared, way) | +2.436 | 12.6 ns |
| `e_ram` (EX's mux, adder, RAM's address) | +4.813 | 10.2 ns |

The worst path is the SQ's search, as expected. About 5.9 ns to spare against 20 ns, for the write into the register file and joining blocks.

## The 3 loops so far

| Loop | Block | Reached | LUTs |
|---|---|---|---|
| 1 | `OOC_IQ2` | 15.6 ns | 8,888 (no payload) |
| 2 | `OOC_EXU2` | Met 15 ns | 20,332 |
| 3 | `OOC_LSU3` | 14.1 ns | 3,326 (no miss logic) |

All are alone. Vivado stops when a target is met, so those of loops 2 and 3 are upper bounds.

## The LUT estimate
With the LSU far below the 9k taken, the chip's estimate is **about 106k (79 %), just under the ceiling of 80 % (107.7k)**. The miss logic is taken as 1.7k. There is only about 1.7k to spare, and the front end 14k, renaming and control 7k, the ROB 8k and the queue's payload 2.1k stay estimates.

As `OOO_DCH2` replaces mmRISC-2's D$ arrays and hit path, the 12.6k "outside the core" may go down, but that is not counted until confirmed.

## The next step
I recommend loop 4 next, fetch (32 bytes, 3 stages, the override at F2). It is the largest unknown left, and a stage more costs −2.1 %, a large effect on cycles. Today's 3-stage front end is 14.3 ns with 16 bytes (19.1 ns at a 20 ns target), so I expect this to be the tightest.

The record is section 29.8 of [Plan/OOC.md](Plan/OOC.md) (Japanese: [Plan/OOC_J.md](Plan/OOC_J.md)).
<!-- /answer -->

## 175. 2026-11-05 22:54:26 JST

```text
Yes, loop 4
```

<!-- answer -->
**Claude Code's answer**

**`OOO_FDEC2` for loop 4 and its harness are done and pushed (b26e5f2; 0 Ref on origin/dev). Simulation passes, but timing and LUTs are not measured yet.** Please run the following on Windows; the results go to `output\OOC_FE3_T15`.

```bash
synth_ooo.bat fe3
```

## What is at stake
The model's values (`-O2`).

| Fetch | Model | Difference |
|---|---|---|
| 3 stages, the override at F2 | 8.633 | |
| A stage more after the override | 8.611 | −0.3 % |
| The override a stage later | 8.482 | −1.7 % |
| Both | 8.460 | −2.0 % |
| 3 stages, uBTB of 4,096 | 8.649 | +0.2 % |

Most of the price is the override's bubble, not the stage. A larger uBTB gains next to nothing, so overrides seem mainly to come from a difference in direction prediction.

## Why 3 stages can be had
I had been thinking of way select in F2, which would make F2 about 23 ns. But the arrays are read at the end of F0, so **the data's arrival, the tags' compare and way select can all be done in F1, into registers**. `OOO_TAGE` and `OOO_BTB` already compare in F1. F2 starts from registers and needs none of the arrays' time.

`OOO_FDEC2` is F3 and F4 of `OOO_FDEC` in one stage. The targets' compares run beside the boundaries and the choice, so the levels do not simply add up; I count about 16 on the longest.

## A change of behaviour
A first half at parcel 15 is now kept unless the block ends in a taken transfer. Before, an override dropped it, so an override to "not taken" lost the first half and the back end recovered.

## Verification
- **Bench `tb_fdec2`:** 525,126 blocks (289,224 overrides, 110,073 first halves, 108,406 returns), 0 mismatches.
- **Bug injection:** M1020 to M1057, all 38 detected, read before the commit. Those carried over from `OOO_FDEC` and new ones.
- **Lint:** no warnings at `-Wall`.

## What to look at in the measurement
In `summary_loop.txt`, the `ovr` line decides as follows; these limits are my judgement before measuring.

| `ovr` reaches | Reading |
|---|---|
| About 17 ns or less | 3 stages stay |
| 17 to 19 ns | Possible. Look at the paths, and turn the boundaries from a chain to groups |
| Above 19 ns | The override a stage later (−2.0 %), unless the paths show another way |

If `tab` (the starts to the buffer's table) is long, a register in front of the table does it (−0.3 %, no bubble).

This harness has none of F1 itself (block RAM, tags, way select), TAGE M, the FTQ, or a fetch buffer across blocks (loop 5).

The record is section 29.9 of [Plan/OOC.md](Plan/OOC.md) (Japanese: [Plan/OOC_J.md](Plan/OOC_J.md)).
<!-- /answer -->

## 176. 2026-11-05 23:13:07 JST

```text
fe3 finished
```

<!-- answer -->
**Claude Code's answer**

**`OOC_FE3` met 15 ns (WNS +0.018 ns), 5,159 LUTs. Fetch can stay at 3 stages with the override at F2, so the model holds at 8.63 and does not fall to 8.46.** The record is pushed (23b4cbb; 0 Ref on origin/dev).

## The result

| Class | Slack at 15 ns | Levels | Reached |
|---|---|---|---|
| `ovr` (the block to F0) | +0.018 | 18 | 15.0 ns |
| `ras` | +0.357 | 16 | 14.6 ns |
| `ubup` | +0.427 | 14 | 14.6 ns |
| `tab` (the starts to the buffer's table) | +0.783 | 12 | 14.2 ns |
| `cut` | +1.128 | 15 | 13.9 ns |

- **Judgement:** within the limit of 17 ns, so 3 stages stay. Moving the arrays' time to F1 saved 2.0 % of CoreMark/MHz. No register before the buffer's table is needed either.
- **Margin:** a value where the target was met and Vivado stopped; about 5 ns against 20 ns.
- **The worst path:** about 8 ns from a parcel through boundaries, kinds and the count of branches, then the choice's carry chain, the compares' AND-OR, into F0. 18 levels against about 16 counted.

## Not measured yet
F1 itself (block RAM's output, tags' compare, way select), TAGE M and the FTQ are not in it. F1 should fit well within 20 ns, but is not measured.

LUTs: `OOO_FDEC2` 2,716, `OOO_FBUF2` 1,687, `OOO_UBTB2` 765. `OOO_RAS` at 1,173 LUTs for 16 entries is more than expected, to be looked at if LUTs run short.

## The 4 loops so far

| Loop | Block | Reached | LUTs |
|---|---|---|---|
| 1 | `OOC_IQ2` | 15.6 ns | 8,888 (no payload) |
| 2 | `OOC_EXU2` | Met 15 ns | 20,332 |
| 3 | `OOC_LSU3` | 14.1 ns | 3,326 (no miss logic) |
| 4 | `OOC_FE3` | 15.0 ns | 5,159 (no F1) |

All alone; what joining the blocks adds is still unknown.

## The next step
I recommend loop 5 next, the fetch buffer giving 6 instructions across 2 blocks. Today's `OOO_FBUF2` is one block a cycle, a difference of −2.2 % in the model (8.49 against 8.68, compared before the rules changed).

This is the last with a real price. Loop 6 (rename in 1 stage) is −0.5 %, a small difference.

The record is section 29.10 of [Plan/OOC.md](Plan/OOC.md) (Japanese: [Plan/OOC_J.md](Plan/OOC_J.md)).
<!-- /answer -->

## 177. 2026-11-05 23:14:54 JST

```text
Yes, loop 5
```

<!-- answer -->
**Claude Code's answer**

**I made `OOO_FBUF3` for loop 5, joined it into `OOC_FE3` and pushed (fe732a5; 0 Ref on origin/dev). Simulation passes, but timing and LUTs are not measured yet.** Please run the following again on Windows; the results go to `output\OOC_FE3_T15`. The last result stays in `output/OOC_FE3_T15_fbuf2`.

```bash
synth_ooo.bat fe3
```

## What is at stake
I added a limit on blocks taken a cycle to the model.

| Decode takes a cycle | `-O2` | Max optimization | rv64gc |
|---|---|---|---|
| No limit | 8.633 | 9.445 | 7.393 |
| **2 blocks** | **8.633** | **9.445** | **7.393** |
| 1 block | 8.456 | 9.358 | 7.370 |

**Reading 2 blocks costs nothing**, +2.1 % over 1 block.

## What was made
A second block in flip-flops beside `OOO_FBUF2`'s. Slot j takes from the next block if what is left of this one is not enough. A rare-class instruction still goes alone, and nothing goes beside a block with one.

## A limit on refilling
Refilling is 1 block a cycle. So with short blocks finished each cycle, the second stays empty even with blocks waiting.

I first took that for a fault, but in the steady state there is no loss, as fetch also gives at most 1 block a cycle. Only a backlog drains no faster.

The model drains a backlog 2 blocks at a time, so here alone it is a little more optimistic than RTL. Another read of the RAM (about 260 LUTs) would solve it, but I do not do it until RTL's cycles against the model show a difference.

## Verification
- **Bench `tb_fbuf3`:** slot by slot across 2 blocks, 0 mismatches. 359,068 cycles gave from 2 blocks.
- **Bug injection:** M1060 to M1088 but M1065, all 28 detected, every line read.
- **The 2 undetected:** `cr` in `d1` was a redundant term, removed with it. "No refill as it moves" differed only in cycles, so the coverage is now stricter and catches it.
- **Lint:** no warnings at `-Wall`.

## What to look at in the measurement
My estimates, both before measuring:

- **Timing:** `slot` up about 2 levels from 11.7 ns. I expect F2's `ovr` (about 15 ns) to stay the worst.
- **LUTs:** about +1k to 1.5k. The same harness, so directly comparable with the last 5,159. A new class, `move` (from the second to the first), to look at too.

The record is section 29.11 of [Plan/OOC.md](Plan/OOC.md) (Japanese: [Plan/OOC_J.md](Plan/OOC_J.md)).
<!-- /answer -->

## 178. 2026-11-05 23:34:12 JST

```text
fe3 finished
```

<!-- answer -->
**Claude Code's answer**

**`OOC_FE3` with `OOO_FBUF3` reached about 15.3 ns (WNS −0.281 ns), 6,539 LUTs. Loop 5 is done alone, at no cost in cycles.** The record is pushed (1f76bb7; 0 Ref on origin/dev).

## The result
LUTs are +1,380 on the `OOO_FBUF2` version, as estimated (+1k to 1.5k). The worst stays F2's `ovr`, as expected.

| Class | With `OOO_FBUF2` | Now | Reached |
|---|---|---|---|
| `ovr` | +0.018 | −0.281 | 15.3 ns |
| `cut`, `tab` | +1.128, +0.783 | +0.650 | 14.4 ns |
| `slot` | +3.272 | +2.112 | 12.9 ns |
| `dloop` | +9.539 | +2.723 | 12.3 ns |
| `move` (new) | | +2.809 | 12.2 ns |

The buffer's own loop grew from 5.5 ns to 12.3 ns, well within 20 ns.

## Where the 6 loops stand

| Loop | Block | Reached | LUTs | What is kept in the model |
|---|---|---|---|---|
| 1 | `OOC_IQ2` | 15.6 ns | 8,888 (no payload) | 2.4 % against distributed queues |
| 2 | `OOC_EXU2` | Met 15 ns | 20,332 | 3.5 % against 3 ALUs |
| 3 | `OOC_LSU3` | 14.1 ns | 3,326 (no miss logic) | 12.7 % against load-use 3, 8.0 % against 1 port |
| 4, 5 | `OOC_FE3` | 15.3 ns | 6,539 (no F1) | 2.0 %, 2.1 % |
| 6 | Rename of 4 | Not measured | | 0.5 % against a stage more |

**The model so far is 8.633, the RTL estimate about 8.1, about 406 CoreMark/s.** All are alone; what joining the blocks adds is still unknown. The RTL estimate still assumes × 0.94.

## The next step
Loop 6 is not only about timing. `OOO_RENAME2` was made for the distributed schedulers, so it has no busy bits. The unified `OOO_IQ2` compares tags, so it needs `disp_rdy`, saying whether a source is ready already.

So this core's rename needs:

- **Busy bits:** 80 bits, 8 reads, cleared by 9 wakeup tags.
- **Against misses at the DS stage:** a µop between rename and dispatch must not miss a wakeup in between.

The effect on CoreMark/MHz is small (a stage more −0.5 %), but the core needs this. It is the last of the loops; after it comes the judgement of gate S1-A (freezing the configuration).

The record is section 29.12 of [Plan/OOC.md](Plan/OOC.md) (Japanese: [Plan/OOC_J.md](Plan/OOC_J.md)).
<!-- /answer -->

## 179. 2026-11-05 23:36:26 JST

```text
Yes, loop 6
```

<!-- answer -->
**Claude Code's answer**

**As loop 6 I made `OOO_BUSY`, and pushed `OOC_REN3`, joining rename, busy bits and the unified queue (ac83233; 0 Ref on origin/dev). Simulation passes, but timing and LUTs are not measured yet.** Please run the following on Windows; the results go to `output\OOC_REN3_T15`.

```bash
synth_ooo.bat ren3
```

## Changes from what I said last time
Last time I wrote that something against misses at the DS stage was needed. It is not.

- **No new stage:** `OOO_RENAME2`'s R1 is the stage R as it is, and R2, keeping what did not go, is the DS register. The model's depth stands.
- **No snoop of the DS register:** the busy bits are read in the cycle of dispatch, so wakeups up to the cycle before are in them. That cycle's wakeup is `OOO_IQ2`'s to see.

## What was made
- **`OOO_BUSY`:** 80 bits. Set as a µop enters the DS register, cleared by 9 wakeup tags.
- **`OOO_IQ2`:** now takes gaps, as when only slots 2, 3 are left in the DS register.
- **`OOO_RENAME2`:** 3 outputs added, for what goes on at R1's edge.

## The first join of blocks
`OOC_REN3` differs from the measurements alone so far: it joins blocks. 2 paths are in it that no harness had.

| Path | What |
|---|---|
| `adv` | The queue's room, `disp_ready`, the slots that go, to whether R moves |
| `wake` | The queue's ready bit, the select, the wakeup tag, to the busy bits |

The decoded queue, ROB and LQ / SQ are not joined yet.

## Verification
- **Benches:** `tb_busy`, `tb_iq2` (with gaps) and `tb_rename2` (with the new check), all 0 mismatches.
- **Bug injection:** 62 on the queue, `OOO_BUSY` and `OOO_RENAME2`'s new outputs, all detected, read before the commit.
- **For what was undetected:** "a slot not valid holds a non-speculative µop" was not detected at first, as the bench drove 0 on slots not valid. It now drives any value.
- **A false loop:** lint warned of a combinational loop between `disp_ready` and `go`. It was not a real loop; splitting the description removed it.

## What to look at in the measurement
My estimates, both before measuring:

- **Timing:** `adv` about 11 to 14 ns, `wake` about 15 ns. I expect the queue's own `loop`, 15.6 ns, to stay the worst or close to it.
- **LUTs:** about 13.5k (queue 8.9k, rename 3.1k, busy bits about 1.5k).

With this the loops have gone round. Given the result, I set out the material for gate S1-A (freezing the configuration).

The record is section 29.13 of [Plan/OOC.md](Plan/OOC.md) (Japanese: [Plan/OOC_J.md](Plan/OOC_J.md)).
<!-- /answer -->

## 180. 2026-11-06 00:08:13 JST

```text
ren3 finished
```

<!-- answer -->
**Claude Code's answer**

**`OOC_REN3` reached about 16.0 ns (WNS −0.953 ns), 13,368 LUTs. Joining the blocks added only 0.4 ns. With this the 6 loops have gone round, so please decide gate S1-A (freezing the configuration).** The record is pushed (2d33efb; 0 Ref on origin/dev).

## The result
`OOO_IQ2` 9,227 LUTs, `OOO_RENAME2` 3,813, `OOO_BUSY` 326. The busy bits came in far below the estimated 1.5k.

| Class | Slack at 15 ns | Reached |
|---|---|---|
| `loop` | −0.953 | 16.0 ns |
| `wake` (ready bit to busy bits) | −0.444 | 15.4 ns |
| `go` (the queue's room to entries) | −0.237 | 15.2 ns |
| `adv` (the queue's room to R's move) | +0.150 | 14.9 ns |

The worst is the queue's own loop, up 0.4 ns from 15.6 ns alone. The 2 new paths are both within 15.5 ns.

## The material for gate S1-A

| Item | Value |
|---|---|
| Model (as built) | `-O2` 8.633, max optimization 9.445, rv64gc 7.391 (today's core `-O2` 5.805) |
| RTL estimate | About 8.1, 406 CoreMark/s (× 0.94 not checked at this width) |
| Timing (asked for 15 ns) | Worst 16.0 ns. About 4 ns to spare against 20 ns |
| LUTs | About 106.5k (79 %) for the chip. 1.2k to the ceiling of 107.7k |

| Loop | Block | Reached | LUTs |
|---|---|---|---|
| 1, 6 | `OOC_REN3` | 16.0 ns | 13,368 (no payload) |
| 2 | `OOC_EXU2` | Met 15 ns | 20,332 |
| 3 | `OOC_LSU3` | 14.1 ns | 3,326 (no miss logic) |
| 4, 5 | `OOC_FE3` | 15.3 ns | 6,539 (no F1) |

Of the LUTs, 43.6k are measured, 23.3k still estimated, and mmRISC-2's parts and LiteX 39.6k. The main estimates: ROB 8k, F1 and decode etc. 7.5k, control 3k.

## What I recommend: freeze the configuration and go to step 1.2
All 6 loops are within reach, each with a fallback of known price. Nothing measured so far asks for a port to go.

3 things are not settled, though:

- **The whole core at 20 ns is not proven:** in the 100 MHz attempt, long paths between blocks appeared in the core when not cut. Today's core also had little to spare at 20 ns (+0.159 ns), so I expect some here too. The 4 cuts proposed before stay in hand.
- **The LUTs have no room:** 1.2k left, with many parts still estimated. Measured at each step. If short, look in order at `OOO_RAS`, 64 registers (−5.7k, −2.4 %), 3 ALUs (−3.5 %).
- **× 0.94 is not checked at this width:** cycles against the model at each step.

## What needs your decision
- **The gate:** if frozen, step 1.2 next is the width as a parameter of `OOO_CORE`. From here today's 2-wide core is actually reworked.
- **Working targets:** RTL 8.0 and board 7.8 are my proposal. RTL 8.0 needs × 0.927 of the model. Say if they should change.

The record is section 29.14 of [Plan/OOC.md](Plan/OOC.md) (Japanese: [Plan/OOC_J.md](Plan/OOC_J.md)).
<!-- /answer -->

## 181. 2026-11-06 00:11:02 JST

```text
Freeze it and go to step 1.2
```

<!-- answer -->
**Claude Code's answer**

**I recorded the passing of gate S1-A and froze the configuration. As the first piece of step 1.2 (A), I widened today's core, still 2-wide, to ROB 48, LQ / SQ 16 and 12 checkpoints, and pushed it (31af4ee; 0 Ref on origin/dev).** The working targets of RTL 8.0 and board 7.8 stand as well.

## How step 1.2 goes changed
STRATEGY said "the width as a parameter of `OOO_CORE`, with tests at both widths", but that does not fit the blocks built. `OOO_RENAME2`, `OOO_IQ2` and the like are fixed at 4-wide, 6 issues from the start, not parameters of today's blocks.

So it now goes **replacing one at a time, passing lock-step and comparing with the model each time**.

| Piece | What | Model compared with |
|---|---|---|
| **A (done)** | ROB 48, LQ / SQ 16, 12 checkpoints (still 2-wide) | The base with those sizes |
| B | `OOO_RENAME2`, `OOO_BUSY`, 80 registers | The same, no register limit |
| C | Dispatch and commit of 4 (ROB, control) | `w=4` |
| D | `OOO_IQ2`, `OOO_EXU2`, 4 ALUs, register file | 1 LSU port |
| E | `OOO_LSU3`, `OOO_DCH2`, miss logic | 16-byte fetch |
| F | 32-byte fetch, 6 decoded, TAGE M | **8.633** |

C with today's queue may be a dead end, so if it costs more than it teaches, C and D go together.

## The result of A

| CoreMark, no misses | RTL cycles | Model /MHz |
|---|---|---|
| Before | 1,817,188 | 5.805 |
| **A** | **1,806,314 (−0.60 %)** | **5.839 (+0.59 %)** |

The RTL moved as the model predicted.

- **Regression:** `run_core.sh` 0 failures in all runs; `run_coremark.sh` PASS on `OOO_CORE`, `OOO_CPU` and random misses.
- **Registers stay 64:** today's `OOO_RENAME` asks registers − 32 to be a power of two; that goes in B.
- **Not done:** `mutate_core.py` (the core's bug injection) was not run, as only sizes changed. It runs at B.

## The next step
Next, B replaces rename with `OOO_RENAME2` and `OOO_BUSY`. Here a new block first runs inside today's core. The recovery's way (how checkpoints are kept) changes, so joining with `OOO_CTRL` is the main work. Vivado is asked from C on; B does not need it.

The record is sections 29.15, 29.16 of [Plan/OOC.md](Plan/OOC.md) (Japanese: [Plan/OOC_J.md](Plan/OOC_J.md)).
<!-- /answer -->

## 182. 2026-11-06 00:35:03 JST

```text
Yes, on to B
```

<!-- answer -->
**Claude Code's answer**

**Step 1.2's B is done. I replaced the core's rename with `OOO_RENAME2` and `OOO_BUSY`, 80 registers, and pushed it (c273d9b; 0 Ref on origin/dev).** `OOO_DSREG`'s snoop is gone. `OOO_CTRL` needed no change.

## The result

| CoreMark, no misses | RTL cycles | Model /MHz |
|---|---|---|
| A | 1,806,314 | 5.839 |
| **B** | **1,805,278 (−0.06 %)** | 5.839 |

`run_core.sh` 0 failures in all 12 runs; `run_coremark.sh` PASS. On `OOO_CPU` (the real D$) 1,832,102 cycles.

## A fault found
CoreMark passed at once, but `ls-*` and the arch tests failed. **A load to x0 wrote a free register.** The core takes tag 0 as "no write"; the old `OOO_RENAME` gave tag 0 for no destination, `OOO_RENAME2` the top of the free list. Fixed to 0 at DS.

A fault CoreMark alone did not find, so all 12 runs go at every piece from now on.

## Bug injection
`mutate_core.py` detected 96 of 98, every line read. The other 2:

- **"Every µop reads 2 sources":** only more cycles, no wrong value, so left out with a note.
- **"D2: both taken when only µop 0 goes":** a real fault the tests no longer reach. It needs 11 checkpoints open: with 6 that happened, with 12 no test gets there. That line is rewritten in C, with a directed program opening many branches behind a long operation.

## The next step
C makes dispatch and commit 4 wide. ROB, `OOO_CTRL` and the group are reworked, a larger piece than B.

Today's `OOO_IQ` has 2 writes, so C alone may not reach the model's `w=4`. If building it shows little to gain, it goes with D (`OOO_IQ2`, `OOO_EXU2`). When C is done I will ask for a Vivado run of `OOO_CPU` at 20 ns.

The record is section 29.17 of [Plan/OOC.md](Plan/OOC.md) (Japanese: [Plan/OOC_J.md](Plan/OOC_J.md)).
<!-- /answer -->

## 183. 2026-11-06 13:34:52 JST

```text
Please try again
```

<!-- answer -->
**Claude Code's answer**

The last work was done and pushed (c273d9b; 0 Ref on origin/dev), with nothing uncommitted but the prompt log. I summarized B again (`OOO_RENAME2`, `OOO_BUSY`, 80 registers; 12 runs pass, −0.06 % cycles; the load to x0 found; 96 of 98 detected, the 2 explained) and asked about C again.
<!-- /answer -->

## 184. 2026-11-06 13:35:57 JST

```text
Yes, on to C
```

<!-- answer -->
**Claude Code's answer**

**Before C, I put in C0: the core's `OOO_IQ` replaced by the unified queue `OOO_IQ2` (24 entries, the 2-ALU-port form), pushed (dcf5580; 0 Ref on origin/dev).**

#### Why C0
Today's `OOO_IQ` takes only 2 writes a cycle. Widening dispatch to 4 with it would make the queue the narrowest point and gain nothing. `OOO_IQ2` takes 4 writes and gaps from the start, so it went in first, still 2 wide.

The number of ALU ports (`NA`) and port 5 (`P5`) are parameters. The core runs it with 2 ALU ports and no port 5, with the same port assignment as `OOO_IQ`. The bench passes both forms.

#### Results

| CoreMark, no misses | RTL cycles | Model /MHz |
|---|---|---|
| B (queue 10) | 1,805,278 | 5.839 |
| **C0 (queue 24)** | **1,777,906 (−1.52 %)** | **5.980 (+2.4 %)** |

- **Regression:** `run_core.sh` 12 runs with 0 failures, `run_coremark.sh` PASS.
- **Bug injection:** all 97 detected. "Both taken when only µop 0 goes", out of reach at B, is detected again: with the larger queue, 11 checkpoints open.

#### Against the model
The RTL gained 0.9 % less than the model. Replays in the run without misses went from 215 to 522: more loads go ahead and meet partly overlapping stores. Not examined yet; after C I compare cycles by function.

#### Found on the way
When A widened things, the unused core signal `lsu_st_known` stayed 8 bits (no effect on behavior). The core build turns width warnings off, so it went unnoticed. From now on the core is linted with `-Wall` at each piece too.

#### Next step
C makes dispatch and commit 4: the ROB 4 writes and 4 commits, with `OOO_CTRL`, the LSU's dispatch, the trap unit and the lock-step trace widened to 4. It is the largest piece so far. When C is done I will ask for a Vivado run of `OOO_CPU` at 20 ns.

The record is section 29.18 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)).
<!-- /answer -->

## 185. 2026-11-06 14:48:09 JST

```text
Yes, on to C
```

<!-- answer -->
**Claude Code's answer**

**Step 1.2's C (dispatch and commit of 4) is done and pushed (e77e09d; 0 Ref on origin/dev).** The core renames, dispatches and commits 4 µops a cycle. The 2 ALU ports and the 1 LSU port stay as they are; D and E widen them.

#### What changed
- **D2:** it takes up to 4 µops, one instruction each, from the rotated group. `OOO_FUSE` is out of the core: it makes 2 µops out of 4 slots, so with 4 µops a group there is nothing left for it to pair (ALU + branch pairing has been off since 5.21).
- **`OOO_ROB`, `OOO_CTRL`, `OOO_LSU`:** their width is the parameter `ND` (2 or 4).
  - The ROB has `ND` banks; it writes 4 and commits 4.
  - Control stops a group where its checkpoints would exceed 2 (`OOO_RENAME2` takes no more).
  - The LSU treats stores in earlier slots as older than a load.
- **`OOO_IQPL2` (new):** the payload of `OOO_IQ2`. The queue puts one cycle's µops in different banks, so each bank is a LUT RAM with one write, and no live-value table is needed.
- **Trap and trace:** 6 tval inputs; the commit trace and `tb_core` have 4 slots.

#### Results

| CoreMark, no misses | RTL cycles | Model /MHz |
|---|---|---|
| C0 (2 wide) | 1,777,906 | 5.980 |
| **C (4 wide)** | **1,680,878 (−5.46 %)** | **6.350 (cycles −5.84 %)** |

- **Against the model:** the RTL gains only 0.4 % less than the model, down from 0.9 % at C0.
- **Real D$:** `OOO_CPU` too gains −5.04 %.
- **Regression:** `run_core.sh` 12 runs with 0 failures, `run_coremark.sh` PASS.
- **Lint:** the core passes `-Wall` with only the warnings already there at C0.
- **Bug injection:** 95 in the changed units and 100 in the core, all detected.
  - The rewrite had moved the targets of 23 and 19 mutations; I checked all of them before the run and put them on the new lines.
  - New mutations cover slots 2 and 3.
  - "Both taken when only µop 0 goes", out of reach at B, is detected too.

#### Not done yet
At C0 I said I would compare cycles by function after C. Not done: after D, with 4 ALU ports, it tells more, so I do it then.

#### Request
Before D, please run this on the Windows side (20 ns by default; results in `output\OOO_CPU`):
```bash
synth_ooo.bat OOO_CPU
```
`synth_ooo.tcl` now includes the new `OOO_IQPL2`.

The record is section 29.19 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)).
<!-- /answer -->

## 186. 2026-11-06 17:24:57 JST

```text
OOO_CPU finished.
```

<!-- answer -->
**Claude Code's answer**

**`OOO_CPU` at 20 ns after C came out at WNS −14.114 ns.** The cause was the circuit that chooses the trap's tval, so I rebuilt that circuit and pushed it (e1c2343; 0 Ref on origin/dev). The slack after the fix is not measured yet.

#### Results (the last `OOO_CPU` run was the Rev.02 core)

| After place and route | Rev.02 core | C |
|---|---|---|
| LUTs | 36,445 | **55,164** |
| WNS | +0.159 ns, 25 levels | **−14.114 ns, 44 levels** |

The blocks that grew include the ROB (3,717 → 8,643), the queue (1,545 → 6,154), the LSU (3,361 → 6,029) and `OOO_CTRL` (220 → 2,117).

#### The worst paths
All 100 reported paths end at `OOO_TRAP`'s tval registers.
- **First half:** from the ROB's tail to the dispatch decision takes about 8 ns.
- **Second half:** from there the oldest exception was chosen one port at a time. Each port costs about 6 ns, and C made the ports 6.

#### The fix
The positions of the 6 reports are found at the same time, and all are compared at once to choose the oldest. The result chosen is the same as before.
- **Unit:** `tb_trap` PASS.
- **Bug injection:** all 15 trap mutations detected (4 moved to the new lines, 1 added).
- **Regression:** `run_core.sh` 12 runs with 0 failures; CoreMark PASS with the same cycles.
- **Cycle changes:** in `results/core.txt`, 14 lines of short tests with traps or branches changed cycles. I looked into it: only the draw of the random initial values shifted. With zero initial values, old and new give the same cycles on every test.

#### A slip on the way
During the core's lint I stashed the change to `OOO_TRAP.sv` with `git stash` for a moment by mistake. I restored it at once, but the regression running then might have built in that window, so I stopped it and started again from the beginning. The regression results above are from the rerun.

#### What to expect next
By block, the run shows what is slowest after the tval: inside the ROB (−5.95 ns) and the D$ to the ROB (−5.62 ns). I expect about −6 ns (about 26 ns) to remain after the fix. Many of these start at the ROB's tail, that is, the dispatch decision. Going on to D adds more paths, so I propose measuring again and cutting these before D.

The record is section 29.20 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also noted in STRATEGY row 1.6.
<!-- /answer -->

## 187. 2026-11-06 19:05:05 JST

```text
Run started
```

<!-- answer -->
**Claude Code's answer**

Thank you. I appended the English of the last answer and this prompt to PROMPT.md and pushed (68ac9e0; 0 Ref on origin/dev).

I leave the RTL alone while Vivado reads it, so I stop here. Please tell me when the results are out. First I will look at the WNS in `output\OOO_CPU` to check that the tval paths are gone. Then I will pick the next slowest path and cut it. By the current estimate it is the dispatch decision that leaves the ROB's tail, or the path from the D$ to the ROB's exception bits.
<!-- /answer -->

## 188. 2026-11-06 19:37:09 JST

```text
OOO_CPU finished.
```

<!-- answer -->
**Claude Code's answer**

**The second `OOO_CPU` run came out at WNS −0.421 ns, 0.4 ns short of 20 ns.** I cut its worst 2 paths and pushed (d653159; 0 Ref on origin/dev). The slack after the fix is not measured yet.

#### The second run
- **LUTs:** 55,590 (+426)
- **WNS:** −0.421 ns, 26 levels
- The tval paths are gone. Last time I expected "about −6 ns to remain", which was too pessimistic: the placement around the tval chain had dragged the nearby logic along.

#### The 2 paths cut
1. **ROB head → the PRF's LVT (−0.421 ns):** whether the ROB is empty was judged by a subtraction modulo 48 (`used != 0`). It led on to the trap, the kill and the write-back.
   - Now it is a compare: "is head + k not equal to the tail".
   - The commit chain, `trap`, `head_ns` and `head_valid` use it.
2. **ALU 1's WB → CTRL's checkpoint masks (−0.371 ns, 38 levels):** the release of the checkpoint of a branch resolved as predicted came from EX in the same cycle. The path ran through the bypassed operand, the 64-bit branch compare, the misprediction compare and the release.
   - The release now comes from the branch result through a register (`br_valid & ~br_mispred`).
   - A checkpoint lives a cycle longer. Before (6 checkpoints) that cost 2 %; with 12 it costs about 0.1 %.

| CoreMark | C | After the cuts |
|---|---|---|
| g14-o2, no misses | 1,680,878 | 1,682,613 (+0.10 %) |
| `OOO_CPU`, real D$ | 1,704,549 | 1,700,964 (−0.21 %) |

#### Checks
- **Regression:** `run_core.sh` 12 runs with 0 failures; CoreMark PASS.
- **Lint:** no new warnings in the core's `-Wall`.
- **Bug injection:** 42 in the ROB and control units and 101 in the core, all detected.
  - The 3 new mutations: "a µop past the tail commits", "a trap from an empty ROB" and "a mispredicted branch's checkpoint is released too".
  - In the first form, one was not detected. On inspection it was a logically equivalent mutation, so I removed the redundant part from the RTL. The cycles are the same before and after.

#### The paths likely next
Next come ALU 0's EX to the CSRs' `tselect` (−0.201 ns) and the wakeup into `OOO_IQ2` (−0.056 ns). Both are small enough to move with placement.

The record is section 29.21 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also noted in STRATEGY row 1.6.
<!-- /answer -->

## 189. 2026-11-06 21:18:51 JST

```text
OOO_CPU finished.
```

<!-- answer -->
**Claude Code's answer**

**The third `OOO_CPU` run came out at WNS −2.097 ns, worse than the last.** I cut the start of the new worst path and pushed (0d8a5c3; 0 Ref on origin/dev). The slack after the fix is not measured yet.

#### The third run
- **LUTs:** 54,795
- **WNS:** −2.097 ns, 27 levels
- The 2 paths cut in 29.21 do not appear.
- **The new worst path:** from the CSRs' privilege level (`priv_r`) to the ROB's exception bits; of its 21.8 ns, 18.0 ns (82 %) is routing.
  - It runs through the interrupt request `irq_pend` (5 LUT levels in the CSRs), the trap, the kill, the LSU, the D$, the LSU's write-back and the completion into the ROB.
  - `priv_r` was also where the worst path into most blocks started.
- **Why it got worse:** I take it that the same long chains were placed differently after small changes: a swing from −0.42 ns to −2.10 ns.

#### What I cut
In `OOO_TRAP`, `irq_pend` and the interrupt's cause go through a register and are used a cycle late. Behavior is unchanged.
- **CSR writes:** what changes interrupt enables and pending bits is a CSR write. It is a non-speculative µop that writes in EX, and `ns_busy` holds interrupts off from the cycle after its issue to the cycle after its commit.
- **Traps and MRET / SRET:** both empty the ROB.
- **External interrupts:** the core's external interrupt inputs are all 0 for now.

#### Checks
- **Unit:** `tb_trap`'s model also takes the interrupt a cycle late; PASS (9,090 interrupts).
- **Regression:** `run_core.sh` 12 runs with 0 failures; CoreMark PASS with the same cycles.
- **Cycle changes:** in `results/core.txt`, 11 lines changed cycles. With zero initial values, old and new give the same cycles on every test, so only the random initial values shifted.
- **Bug injection:** 16 in the trap unit and 101 in the core, all detected.
- **Lint:** no new warnings in the core's `-Wall`.

#### What remains in one cycle
From the trap through the kill, the LSU and the D$ to the completion is still one cycle. If the next run still falls short there, next I make the restore and dispatch not wait on the trap: there is no need to wait, since the next cycle's flush overrides them anyway.

The record is section 29.22 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also noted in STRATEGY row 1.6.
<!-- /answer -->

## 190. 2026-11-06 23:00:27 JST

```text
OOO_CPU finished.
```

<!-- answer -->
**Claude Code's answer**

**The fourth `OOO_CPU` run came out at WNS −0.647 ns.** The worst path was exactly the chain that 29.22 described as "still in one cycle", so I cut it and pushed (9fb61fe; 0 Ref on origin/dev). The slack after the fix is not measured yet.

#### The fourth run
- **LUTs:** 54,705
- **WNS:** −0.647 ns, 25 levels
- The paths starting at the CSRs' `priv_r` are gone.
- **The worst path:** it starts at the ROB's head.
  - It runs through the read of the head's done and exception bits (a choice of 48), the trap, the restore held off by the trap, the kill, the LSU, the D$, the write-back and the completion into the ROB (83 % routing).
  - From the same kill there is also a path through the MDU's result to the PRF's LVT (−0.613 ns).
  - The LSU's own `restore` was on this chain too.

#### What I cut
The kill and the LSU's restore no longer wait on the trap or replay of the same cycle.
- **ROB:** a new output `restore_k` (a mispredicted branch is in the ROB): a restore that does not look at the trap.
- **CTRL:** the kill is made from this `restore_k`, which also goes to the LSU. In a cycle where a trap meets a misprediction the kill acts, but the next cycle's flush overrides everything, so it does no harm.
- **Inside CTRL:** the rest of the restore (renaming, the live checkpoints, the DS register) still waits on the trap as before. A first form changed that internal state too and the bench found the difference, so it stays as it was.
- **The ROB's `live()`:** no more subtraction; two compares.

| CoreMark | 29.22 | Now |
|---|---|---|
| g14-o2, no misses | 1,682,613 | 1,682,490 (−0.01 %) |
| `OOO_CPU`, real D$ | 1,700,964 | 1,699,305 (−0.10 %) |

#### Checks
- **Unit:** `tb_rob`, `tb_ctrl` and `tb_lsu` PASS. The benches now check `restore_k` and the kill in a cycle that meets a trap.
- **Regression:** `run_core.sh` 12 runs with 0 failures; CoreMark PASS.
- **Bug injection:** 98 in the ROB, control, LSU and trap units and 101 in the core, all detected.
  - 4 new mutations in the units.
  - "The kill back on the old `restore`" went undetected, but it is the earlier, correct form, so I took it off the list.
  - In the core, one ("LSU: stores never committed") pointed at a line I had changed; I moved it and reran the whole campaign.
- **Lint:** no new warnings in the core's or the harnesses' `-Wall`.

The record is section 29.23 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also noted in STRATEGY row 1.6.
<!-- /answer -->

## 191. 2026-11-07 09:02:59 JST

```text
CPU_OOO finished.
```

<!-- answer -->
**Claude Code's answer**

**The fifth `OOO_CPU` run came out at WNS −0.068 ns, 0.07 ns short of 20 ns.** I cut the paths that remained and pushed (66078be; 0 Ref on origin/dev). The slack after the fix is not measured yet.

#### The fifth run
- **LUTs:** 54,764
- **WNS:** −0.068 ns, 21 levels
- Only 16 paths are below 0, all to the write address of one bank of the IQ's payload (`OOO_IQPL2`).
- **The path:** the ROB head's done/exception bits, the trap, CTRL's recovery judgment (`rcv`), whether to dispatch (`d_go`), the IQ's entry assignment, the payload's write address.
- Everything else has slack. The next tightest is from the LSU to the ROB's completion, +0.131 ns.

#### What I cut
Dispatch no longer waits on the trap or replay of the same cycle. Its conditions are just three: not `flush_q`, not in a restore (`restore_k`), and room.
- **ROB:** dispatching in a trap cycle is fine; the ROB's tail goes back to the head.
- **Elsewhere:** the next cycle's flush clears the queue, the LSU and the DS register.
- **Renaming:** still waits on the trap as before.
- **Cycles:** not changed at all on any test (no diff in the result files): what a trap cycle dispatches is cleared in the next cycle.

#### Checks
- **Unit:** `tb_ctrl` PASS. Its model now allows dispatch in a cycle of trap or replay and not in a cycle of `flush_q` or restore.
- **Regression:** `run_core.sh` 12 runs with 0 failures; CoreMark PASS.
- **Bug injection:** 21 in the control unit and 101 in the core, all detected. The new unit mutations are "dispatch in a cycle of restore" and "dispatch in a cycle of `flush_all`".
- **Lint:** no new warnings in the core's `-Wall`.

If the next run meets 20 ns, I go on to D (4 ALU ports). The record is section 29.24 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also noted in STRATEGY row 1.6.
<!-- /answer -->

## 192. 2026-11-07 10:31:34 JST

```text
CPU_OOO finished.
```

<!-- answer -->
**Claude Code's answer**

**The sixth `OOO_CPU` run came out at WNS −0.226 ns.** The paths starting at the ROB's head are gone, and only 3 kinds remain below 0. I cut 2 of them and pushed (b9d4bdd; 0 Ref on origin/dev). The slack after the fix is not measured yet.

#### The sixth run (54,463 LUTs)
1. **ALU 1's WB → the ROB's done bits (−0.226 ns, 33 levels):** the path runs through the bypassed operand, the 64-bit branch compare, the misprediction compare and the completion in EX. The rule "a branch resolved as predicted completes in EX, a mispredicted one does not" rode on that compare.
2. **The D$'s tag RAM → the ROB's exception bits (−0.149 ns, 24 levels):** through the hit check and the fill, the LSU's write-back and the load's completion.
3. **ALU 0's EX → tval (−0.043 ns):** the CSRs' illegal-access check itself is the long part. The tval choice has hardly any levels to take out, so I left it this time.

#### What I cut (`OOO_CORE`)
- **Branch completion:** every branch and jalr completes through the registered resolution (a cycle after EX). Branches resolved as predicted are a cycle later too.
- **Load completion:** reported to the ROB a cycle after M. Only the ROB's done bit (commit) is delayed; the register file write and the wakeup are not.
- **Safety:** a late completion does no harm even if its µop was killed or flushed in between.
  - In the ROB, writing a new entry wins over a completion.
  - After a restore or flush, dispatch waits a cycle, so a freed entry is given out again only after the late completion has been written.

| CoreMark | 29.24 | Now |
|---|---|---|
| g14-o2, no misses | 1,682,490 | 1,685,110 (+0.16 %) |
| g14-sflto, no misses | 1,642,805 | 1,634,219 (−0.52 %) |
| `OOO_CPU`, real D$ | 1,699,305 | 1,702,880 (+0.21 %) |

#### Checks
- **Regression:** `run_core.sh` 12 runs with 0 failures; CoreMark PASS.
- **Bug injection:** 103 in the core, all detected. I moved the 2 that pointed at changed lines and added 3 new ones (a mispredicted branch never completes, a branch resolved as predicted never completes, a load's exception a cycle before its completion).
- **Lint:** no new warnings in the core's `-Wall`.

The record is section 29.25 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also noted in STRATEGY row 1.6.
<!-- /answer -->

## 193. 2026-11-07 12:06:00 JST

```text
CPU_OOO finished.
```

<!-- answer -->
**Claude Code's answer**

**The seventh `OOO_CPU` run meets 20 ns (50 MHz).** I recorded it and pushed (dd0013b; 0 Ref on origin/dev). D is not started yet.

#### The seventh run
- **WNS:** +0.026 ns, TNS 0, no failing endpoint. Hold (+0.028 ns) and pulse width are met too.
- **Between registers:** +0.698 ns, 19 levels.
- **The overall worst:** from the I$'s response port `ic_resp_data` (6 ns of input delay) to the micro-BTB; it comes from the input-port constraint of measuring out of context.
- **LUTs:** 54,730 (49,850 logic + 4,880 LUT RAM). FFs: 21,721 after synthesis.
- None of the path kinds that were the problem in 29.20 to 29.25 comes near 0.

#### The way there (from C as it was)

| Run | WNS | Cut after it |
|---|---|---|
| 1 | −14.114 ns | the oldest tval chosen in parallel |
| 2 | −0.421 ns | the ROB's emptiness by compares; checkpoint release through a register |
| 3 | −2.097 ns | the interrupt request through a register |
| 4 | −0.647 ns | the kill and the LSU's restore do not wait on the trap |
| 5 | −0.068 ns | dispatch does not wait on the trap |
| 6 | −0.226 ns | branches and loads complete a cycle later |
| **7** | **+0.026 ns** | — |

- Every cut was a chain that going 4 wide had made long within one cycle. Nothing was taken from the configuration.
- The total effect on CoreMark cycles was +0.25 % (1,680,878 → 1,685,110).
- Every time, routing was about 80 % of the delay, and even small changes swapped the worst path. From D on, each step will likely need several Vivado runs.

D is 4 ALU ports, `OOO_EXU2`, a register file of 6 writes and 11 reads, `OOO_IQ2` with `NA` = 4 and a payload with 6 reads. The record is section 29.26 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also noted in STRATEGY row 1.6.
<!-- /answer -->

## 194. 2026-11-07 12:11:35 JST

```text
Yes, start D
```

<!-- answer -->
**Claude Code's answer**

**Step 1.2's D (4 ALU ports) is done and pushed (e00808d; 0 Ref on origin/dev).** CoreMark cycles fell 6.70 %. The model, though, predicts 9.6 %, so 2.9 % is still missing. Timing at 20 ns is not measured yet either.

#### Where I departed from the plan (2)
- **µops that branch, jump or use the pc go to ALU0 only.** They are branches, jal, jalr and auipc.
  - So branch resolution (ROB, CTRL, FERS, predictor training) and the pc array's reads all stay 2 ports wide.
  - Measured with a new model option `br_p`, the cost is at most 0.1 % (7.034 → 7.026).
- **`OOO_EXU2` is not used as it is.** I widened to 4 the core's own port circuits, checked through A to C and meeting 20 ns. EXU2's approach (choosing the bypass in RR) is kept for when timing falls short.

#### ALU1..3's operations
In the first form, ALU1..3 were the old ALU1 (add/sub, slt and logic only). Shifts and the rest then piled onto ALU0, and cycles went **up 1.8 %** (ALU0 issued in 75 % of all cycles). So OOO_ALU got a middle configuration `MID`.
- **ALU1..3 (`MID`):** adds shifts, Zba, andn/orn/xnor, sext/zext and czero.
- **ALU0 only:** counts, rotates, min/max, Zbs, bext, orc.b, rev8.

| CoreMark, no misses | RTL cycles | Model |
|---|---|---|
| C (meeting 20 ns) | 1,685,110 | 6.350 |
| **D** | **1,572,276 (−6.70 %)** | **7.026 (cycles −9.6 %)** |

- **Issues per port:** ALU0 848k, ALU1 162k, ALU2 487k, ALU3 998k, LSU 714k.
- **Replays:** 922, up from C's 484.
- **Real D$ (`OOO_CPU`):** −7.2 %.

#### A fault found on the way
With 2 ALU ports as a check, the core hung on its first store. It read the LSU's issue from the queue's port `NAP` instead of port 4. At NAP=4 the two coincided, so D's behavior is not affected. Now it reads port 4 whatever NAP is.

#### Checks
- **Unit:** the ALU benches (including the new `tb_alum`) and the decoder bench PASS.
- **Regression:** `run_core.sh` 12 runs with 0 failures; CoreMark PASS.
- **Bug injection:** 50 in the units and 105 in the core, all detected.
- **Lint:** no new warnings in the core's `-Wall`.

#### Next options
1. **A Vivado run:** `OOO_CPU` at 20 ns. D added read ports and bypass inputs, so I would check this first.
2. **Comparison by function:** look into the 2.9 % gap to the model and the rise in replays by comparing with the model function by function. It has been "after D" since C, and it can run alongside the Windows-side run.

The record is section 29.27 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also noted in STRATEGY row 1.3.
<!-- /answer -->

## 195. 2026-11-07 15:25:58 JST

```text
CPU_OOO finished.
```

<!-- answer -->
**Claude Code's answer**

**D's `OOO_CPU` came out at WNS −0.640 ns at 20 ns, with 66,949 LUTs.** I cut the 3 largest of the negative paths and pushed (3953f34; 0 Ref on origin/dev). The slack after the fix is not measured yet.

#### Results
- **LUTs:** 66,949, +12.2k from C. Most of the growth is the PRF (3.6k → 9.6k, 5 writes and 10 reads); the payload went from 0.9k to 1.4k.
- **Negative paths:**
  1. **ROB head → the PRF's LVT (−0.640 ns):** through `restore_k`, the kill, the MDU's result acknowledge, port 0's write and the LVT's choice (5 writes).
  2. **ALU0's EX → tval (−0.377 ns):** the CSRs' illegal check left in 29.25, now worse.
  3. **D$ → the write enable of the PRF's LSU bank (−0.213 ns):** from the hit check through `m_ok` to `rf_valid`.
  4. **Within 0.13 ns of 0:** the fetch buffer, renaming, the payload.

#### What I cut
- **Port 0's PRF write does not wait on the kill:** the MDU has a new output `res_we`. Writing a value into a killed µop's register is harmless, since its tag is not given out again in that cycle. The WB register, completion and wakeup still use `res_valid`.
- **The LSU's PRF write does not wait on the hit:** with a new output `rf_we`, every load in M writes. On a miss the value is wrong, but it goes into that load's own register. The dependents are saved by the replay, and the fill writes the right value later. The bypass keeps `rf_valid`.
- **A CSR µop completes and reports its tval a cycle later:** through a register and a completion port of its own. CSR runs one at a time at the ROB head, so the cost is just one cycle per CSR instruction.

| CoreMark | 29.27 | Now |
|---|---|---|
| g14-o2, no misses | 1,572,276 | 1,570,475 (−0.11 %) |
| `OOO_CPU`, real D$ | 1,580,884 | 1,572,482 (−0.53 %) |

#### Checks
- **Unit:** `tb_mdup` and `tb_lsu` PASS. They now check the relations the new write enables must keep (with `res_valid` there is always `res_we`, and so on).
- **Regression:** `run_core.sh` 12 runs with 0 failures; CoreMark PASS.
- **Bug injection:** 46 in the MDU and LSU units and 109 in the core, all detected. I moved the 8 that pointed at lines rewritten this time and added 7 new ones.
- **Lint:** no new warnings in the core's `-Wall`.

Comparing the 2.9 % gap to the model function by function is not started yet. The record is section 29.28 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also noted in STRATEGY row 1.6.
<!-- /answer -->

## 196. 2026-11-07 20:31:59 JST

```text
CPU_OOO finished.
```

<!-- answer -->
**Claude Code's answer**

**D's second `OOO_CPU` run meets 20 ns between registers.** I recorded it and pushed (e23a6f3; 0 Ref on origin/dev).

#### Results
- **Between registers:** +0.144 ns, 21 levels (from the ROB head to the decoded group register's reset). None of the 3 paths cut in 29.28 is below 0 any more.
- **Hold and pulse width:** both met.
- **LUTs:** 67,196.
- **Overall WNS:** −0.217 ns (4 failing endpoints).

#### Why the overall WNS is negative
All 4 failing paths run from the I$'s response port `ic_resp_data` to the micro-BTB's pc register. They come from the harness assuming 6 ns of delay on the input ports.
- The same path was the worst at 29.26 too, when C met timing (+0.026 ns then).
- In the real chip, what drives it is the I$'s block RAM (step 1.7).
- F rebuilds the fetch (`OOO_UBTB2`, `OOO_FDEC2`), so I look at it again there.

So as a core, I think D can be taken to meet 20 ns.

#### LUT outlook
`OOO_CPU` is 67.2k. E (the second LSU port) and F (32-byte fetch, 6 decoded) come next. mmRISC-2's blocks (FPU, MMU, full-size caches) are separate, outside this. The whole-chip budget was set at gate S1-A at about 106.5k.

#### Candidates for next
1. **Comparison with the model by function:** D's gain is −6.7 % in RTL against −9.6 % in the model, a gap of about 3 %. Replays also doubled, from 484 to 922. Going on to E without finding the cause would make the reasons for the gap hard to see.
2. **Go on to E:** put in the second LSU port (`OOO_LSU3`, `OOO_DCH2`).

The record is section 29.29 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also noted in STRATEGY row 1.6.
<!-- /answer -->

## 197. 2026-11-07 20:36:31 JST

```text
Compare first
```

<!-- answer -->
**Claude Code's answer**

**The 2.9 % gap to the model came from a difference in the front-end assumption.** D itself got faster just as the model predicts. I recorded it and pushed (cb16579; 0 Ref on origin/dev).

#### How I looked
I added `CORE_BYPC` to `tb_core`. It counts the cycles between commits by the pc of the instruction that ends the interval, the same way as the model's `OOO_BYPC`. Summing these by function from the ELF's symbols, I compared C and D in both RTL and model.

#### What I found
- **Most of the gap was in one function.** Of the 36.8k cycles lost, 28.6k were in `matrix_mul_matrix`.
  - In its inner loop the back end (ALU0, LSU, queue, ROB) waits for nothing.
  - Renaming takes all it is given. Yet in nearly 4 cycles of 10 the front end gives only 1 µop.
- **The cause is the decode width.** The loop's 28 bytes span 3 blocks of 16 bytes. Today's RTL decodes one block a cycle, so an iteration takes 4 cycles. The model's base assumes 2 blocks a cycle: the form OOO_FBUF3 brings in F.
- **With the model at 1 block like the RTL, the gains agree.**

| g14-o2 | C | D | C → D |
|---|---|---|---|
| RTL | 1,685,110 | 1,570,475 | **−6.80 %** |
| model (1 block a cycle) | 1,579,152 | 1,475,215 | **−6.58 %** |
| model (base so far) | 1,574,685 | 1,423,245 | −9.62 % |

The RTL being about 6.5 % slower than the model has been the same since C; D did not add to it.

#### What remains
- **Replays (C 669 → D 922):** almost all in `core_bench_list`'s search loops. Right after the stores that rewrote the list's pointers, loads that meet a store with no address yet are cancelled and replayed at commit. D runs further ahead and meets more of these.
- **`core_bench_state`:** the model shrinks from C to D, but the RTL grows slightly, and the RTL stays 52 % slower than the model in this function. The back end does not wait, and in about 30 % of cycles the front end gives nothing. The cause is not known yet.
- **Start-up and `ee_printf`:** about 15k cycles, not in the model's trace.
- **Added to the model:** `ld_cmt` and `br_cmt` (the completion delays put in at 29.25); their effect is about 0.

#### Proposals
1. Until F, compare with the model at `dec_block=1`.
2. Handle the replays in E (`OOO_LSU3`) as a mechanism that holds a load that was cancelled before until the older store's address is known (a wait table, the model's `ld_wt`).
3. Look at `core_bench_state`'s front end in F.

The record is section 29.30 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also noted in STRATEGY row 1.3.
<!-- /answer -->

## 198. 2026-11-07 21:10:49 JST

```text
Go to E
```

<!-- answer -->
**Claude Code's answer**

**I planned E and recorded it (af0fde8; 0 Ref on origin/dev).** No RTL is touched yet.

#### What E is
E replaces `OOO_LSU` (which uses mmRISC-2's DCACHE through OOO_DCAD) with `OOO_LSU3`.
- **What `OOO_LSU3` has:** 2 load ports at load-use 2, a write-back D$ in block RAM (16 KB, a copy of the arrays per port), a DTLB, and tries of loads that had to wait.
- **What it does not have yet:**
  - the miss handling (filling a line, writing back a dirty line)
  - the path for what is not cacheable (tohost, MMIO)
  - AMO, LR, SC

#### The model's estimate (D → E)

| | g14-o2 | g14-sflto | g13-o2-zb |
|---|---|---|---|
| today's front end (1 block a cycle) | −3.8 % | −6.2 % | −3.8 % |
| F's front end | −6.5 % | −7.3 % | −5.8 % |

#### How it goes (each step through lock-step before the next)
- **E1 (OOO_CORE):** replace with `OOO_LSU3`.
  - Turn on the queue's port 5 (the second load).
  - Compute addresses in EX, and put tries in when port 4 is free.
  - Put load results into the bypass and the PRF (6 writes, 11 reads); translation stays off.
  - Take the miss handling's interface out of the core, and build a model of the miss handling (line fills, random latencies, write-backs) on `tb_core`'s side.
- **E1b:** add what is not cacheable and AMO/LR/SC, both at the ROB head, non-speculative, through a port of their own that does not go through the D$.
- **E2 (OOO_CPU):** build the miss handling anew (fills by AXI4 bursts, write-backs of victims, the uncached path on AXI4-Lite, write-backs for FENCE.I). mmRISC-2's DCACHE and OOO_DCAD go.
- **E3:** measure `OOO_CPU` at 20 ns. Then, if the replays seen in 29.30 remain, add the wait table.

Translation (page walks) goes with the MMU in step 1.8, the I$ in 1.7; neither is in E. E1 alone means rewriting both the core's LSU side and `tb_core`'s D$ model.

The record is section 29.31 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)).
<!-- /answer -->

## 199. 2026-11-07 21:17:14 JST

```text
Start E1
```

<!-- answer -->
**Claude Code's answer**

**E1 is done and pushed (d32bb71; 0 Ref on origin/dev).** The core runs on `OOO_LSU3` (with a D$ of its own and 2 load ports). CoreMark got 2.1 % faster than at D.

#### What changed (`OOO_CORE`)
- **LSU:** `OOO_LSU` replaced by `OOO_LSU3` (with the D$ arrays `OOO_DCH2` and the DTLB).
- **Queue:** port 5 (LSU1, loads only) on. The PRF has 6 writes and 11 reads; the bypass has 6 inputs.
- **The LSU's 2 ports:** RR and EX are in the core, and the address is computed in EX. `OOO_LSU3`'s tries go in when the queue leaves LSU0's RR free.
- **Dispatch numbering:** each slot's LQ/SQ number, the boundary of the stores older than a load, and the tails for the checkpoints are now counted in the core.
- **Completion:** completion ports for 2 loads and 1 store; tval for a misaligned access on either LSU port. Translation (page walks) stays off.
- **Miss handling:** moved out of the core (`dc_miss_*`, `dc_tw_*`, `dc_rf_*` and so on).

#### Test bench
- **Miss handling model:** a new `DMissModel` handles line fills and way choice.
- **Memory:** updated by committed stores, so evicting a dirty line needs no write-back.
- **tohost:** the `tohost` that HTIF sets back to 0 leaves a stale value in the D$, so the D$'s line is taken out once the SQ is empty.
  - At first it was taken out too early, before the store had reached the D$, so CoreMark kept reading tohost and hung.
  - Fixed by looking at `sq_drained` 2 cycles after the store's commit.
- **The real path:** this is a bench-side fix; the real path for what is not cacheable is built in E1b.

| CoreMark | D | E1 | model (D → E) |
|---|---|---|---|
| g14-o2 | 1,570,475 | 1,537,421 (−2.1 %) | −3.8 % |
| g14-sflto | 1,534,517 | 1,449,754 (−5.5 %) | −6.2 % |
| g13-o2-zb | 1,644,240 | 1,603,602 (−2.5 %) | −3.8 % |

D was measured with an ideal D$ on which every load hits. E1's numbers are with the real 16 KB one, including the first 578 line fills (cold misses).

#### Checks
- **Regression:** `OOO_CORE`'s 8 runs all with 0 failures; CoreMark's 3 PASS.
- **Runs left out:** `OOO_CPU` is not built until the miss handling (E2) exists. The 4 runs of `run_core.sh` and 1 of `run_coremark.sh` are off; `CPU=1` brings them back.
- **Lint:** no new warnings.
- **Bug injection:** 110 of 113 detected in the core. I moved the 12 that pointed at lines E1 rewrote and added 4 new ones. The 3 not detected:
  - "A mispredicted branch's checkpoint is released too" has been equivalent since 29.21/29.23, so I took it out.
  - "A divide result to x0 is forwarded" and "slots 2 and 3 leave `rob_insn` unwritten" are real faults. E1 changed the timing and today's tests no longer reach those situations. Tests that aim at them are needed.

The record is section 29.32 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also noted in STRATEGY row 1.4.
<!-- /answer -->

## 200. 2026-11-07 23:48:59 JST

```text
Go to E1b
```

<!-- answer -->
**Claude Code's answer**

**E1b (what is not cacheable) is done and pushed (52c9374; 0 Ref on origin/dev).** AMO/LR/SC are not done yet; I propose splitting them off as E1c.

#### What changed (`OOO_LSU3`, `OOO_CORE`, `tb_core`)
- **The check:** outside the cacheable range `[CBASE, CTOP)` (today 0x8000_0000 to 0xFFFF_FFFF), and the one line `uc_line` names (the simulation's tohost), is not cacheable.
- **Loads:** once a load is known to be for what is not cacheable, it does not use the D$'s or the SQ's value and waits. When it is the ROB head and the SQ is empty, it goes to read the device through a port of its own. The answer's value goes through M once more to become its result.
- **Stores:** at the end of the drain, written to the device instead of the D$.
- **Device accesses:** one at a time (port `dc_uc_*`).
- **Test bench:** a new `UcModel`. tohost is not cacheable now, and E1's fix of "take out the line once the SQ is empty" is gone.

| CoreMark | E1 | E1b |
|---|---|---|
| g14-o2 | 1,537,421 | 1,536,572 |
| g14-sflto | 1,449,754 | 1,447,730 |

The console's 502 characters became 502 device writes and 502 device reads. D$ line fills also fell from 578 to 75, as E1's fix filled tohost's line again at every character.

#### Checks
- **Unit:** `tb_lsu3` passes as before with the whole space cacheable (its pages include 0x80_8000_0000). The path for what is not cacheable is checked by the core's lock-step.
- **Regression:** `OOO_CORE`'s 8 runs all with 0 failures; CoreMark PASS.
- **Lint:** no new warnings.
- **Bug injection:** 114 of 119 detected in the core. Of the 7 added on the path for what is not cacheable, 3 went undetected (the value taken from the D$/SQ, reading before older stores, reading before being the head).
  - The bench has no device but tohost (plain memory), so reading early gives the same value.
  - Catching them needs a device whose value changes when read (a counter, say) and tests that read it.
  - The 2 left from E1 (a divide result to x0 forwarded, `rob_insn` of slots 2 and 3) are still not reached by the tests either.

#### Not yet done
- **AMO/LR/SC:** the decoder classes them as non-speculative µops of the LSU, but nothing executes them. A-extension tests (rv64ua) are not in the regression either. CoreMark does not need them and Linux (step 1.8) does, so I propose adding them as E1c, before or after E2, or together with the MMU.
- **`OOO_CPU`:** stays out until E2 (the miss handling) is built.

The record is section 29.33 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also noted in STRATEGY row 1.4.
<!-- /answer -->

## 201. 2026-11-08 03:05:18 JST

```text
Go to E2
```

<!-- answer -->
**Claude Code's answer**

**E2 is done and pushed (f3b45a9; 0 Ref on origin/dev).** `OOO_CPU` runs with the new miss handling, and mmRISC-2's DCACHE and OOO_DCAD are gone. Timing at 20 ns is not measured yet.

#### A decision: the D$ is written through
`OOO_LSU3`'s arrays have no port to read the data of a line being evicted (the 2 loads use the read ports). So every store written into the D$ is written to memory too.
- **The gain:** no write-back on eviction and none for FENCE.I. A fill just waits for the earlier writes to reach memory.
- **Against 29.31:** 29.31 said write-back, but it is write-through for now. If bus traffic becomes a problem, a read port for the evicted line and dirty bits can make it write-back.

#### `OOO_DMISS` (new)
- **Line fill:** requests go into a queue of 4, a line asked twice once. When the earlier writes are done, the tag of a free or a random way is made invalid and 8 beats are read over AXI4. The words read go into the arrays, the tag is made valid, and `fill_done` is returned.
- **Write-through:** from a queue of 8, one-beat writes on AXI4.
  - At first AW → W → B were waited for one at a time, and `OOO_CPU`'s CoreMark got 12.6 % slower.
  - With the address, data and answer going on apart so that several overlap, the difference from the bench's model shrank to 0.14 %.
- **Devices:** one at a time over AXI4-Lite.
- **FENCE.I:** done once the writes are out.

| CoreMark | D (`OOO_CPU`) | E2 (`OOO_CPU`) |
|---|---|---|
| g14-o2 | 1,572,482 | 1,539,579 (−2.1 %) |

#### The test bench made stricter
- **Write stalls:** the AXI4 memory model now and then stops taking writes for 20 to 50 cycles.
- **Memory check after the end:** after a program ends, 3,000 more cycles run, and then the memory the D$ wrote is compared in full with the memory of the committed stores.
  - In the first form, the loop exited at the end at once and the drain never ran. So the last write had not arrived, and a false mismatch was reported. Fixed.
- **The resulting number:** after adding the write stalls, `OOO_CPU`'s CoreMark is 1,541,084.

#### Checks
- **Regression:** all 12 runs with 0 failures (`OOO_CPU`'s 4 are back); CoreMark's 4 PASS.
- **Unit:** `tb_lsu3` PASS.
- **Lint:** no new warnings.
- **Bug injection:** 120 of 126 detected in the core. OOO_DMISS's mutations run on `OOO_CPU`; 6 of 7 detected.
  - "A fill before the writes reach memory" only shows when a written line is evicted and filled again while its write waits, and the tests do not reach that.
  - Besides, 2 from 29.32 and 3 from 29.33 remain. All are work for aimed tests.

#### What remains
- **AMO/LR/SC (E1c):** not implemented yet.
- **Aimed tests:** to catch the 6 mutations not reached; to be written.
- **Vivado run:** E1 to E2 put the D$'s arrays and search, and the miss handling, into the core and `OOO_CPU`. `OOO_DMISS` is added to `synth_ooo.tcl`.

The record is section 29.34 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also noted in STRATEGY row 1.4.
<!-- /answer -->

## 202. 2026-11-08 12:11:52 JST

```text
OOO_CPU run finished.
```

<!-- answer -->
**Claude Code's answer**

**E's `OOO_CPU` came out at WNS −0.144 ns at 20 ns (5 failing endpoints).** I fixed 3 things and pushed (3f48e83; 0 Ref on origin/dev). The slack after the fix is not measured yet.

#### Results
- **LUTs:** 67,392, about the same as D.
  - mmRISC-2's DCACHE (6.5k) and OOO_DCAD are gone.
  - In their place, `OOO_LSU3` (3.2k), `OOO_DMISS` (3.1k) and the PRF (12.3k, 6 writes and 11 reads) grew.
- **Waste found:** `OOO_DMISS` had as many as 7,824 flip-flops. Its copy of the tags did not go into LUT RAM but became flip-flops and selection logic.
- **Negative paths:**
  - from the ROB head's exception bit through the trap and the rename go/no-go to the front end's group register (−0.144 ns)
  - 2 paths that choose a CSR µop's instruction bits in EX from `rob_insn`'s 48 to 1, then go through the CSR decode to the PRF's write data or the CSRs (about −0.13 ns)
- **The I$ port path that was a problem at D:** not among the worst this time.

#### What I fixed
- **Renaming no longer waits on the trap either** (the same treatment as dispatch in 29.24). What renames in a trap cycle is put back to the committed RAT and free list by the next cycle's flush.
- **A CSR µop's instruction bits are read in RR and passed to EX in a register.**
- **`OOO_DMISS`'s copy of the tags is now LUT RAM, one per way.**

#### Checks
- **Cycles:** CoreMark gave exactly the same cycles on every run.
- **Unit:** `tb_ctrl` PASS (its model now renames in a trap cycle too).
- **Regression:** all 12 runs with 0 failures; CoreMark's 4 PASS.
- **Bug injection:** all 21 detected in the control unit. In the core, 120 of 126; the 6 not reached are the same as in 29.34.
- **Lint:** no new warnings.

The record is section 29.35 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also noted in STRATEGY row 1.6.
<!-- /answer -->

## 203. 2026-11-08 13:51:39 JST

```text
OOO_CPU run finished.
```

<!-- answer -->
**Claude Code's answer**

**E's second `OOO_CPU` run meets 20 ns (50 MHz).** I recorded it and pushed (87630fb; 0 Ref on origin/dev).

#### Results
- **Timing:** WNS +0.210 ns, TNS 0, no failing endpoints. Hold and pulse width are met too. The worst path is 17 levels, from ALU3's WB register to the PRF's write data.
- **Size:** 63,938 LUTs (−3.4k from the last run), 15,682 FF (−7.4k).
  - `OOO_DMISS` went from 3,135 LUTs and 7,824 FF to 731 LUTs and 355 FF.
  - With the second load port, the D$ arrays and the miss handler in, it is 3.3k LUTs smaller than at D.

#### Where E stands
CoreMark without misses (g14-o2) takes 1,541,084 cycles on `OOO_CPU`. That is −2.0 % from D's 1,572,482, and it meets 20 ns.

#### What is left in E
- **E1c:** making AMO, LR and SC work. Linux (step 1.8) needs them.
- **Directed tests:** to catch the 6 mutations today's tests do not reach (29.32–29.34). They need a device whose reads change it, an eviction and refill while writes wait, and so on.

#### Next candidates
- **F (the 32-byte front end):** the 2.9 % gap from the model found in 29.30 should come back here.
- **E1c and the directed tests:** first, if E is to be closed before F.

The record is section 29.36 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also noted in STRATEGY row 1.6.
<!-- /answer -->

## 204. 2026-11-08 14:02:08 JST

```text
Go to F
```

<!-- answer -->
**Claude Code's answer**

**I made F's plan, wrote it in section 29.37 of Plan/OOC.md and pushed it** (ae66264; 0 Ref on origin/dev). The RTL is not touched yet.

#### What the model shows
Cycles against today's E (g14-o2):

| Stage | CoreMark/MHz | Cycles |
|---|---|---|
| Today's E (16 bytes, one block a cycle, uBTB 8, TAGE S) | 7.049 | base |
| 32 bytes, one block a cycle | 7.759 | −9.2 % |
| 32 bytes, 2 blocks a cycle (`OOO_FBUF3`) | 8.191 | −13.9 % |
| and uBTB 96 (F1) | 8.318 | −15.3 % |
| and TAGE M (F2) | 8.445 | −16.5 % |

- **F is the largest piece of the core.** It is worth far more than the 2.9 % found in 29.30.
- **What the RTL should get:** E's 1,541,084 cycles become about 1,286k after F2, about 7.8 CoreMark/MHz. To reach gate S1-B's 8.0, the 6.5 % gap between the RTL and the model still has to be closed after F.

#### A proposal (your decision)
**6 decoded and the decoded queue are worth 0 in the model.** With 4 renamed, decode of 4, 6 or 8 gives exactly the same cycles (8.445), as the fetch buffer already runs ahead of renaming.

So I propose to keep 4 decoders and today's group of 4. That saves 2 decoders and the queue. Two of `OOO_FBUF3`'s 6 outputs are left unconnected, so 6 can come back later if needed. This changes the configuration fixed in 29.15 (6 decoded), so it is the author's decision.

#### The pieces
- **F1a:** a new `OOO_FETCH2`: `OOO_UBTB2`, the I$ of 32 bytes, TAGE and BTB for 16 parcels, `OOO_FDEC2`.
- **F1b:** the FTQ, `OOO_FBUF3` (4 of its 6 used), the back end's parcel fields from 3 to 4 bits; tb_core's I$ model at 256 bits.
- **F2:** TAGE M.
- **F3:** `OOO_CPU` at 20 ns (to be run by the author).

Also written in STRATEGY row 1.5.
<!-- /answer -->

## 205. 2026-11-08 14:22:30 JST

```text
Yes, start F1a
```

<!-- answer -->
**Claude Code's answer**

**F1a (fetch of 32 bytes) is done.** I recorded it and pushed (9eb6455; 0 Ref on origin/dev). It is not in the core yet; putting it there is F1b. The decoders stay 4, as you approved.

#### What I built
- **`OOO_FETCH2` (new):** F0 to F2 on blocks of 32 bytes.
  - F0 has `OOO_UBTB2` (96 entries), F1 the I$ 32 bytes wide, TAGE and the BTB, F2 `OOO_FDEC2`.
  - The block goes out with "where instructions start" and "the transfer that ends it", which `OOO_FBUF3` uses.
- **`OOO_TAGE2` (new):** the TAGE for 32 bytes. Its sizes are still S; F2 makes them M.
  - In F2 it gives, per slot, "whether a tagged row decides it and which way" and the base's direction by parcel, and takes back the slots `OOO_FDEC2` decided. So the slots' parcels are not on the path that chooses the prediction.
- **Two fixes in `OOO_FDEC2`:**
  - **The slots go back to TAGE in the same cycle.** Before, they came a cycle late, which as it was would have made the history lag 3 blocks, not 2.
  - **The uBTB is also trained when it guessed taken and F2 did not take it.** As it was built, such a conditional branch would have been overridden every time.
- **`OOO_BTB`:** the line width is a parameter.

#### Checks
- **tb_fetch2 (new):** with the default seed it checks 112,732 blocks, 50,126 overrides and 21,305 mispredictions: 0 mismatches. Seeds 1 to 6 also give 0 mismatches.
- **Earlier benches:** tb_fdec2, tb_fetch, tb_tage, tb_predec, tb_btb and tb_front (5 runs) all PASS.
- **Bug injection:** all 66 detected. I read every line and added M1127 to M1152.
- **Lint:** no warnings with `verilator -Wall`.

#### Found on the way
The bench gave a mismatch once, and the cause was a shortcut taken on purpose before (28.22). When a 32-bit instruction's upper half looks like a branch's bits, the 16-bit branch right after it gets its target computed in the 32-bit form. The target is wrong, but the back end fixes it as a misprediction, so correctness holds. It was already checked that CoreMark never executes this pattern. The bench's reference model now follows the same rule.

The record is section 29.38 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also written in STRATEGY row 1.5.
<!-- /answer -->

## 206. 2026-11-08 14:56:12 JST

```text
Yes, start F1b
```

<!-- answer -->
**Claude Code's answer**

**F1b is done: the front end of 32 bytes is in the core.** I recorded it and pushed (8224ab2; 0 Ref on origin/dev). Timing at 20 ns is not measured yet.

#### Cycles (CoreMark, no misses)
| | E | F1b | RTL change | Model change |
|---|---|---|---|---|
| g14-o2 | 1,537,367 | **1,332,422** | **−13.3 %** | −15.3 % |
| g14-sflto | 1,448,830 | 1,228,690 | −15.2 % | −11.7 % |
| g13-o2-zb | 1,604,291 | 1,386,541 | −13.6 % | −13.3 % |

- On `OOO_CPU`, g14-o2 takes 1,336,080 cycles: about 7.5 CoreMark/MHz without misses.
- The gap between the RTL and the model is 10.8 % on g14-o2 (8.4 % at E). I will look at it by function at the end of F2.

#### What changed
- **`OOO_FRONT`:** `OOO_FETCH2` and `OOO_FBUF3` in place of the old blocks. `OOO_FBUF3` got a parameter "give at most 4" (decode stays 4).
- **How the pc is found:** from the line of the block that holds the instruction's last half. `OOO_FBUF3` drops a block in which no instruction starts, so counting by the first half's block, one group could need 3 lines.
- **Core, FTQ, FERS, ROB:** parcel numbers are 4 bits, and the I$ is 256 bits.

#### Faults found and fixed on the way (both in F1a's blocks)
1. **A 4th branch in a block was always predicted not taken.**
   - CoreMark at 16 bytes had no 4th branch, but at 32 bytes it has them. g14-sflto's mispredictions had grown from 4,765 to 14,173.
   - Each time the 4th branch was missed, the wrong path broke the RAS, so the returns after it missed too.
   - I compared the choices in the model and chose to predict by the base counter and train it too. That brought it back to 5,712. It is still 20 % above 16 bytes, and the gap is spread over many branches, so I will look again in F2.
2. **The shortcut that tells a target's form from the bits alone was sending the core down a wrong path.**
   - 28.22 assumed "the back end finds a wrong target", but this core checks neither a branch's target nor a jal's; it trusts predecode.
   - `FDEC2` now takes the form from the instruction boundaries. How much time this adds, F3 will show. If it is too much, there is a fallback: compute both forms and choose by the boundaries (about 800 LUTs).

#### Checks
- **Tests:** 12 regression runs, 4 CoreMark runs, 5 tb_front runs and the unit benches all PASS.
- **Bug injection:** the front end 51 of 51 and the units 136 of 136 detected. The core 119 of 126.
  - 72 and 89 cannot be reached. `FBUF3` always gives a CSR alone in slot 0, so mutations that need a CSR µop in slot 1 or later never show.
  - 107 was not hit this time. It was a mutation only the old front end's timing hit.
  - 100 to 102 and 108 are not reached, as before.
  - Besides, I removed one equivalent mutation (M1154) and its redundant term from the RTL too.
- **Lint:** no new warnings with `verilator -Wall`.

The record is section 29.39 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also written in STRATEGY row 1.5.
<!-- /answer -->

## 207. 2026-11-08 17:54:30 JST

```text
Yes, start F2
```

<!-- answer -->
**Claude Code's answer**

**F2 (TAGE M) is done.** I recorded it and pushed (a9e7900; 0 Ref on origin/dev). With this, all of F's pieces are in, except the check at 20 ns (F3).

#### Cycles (CoreMark, no misses)
| | F1b | F2 | RTL change | Model change |
|---|---|---|---|---|
| g14-o2 | 1,332,422 | **1,311,645** | **−1.6 %** | −1.5 % |
| g14-sflto | 1,228,690 | 1,219,046 | −0.8 % | −0.4 % |
| g13-o2-zb | 1,386,541 | 1,370,745 | −1.1 % | −1.3 % |

- **From E in all:** g14-o2 goes from 1,537,367 to 1,311,645, **−14.7 %** (the model −16.5 %). On `OOO_CPU` it is about 7.6 CoreMark/MHz without misses.
- **Gap from the model:** the RTL stays about 10.7 % above the model (8.4 % at E). I will look at it by function after F3.

#### What changed
- **`OOO_TAGE2`:** TAGE M's sizes behind a parameter; it can go back to S.
  - 6 tagged tables (2,048 rows each), histories 4 to 200, tags 9 to 11 bits.
  - The metadata grows from 290 to 531 bits.
- **The FTQ and the restore path:** widened to match. The history used for the restore is 202 bits.
- **Checked in the model first.** M pays per 32-byte block too: g14-o2's conditional branch mispredictions go from 4,822 to 3,563.

#### Checks
- **Mispredictions (tb_front):** g14-o2 5,345 → 4,041, g14-sflto 5,712 → 4,665. Below 16 bytes with S (5,614, 4,765), and the 20 % gap left at F1b is gone.
- **Tests:** 12 regression runs, CoreMark, 5 tb_front runs and the unit benches all PASS.
- **Bug injection:** the units 28 and the front end 52, all detected (including the 9 new ones). The core's files did not change, so the core's campaign was not run again.
- **Lint:** no new warnings with `verilator -Wall`.

#### Next (F3): `OOO_CPU` at 20 ns
Please run `synth_ooo.bat OOO_CPU`. The new paths in this run are these 4:
- F2 to F0. The target's form now waits for the instruction boundaries, so this may have grown. If it misses, there is a fallback: compute both forms and choose by the boundaries (about 800 LUTs).
- The slots going back to TAGE's history in the same cycle
- The FTQ, now 573 bits
- TAGE M's index made from a history of 200 bits

The record is section 29.40 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also written in STRATEGY row 1.5.
<!-- /answer -->

## 208. 2026-11-08 19:14:31 JST

```text
OOO_CPU run finished.
```

<!-- answer -->
**Claude Code's answer**

**F's first `OOO_CPU` run did not meet 20 ns.** Between flip-flops it is −2.226 ns (25 levels), WNS −5.534 ns. I cut the causes and pushed (2bdcf68; 0 Ref on origin/dev). The effect of the cuts is unknown until the next run.

#### Results
- **Size:** 68,224 LUTs (E: 63,938), 16,797 FF, 24.5 tiles of block RAM (E: 19.5).
- **What WNS −5.534 ns was:** the 6 ns of delay on the I$ answer's input port stood in front of all of F2's levels. By design F2 starts from registers, so I changed the constraint to 1.5 ns. This is recorded as a requirement on the real I$ of step 1.7 (its answer comes from flip-flops).

#### The failing paths and the cuts (none changes the cycles)
| Path | Slack | Cut |
|---|---|---|
| ROB head → fetch's stop → FDEC2's decision → uBTB | −2.226 ns | The late stop taken out of the decision, used only for the block's last enables |
| FDEC2's boundaries → slot count → TAGE's history | −1.690 ns | Boundaries by carry-select over groups of 4 parcels; the slots' test by a prefix OR, not a subtraction; the history's push a cycle later (the readers bypass) |
| IQ room → go → bank assignment → payload | −1.768 ns | Banks counted from the early candidates; the go only enables the writes (dispatch is all or nothing, so the result is the same) |

Paths of −0.2 to −1.4 ns also remained, such as the writes into the PRF. Their details were not in the report, so **I added a report that writes each block's failing paths in full (`timing_blocks.rpt`).** The next run will show them.

#### Checks
- **Cycles:** CoreMark exactly as before (`OOO_CPU` g14-o2: 1,316,322).
- **Tests:** 12 regression runs, 4 CoreMark runs, 5 tb_front runs and the changed units' benches all PASS.
- **Bug injection:** all 140 of the changed blocks' unit mutations detected. One found equivalent was replaced by another, and its redundant term removed from the RTL too. I also retargeted M860 to M867, which had not applied since C0. The core is 119 of 126; the 7 not detected are the same as in 29.39.
- **Lint:** no new warnings with `verilator -Wall`.

The record is section 29.41 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also written in STRATEGY row 1.6.

Please run `synth_ooo.bat OOO_CPU` again.
<!-- /answer -->

## 209. 2026-11-08 21:51:33 JST

```text
OOO_CPU run finished.
```

<!-- answer -->
**Claude Code's answer**

**F's second `OOO_CPU` run reached WNS −0.306 ns, but does not meet 20 ns yet.** Last time it was −2.226 ns between flip-flops. I cut the remaining paths and pushed (b4c14e4; 0 Ref on origin/dev). The effect of the cuts is unknown until the next run.

#### Results
- **Size:** 68,861 LUTs, 16,847 FF, 24.5 tiles of block RAM.
- **The I$ port's path:** gone with the corrected constraint. WNS and the flip-flop value are now the same.
- **New report (`timing_blocks.rpt`):** only the following 2 classes of path were negative.

#### The remaining paths and the cuts (neither changes the cycles)
| Path | Slack | Cut |
|---|---|---|
| Branch result → kill → multiplier's `res_valid` → the MDU's "slot busy" → the PRF's LVT | −0.306 ns (19 levels) | A write `res_we` for the multiplier that does not wait on the kill (as done for the MDU in 29.28; a killed µop's result only goes to its own register, which is harmless) |
| `hpc` (F2's address) → decode of the start → boundaries → override → uBTB | −0.169 ns (21 levels) | The address decoded a cycle ahead, kept in 16 flip-flops |

#### Checks
- **Cycles:** CoreMark exactly as before (`OOO_CPU` g14-o2: 1,316,322).
- **Tests:** 12 regression runs, 4 CoreMark runs, 5 tb_front runs and the changed units' benches all PASS.
- **Bug injection:** all 75 unit mutations detected. The core is 121 of 128; the 7 not detected are the same as before.
- **Mutations tidied:** I checked all 1,060 in `mutate.py` and fixed the 7 of LSU3 that had stopped applying since the rewrite of E1b. Now all apply to today's RTL.
- **Lint:** no new warnings with `verilator -Wall`.

The record is section 29.42 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also written in STRATEGY row 1.6.

Please run `synth_ooo.bat OOO_CPU` again.
<!-- /answer -->

## 210. 2026-11-09 20:56:51 JST

```text
OOO_CPU run finished.
```

<!-- answer -->
**Claude Code's answer**

**The third `OOO_CPU` run meets 20 ns (50 MHz), and F is done.** I recorded it and pushed (4cdd501; 0 Ref on origin/dev).

#### Results
- **Timing:** WNS +0.203 ns, TNS 0, no failing endpoint out of 148,770. Hold (+0.028 ns) and pulse width are met.
- **The worst path:** 19 levels from ALU3's WB register to the PRF's write data, the same place as at E. The new paths F brought are not among the worst 20.
- **Size:** 68,526 LUTs (+4.6k from E), 16,836 FF, 24.5 tiles of block RAM (+5 from E).

| Run | Between flip-flops | LUTs |
|---|---|---|
| 1st (29.41) | −2.226 ns | 68,224 |
| 2nd (29.42) | −0.306 ns | 68,861 |
| 3rd (29.43) | **+0.203 ns** | 68,526 |

#### F's performance now (CoreMark, no misses, `OOO_CPU`, 20 ns)
| | E | F | Change |
|---|---|---|---|
| g14-o2 | 1,541,084 | **1,316,322** | **−14.6 %** (the model −16.5 %) |
| g14-sflto | 1,458,490 | 1,226,653 | −15.9 % |
| g13-o2-zb | 1,607,994 | 1,374,118 | −14.5 % |

g14-o2 is about **7.6 CoreMark/MHz**. It does not reach gate S1-B's 8.0 (with the real caches) yet.

#### What this result assumes
It is met with the I$ answer's port at an input delay of 1.5 ns. The real I$ of step 1.7 has to **give its answer from flip-flops**.

#### Next candidates
- **The 10.7 % between the RTL and the model, by function (recommended):** it was 8.4 % at E. Whether 8.0 can be reached depends on this.
- **E1c (AMO, LR, SC):** Linux (step 1.8) needs them.
- **The real I$ (step 1.7):** built to meet the assumption above.
- **Directed tests:** for the 7 core mutations today's tests do not reach.

The record is section 29.43 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)), also written in STRATEGY rows 1.5 and 1.6.
<!-- /answer -->

## 211. 2026-11-09 21:15:53 JST

```text
Look at the 10.7 %
```

<!-- answer -->
**Claude Code's answer**

**3.4 % of the 10.7 % is in what CoreMark does not time. In the timed part alone the gap is 7.2 %.** But of that I could explain only about 1.3 points; **the cause of the other 6 or so is not known yet.** I recorded it and pushed (3779f07; 0 Ref on origin/dev). The RTL is unchanged.

#### What is in the 10.7 %
The bench's cycles run from reset to the exit, while the model's trace holds the timed part only. Outside it there are 39.8k cycles on g14-o2, mostly printing (`tohost_putc` 23.8k, `ee_printf` 6.0k), the rest the exit and start-up.

From `start_time` to `stop_time` the RTL commits 3,118,899 instructions and the model 3,118,901: nearly the same. In that part:

| CoreMark (no misses) | RTL above | CoreMark/MHz (RTL) | Model |
|---|---|---|---|
| g14-o2 | **7.2 %** | **about 7.9** | 8.44 |
| g14-sflto | 8.0 % | 8.50 | 9.18 |
| g13-o2-zb | 7.8 % | 7.49 | 8.08 |

The 7.6 CoreMark/MHz I gave you last time included the printing. The score CoreMark itself reports would be about 7.9 (g14-o2's timed part, ideal caches). Gate S1-B's 8.0 is about 1.6 % away, and the real caches' loss comes on top.

#### What I measured about the 7.2 %
| Examined | Result |
|---|---|
| Mispredictions (4,046 restores, the model 3,030) | at most 12k cycles, **about 1.0 point** |
| Overrides (82.6k, the model 50.8k) | about 4k cycles, **about 0.3 point** |
| DS "all go or all stay" | a scratch RTL dispatching a prefix gave **−0.09 %**: not the cause; the queue really is full |
| The limit of 80 physical registers | 0 (in the model) |
| Later completion (loads, branches, stores) | +0.15 to 0.18 % (in the model) |
| Replays | 0 in the timed part |

I first thought DS waiting was the main cause; the test showed it is not.

#### The functions furthest off (g14-o2, RTL − model)
| Function | Difference |
|---|---|
| `core_state_transition` | +16.2k (7.6 %) |
| `core_bench_state` | +13.7k (**44 %**) |
| `matrix_test` | +13.2k (16 %) |
| `core_bench_list` | +11.2k (3.4 %) |
| `core_list_mergesort` | +9.4k (20 %) |
| `matrix_mul_matrix_bitextract` | +8.7k (6.9 %) |
| `cmp_idx` | +7.0k (**32 %**) |

#### Proposal
Take the hot loops one at a time, as 29.30 did with `matrix_mul_matrix`, starting with `core_bench_state`, `cmp_idx` and `matrix_test`, whose gaps are large for their size. 8.0 is about 1.6 % away, so one or two causes found here may be enough.

The record is section 29.44 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)); I also added [Plan/model/byfn.py](../Plan/model/byfn.py) for the summing.
<!-- /answer -->

## 212. 2026-11-09 22:07:41 JST

```text
Yes, hot loops
```

<!-- answer -->
**Claude Code's answer**

**I found one cause of the gap: the FTQ (16 blocks) is nearly always full and stops fetch.** With a scratch copy of the RTL at 32 blocks, g14-o2 improves by 1.30 %, and the timed part reaches **7.98 CoreMark/MHz**. I recorded it and pushed (5bdd121; 0 Ref on origin/dev). The repository's RTL is unchanged so far.

#### How I looked
I set the same instructions in the RTL and the model one against one, and compared the times of dispatch, issue, completion and commit. In nearly every function the wait in the queue is shorter in the RTL, and yet dispatch falls behind the model. So most of the loss is before the queue.

#### What I found: the FTQ
A 6-instruction loop of `matrix_test` takes 3 cycles a turn in the model and 4 in the RTL. Cycle by cycle, the requests pass only every other cycle, though the I$ and the fetch buffer are free.

The cause is the FTQ. 16 blocks was chosen when the ROB had 24 entries (D-18); it is not enough with a ROB of 48 and short blocks. In 64 % of the timed part's cycles it had 2 or fewer free. The model has no FTQ, so this was invisible.

| No misses, `OOO_CORE` | FTQ 16 | FTQ 32 | Change |
|---|---|---|---|
| g14-o2 | 1,311,645 | **1,294,645** | **−1.30 %** |
| g14-sflto | 1,219,046 | 1,216,474 | −0.21 % |
| g13-o2-zb | 1,370,745 | 1,360,115 | −0.78 % |
| g14-o2, timed part | 1,269,766 | **1,252,575** | 7.88 → **7.98 CoreMark/MHz** |

- **Checks:** lock-step PASS on the copy (b2's 60 programs and CoreMark). The whole regression and bug injection will be run when it is applied.
- **Cost:** should be small. LUT RAM of 32 rows takes as many LUTs as 16; what grows is 512 FF, their choice, and one bit of the FTQ index.
- **Gap from the model:** the timed part goes from 7.2 % to **5.8 %**.

#### What is left
- **Next suspect (not measured):** groups that split. In the branchy `core_state_transition` the RTL's groups split as 3, 4, 3, 1, 4, 4, 3, 1, none, 3. There is a limit of 2 checkpoints a cycle, and what is left of a group cannot be topped up from the next. The model tops up to 4, so it has no such loss.
- **Functions with the largest gaps left (dispatch falling behind):** `core_state_transition` +16.8k, `matrix_test` +12.3k, `core_list_mergesort` +12.1k, `core_bench_list` +8.9k, `matrix_mul_matrix_bitextract` +8.6k, `core_bench_state` +7.0k.

An FTQ of 32 changes the decision D-18, and I will ask you for another run at 20 ns. 8.0 is still just out of reach before the real caches, and their loss comes on top.

The record is section 29.45 of [Plan/OOC.md](../Plan/OOC.md) (Japanese: [Plan/OOC_J.md](../Plan/OOC_J.md)). I also added the analysis tools (`Plan/model/tl*.py`, `SIM/CORE/acct.patch`).
<!-- /answer -->

## 213. 2026-11-09 22:55:29 JST

```text
Yes, FTQ 32
```

<!-- answer -->
**Claude Code's answer**

I put the FTQ of 32 blocks in the RTL and pushed it to dev (ff19d07). origin has 0 Ref files. Whether it meets 20 ns waits for the Vivado run.

| Cycles | FTQ 16 | FTQ 32 | Change |
|---|---|---|---|
| `OOO_CORE` (no misses) `g14-o2-zbsc` | 1,311,645 | **1,294,645** | −1.30 % |
| `g14-sflto-zbsc` | 1,219,046 | 1,216,474 | −0.21 % |
| `g13-o2-zb` | 1,370,745 | 1,360,115 | −0.78 % |
| `OOO_CPU` (the real D$) `g14-o2-zbsc` | 1,316,322 | **1,298,795** | −1.33 % |
| `g14-sflto-zbsc` | 1,226,653 | 1,224,276 | −0.19 % |
| `g13-o2-zb` | 1,374,118 | 1,363,088 | −0.80 % |

- **Performance:** the three `OOO_CORE` runs equal the scratch copy's to the cycle, so the timed-part result holds as it is: **7.98 CoreMark/MHz** with ideal caches, 5.8 % above the model.
- **Regression:** `run_front` PASS, the 12 runs of `tb_core` 0 failures, CoreMark all PASS in lock-step. Lint: only the warnings from before.
- **Bug injection:** `mutate_front.py` detected 52 of 52. `mutate_core.py` 121 of 128; the 7 not detected (72, 91, 102, 103, 104, 109, 110) are the same as before.
- **Records:** section 29.46 of `Plan/OOC(_J).md`, `Doc/STRATEGY(_J).md`, `Doc/UARCH(_J).md` updated.

F's margin is only +0.203 ns. This adds 512 flip-flops, a 32-to-1 choice and a bit of FTQ index in each µop, so please run `OOO_CPU` again.

```bash
synth_ooo.bat OOO_CPU
```

When it finishes, I will read the results from `FPGA/OOO_OOC/output/OOO_CPU`.
<!-- /answer -->

## 214. 2026-11-10 21:05:14 JST

```text
OOO_CPU finished running.
```

<!-- answer -->
**Claude Code's answer**

With the FTQ of 32 blocks, `OOO_CPU` still meets 20 ns. I recorded it as 29.47 and pushed it to dev (2653bf4). origin has 0 Ref files.

| | FTQ 16 (29.43) | FTQ 32 | Change |
|---|---|---|---|
| WNS | +0.203 ns | **+0.447 ns** | |
| Between flip-flops | +0.203 ns | **+0.493 ns** | |
| LUTs (whole) | 68,526 | 69,887 | +1,361 |
| FF after synthesis | 16,836 | 17,419 | +583 |
| `OOO_FRONT` LUTs / FF | 12,627 / 3,605 | 13,847 / 4,141 | +1,220 / +536 |
| `OOO_FTQ` LUTs (LUT RAM) | 1,382 (472) | 1,826 (472) | +444 (0) |

- **Timing:** TNS 0, hold +0.028 ns. The worst path is of the same kind as before: 31 levels from ALU 2's WB to the register file's write data. No FTQ path is in the top 20.
- **Cost:** as expected, the FTQ's LUT RAM does not grow. What grows is mainly the 512 flip-flops of the slots' outcomes in `OOO_FRONT` and their choice. The other blocks move by a few hundred LUTs from placement.
- **Where it stands:** at 20 ns `g14-o2` takes 1,298,795 cycles (`OOO_CPU`, the real D$). With ideal caches the timed part is **7.98 CoreMark/MHz**.

The record is section 29.47 of `Plan/OOC(_J).md` and rows 1.5 and 1.6 of `Doc/STRATEGY(_J).md`. The gap to the model is still 5.8 %. The next suspect is "dispatch groups that split", not measured yet.
<!-- /answer -->

## 215. 2026-11-10 21:15:49 JST

```text
Yes, groups
```

<!-- answer -->
**Claude Code's answer**

Groups that split cost about 0.4 %; they are not the main cause of the gap. I recorded it as 29.48 and pushed it to dev (f50082c). origin has 0 Ref files.

**Slots the RTL loses** (timed part, `g14-o2`, FTQ 32):

| Cause | Slots lost |
|---|---|
| The back end not free (mainly the IQ, 214,324 cycles) | 1,131,232 |
| A group's leftover renamed alone | 204,507 |
| No group (after a redirect or override) | 143,300 |
| A short group ending with a taken branch | 110,956 |
| The rename not ready | 92,260 |
| A checkpoint's id still in use | 60,422 |
| At most 2 checkpoints a cycle | 51,082 |

"Leftover alone" is 200k slots, but most of it comes when the back end could not have taken more anyway.

**Reproduced in the model:** I added two options to the model (off by default).
- `grp=1`: groups formed as the RTL does.
- `ck_rr=1`: checkpoint ids used in turn, as in the RTL.

| Model (F's configuration) | Before | `grp=1` | `ck_rr=1` | Both |
|---|---|---|---|---|
| `g14-o2-zbsc` | 1,184,347 | +0.42 % | +0.05 % | +0.49 % |
| `g14-sflto-zbsc` | 1,089,510 | +0.31 % | +0.01 % | +0.33 % |
| `g13-o2-zb` | 1,237,838 | +0.44 % | +0.08 % | +0.50 % |

- **Decision:** I do not propose topping the RTL's group register G up from the R that follows. It would move about 120 bits of decoded fields per slot 4 ways, in D2's path, for only 0.4 %.
- **Checked on the way:** the IQ frees its entries at the same time as the model.
- **Where the gap stands:** with both options the gap to the model in the timed part goes from 5.8 % to **5.2 %**. Mispredictions are up to 1.0 point of it and overrides 0.3. About 3 points are not explained yet.

The record is section 29.48 of `Plan/OOC(_J).md`. The model changes are in `Plan/model/ooo.h` and `model.cpp`.
<!-- /answer -->

## 216. 2026-11-10 21:29:49 JST

```text
Yes, the 3 points
```

<!-- answer -->
**Claude Code's answer**

(None: the turn was cut off while the model runs were going.)
<!-- /answer -->

## 217. 2026-11-10 21:37:01 JST

```text
Please try again
```

<!-- answer -->
**Claude Code's answer**

(None: the turn ended while the split-store runs were going in the background.)
<!-- /answer -->

## 218. 2026-11-10 21:39:11 JST

```text
Please try again
```

<!-- answer -->
**Claude Code's answer**

(None: a model run with `sd_alu=1` on the unified queue never ended and used up the memory; the VM rebooted.)
<!-- /answer -->

## 219. 2026-11-10 21:50:02 JST

```text
Please try again
```

<!-- answer -->
**Claude Code's answer**

About 2 of the 3 points are explained by four RTL rules the model did not have. About 1 point is left unexplained. I also found a change that could cut the RTL's cycles a lot. I recorded it as 29.49 and pushed it to dev (5905b57). origin has 0 Ref files; the RTL is unchanged.

**First, an apology.** The two "Please try again" in a row were caused by my model runs. `sd_alu=1` became a loop without end on F's unified IQ, used up the memory, and the VM rebooted. The scratch files were lost, but the numbers needed were still in this conversation. I fixed it with code for the unified IQ, and from now on every model run has a memory limit. I also wrote this pitfall into memory.

**RTL rules added to the model** (`g14-o2`, each on top of the ones before):

| Option | The RTL's rule | Step |
|---|---|---|
| `grp=1`, `ck_rr=1` | how groups are formed, checkpoint ids in turn (29.48) | +0.49 % |
| `ck_stop=1` | after the second branch, not even a non-branch goes in that cycle | +0.24 % |
| `regs=72` | no renaming unless 8 or more registers are free | +0.55 % |
| `lsu_cmt=2 br_cmt=1` | loads and stores complete 2 cycles later, branches 1 | +0.30 % |
| `sa_lag=1` | a load issues only from the cycle after an older store's issue | **+1.63 %** |

The model with all of them (from now on "the RTL's model") takes 1,222,750 cycles, **2.4 %** below the RTL. Of that, mispredictions are up to 1.0 point and overrides 0.3, so about 1 point is unexplained.

**Candidates to win it back** (measured on the RTL's model):

| Change | `g14-o2` | Cost |
|---|---|---|
| **Split stores**: the address issued without waiting for the data, the data written into the SQ later through an ALU issue slot | **−3.84 %** | a store issues twice, a write port for the SQ's data, a way to hold a load that meets a store waiting for its data |
| A load issued in the same cycle as an older store | −1.61 % | inside the wakeup-select loop, so 20 ns gets hard |
| 88 registers | −0.54 % | a larger register file and free list |

- **Why split stores:** in "read, change, write" loops such as `matrix_test` and the CRCs, the next load now waits for a store that waits for its data. `sflto` −3.20 %, `g13` −3.65 %. If the RTL gets what the model does, the timed part reaches about **8.3 CoreMark/MHz** with ideal caches (7.98 now).
- **Condition:** a load that meets a store without its data must wait for that data in the IQ. Replaying it at commit makes things 1.6–3.2 % worse than now.

Splitting stores is an RTL change of E's size.
<!-- /answer -->

## 220. 2026-11-10 22:13:43 JST

```text
Please try again
```

<!-- answer -->
**Claude Code's answer**

The previous answer had run to the end, and 29.49 is pushed (5905b57). There was no VM reboot this time. The app's restart seems to have kept the answer from showing, so here are the main points again. I also committed the prompt log (e168864). origin has 0 Ref files.

**What the 3 points are:** four RTL rules the model did not have explain about 2 points (`g14-o2`, each on top of the ones before).
- After the second branch, not even a non-branch goes in that cycle (`ck_stop`): +0.24 %
- No renaming unless 8 or more registers are free (`regs=72`): +0.55 %
- Loads and stores complete 2 cycles later, branches 1: +0.30 %
- A load issues only from the cycle after an older store's issue (`sa_lag`): **+1.63 %**

"The RTL's model", with 29.48's way of forming groups too (+0.49 %), is only **2.4 %** below the RTL. Of that, mispredictions are up to 1.0 point and overrides 0.3, so about 1 point is unexplained.

**Candidates to win it back** (measured on the RTL's model):

| Change | `g14-o2` | Cost |
|---|---|---|
| **Split stores** (the address issued without waiting for the data, the data written into the SQ later through an ALU issue slot) | **−3.84 %** | a store issues twice, a data write port in the SQ, a way to hold in the IQ a load that meets a store waiting for its data |
| A load issued in the same cycle as an older store | −1.61 % | inside the wakeup-select loop, so 20 ns gets hard |
| 88 registers | −0.54 % | a larger register file and free list |

Splitting stores speeds up "read, change, write" loops such as `matrix_test` and the CRCs. With ideal caches the timed part should reach about **8.3 CoreMark/MHz** (7.98 now). But if a load that meets a store waiting for its data is replayed at commit, it gets worse than now. As an RTL change it is about the size of E.

The two "Please try again" before that were because my model run used up the memory and rebooted the VM. The cause is fixed, and model runs now have a memory limit.
<!-- /answer -->

## 221. 2026-11-10 22:14:50 JST

```text
Yes, plan it
```

<!-- answer -->
**Claude Code's answer**

I planned splitting stores as step G and wrote it into row 1.5b of `Doc/STRATEGY(_J).md` and section 29.50 of `Plan/OOC(_J).md`. It is pushed to dev (e8c29d6). origin has 0 Ref files, and nothing in the RTL has changed yet.

**What to do with a load that meets a store without its data** (measured on 29.49's RTL's model):

| Way | `g14-o2` | `g14-sflto` | `g13-o2-zb` | Replays |
|---|---|---|---|---|
| Wait exactly for the data (ideal) | −3.92 % | −3.26 % | −3.73 % | |
| Only replay at commit | +2.11 % | +3.55 % | +1.51 % | 3,859 |
| **Replay + a wait table of 256 bits by pc** | **−3.67 %** | **−2.61 %** | **−3.65 %** | 8 |

- **The way chosen:** the wait table (the idea of the Alpha 21264). A load replayed once waits from then on in the IQ until the older stores have their data. There are only 8 to 20 replays in a whole run, so it nearly reaches the ideal.
- **The RTL's way can be kept:** it rides on today's IQ without a cancel and its replay at commit. The LSU already has a way to hold a µop and try it again.
- **The model was fixed too:** the trace now carries each load's and store's size, and the match is by bytes as in the RTL (`st_bytes=1`). By the 8-byte word, as before, a load of `a[i+1]` was caught by the store of `a[i]` and waited too much.

**The pieces** (each through lock-step before the next):
- **G1 `OOO_LSU4`:** a data valid bit and a write port in the SQ. A load that meets a store without its data waits and is replayed at commit.
- **G2 `OOO_IQ3`:** a store issues twice (the address on port 4, the data on ALU port 3). A load with its table bit set gets a second wait.
- **G3 the core:** the data path from ALU 3 to the LSU, and the wait table (read in D2, set at commit). Checked with the 12 runs, CoreMark and bug injection.
- **G4:** `OOO_CPU` at 20 ns (I will ask you).

**Expected:** the timed part from 1,252,575 cycles to about 1,206,600, **about 8.28 CoreMark/MHz** with ideal caches (7.98 now). What step 1.7's real caches may lose becomes about 0.3. The cost in LUTs is not measured yet.
<!-- /answer -->

## 222. 2026-11-11 21:48:07 JST

```text
Yes, start G1
```

<!-- answer -->
**Claude Code's answer**

G1 is done. `OOO_LSU4` (the LSU with stores split) passes its bench `tb_lsu4`, and bug injection detected 65 of 65. I recorded it as 29.51 and pushed it to dev (8c10657). origin has 0 Ref files. It is not in the core yet.

**What changed in `OOO_LSU4`** (from `OOO_LSU3`):
- **A store's issue:** a store's µop on port 0 carries its address alone. The data comes on a port of its own and is written into the SQ at the end of that cycle, with a data valid bit an entry.
- **A store's completion:** it completes when address and data are both there. A store whose data came later reports it through the same completion port in a free cycle, so the ROB gets no more ports.
- **A load waiting for data:** a load that meets a store without its data waits. When the data is written it is tried again, and replayed at its commit. That it waited for data is reported, for G3's wait table.
- **A mistake of mine found on the way:** the first version cleared the valid bit when the store left, and a load that met a draining store waited for nothing. It now clears it at the allocation.
- **Terms removed:** four terms that bug injection showed doing nothing (the data's branch mask among them).

**The bench `tb_lsu4`** (PASS, 2 modes × 600,000 cycles):
- Each store's data comes at a random time, before or after its address. Data of stores being killed is mixed in.
- A time with only "a store whose data is 60 cycles late + a load of the same address": the load must complete within 12 cycles of the data (805 pairs physical, 814 translated).

**A hole in `tb_lsu3` too:** an input, `uc_done`, was never driven. In runs where it started at 1, the LSU's retry event stood in every cycle and event bugs could not be seen. That is why the bench's counts and the campaign results changed from run to run. I fixed both benches and checked that `OOO_LSU3`'s 51 are all detected. I also wrote this pitfall into memory.

The next, G2, is the IQ that issues a store twice (`OOO_IQ3`).
<!-- /answer -->

## 223. 2026-11-11 22:42:18 JST

```text
Yes, start G2
```

<!-- answer -->
**Claude Code's answer**

G2 is done. `OOO_IQ3` (the IQ that issues a store twice) passes its bench `tb_iq3` with 0 mismatches, and bug injection detected 81 of 81. I recorded it as 29.52 and pushed it to dev (9feb326). origin has 0 Ref files. It is not in the core yet.

**What changed in `OOO_IQ3`** (from `OOO_IQ2`):
- **A store's issue:** a store issues twice from one entry: its address on port 4 when its base is ready, its data on port 1 when the data is ready. Either may go first, or both in one cycle. The entry leaves when both have gone.
- **A change from the plan:** the data goes on **port 1**, not port 3 as planned. The data takes the port before the ALU µop that would come to it, which then waits a cycle. Port 1 is the third of the 4 ALU ports to fill, so what waits is the third oldest µop, not the oldest. The data's choice runs beside the rank's computation, not after it.
- **The loads' waits:** a load may issue from the cycle after the older stores' addresses went. A load that the wait table marks waits for the data too. Both are registers outside the wakeup-select loop, as now.
- **What does not change:** a non-speculative store (AMO and such, later) is not split; it goes once, as before.

**The bench `tb_iq3`:** I added the two issues and the waits to `tb_iq2`'s reference model, which computes exactly what must issue each cycle. The first failure was the bench's own mistake: a store that gave its address and data in the cycle a kill took it was removed twice, and a tag in use was given out again. After the fix, 400,000 cycles with 22,959 stores' data issued, 0 mismatches.

Next, G3 builds the data path from ALU1 to the LSU and the wait table, and puts `OOO_IQ3` and `OOO_LSU4` in the core.
<!-- /answer -->

## 224. 2026-11-11 23:11:07 JST

```text
Yes, start G3
```

<!-- answer -->
**Claude Code's answer**

G3 (stores split, put in the core) is done and pushed to dev (6e30e65). origin has 0 Ref files. Timing at 20 ns (G4) is not checked yet.

**Tests**
- run_core passes all 12 runs, and run_coremark passes all 4 configurations.

**CoreMark cycles (F → G3)**

| Configuration | F | G3 | Change |
|---|---|---|---|
| OOO_CORE, ideal caches, g14-o2 | 1,294,645 | 1,253,413 | −3.18 % |
| OOO_CPU, real D$, g14-o2 | 1,298,795 | 1,257,666 | −3.17 % |

- The timed part is about **8.26 CoreMark/MHz**, up from 7.98. It is an estimate that subtracts the outside part as measured at F, 42,070 cycles. It is 0.4 % from the model's 8.28.
- Replays barely moved (534 → 538): the wait table is working.

**Bug injection**
- 131 of 137 detected. The 10 added for G3 are all detected.
- The 6 not detected are the same ones as in the last campaign.
- In the first run, removing the `ex_v[1]` term from `sd_v` was not detected, so I removed that term. `iss_sd` is 1 only when something issues, so the term matters only for a store killed in RR or EX. Its write then goes to a free SQ entry, which is harmless for the same reason as when the kill and flush terms were removed.
- This removal changed only g14-sflto, slightly (OOO_CORE −42, OOO_CPU +478 cycles). The data write is now an LSU4 event, which shifts when waiting loads are tried again.

**Records**
- I wrote Plan/OOC(_J).md 29.53, marked STRATEGY 1.5b "G3 done", and updated the README rows for OOO_CORE, OOO_CPU, LSU4 and IQ3.

**Next (G4)**
- Please run `synth_ooo.bat OOO_CPU` at 20 ns.
- The new paths are the data register, port 1's `sd` bit and the wait table's read. All three are short, so I do not expect much worse timing.
<!-- /answer -->

## 225. 2026-11-12 22:54:31 JST

```text
The OOO_CPU run has finished.
```

<!-- answer -->
**Claude Code's answer**

OOO_CPU meets 20 ns. G needed no extra fixes; it passed in one run. That finishes G4, and with it all of step G (stores split).

**Result (against F, 29.47)**

| Item | F | G | Difference |
|---|---|---|---|
| WNS (between flip-flops) | +0.447 ns (+0.493) | **+0.411 ns** (+0.606) | |
| LUTs (after place and route) | 69,887 | **70,845** | +958 |
| of which logic / LUT RAM | 57,451 / 12,432 | 59,105 / 11,736 | +1,654 / −696 |
| FF (after synthesis) | 17,419 | 17,483 | +64 |

- Hold is +0.028 ns, and pulse width is met too.
- The added LUTs are mainly IQ3's two issues and waits, and LSU4's data port. The register file's read ports went from 11 to 10, which lowered the LUT RAM and roughly offsets the wait table (it is in LUT RAM).
- The worst paths are the same kinds as at F (WB into the register file, the front end's history, the TAGE's update). No path through the store's data, port 1's `sd` bit or the wait table is near the top.

**Step G in sum**
- −3.18 % cycles, about 8.26 CoreMark/MHz in the timed part (an estimate with ideal caches), at 20 ns, for about 0.9k more LUTs.
- OOO_CPU uses 70.8k of gate S1-A's budget of 106.5k LUTs.

**Records**
- I wrote Plan/OOC(_J).md 29.54, updated STRATEGY 1.5b (G done) and 1.6, and logged answer 224 and prompt 225 in PROMPT.md.
- Pushed to dev with the Vivado reports (0eb2946, 65aca1f). origin has 0 Ref files.

**Next candidates**
- Step 1.7, the real I$ and L2. Gate S1-B asks 8.0 CoreMark/MHz with the real caches, which leaves about 0.26 for the caches to lose.
- E1c: AMO, LR and SC are still open.
<!-- /answer -->

## 226. 2026-11-12 23:03:13 JST

```text
By the way, is the D$ write-through or write-back? What was the reason for that choice?
```

<!-- answer -->
**Claude Code's answer**

The D$ is **write-through**. That was decided at E2 (Plan/OOC.md 29.34, 2026-11-08). Before that, OOO_LSU3 was designed as write-back, and 29.31 still called it write-back.

**Why**
- The D$'s data arrays (OOO_DCH2) have one copy per load port.
- Each copy's read port is used by its load port, so no read port is left to read the words of a dirty line being evicted.
- Write-back would need a third read port or another copy, which costs block RAM and timing.
- So every store the D$ takes also goes on to memory (OOO_LSU3's `wt_*`).

**What write-through made simple**
- An eviction has nothing to write back.
- FENCE.I has nothing to flush; it is done when all writes have reached memory.
- A fill only waits for the writes before it to reach memory.

**What it costs**
- One CoreMark run puts about 147k one-beat writes on the bus (against 75 line reads).
- So OOO_DMISS got an 8-entry write queue, with the address, the data and the answers going separately so that several are out at once. Issued one at a time, CoreMark was 12.6 % slower than OOO_CORE.

**Later**
- 29.34 says write-back can come back if the bus traffic becomes a problem, by adding a way to read the evicted line and a dirty bit per line.
- Once step 1.7 puts in L2, the L2 takes the write-through traffic. That gives the common arrangement of a write-through L1 and a write-back L2. It will be decided again when the L2 is designed.

Answer 225 and prompt 226 are logged in Doc/PROMPT.md. They will be committed with the next piece of work.
<!-- /answer -->

## 227. 2026-11-12 23:06:30 JST

```text
Let's revisit the D$ later.
First, please go on to step 1.7.
```

<!-- answer -->
**Claude Code's answer**

I wrote the step 1.7 plan in Plan/OOC(_J).md 29.55 and STRATEGY 1.7, and pushed it to dev (35a73ee). origin has 0 Ref files. No RTL is written yet.

**What I found**
- CoreMark's timed part touches few lines, 61 of code and 42 of data on g14-o2, so it fits in the caches.
- So a real I$ and L2 only add the first loads (cold misses): about 5k cycles on g14-o2, about −0.4 %, an estimated 8.22 CoreMark/MHz.
- The L2 does not speed up CoreMark. It matters for Linux.
- **The risk is the writes.** The D$ is write-through, so the roughly 147k one-beat writes of one CoreMark run all go into the L2.
- mmRISC-2's L2 handles one request at a time and passes a partial write on to memory, waiting for the answer. It was built for a write-back D$, and as it is it would use up all of the margin to 8.0.

**The plan (H1 to H4)**
- **H1 `OOO_ICACHE` (new)**
  - The same timing as today's bench model: a request taken at F0, the tags compared and the way chosen at F1, 32 bytes given from flip-flops at F2.
  - **32 KB (64 sets × 8 ways) recommended.** It takes as many block RAMs as 16 KB, and g14-sflto's misses go down 37 %. With 64 sets the index stays inside a 4 KB page, so step 1.8's ITLB fits without aliases.
  - FENCE.I clears the valid bits in one cycle.
  - A unit bench and bug injection.
- **H2 L2**
  - mmRISC-2's `CPU_L2`, reused: 256 KB, proven on the board with Linux.
  - The change: a partial write that hits is written into the L2 and answered at once, pipelined if needed.
  - An arbiter so that the I$ and the D$ share the L2.
- **H3 into `OOO_CPU`**
  - The bench's memory gains the board's latency (25 to 45 cycles to the first beat); the timed part of that CoreMark run is the gate's number.
- **H4 20 ns**
  - The timing check is yours again.

**Estimated cost**
- About +2.3k LUTs, OOO_CPU about 73k.
- About 125 tiles of block RAM, out of 365.

**Left for later**
- The D$'s write policy, as you asked. It is tied to H2, though: if H3 shows the writes cost too much, that question comes first.
- E1c (AMO, LR, SC) is still open.
<!-- /answer -->

## 228. 2026-11-13 23:51:18 JST

```text
Yes. I want to look at the D$'s caching scheme later, and also at raising each cache's size if the FPGA's block RAM is left over.
Here, let's go ahead with H1 first.
```

<!-- answer -->
**Claude Code's answer**

H1's I$ (`OOO_ICACHE`) is done. Its unit bench `tb_icache` passes with 0 mismatches, and bug injection detected 42 of 42. It is pushed to dev (7aaccd2). origin has 0 Ref files. It is not in OOO_CPU yet (H3 puts it there), and Vivado has not seen it.

**What was built**
- **Size:** 32 KB (64 sets × 8 ways × 64 bytes).
- **Timing:** the same as today's bench model. A request taken at F0 is answered at F2 with 32 bytes from flip-flops, one request every cycle while they hit.
- **A miss:** one at a time, 8 beats on AXI4. When the line is in, the request is looked up again inside and answered as a hit.
- **FENCE.I and the reset:** every set is cleared over 64 cycles. FENCE.I is rare, so the length does not matter.

**Size from 4.2k down to 1.2k LUTs (Yosys estimates)**
- The first form was about 4.2k LUTs, far above the plan's 1.0k.
- Moving the valid bits from 512 flip-flops into the tags' LUT RAM, and replacing the way select with the block RAMs' output reset, brought it to about 2.5k.
- The path writing a miss's data straight into the answer alone took about 1.5k, so a miss now looks its request up again after the line is in. A miss is 2 cycles slower in exchange, a few hundred cycles on CoreMark.
- In the end about 1.2k LUTs, 320 LUT RAM and 32 tiles of block RAM. Vivado's numbers come at H4.

**What verification found**
- Before any run I found and fixed an RTL bug: a fill with an error answer left the way's old line valid under the new tag.
- The 2 mutations the first campaign did not detect were both redundant forms; the RTL now has the simpler ones.
- I also fixed a mistake in the bench itself (the sweep's start looked at `busy` after it was updated).

It is recorded in Plan/OOC(_J).md 29.56, STRATEGY 1.7 and the README.

The D$'s write policy and larger caches if block RAM is left over will come up once step H is done. I kept a memory note so they are not forgotten.
<!-- /answer -->

## 229. 2026-11-14 00:28:27 JST

```text
Yes, start H2
```

<!-- answer -->
**Claude Code's answer**

H2 is done and pushed to dev (17f788b). origin has 0 Ref files. The L2 and the arbiter are not in OOO_CPU yet (H3 puts them there).

**The L2 (`CPU_L2`)**
- I brought mmRISC-2's L2 (256 KB, 4 ways, write back, proven on the board with Linux) into `RTL/CPU/CACHE/CPU_L2`.
- One change: a part write that hits is written into the L2's line, which becomes dirty, and is answered without waiting for memory.
- In mmRISC-2 only the debugger wrote partially, so part writes went through to memory. mmRISC-3's D$ is write-through and every store comes as a part write, so as it was, each would wait for memory.
- A part write that misses goes on to memory as before.

**The arbiter (`OOO_MARB`, new)**
- It puts the I$'s fills and the D$ (`OOO_DMISS`) on one AXI4 into the L2.
- When both ask for a read at once they go in turn, and the choice is held while it waits. Read data goes back by ID, and the D$'s writes pass straight through.

**Verification (`SIM/L2`)**
- I brought over mmRISC-2's L2 bench with the arbiter's two ports in front, and renewed its checks of part writes and of which port goes first.
- All 6 configurations pass (the 256 KB design, small ones that evict all the time, direct mapped, 8 ways and so on).
- Bug injection detected 46 of 46: mmRISC-2's 31, 2 for the part writes and 13 for the arbiter.
- The first campaign missed 4 of the arbiter's (which goes first, and holding a waiting read request). Random traffic almost never makes those situations, so I added a directed test that detects them.
- The 2 failures on the way were both wrong assumptions in the bench, now fixed.

**The concern H3 will check**
- A part write that hits takes 4 cycles each.
- CoreMark's roughly 147k stores would keep the L2 busy about 0.6M of about 1.25M cycles.
- H3 puts everything into OOO_CPU and measures how much slower it really gets.

It is recorded in Plan/OOC(_J).md 29.57, STRATEGY 1.7 and the READMEs.
<!-- /answer -->

## 230. 2026-11-14 00:53:08 JST

```text
Yes, start H3
```

<!-- answer -->
**Claude Code's answer**

H3 is done. It is committed as 4c1d4fb and pushed to dev; Ref is 0 on the remote.

**CoreMark** (the timed window of `g14-o2`, 10 iterations)

| Configuration | Timed window (cycles) | CoreMark/MHz |
|---|---|---|
| Ideal caches | 1,211,976 | 8.25 |
| Real caches, the tests' memory | 1,225,683 | 8.16 |
| Real caches, the board's memory (`-mlat 25`) | 1,226,719 | **8.15** |

Gate S1-B (8.0 or more) is met if H4 meets 20 ns.

**A correction found on the way.** The bench counted wrongly and reported "0 cycles" for stores waiting on the write queue. The LSU raises `wt_valid` only when `wt_ready` is up, so that count could never fire. Counting the cycles the queue is full instead showed:
- The D$'s write queue (8 entries) is full 5.3 % of the timed window (64,503 cycles). The L2 takes 4 cycles a part write, and CoreMark's stores come in faster bursts.
- With a queue of 64 entries (on a copy of the RTL) the timed window is 1,213,431 cycles, 8.24 CoreMark/MHz. 13.3k of the real caches' 14.7k-cycle cost is this wait.
- This bears directly on the deferred D$ write-policy question, so I left the RTL as it is and recorded it in 29.58 and in memory.

**Bug injection detected 134 of 140**; the 6 missed are the ones from before.
- With the 256 KB L2, 3 of `OOO_DMISS`'s that were detected before were missed. 108 and 111: the fast L2 closes their race windows. 113: the `wq_n` the bench reads was optimized away, so it did not build.
- Three fixes: the campaign builds `OOO_CPU` with a 4 KB L2 (`L2KB=4`); `tb_cpu.vlt` keeps `wq_n`; a directed test `b4/dir/dcrace.S` opens the races on purpose. All 3 are detected again.
- Only the 10 mutations that run on `OOO_CPU` were rerun, not the whole campaign; the results are merged into `results/mutate_core.txt`.

`run_core` (12 runs, B4 now 187 programs) and `run_coremark` PASS.

Next is H4: please run `synth_ooo.bat OOO_CPU` at 20 ns. New in it are the I$, `OOO_MARB` and the L2 (68 tiles).
<!-- /answer -->

## 231. 2026-11-14 09:23:08 JST

```text
The OOO_CPU run is done.
```

<!-- answer -->
**Claude Code's answer**

H4 met 20 ns in one run, so step H is done and **gate S1-B is met** (8.15 CoreMark/MHz with the real caches at 50 MHz). Committed as 1c99154 and pushed to dev; Ref is 0 on the remote.

**The Vivado result**
- WNS +0.644 ns, TNS 0, hold +0.028 ns.
- 72,783 LUTs, +1,938 from G4.
- 124.5 block RAM tiles: the core 24.5, the I$ 32, the L2 68.

| Against G4 | G4 | H4 |
|---|---|---|
| All LUTs | 70,845 | 72,783 |
| `OOO_FRONT` | 14,030 | 11,930 |
| I$ / L2 | — | 3,073 / 1,059 |
| Block RAM | 24.5 | 124.5 |

- **The front end lost 2.1k LUTs.** `OOO_FDEC2` went from 2,665 to 571, and `OOO_RAS` inside it from 1,256 to 152. I did not chase the cause; my reading is that the I$'s answer now comes from flip-flops inside rather than through a delayed port.
- **The I$ is 3,073 LUTs in Vivado**, more than Yosys's estimate of about 1.2k.
- **The worst paths** are of the same kind as before: the ROB's head pointer to the entries' enables. New near the top is the L2's way register to the enables of its 64 data tiles (+0.659 ns): 8.5 ns of routing to tiles spread over the chip.

`OOO_CPU` uses 72.8k of the 106.5k LUT budget and 124.5 of 365 block RAM tiles. Recorded in 29.59, STRATEGY 1.7 and the reports.

It is time for the two deferred questions.
- **The D$'s write policy**: H3 found that 13.3k of the real caches' 14.7k-cycle cost is stores waiting for the 8-entry write queue. A queue of 64 alone gives 8.24.
- **Bigger caches**: about 240 block RAM tiles are left.

AMO/LR/SC (E1c) is also still open.
<!-- /answer -->

## 232. 2026-11-14 10:28:50 JST

```text
D$ write policy first
```

<!-- answer -->
**Claude Code's answer**

I measured the D$'s write policy and compared three ways (29.60). My recommendation is **write-back**. The RTL is unchanged: the measurements ran on copies of the RTL and the bench, and `Plan/wpol/wpol.sh` reproduces them exactly. Committed as d5d5eb9 and pushed to dev; Ref is 0 on the remote.

**The measurements** (CoreMark with the board's memory; memset and memcpy write 4 KB in the D$ 16 times, 8,192 stores)

| Configuration | CoreMark/MHz | memset / memcpy: cycles a store |
|---|---|---|
| Today (queue of 8) | 8.152 | 3.99 |
| Queue of 16 / 32 / 64 | 8.176 / 8.205 / 8.241 | 3.99 / 3.98 / 3.96 |
| The L2's part write in 3 cycles | 8.226 | 2.99 |
| A store that never waits for the bus (standing in for write-back) | **8.254** | **1.01** |

- **On CoreMark the whole prize is 1.2 %**, and any of the ways takes most of it.
- **The real limit is store bandwidth.** With write-through every store becomes a part write to the L2 (4 cycles). Streams of stores are held to one every 4 cycles, 100 MB/s at 50 MHz, at any queue depth. With write-back a store that hits goes at 1 a cycle, 4 times as fast. That bears directly on Linux's memset, memcpy and page clearing.
- On CoreMark, 45 % of the stores go to a line already waiting in the queue.

**The reason for choosing write-through in 29.34 is gone.** Then there was no port to read a dirty victim. A 3rd copy added to the data copies kept for each load port (`OOO_DCH2`) becomes the read port for the victim and for FENCE.I.
- Only 4 more block RAM tiles, and nothing added to the loads' paths.
- The write queue is no longer needed, so by my estimate the LUTs stay about the same.

**The other ways**
- **A (a queue of 32)**: one parameter, +0.65 %. The fallback if you want it now with no risk.
- **B (gathering stores by line)**: by my estimate more LUTs than C, and it does nothing for scattered stores, so I don't recommend it.

**What write-back newly needs**
- Verifying the new races, extending the memory check at the end of the bench, adding to `dcrace.S`, and new mutations.
- The page table walk, not built yet, must read through the D$.
- AMO/LR/SC (E1c, not started) becomes simpler with write-back.

If C is chosen, the steps are W1 (the 3rd copy and `OOO_DMISS`'s write-back, a unit bench), W2 (the core and `OOO_CPU`, tests and mutations), W3 (a 20 ns run by the author). Bigger caches come after this decision.
<!-- /answer -->

## 233. 2026-11-14 10:50:32 JST

```text
C: write-back (W1)
```

<!-- answer -->
**Claude Code's answer**

W1 is done: the miss handler `OOO_DMISS2`, which writes the D$ back, and `OOO_DCH2`'s victim's copy. The unit bench passes and all 36 mutations are detected. Committed as 8a249f9 and pushed to dev; Ref is 0 on the remote. The core runs today's `OOO_DMISS` until W2, so the CoreMark numbers do not change yet.

**What went in**
- **`OOO_DCH2`'s 3rd copy** (`VR=1`, 4 tiles): written with the other copies, read only by `OOO_DMISS2`. It is the read port for the victim and for FENCE.I, and adds nothing to the loads' paths. With `VR=0` it is as before.
- **`OOO_DMISS2`**:
  - A store only sets its line's dirty bit; the write queue and `wt_*` are gone.
  - A dirty victim's 8 words are read from the 3rd copy and sent as one line write (8 beats). The next fill waits for that write's answer.
  - FENCE.I walks the 256 lines and writes the dirty ones out.

**Found and tidied on the way**
- The gate "hold a beat until the victim's word is read" turned out never to act: the words are read one a cycle from the first cycle of AR, and a beat comes at the earliest the cycle after AR. So I removed it and wrote the reason in the header.
- With a device access waiting, FENCE.I could begin without `fl_take`. This inconsistency was inherited from today's `OOO_DMISS`; fixed.
- **M1397** (a line taken as held without looking at the valid bit) got through twice. An invalid way with a matching tag exists only right after reset, with tag 0, and the bench had no line in the first 4 KB. It is a real mistake: taking a line in the first 4 KB as held after reset.

**`tb_dmiss2`**: the bench acts as the LSU and compares against a reference memory. In a run of 606,000 cycles: about 216k loads checked, about 10.6k dirty victims written out, 96 FENCE.I (2,318 lines cleaned), 0 mismatches.
- It checks that a fill reads only a line memory holds in full.
- It checks that a line written out is the program's data and a line a store wrote.
- It checks that after FENCE.I the whole memory matches the program's.

`verilator -Wall` is clean, and `tb_lsu3` and `tb_lsu4` pass.

W2 connects the write-back D$ to LSU4 and `OOO_CPU`. With it, `tb_core`'s check after the exit lays the D$'s dirty lines over memory, and `dcrace.S` gets dirty-victim cases. Last, the core's mutations run.
<!-- /answer -->

## 234. 2026-11-14 11:12:57 JST

```text
Yes, start W2
```

<!-- answer -->
**Claude Code's answer**

W2 is done. `OOO_CPU` runs with the write-back D$ at **8.244 CoreMark/MHz** with the board's memory (8.152 at H3). Committed as e4ea868 and pushed to dev; Ref is 0 on the remote. The 20 ns timing is not checked yet (W3).

**Changes**
- **`OOO_LSU4`**: gets the victim's copy (`VR=1`) and loses `wt_ready`; a store no longer waits for the bus. `wt_*` stays as the "store written" report the `OOO_CORE` bench's model uses, left open in `OOO_CPU`.
- **`OOO_CPU`**: switched to `OOO_DMISS2`, and `synth_ooo.tcl` reads `OOO_DMISS2` too.
- **`tb_core`**: the check after the exit lays the L2's dirty lines over memory and the D$'s dirty lines over those, then compares.
- **`dcrace.S`**: a part 3 that repeats dirty evictions. Part 2 now also tests FENCE.I behind dirty lines.

**Results**

| `g14-o2`'s timed window | Before | W2 |
|---|---|---|
| `OOO_CPU`, the board's memory | 1,226,719 (8.152) | **1,213,068 (8.244)** |
| `OOO_CORE`, ideal caches | 1,211,976 (8.251) | 1,211,530 (8.254) |

- The real caches' cost went from 1.22 % to 0.13 %; what is left is cold misses. Within 0.1 % of 29.60's prediction (8.254).
- memset / memcpy went from 3.99 to **1.01 cycles a store**: 400 MB/s at 50 MHz.
- `run_core` (12 runs) and `run_coremark` pass. The only new `-Wall` output is the 4 `dc_wt_*` pins left open on purpose.

**The core's bug injection detected 136 of 144.** The 8 not detected:
- 5 are the ones known from before.
- The other 3 are `OOO_DMISS2`'s, and I checked they cannot happen behind `CPU_L2`: the L2 takes one transaction at a time in the order accepted, so a write out is always ahead of the next read.
  - a fill before the write out's answer
  - a beat before its word is in the buffer
  - FENCE.I done before the last write out's answer
- The unit bench `tb_dmiss2` detects all 3. AXI gives no order between AR and AW, so they stay in the RTL.

For W3, please do the 20 ns Vivado run. New in it:
- The victim's copy, which takes the writes to the D$'s data from 8 tiles to 12.
- `OOO_DMISS2` (the dirty bits, the evict buffer, the walk).
- The drain without `!wt_ready`.
<!-- /answer -->

## 235. 2026-11-14 13:17:06 JST

```text
OOO_CPU run done
```

<!-- answer -->
**Claude Code's answer**

W3 met 20 ns in one run, and **step W (the D$ written back) is done**. Committed as 7716b97 and pushed to dev; Ref is 0 on the remote.

**The Vivado result**
- WNS +0.511 ns, TNS 0, hold +0.028 ns.
- 73,094 LUTs, +311 (+0.4 %) from H4.
- 128.5 block RAM tiles: +4 for the victim's copy.

| Against H4 | H4 | W3 |
|---|---|---|
| `OOO_DMISS` → `OOO_DMISS2` | 611 LUTs, 355 FF | 947 LUTs, 654 FF |
| `OOO_LSU4` | 3,510 | 3,980 |
| FF, the whole | 18,823 | 19,144 |

- 29.60 estimated the LUTs at "about ±0"; they came to +311.
  - `OOO_DMISS2`'s dirty bits are 256 flip-flops, with a 256-to-1 select to read them.
  - `OOO_LSU4`'s +470 is large for what changed; my reading is that it includes synthesis's spread, as `OOO_FRONT` (−407) and `OOO_ROB` (−447) moved the other way.
- **The worst paths** are of the same kind as before: the ROB's head pointer into the issue queue's entries. The path into `OOO_DMISS2`'s device-data register, new in the first 20 (+0.727 ns), is logic `OOO_DMISS` had too, so it is placement. The victim's copy and the evict buffer have no path in the first 20.

**Step W in sum** (29.60–29.63)
- **8.244 CoreMark/MHz** with the board's memory (from 8.152), 0.13 % from ideal caches.
- Stores went from one every 4 cycles to one a cycle.
- The cost: +311 LUTs and 4 block RAM tiles.
- `OOO_CPU` uses 73.1k of the 106.5k LUT budget and 128.5 of 365 block RAM tiles.

The second deferred question is bigger caches; about 236 block RAM tiles are left. AMO/LR/SC (E1c) is also still open, but now that the D$ is written back it can run on the line in the D$, which makes it simpler than before.
<!-- /answer -->

## 236. 2026-11-14 13:19:20 JST

```text
Yes, study caches
```

<!-- answer -->
**Claude Code's answer**

I put the study of the caches' sizes in 29.64. The proposal: **the I$ to 128 KB and the D$ to 64 KB, both grown by sets with their ways kept**, and the L2 kept at 256 KB. The RTL is unchanged. Committed as 537ae3d and pushed to dev; Ref is 0.

**How it was measured**
- CoreMark fits the caches: the real caches cost it 0.13 %, so no size moves its number. I measured on Linux.
- The Linux kernel under Spike with its cache models, on OpenSBI and a busybox initramfs. The workload repeats `ls -R`, gzip/gunzip, find/sort, cp/cmp of 4 MB and more, 3 times.
- The workload is 5.1 billion instructions, from 30 runs.
- Block RAM: about 206 tiles are free once LiteX's ~30 are taken out.

**The main results** (misses per 1,000 instructions; the stall is my estimate with penalties of 15/40 cycles, an upper bound)

| Configuration | I$ | D$ | L2 | Stall / insn |
|---|---|---|---|---|
| Today (I$ 32K, D$ 16K, L2 256K) | 4.04 | 18.6 | 1.23 | 0.389 |
| I$ 128K (by sets) | 0.17 | | | 0.317 |
| D$ 64K (by sets) | | 7.06 | | 0.216 |
| L2 512K | | | 0.76 | 0.370 |
| **I$ 128K + D$ 64K** | 0.17 | 7.06 | 0.91 | **0.145** |

- The D$ gains most, then the I$. The L2 saves only 0.019 for 68 tiles, the least per tile.
- Growing by sets came within 3 % of growing by ways, so I choose sets, which leaves the load's hit path alone.
- At a CPI of 1.0 without misses, the same work would be up to about 18 % faster.

**The cost**
- **I$ 128 KB**: no more block RAM; the data tiles are 3/4 empty today and hold it. The tags' LUT RAM, about +1.5k LUTs.
  - The index goes beyond the 4 KB page, so with the MMU a line can sit in more than one set. In the I$ that is harmless: no store writes it and FENCE.I clears it all.
- **D$ 64 KB**: +36 block RAM tiles, about +1.2k LUTs.
  - A physical line in 4 sets (synonyms) is handled at the fill: `OOO_DMISS2` looks in the other 3 sets and writes out and invalidates the line if it finds it.
  - The risk is the load path's output mux; if the timing is tight, 32 KB (+12 tiles).
- In all, `OOO_CPU` at 164.5 tiles and about 75.8k LUTs (budget 106.5k).

The numbers have limits: Spike's models take one miss at a time, the penalties are estimates, the workload is busybox, not Debian. The comparisons between sizes are sound; read the cycles as an upper bound.

To go ahead: C1 the I$ (the smaller risk), then C2 the D$, each to the 20 ns check.
<!-- /answer -->

## 237. 2026-11-14 17:59:59 JST

```text
The I$ and D$ sizes as proposed are OK. For the L2, I want 512 KB with large user applications in mind; is that possible?
```

<!-- answer -->
**Claude Code's answer**

**The L2 at 512 KB is possible.** I put it in 29.65 and pushed it as 1c6be3c (Ref 0). The RTL is unchanged so far.

**The gain (measured behind the I$ 128 KB + D$ 64 KB)**
I added a workload with larger working sets, `init_big` (sort, a large awk table, gzip -9; 12.2 billion instructions), and measured on it and on 29.64's.

| L2 | 29.64's workload: L2 misses | stall / insn | `init_big`: L2 misses | stall / insn |
|---|---|---|---|---|
| 256 KB | 0.91 | 0.145 | 0.64 | 0.096 |
| **512 KB** | 0.68 | 0.135 | 0.49 | 0.089 |
| 1 MB | 0.58 | 0.131 | 0.38 | 0.085 |

- On both workloads the L2's misses fall by about a quarter.
- Behind the bigger L1s, though, the L2 sees few accesses, and the gain in time is about 1 %.
- A program whose working set is between 256 and 512 KB gains more, but these workloads are not such programs. For large user applications, take it as insurance more than a measured gain.

**The check**
Changing `L2_SIZE` to 512 KB is all it takes. The core's 4 test runs on `OOO_CPU` all PASS. CoreMark's timed window stays at 1,213,068 cycles, 8.244 CoreMark/MHz.

**The cost**
- +68 block RAM tiles (the data +64, the tags +4).
- With the I$/D$ changes, `OOO_CPU` at 232.5 tiles; with LiteX about 262 of 365 (72 %), about 100 left.
- Few LUTs.

**The timing**
This is the main issue. The L2's path that had +0.659 ns at H4 (the way register → the write enables of 128 tiles) gets longer with twice the tiles.
- The remedy: the L2's write port registered. The reads do not change, so an L2 hit is no slower.
- If 20 ns is still not met, the arrays' output register: but that costs +1 cycle on each L2 hit, about as much as 512 KB gains. So only if really needed, keeping the option of staying at 256 KB in the end.

**The plan of step C** (added as STRATEGY 1.7c)
1. C1: I$ 128 KB
2. C2: D$ 64 KB
3. C3: L2 512 KB
4. C4: the 20 ns check

The Vivado runs can be one for all three, or one after each step to separate the risks.
<!-- /answer -->

## 238. 2026-11-14 19:50:13 JST

```text
Start C1
```

<!-- answer -->
**Claude Code's answer**

C1 (the I$ at 128 KB) is done. I put it in 29.66 and pushed it as 46c47fc (Ref 0). Whether it fits 20 ns is not yet checked.

**What changed**
- `OOO_ICACHE` was written to work at any `SETS`, so only its default changed, to 256. `OOO_CPU` names `.SETS(256), .WAYS(8)`.
- The data block RAM stays in the same 32 tiles: each column is 512 × 64 bits, one RAMB36.
- The tags' LUT RAM is 4 times as deep.

**The checks**
- `tb_icache` PASS. At 256 sets it uses sets 3, 67 and 195, which differ only in the index's top 2 bits (the address's 13:12), and checks that they do not mix.
- All 47 mutations detected. The 5 new ones (M1403-M1407) are the new index bits dropped and the sweep ending at 64 sets. I checked there is no NOT line.
- `run_core` (12 runs) and `run_coremark` PASS.

**Performance**
- CoreMark unchanged to the cycle (8.244 CoreMark/MHz). Its code is 61 lines and fits either size.
- FENCE.I costs about 190 cycles more each: its sweep goes from 64 to 256 cycles. So the arch tests take +430 cycles each and `dcrace` +5,161. In Linux FENCE.I is rare, so I see no problem; if needed, the sweep can clear 2 sets a cycle.

**The 20 ns check**
Please run Vivado. I expect the block RAM to stay at 128.5 tiles and the LUTs about +1.5k. The risk is F0's path (the deeper tag LUT RAM → the compare → the block RAMs' output reset). At W3 the I$ had no path in the first 100. If it fails, down to 64 KB.
<!-- /answer -->

## 239. 2026-11-14 20:43:44 JST

```text
I ran OOO_CPU. Let's go on to C2.
```

<!-- answer -->
**Claude Code's answer**

The core mutation campaign has finished. With it, C2 (the D$ at 64 KB) is fully checked; I committed and pushed it as 2d30daa. Ref was not pushed (0 files). The 20 ns timing is not yet checked in Vivado.

**Core mutations: 138 of 146 detected**
- The 2 added this time (wiring that gives a load's or a store's miss vx 0) are both detected.
- The 8 undetected are the same as before: 71, 90, 101-103 and the 3 of `OOO_DMISS2` that the L2 hides.
- I wrote the result into 29.68 of Plan/OOC(_J).

**The C2 checks**
- **Unit benches**:
  - tb_dmiss2: PASS with 10,038 synonyms (4,284 dirty)
  - tb_lsu4: PASS with 2,410 synonyms
  - Unit mutations: DMISS2 43/43, LSU4 73/73
- **run_core**: PASS, but +2.0 % cycles in sum, from FENCE.I walking 1,024 lines each time.
- **run_coremark**: PASS, the same to the cycle, still 8.244 CoreMark/MHz.

**Vivado**
- I expect 164.5 block RAM tiles (+36) and about +1k LUTs.
- The worry is the load's path that reads the 4-tile arrays. If 20 ns is not met, it can go back to 128 sets.
- Once you run `synth_ooo.bat OOO_CPU`, I will record the result as 29.69 and go on to C3 (the L2 at 512 KB).
<!-- /answer -->

## 240. 2026-11-14 23:32:15 JST

```text
I ran Vivado
```

<!-- answer -->
**Claude Code's answer**

C2 (the D$ at 64 KB) met 20 ns in one run, so step C2 is done. I wrote the result into 29.69 of Plan/OOC(_J) and row 1.7c of STRATEGY, and committed and pushed it as 5987622. Ref was not pushed (0 files).

| | C1 | C2 |
|---|---|---|
| WNS / hold | +0.254 / +0.014 ns | **+0.639 / +0.028 ns** |
| LUTs (after place and route) | 74,205 | 74,809 (+604) |
| `OOO_DMISS2` | 949 LUTs (654 FF) | 1,485 LUTs (416 FF) |
| Block RAM tiles | 128.5 | **164.5** (+36) |

- **The block RAM** is +36 tiles, as expected.
- **The LUTs** are +604, fewer than the estimate of about +1k.
  - `OOO_DMISS2` grew by 536: the tags in 4 banks and the dirty bits moved into LUT RAM. Its flip-flops went down by 238 in exchange.
  - `OOO_LSU4`'s −357 is synthesis's spread.
- **The worst paths are not the caches'.**
  - The first is a mispredicted branch's restore: from `OOO_PMUL`'s ROB index through the ROB's kill into the trap's window (+0.639 ns).
  - From the same start there is also a path into `OOO_DMISS2`'s queue enables (+0.752 ns). Both are logic that was there before C2, only placed farther.
  - The worry, "the load path reading the 4-tile arrays", is not in the first 20.
- The WNS better than C1's is place and route's spread. Nothing was fixed on purpose.

Next is C3: the L2 at 512 KB. Expected 232.5 tiles in `OOO_CPU`, about 262 of 365 with LiteX. As planned in 29.65, the write port is registered.
<!-- /answer -->

## 241. 2026-11-14 23:35:00 JST

```text
Start C3
```

<!-- answer -->
**Claude Code's answer**

C3 (the L2 at 512 KB) is committed and pushed (486d6ec). Ref/ was not pushed (checked: 0 files). It has not been through Vivado yet, so whether it meets 20 ns is not known.

**Changes**
- **CACHE_DATA_ARRAY**: a new parameter `WR_REG`. The L2 sets it to 1: a write's address, data, strobes and per-way enables are first held in flip-flops and then written to the block RAMs, so a write lands one cycle later.
- **CPU_L2**: a read in the cycle the held write lands would return the old word. To avoid it, the read waits one cycle then (`wr_held`). OOO_CPU reads whole lines, so in practice this wait never costs a cycle.
- **OOO_CPU and build_core.sh**: the L2 at 512 KB (2,048 sets x 4 ways).

**Verification**
- **tb_L2**: PASS in all 6 configurations.
  - A directed test makes a read wait while the fill's last word is held, because the random tests alone did not detect mutations L47 and L48.
  - L2 mutations: 51 of 51 detected (L47-L51 new). L48 hit a g++ crash under load in the full run, so it was rerun alone and detected.
- **run_core and run_coremark**: both PASS. CoreMark's timed window is unchanged at 8.244 CoreMark/MHz. The reset walk over 2,048 sets adds about 1,000 cycles a run.
- **Core mutations**: 138 of 146 detected. The 8 undetected (71, 90, 101-103, 109, 113, 115) are the same as before; every NOT line was read.

**Expected in Vivado**
- 232.5 block RAM tiles (+68).
- About +100 LUTs and +90 flip-flops.
- The worry is the read side's path. If it fails, an output register fixes it (+1 cycle a hit, about 0.007 CPI). Failing that, back to 256 KB.

Once `synth_ooo.bat OOO_CPU` has run, I will record it as 29.71 and go on to C4.
<!-- /answer -->

## 242. 2026-11-15 06:25:05 JST

```text
I ran Vivado
```

<!-- answer -->
**Claude Code's answer**

C3 (the L2 at 512 KB) met 20 ns in one run. This Vivado run has all three together (I$ 128 KB, D$ 64 KB, L2 512 KB), so C4 is met as well and step 1.7c C is done. I recorded it in 29.71 of Plan/OOC(_J) and row 1.7c of STRATEGY, and committed and pushed it as 7b51b44. Ref/ was not pushed (0 files).

| | C2 | C3 |
|---|---|---|
| WNS / hold | +0.639 / +0.028 ns | **+0.166 / +0.028 ns** |
| LUTs (after place and route) | 74,809 | 75,027 (+218) |
| Flip-flops | 18,925 | 19,060 (+135) |
| Block RAM tiles | 164.5 | **230.5** (+66) |

- **Block RAM**: +66 tiles, 2 fewer than the +68 expected. The data is 128 RAMB36 as planned. The tags are 4 RAMB36 and 4 RAMB18, 6 tiles, fewer than the 8 expected. With LiteX, about 260 of 365 tiles.
- **LUTs**: +218 against an estimate of about +100.
  - `CPU_L2` +150: the pseudo-LRU's LUT RAM 4 times as deep, and the tag array's read mux grew.
  - `CACHE_DATA_ARRAY` −76.
- **Flip-flops**: the write register is 160 flip-flops, not the 87 of its bits; most likely Vivado copied the address and the enables for their fan-out to 128 tiles.
- **The worst path is the core's** (+0.166 ns, 31 levels).
  - ALU 3's write-back register, the bypass into ALU 0's operand, its adder, and the write into the register file. It was third at C2 too; only its placement changed.
  - The worry, the L2's read side, is in none of the first 100 paths of `timing_paths.rpt`. No output register is needed.

With the 20 ns margin down to +0.166 ns, this bypass and write-back path is the first constraint the next time the core is changed.
<!-- /answer -->

## 243. 2026-11-15 09:31:30 JST

```text
Summarize for me the current specifications and methods of the caches: I$, D$ and L2.
```

<!-- answer -->
**Claude Code's answer**

The caches of `OOO_CPU` as they stand after step 1.7c C (2026-11-15). Summarized from the headers of the RTL modules and this run's Vivado reports (`FPGA/OOO_OOC/output/OOO_CPU`).

## Overall structure

```
OOO_FETCH2 ── OOO_ICACHE (I$ 128 KB) ─────────┐
                                              ├─ OOO_MARB ── CPU_L2 (512 KB) ── AXI4 → memory
OOO_LSU4 (the D$'s arrays OOO_DCH2) ── OOO_DMISS2 ┘
                                └─ AXI4-Lite → devices (what is not cacheable)
```

- All three have 64-byte lines. The bus to memory is AXI4, a line a burst of 8 beats.
- The cacheable range is physical [0x8000_0000, 0x1_0000_0000). Anything else bypasses the D$ and goes to the devices one access at a time on AXI4-Lite.
- The hardware keeps no coherence between the I$ and the D$. FENCE.I writes every dirty D$ line into the L2 and invalidates the whole I$.

## At a glance

| | I$ | D$ | L2 |
|---|---|---|---|
| Module | `OOO_ICACHE` | `OOO_DCH2` (arrays) and `OOO_DMISS2` (misses), in `OOO_LSU4` | `CPU_L2` (taken from mmRISC-2 Rev.02) |
| Size | **128 KB** | **64 KB** | **512 KB** |
| Organization | 256 sets × 8 ways | 256 sets × 4 ways | 2,048 sets × 4 ways |
| Index | fetch address 13:6 | virtual address 13:6 | physical address |
| Tag | fetch address (no translation yet) | physical (39:12), looked up beside the DTLB | physical |
| Writes | none | write back, write allocate | write back |
| Replacement | a free way, else a rotating counter | a free way, else random (not the last written) | tree pseudo LRU |
| Hit | 32 bytes a cycle: F0 look up, F1 compare, F2 answer | load-use 2 cycles, 2 load ports | first beat 2 cycles after the request, then a word a cycle |
| Miss | one at a time (stalls meanwhile) | a queue of 4 lines asked for, one fill at a time; loads that hit go on | one at a time; a one-line evict buffer written out beside |
| Block RAM | 32 tiles | 54 tiles | 134 tiles |
| LUTs (after place and route) | 4,199 | `OOO_DCH2` 972 and `OOO_DMISS2` 1,479 | 1,205 |

All of `OOO_CPU` takes 230.5 block RAM tiles: about 260 of the XC7A200T's 365 with LiteX.

## I$ (`OOO_ICACHE`)

- **Pipeline**
  - F0: the tags (LUT RAM) read and compared at once; the data (block RAM) read at the same time.
  - F1: the hit way's 32 bytes chosen. A way that does not hit gives zeros from its block RAM, so the ways' OR is enough.
  - F2: the answer from flip-flops. A request every cycle while they hit.
- **Data arrays**: each way in 4 columns of 64 bits, 32 RAMB36 in all. With 4 times the sets (C1) the depth still fits, so no tile was added.
- **Misses**: one at a time. Each of the 8 beats is written into the arrays as it comes, the tag and valid bit at the last beat; the request is then looked up again and answered as a hit. A way whose beats carried an error answer stays invalid.
- **Invalidation**: the valid bits are in the tags' LUT RAM. After the reset and for FENCE.I they are cleared one set a cycle, 256 cycles.
- **Open point**: the index uses bits 13:12, outside a 4 KB page. Once the ITLB comes in step 1.8, one physical line could sit in up to 4 sets. No store writes the I$ and FENCE.I clears every set, so it does no harm.

## D$ (`OOO_LSU4`, `OOO_DCH2`, `OOO_DMISS2`)

- **Ports**
  - Port 0 takes loads and stores, port 1 loads only.
  - Each port has its own copy of the data and the tags, and a write goes to every copy, so the 2 loads, the stores from the SQ and the fills never wait for each other.
  - Block RAM:
    - data: 2 copies for the loads and 1 for reading victims × 4 ways × 4 RAMB36 = 48;
    - tags: 3 copies (the 2 load ports and the stores) × 4 ways = 12 RAMB18.
- **Load pipeline**: RR → E (address, arrays read) → M (tags compared, DTLB, SQ searched, result chosen) → W.
  - Dependents are woken 2 cycles after issue without waiting for the hit.
  - On a miss, the load replays at its commit and undoes its dependents.
- **Stores**: an SQ of 16 entries; address and data arrive separately. After commit a store is written into the D$ through its own pipeline and copy of the tags, and its line becomes dirty.
- **Dirty bits**: one a line, in LUT RAM.
- **VIPT and synonyms** (one physical line in several sets)
  - The set comes from virtual 13:6 and the tag is physical.
  - So each miss passes vx (virtual 13:12) to `OOO_DMISS2`.
  - `OOO_DMISS2` keeps the tags in 4 banks by vx, so the 4 sets a physical line could be in are checked at once.
  - If another set already holds the line, it is invalidated before the fill (written out first if dirty). So no line is ever in two sets.
- **Misses (`OOO_DMISS2`)**
  - The lines asked for go into a queue (4); the same line asked twice is kept once.
  - If the victim way is dirty, its 8 words are read from the victim's copy into the evict buffer and written out as an 8-beat line write, beside the new line's read.
  - One line write at a time. A fill of a line just written out waits for that write's answer (B).
- **FENCE.I**: once the SQ is empty, the 1,024 lines are walked, each dirty one written out and made clean (it stays in the D$). Done at the last write out's answer.
- **What is not cacheable**: a load waits until it is the ROB's head and the SQ is empty, then makes one access on AXI4-Lite.
- **Not yet**: AMO / LR / SC (open as E1c).

## L2 (`CPU_L2`)

- **Front**: `OOO_MARB` puts the I$'s fills and the D$'s fills and line writes on one AXI4. Read requests are taken in turn; answers go back to the I$ or the D$ by their ID.
- **Transactions**: one at a time.
  - Line read: a hit is answered from the data array. A miss chooses a victim, reads memory, and passes the line up while writing it into the array.
  - Line write: a hit is written into the line, which becomes dirty. A miss is allocated without reading memory, dirty.
  - Part write: a hit is written into the line; a miss goes through to memory. With the D$ written back, `OOO_CPU` no longer uses it.
- **Eviction**: a one-line evict buffer, written out in the background by its own logic. A transaction that needs memory or the buffer waits until the buffer is empty, which keeps the accesses to one line in order.
- **Inclusion**: non-inclusive. A line in an L1 need not be in the L2.
- **Arrays**: data 128 RAMB36, tags (valid, dirty, tag) 6 tiles; the pseudo-LRU bits in LUT RAM.
- **Changed in C3**: the data array's write port is registered (`WR_REG`), so a write lands a cycle later.
  - A read waits one cycle when the held write lands.
  - It happens only right after a fill's last beat, and `OOO_CPU` reads whole lines, so it costs nothing.
- **After reset**: the 2,048 sets are walked before anything is accepted.
- **PMU**: a pulse for each read and each miss (`ev_read` / `ev_miss`).

## Two stale descriptions

The header of `CPU_L2.sv` and the CPU_L2 row of `RTL/CPU/CACHE/README(_J).md` still say "the D$ is written through, so every store comes as a part write". Since step W the D$ is written back, so that no longer matches.
<!-- /answer -->

## 244. 2026-11-15 09:57:47 JST

```text
Yes, fix them
```

<!-- answer -->
**Claude Code's answer**

I fixed the old notes that called the D$ "write-through", and committed and pushed it as a3ee0cc. Ref/ was not pushed (0 files).

- **The header of `CPU_L2.sv`**, rewritten as follows:
  - A part write that hits was made to write into the line because the D$ was written through at the time (step 1.7 H2).
  - Since step 1.7b W the D$ is written back, and `OOO_CPU` sends the L2 only line reads and line writes.
  - The part write's handling stays and is tested by tb_L2.
  - The part write's row in the list of transactions also says "none from `OOO_CPU` since step 1.7b W".
- **`RTL/CPU/CACHE/README.md` and `README_J.md`**: the CPU_L2 row says the same.

Only comments and docs changed, so no simulation was rerun. The diff shows no RTL line outside the comments changed.
<!-- /answer -->

## 245. 2026-11-15 10:06:23 JST

```text
Before AMO/LR/SC, I want to change the D$'s size and organization to 128 KB, 8 ways, like the I$. I am thinking of it more as how the external specification looks than as a technical necessity. Is it possible?
```

<!-- answer -->
**Claude Code's answer**

It is possible. With 256 sets × 8 ways most of today's D$ stays as it is. In exchange it takes 54 more block RAM tiles, and the load's timing gets somewhat tighter.

## Organization: 256 sets × 8 ways = 128 KB

- The sets stay at 256; only the ways double. The index stays virtual address 13:6.
- So synonyms (one physical line in several sets) are handled as today: vx stays 2 bits and `OOO_DMISS2` still looks in the other 3 sets, only over 8 ways instead of 4.
- 512 sets × 4 ways is also 128 KB, but the index would reach bit 14 and synonyms get heavier. Nor would it look like 8 ways.

## Cost

| | Today (64 KB, 4 ways) | 128 KB, 8 ways |
|---|---|---|
| The D$'s block RAM | 54 tiles | **108 tiles** (+54) |
| All of `OOO_CPU` | 230.5 tiles | **about 284.5 tiles** |
| With LiteX (of 365) | about 260 | **about 314 (86 %)** |
| LUTs | | about +3-4k (estimate) |

- **Block RAM**
  - Data: 2 copies for the loads and 1 for victims × 8 ways × 4 RAMB36 = 96 (+48).
  - Tags: 3 copies × 8 ways = 24 RAMB18 (+6 tiles).
- **Margin**: it fits, but about 50 tiles remain. Little room is left to grow the branch predictors or TLBs in block RAM later.
- **Where the LUTs grow**
  - Each way's load alignment (for 2 ports) and tag compare double.
  - `OOO_DCH2`'s depth mux doubles.
  - `OOO_DMISS2`'s tags (LUT RAM) and dirty bits double, and the synonym search's comparators go from 12 to 24.
- **FENCE.I**: 2,048 lines walked instead of 1,024, about 1,000 cycles more each time (rare).

## The timing worry

- On the load's hit path the tag compare picks the way, and the result is an OR of 5 candidates (4 ways and the SQ's forward). With 8 ways there are 9, about one more LUT level.
- Each load port also reads 32 block RAMs instead of 16, so the placement spreads and the routes get longer.
- The study of 29.64 avoided 8 ways on this path as risky for timing.
- On the other hand, at C2 this path was not in the first 20 and `OOO_LSU4` had about +1.7 ns of margin. It will likely fit, but that is not certain.
- If it fails, two fixes:
  - a smarter choice of the hit way;
  - dropping the victim's copy and reading victims from port 1's copy: 32 tiles fewer, but port 1's loads stop during an eviction.

## Performance

- CoreMark fits in 64 KB, so it does not change.
- On Linux's busybox the D$'s misses should drop, but the gain of 64 KB → 128 KB has not been measured. Plan/csize can measure it if wanted.
- Today's D$ assumes 4 ways in a dozen or so places in `OOO_LSU4` and `OOO_DMISS2`, and the benches (tb_lsu4, tb_dmiss2) assume 4 ways too. The changes are mechanical, about the size of C2.

To go ahead, as step 1.7c C5: the RTL and the benches, the mutation tests and the CoreMark check, then a request for your Vivado run.
<!-- /answer -->

## 246. 2026-11-15 10:09:48 JST

```text
Start C5
```

<!-- answer -->
**Claude Code's answer**

C5 is done. The D$ is now 128 KB with 8 ways (256 sets × 8 ways), like the I$; it is pushed to dev as dea267f. I checked that the remote has no Ref/ (0 files).

**The changes**
- **The number of ways**: 8 ways through OOO_CPU, OOO_CORE, OOO_LSU4 and OOO_DMISS2.
  - The set is still VA 13:6 and the tags are physical.
  - In OOO_DMISS2 each of the 4 tag banks (one per vx) now has 8 ways.
  - The victim is chosen as before (a free way if any, else random but not the way last written).
  - FENCE.I walks 2,048 lines, 2,048 cycles longer each time.
- **OOO_DCH2**: already parameterized; only its comments changed.
- **dcrace.S**: parts 1 and 3 now use 12 lines of a set (6 before).
  - With 8 ways the 6 lines all stayed in the D$, so the races it is meant to check (a load to a victim being filled, a dirty victim written out) no longer happened.
  - It now runs 172k-187k cycles.

**The results**
- **Unit benches**: tb_lsu4 and tb_dmiss2 PASS at 8 ways.
- **Unit mutations**: all 131 detected.
  - M1427-M1433 are the 7 new ones.
  - The old M1013 had never been applied since W1, because its target line appeared twice. Its target is now unique, and it is detected.
  - The first M1430 was an equivalent mutant (taking a free way 4-7 as 0-3 is no fault), so it was replaced by "a store in ways 4-7 leaves its line clean".
- **run_core**: PASS (127 files).
- **run_coremark**: PASS, unchanged to the cycle at 8.244 CoreMark/MHz. CoreMark's data fit in 64 KB, so no change was expected.
- **Core mutations**: 138 of 146 detected. The 8 undetected are the same as at C2 (71, 90, 101, 102, 103, 109, 113, 115); none is new.

**What I expect from Vivado**
- **Block RAM**: 230.5 → 284.5 tiles (the D$ 54 → 108); about 314 of 365 with LiteX.
- **LUTs**: about 3k more.
- **Timing**: the risk is the load's hit path in M: an OR of 9 instead of 5, and 32 block RAMs on each port.

When you have run `synth_ooo.bat OOO_CPU`, I will record the result in 29.73 and go on to E1c (AMO/LR/SC).
<!-- /answer -->

## 247. 2026-11-15 12:45:12 JST

```text
I ran Vivado
```

<!-- answer -->
**Claude Code's answer**

C5 met 20 ns in one run, and the load's hit path, the worry, was no problem. The result is recorded in Plan/OOC 29.73 and STRATEGY 1.7c, and pushed to dev as c4935f1 (Ref/ on the remote: 0 files).

| | C3 | C5 |
|---|---|---|
| WNS / hold | +0.166 / +0.028 ns | **+0.477 / +0.028 ns** |
| LUTs (after place and route) | 75,027 | 76,672 (+1,645) |
| Flip-flops | 19,060 | 19,104 (+44) |
| Block RAM | 230.5 | **284.5 tiles** (+54) |

- **Block RAM**: +54 tiles, as expected: the D$'s data 48 RAMB36 more, its tags 12 RAMB18 more. About 314 of 365 tiles with LiteX.
- **LUTs**: +1,645, fewer than the expected +3k.
  - OOO_DCH2 +907.
  - OOO_DMISS2 +1,382 (its tags' and dirty bits' LUT RAM twice, 556 → 1,052).
  - The rest of the core −604, synthesis's spread.
- **The load's hit path**: in none of the worst 100 paths.
  - OOO_LSU4's margin is +1.626 ns in (the L2's fill) and +2.257 ns out (the load's data into the register file).
  - The OR of 9 inputs and 32 block RAMs a port both fit, so neither of the 2 fallbacks is used.
- **The worst path**: the front end's, not the caches' (OOO_FDEC2's `c_v` → OOO_FBUF3's `hj`, 20 levels, +0.477 ns).
  - C3's worst, the ALU's write-back → the bypass → the register file, is now +0.626 ns.
  - The larger margin than C3 is place and route's spread; no path was shortened on purpose.

So the I$ and the D$ are both 128 KB, 8 ways, and the L2 512 KB, running at 50 MHz. Next is E1c (AMO/LR/SC).
<!-- /answer -->

## 248. 2026-11-15 13:03:52 JST

```text
Start E1c
```

<!-- answer -->
**Claude Code's answer**

E1c (AMO / LR / SC) is done and pushed to dev as 137c7b5. Ref/ is not on the remote (0 files). Timing at 20 ns is not checked yet.

**The design (everything at the ROB head, one at a time)**
- **LR**: a load; it sets the reservation (the physical address) at W.
- **SC**: a store decided at W. The reservation follows Spike's rule: only SC clears it. A failed SC stores nothing.
- **AMO**: its load part reads the old value, and the new value is written over rs2 in its SQ entry. The result goes in through port 0's M and wakes its consumers on the IQ's external port 1.
- **Access faults**: an atomic outside the memory raises cause 5 for LR, cause 7 for SC and AMO.
- **OOO_IQ3**: non-speculative stores are now split into address and data too.

**Verification**
- run_core passes all 12 runs: B4 212 programs (arch-test 209), riscv-tests -p- 146.
- CoreMark is unchanged to the cycle: 8.244 CoreMark/MHz.
- Unit mutations: 194 of 194 detected.

**Core mutation campaign (166 of 174 detected)**

The 8 undetected are all old ones, still undetected when each is run again alone with the final atomic.S. The first run had 2 new undetected ones, handled as follows:

- **165 (an AMO's try writes another SQ entry)**: atomic.S had no younger store whose address was in the SQ while an AMO waited on a miss. Part 6 (5 stores behind an AMO that misses) was added, and it is now detected.
- **171 (an AMO computes before its rs2 is there)**: it cannot happen in time, so it is left out as equivalent. IQ3 sends store data oldest first, so rs2 is always written before the AMO reaches A_DATA. The guard stays in the RTL.

`results/mutate_core.txt` is the first run with 165 from its run alone and 171's line removed; Plan/OOC 29.74 says so.

Expected in Vivado: about +1k LUTs and +300 flip-flops, no more block RAM.
<!-- /answer -->

## 249. 2026-11-15 21:22:52 JST

```text
Ran Vivado
```

<!-- answer -->
**Claude Code's answer**

OOO_CPU with E1c meets 20 ns in one run. The results are in Plan/OOC 29.75 and STRATEGY, pushed to dev as e3eb03b (Ref/ on the remote is still 0 files).

| | C5 | E1c |
|---|---|---|
| WNS / hold | +0.477 / +0.028 ns | **+0.470 / +0.028 ns** |
| LUTs | 76,672 | 78,156 (+1,484) |
| Flip-flops | 19,104 | 19,316 (+212) |
| Block RAM tiles | 284.5 | 284.5 (no more) |

**How the LUTs grew**
- **OOO_LSU4 +914, as expected**: `amo_calc`, the reservation's compare, the result's mux and so on.
- **OOO_BUSY +656 was not expected.** The IQ's external port 1 was a constant 0 before E1c and pruned by synthesis. It is now the atomics' wakeup, a 9th wakeup bus over the 80 busy bits.
- The total is above the estimate (about +1k). The flip-flops, +212, are below it (about +300).

**Timing**
- **The worst path (+0.470 ns)** is C3's family: ALU0's result → the bypass → the adder → the register file.
- **The second (+0.545 ns) is new with E1c**: a branch's kill → whether port 0's W is alive → the atomic's access-fault tval → OOO_TRAP's `tv_d`.
  - An atomic at W is the ROB's oldest, so no branch can kill it.
  - So `at_tv_v` could be `w_v && w_af`, which cuts it. 20 ns is met, so nothing is changed now; it is noted in 29.75.
- **The load's hit path** is in none of the worst 100 paths.

Step 1.4 E1c is done. Next in STRATEGY is 1.8 (interrupts, MMU Sv39, FPU, debug, PMU, Linux on the simulator).
<!-- /answer -->

## 250. 2026-11-15 22:12:23 JST

```text
Reflect the current specification and structure of OOO_CPU (4 issues, OoO, caches, etc.) in the whole set of md documents.
Then go on to Step 1.8.
```

<!-- answer -->
**Claude Code's answer**

I have reflected the current specification and structure of OOO_CPU in the whole set of documents, then planned step 1.8. Both are pushed to dev (2dcc8b7, ac26a2f), and Ref/ on the remote is still 0 files. No RTL of 1.8 is written yet.

## The documents (English and Japanese both)

- **Doc/UARCH.md:** a new **section A, "OOO_CPU as built (2026-11-15)"**, at its head, now the body of the specification. Sections 0 to 9 (the 2-wide G0 specification) stay as history, since the Plan documents cite them. Section A holds:
  - a table of the specification;
  - the pipeline with a diagram and each stage's work;
  - the front end; rename, dispatch and issue; execution;
  - the LSU and the D$;
  - the memory system with a diagram (I$, D$, L2, MARB, buses);
  - commit, exceptions, and what runs only at the ROB head;
  - verification, and what comes next.
- **README.md:** the status rewritten for 2026-11-15 (configuration, caches, ISA, CoreMark 8.244, 78,156 LUTs, WNS +0.470 ns).
- **Doc/STRATEGY.md:**
  - "where it stands" added to section 0;
  - an "as built" column and a caches row added to the configuration table in 4.2;
  - as-built notes added to 4.1 and 4.3.
- **RTL/CPU/OOO/README.md:**
  - a new preface, with the hierarchy inside OOO_CPU;
  - each block marked "not in the core yet" corrected to where it stands (in the core / replaced / not used);
  - the unit mutation count set to 1,315.
- **RTL/CPU/CACHE/README.md:** OOO_CPU uses only CPU_L2; DCACHE was used until E2.
- **Plan/README.md:** OOC.md's section 29 is the record of the steps.

## The plan of step 1.8 (Plan/OOC 29.76)

mmRISC-2's blocks are reused; the core's side of each is new.

| Order | Steps | Content |
|---|---|---|
| 1 | I1, I2 | Interrupts: the CLINT and the PLIC in OOO_CPU; Spike is made to take the interrupt the core took, at the same commit |
| 2 | V1, V2, P1, V3 | Sv39: the walker on OOO_LSU4's walk port, the DTLBs on; an ITLB at F1 and the I$'s tags made physical; PMP. Tests: riscv-tests -v- (about 158) and arch-test's Sv / PMP |
| 3 | U1, U2 | The FPU: arch-test F (84) and D (116) |
| 4 | K1 | The PMU's events |
| 5 | L1 | Linux in lock-step to its prompt (**gate S1-C**) |
| 6 | J1, J2 | Debug, after S1-C: Linux does not need it |

At the end of 1.8 about 96.6k LUTs (72 %) are expected, about 102k (76 %) with LiteX: under the ceiling of 107.7k.

## The FPU's structure (your decision, please)

- **(a) At the ROB head, not renamed (recommended):**
  - an FP register file beside mmRISC-2's FPU_PIPE, nothing more;
  - about +10k LUTs: the smallest, and the quickest to get right;
  - an FP operation costs about 10 to 15 cycles. CoreMark has no FP, and Linux uses FP for its context switch and little else.
- **(b) Renamed:**
  - FP code runs out of order;
  - several k LUTs more than (a), and the longest work;
  - (a) can be replaced by (b) after S1-C.

If (a) is fine, I will go on and start with I1 (interrupts).
<!-- /answer -->

## 251. 2026-11-15 22:33:31 JST

```text
I want the FPU's performance up, as it may also be written in assembler for DSP work. I want the FPU designed as (b), renamed.
```

<!-- answer -->
**Claude Code's answer**

Step 1.8 I1 (interrupts) is done. Commit f29d51b is pushed to dev, and the remote holds no files under `Ref/`. Next is I2, the timing check: please run Vivado.

**The FPU's direction (your instruction, now in the plan)**
- The plan for (b), renamed, is in Plan/OOC 29.77: it can take one FMA a cycle, also for DSP code written in assembler.
- The order is I → U (U0 to U3) → V → P → K → L → J.
- The FPU is expected at about +18k LUTs, about 110k with LiteX: about 2k above the ceiling of 107.7k. The exact figure will come from Vivado at U3.

**What I1 put in**
- mmRISC-2's CLINT and PLIC, unchanged, on `OOO_CPU`'s peripheral bus (new `RTL/CPU/MMIO`).
  - The PLIC's 31 sources come from the new input `irq_src`.
  - The interrupt lines and mtime go into `OOO_CSRU`.
- Three bugs older than I1 were found on the way and fixed:
  1. A load from a device at the ROB head, with nothing else in flight, waited for ever (`OOO_LSU4`).
  2. The device port sent the word's address, so the PLIC's registers at +4 (the claim and others) were never reached (`OOO_DMISS2`, `OOO_LSU4`).
  3. WFI in U mode waited (`OOO_SYS`). It is now illegal, as in Spike and the specification.
- In lock-step, Spike is made to take the interrupt the core took, at the same instruction.
- New tests:
  - `b4/irq/irq.S`: the timer, software and external interrupts over many kinds of work, with WFI and delegated S-mode interrupts;
  - riscv-arch-test's InterruptsSm / InterruptsS (32 tests);
  - `b4/dir/devld.S`: device loads at the head.

**Results**
- run_core: all 12 runs PASS.
  - B4: 213 programs on `OOO_CORE`, 246 on `OOO_CPU` with the interrupts.
  - riscv-tests -p-: 146.
- CoreMark's timed window is unchanged to the cycle: 8.244 CoreMark/MHz.
- Core mutations: 178/186 detected. All 12 new ones for I1 are detected; the only misses are the 8 from before.

**What the campaign found**
The first campaign missed two. Each was rerun alone after its fix and is now detected; the results file is updated.
- **86 (no replay after a CSR write)**
  - Cause: it was detected before I1, and was missed once lock-step hid all of Spike's pending interrupts. When Spike only follows the core, it cannot see an interrupt taken late.
  - Fix: SSIP, which CSR writes alone set and clear and which Spike decides correctly itself, is left to Spike. Only the devices' lines and Sstc's STIP (from the core's time) are hidden.
- **178 (the time CSR at 0)**
  - Cause: no test read time or used Sstc.
  - Fix: two parts added to `irq.S`:
    - rdtime compared with the CLINT's mtime;
    - Sstc's timer used in S mode.

**Vivado (I2)**
Please run:

```bash
synth_ooo.bat OOO_CPU
```

Expected: about +0.6k LUTs, a few hundred flip-flops, no more block RAM. Once the results are in I will write up I2, then go on to U0 (the FPU's design study).
<!-- /answer -->

## 252. 2026-11-16 21:41:49 JST

```text
Vivado's synthesis gave an error.

<pasted_content>
(Vivado's log: OOO_DMISS2 synthesized, then
ERROR: [Synth 8-439] module 'CPU_MMIO' not found [.../RTL/CPU/OOO/OOO_CPU/OOO_CPU.sv:222]
ERROR: [Synth 8-6156] failed synthesizing module 'OOO_CPU'
synth_design failed)
</pasted_content>
```

<!-- answer -->
**Claude Code's answer**

The synthesis error came from a missing entry in Vivado's file list. The fix is pushed to dev as f4f89a2, and the remote holds no files under `Ref/`. It is not yet checked in Vivado (synthesis cannot run here).

**Cause**
- When I1 put `CPU_MMIO` (the CLINT and the PLIC) into `OOO_CPU`, the new `RTL/CPU/MMIO` was added to `build_core.sh` for simulation.
- It was not added to [synth_ooo.tcl](FPGA/OOO_OOC/synth_ooo.tcl) for Vivado, so synthesis stopped at `module 'CPU_MMIO' not found`.

**Fix**
- `synth_ooo.tcl` now has `set mmio ../../RTL/CPU/MMIO`, and these three files are in its list:
  - `CPU_CLINT.sv`
  - `CPU_PLIC.sv`
  - `CPU_MMIO.sv`
- The new input `irq_src` gets the same I/O delay as the other inputs (30 % of the period) automatically. It goes into a register inside the PLIC, so it should not be a timing problem.
- One sentence on this was added to Plan/OOC 29.78 (English and Japanese).

Please run again:

```bash
synth_ooo.bat OOO_CPU
```

Expected as before: about +0.6k LUTs, a few hundred flip-flops, no more block RAM.
<!-- /answer -->

## 253. 2026-11-16 22:31:41 JST

```text
I ran Vivado, but there is a rather large negative WNS.
```

<!-- answer -->
**Claude Code's answer**

The WNS of -19.4 ns came from a long chain of logic inside the PLIC taken from mmRISC-2. It is fixed, checked in simulation and by mutations, and pushed to dev as 748311a; the remote holds no files under `Ref/`. Whether the timing really improved needs Vivado to be run again.

**Cause**
- All of the 20 worst paths started at `CPU_PLIC`'s threshold register.
  - The PLIC chooses, for each context, the best of 31 sources.
  - mmRISC-2's implementation was a loop that counted down through the sources one by one, comparing each with the best so far.
  - So 31 comparisons and selections were chained: about 46 levels of logic.
- Inside the PLIC alone, the path to the pending bits was -17.8 ns.
- Its output went on into CORE_CSR's mip and the CSR writes behind it: 60 levels, -19.4 ns in all.
- The LUTs grew by +3,295 rather than the expected +0.6k, for two reasons:
  - until I1 the interrupt lines were tied to 0, so the core's interrupt logic was optimized away; with live lines it stays as logic;
  - cells were replicated on the failing paths.
- The core's own paths were also worse, -4 to -7 ns. E1c had +0.47 ns, so I read it as placement pulled around by the failing path; the next run will tell.

**Fix**
- **`CPU_PLIC`**: the choice is rewritten as a tree of 5 levels.
  - With equal priorities the lower number still wins.
  - This is the only change to mmRISC-2's blocks.
- **`OOO_CPU`**: the four interrupt lines (MSIP, MTIP, MEIP, SEIP) each go into the core through a flip-flop. An interrupt comes one cycle later.

**Checks**
- **New `SIM/MMIO/run_plic_eq.sh`**: mmRISC-2's PLIC and the new one side by side, 4 million cycles of random register accesses and sources: no difference. A deliberately broken version (ties to the higher number) differs within 900 cycles, so the comparison itself works.
- **`irq.S` part 3b (new)**: with MIE 0 it polls the PLIC's claims and checks priorities, the threshold and ties.
- **Interrupt programs**: the 33 and `devld.S` PASS; `irq.S` over 6 seeds and memory latencies.
- **run_core**: all 12 runs PASS.
- **Core mutations**: 183 of 191 detected.
  - `CPU_PLIC` can now be mutated too; all 5 new mutations are detected.
  - The only misses are the 8 from before.
  - One of the first ideas turned out equivalent (it gives the same answer anyway), so it was replaced; the RTL's redundant test was dropped with it.
  - The new mutations were run alone; the other 185 stand from I1.
- One caveat: I edited `CPU_PLIC` while run_core was running. The change is equivalent, so the results hold, but the interrupt programs and mutation 188 were run again on the new build to be sure.

**Expected in Vivado**
- The PLIC's choice about 10 levels.
- Into the core from flip-flops: mip to the CSR writes about 14 levels.
- If placement was the cause, the core's paths should come back near E1c's +0.47 ns.

Please run again:

```bash
synth_ooo.bat OOO_CPU
```
<!-- /answer -->

## 254. 2026-11-16 23:49:25 JST

```text
Ran Vivado
```

<!-- answer -->
**Claude Code's answer**

With I2, `OOO_CPU` with the interrupts meets 20 ns, and step I2 is done. The commit is 48d38b1, pushed to dev (the 1e7a0d6 written in the next-step box was a mistake; 48d38b1 is right). The remote holds no files under `Ref/`.

| | E1c | I2's first run | **I2** |
|---|---|---|---|
| WNS / hold | +0.470 / +0.028 ns | −19.402 ns | **+0.027 / +0.028 ns** (no failing endpoint) |
| LUTs | 78,156 | 81,451 | **80,345 (+2,189, 60 %)** |
| flip-flops | 19,316 | 19,920 | **19,942 (+626)** |
| block RAM | 284.5 | 284.5 | 284.5 |

**What the result shows**
- **The PLIC and the interrupt lines are in none of the 100 worst paths.** With its choice a tree, the PLIC itself went from 1,489 to 1,026 LUTs.
- **Where the added LUTs are**
  - `CPU_MMIO` 1,427 (PLIC 1,026, CLINT 345).
  - In the core, the CSR logic kept now that the interrupt lines are live: +237.
  - I1's LSU change (the device load's retry and byte addresses): +146.
  - The rest comes and goes with the placement.
- **The worst path (+0.027 ns, 20 levels) is in the front end**: from `OOO_FETCH2`'s `hge` to `OOO_FBUF3` and the micro-BTB.
  - It was there at E1c (+1.360 ns), and nothing in it changed: the placement moved.
  - The core's other paths are back from −4 to −7 ns to where they were (+0.7 to +1.3 ns): the last run's loss was indeed the placement pulled by the PLIC's path.
- **The margin is thin.** The FPU will move all the placement, so it is watched at each step; if it goes negative, this front-end path is cut (`hge` a stage earlier).

The numbers in Plan/OOC 29.79, STRATEGY, UARCH and README are updated in English and Japanese.

Next is step 1.8's U0, the design study of the renamed FPU (following Plan/OOC 29.77).
<!-- /answer -->

## 255. 2026-11-17 00:14:25 JST

```text
Start U0
```

<!-- answer -->
**Claude Code's answer**

U0 (the design study of the renamed FPU) is written up in Plan/OOC 29.80 (English and Japanese). Commit 4afbf98 is pushed to dev, and the remote holds no files under `Ref/`. Once you confirm the five points below, I go on to U1.

**What was made (new `Plan/fpu`)**
- **`gen.py`**: generates DSP kernels in assembler, 20 in all in single and double precision; all PASS on Spike.
  - Dot product (1/4/8/12 accumulators), FIR (16 taps, 4/8/12 outputs at once), a 32×32 matrix product (4×4 blocks), a biquad (1/4 channels).
  - Each checks its result bit for bit against a plain scalar loop.
  - In U2 they become lock-step tests.
- **`fpsched.py`**: a scheduling model that steps Spike's log a cycle at a time.
  - The core as built, plus the proposed FP side.
  - Branch prediction perfect, every load a hit: it measures the instruction window and the FPU, not the memory or the front end.
- **`yest.sh`**: Yosys estimates of the FP register file and the FP map.

**Results (the model's FPU operations a cycle)**
- Where the code has enough independent chains, **it comes close to one FMA a cycle**: matrix product 0.992, FIR (12 outputs) 0.975, biquad (4 channels) 0.998.
- An FP queue of **12 is enough** (within 1 % of 16).
- **64 FP physical registers are needed**: 48 loses 11 to 34 %, so 29.77's fallback to 48 cannot be used.
- **A bypass** from the FPU's output to its input **is needed**: without it the latency is 10, and kernels whose chains are just enough lose 5 to 10 %.
- What holds the dot product at 0.72 is not the FP side but **the LQ (16)**: two loads per FMA hold their entries until commit. With LQ 24 the dot product gains +16 to +19 %.

**The design's main points**
- FP instructions in every decode slot (today slot 0 only).
- Four new blocks:
  - **`OOO_FREN`**: FP renaming (32 onto 64 physical, 12 checkpoints)
  - **`OOO_FIQ`**: the FP queue (12 entries; a cycle, one issue to the FPU and one store's data)
  - **the FP register file**: `OOO_PRF` with 64 registers, 3 writes, 4 reads
  - **`OOO_FPUW`**: a wrapper around `FPU_PIPE`, unchanged
- The paths to the integer side:
  - FP results for integer registers written through port 0's free write slot, shared with `OOO_MDUP`; the integer queue needs no new port.
  - Integer-to-FP instructions go into the FPU from the integer queue's port 0.
  - FP store data enters through a second SQ data write port.
  - fflags and mstatus.FS are updated at commit.

**LUTs**
- The FPU in all about +17.2k (29.77 said +18k).
- About 105.3k (79 %) at the end of step 1.8; about 110.6k (83 %) with LiteX, about 2.9k above the 107.7k taken as the ceiling. The gap grew because I2 cost 1.6k more than expected.
- The ceiling comes from experience on the Arty, not from a limit measured on this device; U3 measures it in Vivado.
- If it does not fit: a PMP checker shared (about 0.8k), the FPU's C2 / C3 (about 0.3k and 0.8k), the debug's size.

**Five points to confirm**
1. The FP queue at 12 entries.
2. 64 FP physical registers.
3. A bypass at the FPU (latency 9).
4. A divide killed by a misprediction runs to its end (it holds the FPU up to 130 cycles, but `FPU_PIPE` stays unchanged).
5. The LQ stays at 16 for now (24 kept as an option of the LSU).
<!-- /answer -->

## 256. 2026-11-17 14:56:40 JST

```text
Confirm, start U1
```

<!-- answer -->
**Claude Code's answer**

U1 (the renamed FPU's blocks, built alone) is done and pushed as 986f3cc. `Ref/` on the remote: 0 files.

**The blocks**
- **OOO_FREN**: the FP register map. It sits beside OOO_RENAME2 and moves with it. Up to 3 FP sources a µop (FMA's rs3); f0 is renamed like any other register.
- **OOO_FIQ**: the FP issue queue, 12 entries, 2 issues a cycle. Port A goes to the FPU, port B to an FP store's data.
- **OOO_FPUW**: mmRISC-2's `FPU_PIPE` used unchanged, placed in `RTL/CPU/FPU`. Latency 9 for dependents. FP-to-integer results go through a FIFO of 4 into port 0's free write slot.
- **The FP register file**: `OOO_PRF` gets a `ZERO` parameter, so that only the FP side does not fix register 0 at zero. The integer side is unchanged.

**Verification**
- The unit regression, with the 4 new benches (tb_fren, tb_fiq, tb_fpuw, fprf), all PASS. tb_fpuw checks every FPU operation against IEEE arithmetic.
- The core regression PASS: the `OOO_PRF` change leaves the core unchanged.
- Lint: the 4 new blocks clean. `FPU_PIPE` has 6 warnings of its own, left as mmRISC-2 has it.
- tb_fpuw found one RTL bug: an integer result killed behind the FIFO's head was later written into the integer file. Each entry now keeps a killed flag.

**Mutations**
- 45 new, 1,364 in all.
- The first run detected 1,361. The other 3 were not equivalents but gaps in the bench:
  - an S1 never met a load's write;
  - `a_bm` was given with this cycle's clear already taken off;
  - a wakeup in the cycle its µop is killed was not checked.
- After fixing the bench: 1,364 of 1,364.

Recorded in `Plan/OOC.md` 29.81 (EN/JA), `Doc/STRATEGY` 1.8 and `RTL/CPU/OOO/README`.

Next, U2 joins them to the core: FP in every slot of decode, FP loads and stores, the ROB's flags, fflags and FS at commit; riscv-arch-test's F / D and the DSP kernels in lock-step with Spike.
<!-- /answer -->

## 257. 2026-11-17 17:39:18 JST

```text
Start U2
```

<!-- answer -->
**Claude Code's answer**

I was stopped part-way, so here is where things stand.

**U2a (the FP datapath in the core, FP still decoded in slot 0 only) is pushed (1cd4f6d).** `Ref/` on the remote: 0 files.
- In lock-step with Spike, all of these pass:
  - rv64uf / ud, rv64mi-p-csr
  - riscv-arch-test F, D, Zcd and the FP privileged tests (FS-off traps included)
  - the 20 DSP kernels
  - the new random FP programs
- Core mutations: 36 of 38 detected.
  - 192 (a dynamic rounding mode with frm reserved) was a gap in the tests; the new `b4/dir/fprm.S` catches it (checked).
  - 212 (an FP -> integer result does not hold port 0's writers) changes only cycles, not results (equivalent); the guard stays.

**U2b (FP in every slot) is not committed.** run_core passes all 12 runs on both tops; unit mutations 19 of 19 detected. Four changes:
- OOO_RARE no longer treats FP as a rare class, and OOO_DEC gives the FP fields in all 4 slots.
- Dispatch compares each queue's room with that queue's µops only.
- OOO_FREN's ready is exact. It used to need 8 free in the last cycle, which left 8 of the 32 unused; now it needs 4 free in the next state.
- 11 older unit mutations that U2a's changes had moved were retargeted to the new lines (missed at U2a).

**The DSP kernels (double, cycles from kstart to kend) against the model:**

| Kernel | Slot 0 only (U2a) | Every slot (U2b) | Model |
|---|---|---|---|
| mm 4x4 | 55,798 | 38,118 (1.12 x) | 34,075 |
| fir out12 | 18,403 | 10,696 (1.28 x) | 8,373 |
| bq ch4 | 15,900 | 12,061 (1.18 x) | 10,265 |
| dot acc12 | 3,335 | 2,000 (1.40 x) | 1,432 |
| bq ch1 / dot acc1 | 9,477 / 9,040 | 9,478 / 9,039 | 9,486 / 9,084 |

The latency-bound kernels match the model. The rest of the gap comes from FP µops completing later than in the model:
- in the core a result comes 11 cycles after issue and then commits (the model: 9), and the FP register is taken at R1, 2 stages before dispatch;
- so the FP registers, the FP queue and the LQ stay full longer than in the model.

Estimates with the confirmed values changed (cycles, as in the table):
- **80 FP registers + FP queue 16:** mm 37,402, fir out12 10,194, bq ch4 10,271.
  - The FP file's LUT RAM nearly doubles (past 64 rows); about +1k LUTs or a little more.
- **dot:** capped by the LQ, as U0 expected.

The FP queue of 12 and the 64 FP registers are values you confirmed, so I left them unchanged.

**Still to do:**
- U2b's 5 core mutations (on a snapshot)
- checking CoreMark is unchanged
- Plan/OOC 29.83 (EN/JA) and the U2b commit
<!-- /answer -->

## 258. 2026-11-17 20:10:03 JST

```text
Go to 80 / 16
```

<!-- answer -->
**Claude Code's answer**

U2b is done with 80 FP registers and an FP queue of 16, pushed as b84d068. `Ref/` on the remote: 0 files.

**What changed**
- **FP in every slot:** OOO_RARE no longer treats FP as a rare class, and OOO_DEC gives the FP fields in all 4 slots. Dispatch compares each queue's room with that queue's µops only.
- **OOO_FREN's ready made exact:** ready when 4 are free in the next state. The old rule left a quarter of the usable registers unused.
- **80 FP registers (7-bit FP tags), OOO_FIQ of 16 entries.**
- **The unit benches also run at the core's sizes:** `fren80`, `fiq16`, `fpuw80`, `fprf80` added.

**The DSP kernels (double, cycles)**

| Kernel | 64 / 12 | **80 / 16** | Model |
|---|---|---|---|
| bq ch4 | 12,061 | **10,271** | 10,265 (as the model) |
| mm 4x4 | 38,118 | **37,402** (1.10 x) | 34,075 |
| fir out12 | 10,696 | **10,194** (1.22 x) | 8,373 |
| dot acc12 | 2,000 | **2,000** (1.40 x) | 1,432 |
| bq ch1 / dot acc1 | 9,478 / 9,039 | 9,479 / 9,039 | 9,486 / 9,084 |

- mm and fir stop with the whole window (the ROB and the queues) full.
- dot stops at the LQ (16). LQ 24, the option left at U0, is still a candidate.

**Verification**
- run_core: all 12 runs PASS on both tops; the unit regression: every bench PASS.
- CoreMark's timed window unchanged to the cycle (1,211,530 cycles).
- The new `b4/dir/fprm.S` checks dynamic rounding with frm 0 to 7 and the reserved static modes. It catches mutation 192, which U2a left undetected.
- **Mutations (unit):**
  - 11 old ones that U2a's changes had moved were retargeted (missed at U2a).
  - With the new and replaced ones, 19 in all, all detected.
- **Mutations (core):**
  - U2a's: 36 of 38 detected. 192 is now caught by `fprm.S`; 212 changes only cycles, not results (equivalent).
  - U2b's 5: all detected.
  - The core's whole campaign (230) has not been run through again.

Recorded in `Plan/OOC.md` 29.83 (EN/JA), `Doc/STRATEGY` 1.8 and the READMEs.

Next is U3: please run Vivado at 20 ns (`synth_ooo.bat OOO_CPU`). The FP side's LUTs and the timing of the new FP paths are checked there. U0 estimated about +17.2k LUTs; with 80 registers the FP file adds a little more.
<!-- /answer -->

## 259. 2026-11-17 21:44:31 JST

```text
Vivado is running now, but the ERROR and WARNING messages below came out. The run goes on after them; is it all right?
...

[pasted: the Vivado log around "Start Part Resource Summary"]
ERROR: [Common 17-1257] Failed to create directory 'C'.
...
WARNING: [Synth 8-3936] Found unconnected internal register 's1_pl_reg' and it is trimmed from '32' to '24' bits. [.../OOO_FPUW/OOO_FPUW.sv:181]

...
```

<!-- answer -->
**Claude Code's answer**

Both are harmless; let the run go on to the end.

**ERROR: [Common 17-1257] Failed to create directory 'C'**
- It is not in the log file `output/vivado_OOO_CPU.log` (0 ERROR lines there). Where the console showed it, the log reads "No constraint files found."
- Synthesis finished as usual: `post_synth.dcp` was written at 21:36, and the log's end is already in placement (Phase 3.8).
- It is not the kind of message RTL causes. It looks like Vivado failing to make a directory for its console output; a Windows path or an environment variable's "C:" cut short is possible, but I have not pinned the cause down.
- No earlier run of OOO_CPU had it in its log, so it belongs to this Vivado session. It does not change the results.

**WARNING: [Synth 8-3936] s1_pl_reg trimmed from 32 to 24 bits**
- Expected. Of OOO_FIQ's 32-bit payload, port A (the FPU) uses only bits 0 to 23 (op, fmt, rm, sign, w, the ROB index, the integer destination).
- Bits 24 to 28 are the SQ index and size for an FP store's data (port B); 29 to 31 are unused.
- Vivado only removed bits OOO_FPUW never reads, which saves LUTs and flip-flops.

Tell me when the run ends. As U3 I will look at the WNS, how much the LUTs grew, and whether the new FP paths are among the worst.
<!-- /answer -->

## 260. 2026-11-18 00:54:44 JST

```text
Ran Vivado.
```

<!-- answer -->
**Claude Code's answer**

U3's first run just misses 20 ns (WNS −0.108 ns), and the LUTs are about 7.6k above the estimate. The causes of both are found, and there are changes that fix them at once. But the whole chip is now expected to go well over the LUT ceiling, so the budget is yours to decide.

**The numbers (against I2)**

| Item | I2 | U3 |
|---|---|---|
| WNS | +0.027 ns | **−0.108 ns** (TNS −0.297 ns, 6 failing endpoints) |
| Hold | | +0.028 ns (none failing) |
| LUTs | 80,345 | **105,169** (+24,824) |
| FF | 19,942 | 27,506 (+7,564) |
| DSP | 26 | 42 (+16, FPU_PIPE's multipliers) |
| BRAM | 284.5 | 284.5 (unchanged) |

**Timing**
- 77 of the 100 worst paths (all 6 failing ones) are one new path: a branch's kill, then the head of OOO_FPUW's FIFO (an FP→integer result), `iw_ack`, port 0's write select, into the integer register file's LVT.
- The fix: `iw_valid` stops looking at "killed in this cycle" and decides from the kill held in a flip-flop alone.
  - A result killed in this cycle is written once, which is harmless.
  - Its integer register becomes free only with this kill, so no other µop has it yet.
  - Only µops killed with it are woken.
  - The integer ports already work this way (they write without waiting for the kill).
- The next slowest path is E1c's atomic tval (+0.077 ns), which is met. No other FP path is among the 100 worst.

**LUTs**
- The new blocks total 17,453, about as estimated:
  - OOO_FPUW: 9,636
  - OOO_FREN and the FP busy bits: 3,484
  - The FP file: 2,490
  - OOO_FIQ: 1,843
- What went over is the core's own logic, +7.4k (estimated 1.5k).
  - Synthesis rebuilds the hierarchy, so it is counted inside blocks such as OOO_ROB (+5,040).
  - The main reason is the FP arrays kept per ROB entry (25 bits × 48 = 1,200), built in flip-flops. Any entry is written from 4 slots and read by 4 slots, which takes many LUTs.
  - Four of the arrays are only written at dispatch and read at commit, so they can move into OOO_ROB's banked LUT RAM. I expect 2 to 3k saved; that is an estimate, measured in the next run.
- The outlook at the end of step 1.8 is about 113.0k (84 %), about 118.3k (88 %) with LiteX: **10.6k over** the 107.7k ceiling (U0 estimated 2.9k).
- The ceiling is experience from the Arty, not a value measured on this device (133,800 LUTs).

**Proposal: U3b**
1. Put in the timing fix above, with `tb_fpuw`'s model of the FIFO following it.
2. Move the four FP arrays into OOO_ROB's LUT RAM (`fr_fl` stays in flip-flops, since it is written at completion).
3. After the tests and mutations, you run Vivado again.

What to do about the budget itself can wait for U3b's numbers. Candidates that give LUTs back:
- FP back to 64 registers / 12 entries: about 1.5k saved. Performance: bq ch4 +17 %, mm +1.9 %, fir out12 +4.9 % slower.
- One PMP checker shared: about 0.8k.
- mmRISC-2's C2/C3 for the FPU: about 1.1k.
- A smaller debug.
- Or, before taking it as the limit, measure the real ceiling with LiteX included.

U3 cannot be called passed yet, so the RTL is unchanged. The analysis is in Plan/OOC 29.84 (EN/JA) and STRATEGY 1.8, committed with the reports and pushed (Ref/: 0).
<!-- /answer -->

## 261. 2026-11-18 01:02:42 JST

```text
Start U3b
```

<!-- answer -->
**Claude Code's answer**

U3b's changes are in; every test and mutation passes, and the cycle counts are unchanged. Next, please run Vivado again (`synth_ooo.bat OOO_CPU`). How much the timing and the LUTs improve has not been measured in Vivado yet.

**Change 1: timing (OOO_FPUW)**
- The head of the FP-to-integer FIFO is now dropped only by the kill held in a flip-flop. This cycle's kill no longer reaches port 0's write and the integer file's LVT, so the path that failed in U3 (77 of the 100 worst) should be gone.
- A head may go out once in the very cycle it is killed, which is harmless: its integer register becomes free only through this kill, its ROB entry is squashed, and the only µops it wakes are killed with it.
- `tb_fpuw`'s model of the FIFO follows. This case happens 179 to 241 times a run, and those results are checked too.

**Change 2: LUTs (OOO_ROB and the core)**
- OOO_ROB has an extra field (`disp_x` / `cmt_x`) kept in LUT RAM together with the payload.
- The FP destination per ROB entry (wr, arch, new, old: 20 bits) moved into it. Until now it was about 1,200 flip-flops, written by 4 slots and read by 4.
- Only `fr_fl`, written at completion, stays in flip-flops.
- `tb_rob` drives the new field and checks it at every commit.

**Checks**

| Item | Result |
|---|---|
| Unit regression | all PASS |
| run_core | all 12 runs PASS (both tops) |
| DSP kernels | the same as U2b to the cycle (mm 37,402, fir out12 10,194, bq ch4 10,271, dot acc12 2,000) |
| CoreMark's timed window | unchanged at 1,211,530 cycles |
| `verilator -Wall` | the same warnings as before |
| Unit mutations | ROB's and FPUW's 47 all detected (1 retargeted, 2 new) |
| Core mutations | the 4 on changed lines and new ones all detected |

The whole list of core mutations (232) has not been run again.

The results are in Plan/OOC 29.85 (EN/JA), STRATEGY 1.8 and the READMEs, committed and pushed (1add801, Ref/: 0).

When Vivado has run, please tell me. Whether the WNS is positive again and how many LUTs came back (2 to 3k expected) will be the material for your decision on the budget.
<!-- /answer -->

## 262. 2026-11-18 20:24:02 JST

```text
Ran Vivado.
```

<!-- answer -->
**Claude Code's answer**

U3b meets timing at 20 ns. With U3 passed, step 1.8's U (the renamed FPU) is done.

**Results (against U3's first run)**

| Item | U3 | U3b |
|---|---|---|
| WNS | −0.108 ns | **+0.216 ns** (TNS 0) |
| Worst between flip-flops | −0.108 ns | **+0.285 ns** (19 levels) |
| Hold | +0.028 ns | +0.028 ns |
| LUTs | 105,169 | **101,637 (−3,532)** |
| FF | 27,506 | 26,595 (−911) |

- **The +0.216 ns WNS path:** from the L2 to an AXI output port. It comes from the 6 ns I/O delay given to every port out of context, not from a path inside the core.
- **LUTs:** more came back than the 2–3k expected. OOO_ROB is −3,312 and the core's flip-flops −925: the effect of moving the FP destination per ROB entry (20 bits × 48) into LUT RAM. The other blocks' changes come from synthesis redistributing logic; only the sum means anything.
- **Against I2:** the renamed FPU costs +21.3k LUTs: 17.0k for the new blocks, about +4.3k for the core's own logic.

**Timing**
- The path that failed in U3 is gone. The worst path out of OOO_FPUW is +3.191 ns.
- The worst now runs from dispatch deciding which slots go to OOO_FREN's `free_ok` and the FP busy bits: +0.285 to +0.346 ns.
- If needed, registering `free_ok` would cut it, at the cost of FP registers left unused. While it is met, I leave it.

**LUT outlook**
- About 109.4k (82 %) at the end of step 1.8.
- With LiteX about 114.7k (86 %), **7.0k over** the 107.7k ceiling (10.6k over at U3).
- The ceiling is experience from the Arty, not measured on this device.

**Budget (your decision)**

Four ways to give LUTs back. Each is a parameter or a single block's change, so it can be taken later without undoing other work.

| Means | LUTs back | Cost |
|---|---|---|
| FP registers / queue back to 64 / 12 | about 1.5k | bq ch4 17 % slower |
| One shared PMP checker | about 0.8k | |
| mmRISC-2's C2 / C3 for the FPU | about 1.1k | |
| A smaller debug | | |

My recommendation is to go on to V1 (Sv39's data side) as planned. The budget is decided again with V3's 20 ns run, once V1, V2 and P1 are in. If the ceiling is measured with LiteX first, it can be decided earlier.

The record is in Plan/OOC 29.86 (EN/JA) and STRATEGY 1.8, committed with the reports and pushed (452a14e, Ref/: 0).
<!-- /answer -->

## 263. 2026-11-18 20:34:16 JST

```text
Start V1
```

<!-- answer -->
**Claude Code's answer**

V1 is done: loads and stores are now translated with Sv39. Instruction fetch is still untranslated; that is V2. The tests, mutations and CoreMark all check out, and the LUT increase is my estimate until the Vivado run at V3.

**What I added**
- **OOO_PTW (new):** the page table walker, based on mmRISC-2's MMU_PTW and connected to OOO_LSU4's walk port.
  - It reads the page tables through the D$'s miss handler, so it also sees table entries that are still dirty in the write-back D$.
  - Faults follow Spike's rules. The walker never sets A or D (Svade).
  - Each walk is cancelled at a TLB flush or a full flush.
- **OOO_DTLB3 (new):** the DTLB now checks permissions when it is looked up, against the effective privilege.
  - Each entry keeps the page's U, R, W (only with D), X bits and an access-fault bit.
  - So traps, returns and mstatus writes need no flush. Otherwise Linux would empty the DTLB on every system call and interrupt.
  - A flush takes one cycle.
  - There is no ASID, so SFENCE.VMA and any change of satp flush everything.
- **OOO_LSU4 / OOO_CORE:** every exception reports its cause (load 4/5/13, store 6/7/15) and its tval, per port. MPRV (with MPP) is handled.
- **OOO_DMISS2:** reads a page table entry. It looks in the D$ first and fills the line if it isn't there.

**Bench fixes**
- The bench's final memory compare was applying stores at their virtual address. The lock-step now gives each store's physical address, worked out from Spike's own page tables.
- The D$ model in the core-only bench could keep one physical line in two sets. It now removes the other copy first, as OOO_DMISS2 does.

**Verification**

| Check | Result |
|---|---|
| Unit benches | new tb_ptw against a reference walk that follows Spike's rules; tb_lsu4 now covers privileges, causes and tvals; tb_dmiss2 covers entry reads. All PASS |
| b4/dir/vm.S (new) | all 28 intended exceptions match Spike's cause and tval in lock-step, on both tops |
| rv64si-p-dirty | previously left out for paging; now passes and is in run_core |
| run_core | all 12 runs PASS |
| Unit regression, lock-step self-test | PASS |
| `verilator -Wall` | the same warnings as before |
| CoreMark timed window | 1,211,530 cycles, unchanged to the cycle |
| Unit mutations | 169 of 169 detected (34 new, 7 retargeted) |
| Core mutations | 15 of 16 detected (10 new, 6 retargeted) |

- **Unit mutations:** the first pass missed two, and both were gaps in the benches, now closed. tb_lsu4 didn't require a tval for every exception. tb_ptw only generated "W without R" entries in a form the walker rejects for another reason anyway.
- **Core mutations:** the one undetected (109) was already one of the 8 known undetected. The L2 hides that case from the core, and tb_dmiss2 catches it.

**Estimated cost:** about +0.7k LUTs, inside the +2k that step 1.8's plan allowed for the walker and the ITLB together.

I made one process slip. I edited run_core.sh while bash was still running it, so I stopped that run and reran it clean; the passing run is that clean one.

Everything is recorded in Plan/OOC 29.87 (English and Japanese), STRATEGY, Doc/UARCH and the READMEs. Committed and pushed as 68e9443; Ref/ count on the remote is 0.

Next is V2, translating instruction fetch:
- an ITLB beside the I$ tags;
- physical I$ tags;
- instruction page faults.

After that, the riscv-tests -v- programs and the riscv-arch-test Sv groups can run.
<!-- /answer -->

## 264. 2026-11-18 22:42:48 JST

```text
Start V2
```

<!-- answer -->
**Claude Code's answer**

V2 is done: instruction fetch is now translated with Sv39. Together with V1, the core runs paging in full: all 155 riscv-tests -v- programs pass in lock-step on both tops. 54 of the 56 riscv-arch-test Sv39 tests pass; I left two out (below).

**What changed**
- **ITLB:** an OOO_DTLB3 in OOO_FRONT, looked up at F0 with the fetch address. The fetch address is a register there, so the I$ can keep its tag compare at F0, now against a physical tag. OOO_FETCH2 is unchanged:
  - an ITLB miss simply holds the I$ request while the walker fetches the entry;
  - a page without execute permission is answered with zeros, and its fault travels with the block (stored per FTQ entry) to decode;
  - the faulting instruction raises cause 12 or 1 with tval = its pc. If it straddles into the faulting page, tval is pc+2, as Spike does.
- **OOO_ICACHE:** the tags are now physical (28 bits), and fills read the physical line. A request without fetch permission neither hits nor fills.
- **OOO_CORE:** one walker serves both sides, with the LSU first. The fetch's walks write the ITLB, the LSU's write the DTLBs.

**A bug from V1, found by the -v- programs:** when a load or store was retried after a walk or a miss, the core zero-extended its address. A high S-mode address such as the test kernel's 0xffff…ffe0… then looked non-canonical and page-faulted. It is now sign-extended. The unit bench had always sign-extended it, which is why it didn't show earlier.

**Bench fixes**
- The trace's pc is now sign-extended.
- The lock-step's reference now reads instructions through Spike's page tables.
- An instruction fetch fault is compared without its instruction bits: the core has zeros there, while the reference's own fetch may read the page the walk refused.

**Two arch tests left out:** `Sv_sv39_canonical_Smode/Umode` jump to a non-canonical address. Spike reports that full address as epc and tval, which the core's 39-bit pc can't hold. The spec lets mepc and mtval hold another invalid address instead, but a sign-extended 39-bit pc can only produce a valid one. The reason is recorded in b4/build.sh. Non-canonical data addresses are still compared (vm.S and the VA_all_ones/zeros tests).

**Verification**

| Check | Result |
|---|---|
| riscv-tests -v- | 155 of 155 PASS on both tops; now in run_core |
| riscv-arch-test Sv39 groups | 54 of 56 PASS on both tops |
| b4/dir/vmx.S (new) | its 5 fetch faults match Spike, including the page-crossing one (epc 0x2ffe, tval 0x3000) |
| run_core | 12 of 12 runs PASS |
| run_front, unit regression, lock-step self-test | PASS |
| `verilator -Wall` | the same warnings as before |
| CoreMark timed window | 1,211,530 cycles, unchanged to the cycle |
| Unit mutations | 52 of 52 detected (I$, 5 new) |
| Core mutations | 14 of 14 detected (11 new) |

**Estimated cost:** about +0.4k LUTs, so about +1.1k with V1, inside the 2k step 1.8's plan allowed for the walker and ITLB. The timing risk is the I$'s F0 path, which now reads the ITLB before its own tag compare. V3's Vivado run will measure it. If F0 is too long, the hit can move to F1, at the cost of a 256-bit way select there.

The record is in Plan/OOC 29.88 (English and Japanese), STRATEGY, Doc/UARCH and the READMEs. Committed and pushed as 22bd8d1; Ref/ count on the remote is 0.

Next is P1, PMP checks: mmRISC-2's MMU_PMP on the load/store, fetch and walker addresses. After that comes V3, the Vivado run at 20 ns with V and P together.
<!-- /answer -->

## 265. 2026-11-19 01:00:46 JST

```text
Start P1
```

<!-- answer -->
**Claude Code's answer**

P1 is done: PMP now checks every load, store, instruction fetch and page-table read. The arch-test PMP group passes 81 of the 82 tests this core can run, in lock-step on both tops; I left one out (below).

**How it is built**
- **New checker OOO_PMP:** based on mmRISC-2's MMU_PMP, for 40-bit physical addresses. It can also answer for each 4-byte word of a block on its own.
- **Three checkers:**
  - one per LSU port, at M, using the effective privilege (MPRV included). A denial is an access fault, after any translation fault.
  - one for the fetch, at F0, on the 32-byte fetch block word by word.
  - the walker shares the fetch's checker. In the cycle it checks a page-table entry (as an S-mode read), the fetch is held. Sharing it saves about 0.8k LUTs.
- **The I$** now applies "may not fetch" at F1, so the ITLB and PMP decision stays off its F0 path.

**Things the tests turned up**
- **Fetch checked word by word:** my first version checked the fetch block only at its two ends, and 22 PMP tests failed. They place a one-word region inside a block of code, and Spike checks each 16-bit piece of an instruction.
  - So each FTQ block now carries 8 denial bits, plus the previous block's last word for an instruction that crosses blocks.
  - An instruction's two halves are checked in Spike's order. tval is the pc, or pc+2 when the second half is denied.
  - A block that is only partly denied is still fetched, and its allowed instructions run.
- **Reference fixed:** Spike had 16 PMP regions configured, so it kept entries 8 to 15, which the core reads as 0. It now has 8, matching the core.
- **My own tests fixed:** vm.S and vmx.S didn't program PMP. Spike opens entry 0 at reset, while the core resets every entry to OFF as the spec requires, so their S and U code was denied only in the core. They now program PMP, as riscv-tests and the arch tests do. vm.S also now has the page-table walk denied by PMP, which caught the one core mutation that had slipped through.

**One arch test left out:** `PMP_Sm_cfg_A_tor_zero` accesses physical address 0. Spike faults because it has no memory there (a physical-memory-attribute check), while the core sends anything outside memory to the device bus. Those attributes follow the SoC's memory map, so they belong to step 2. The reason is recorded in b4/build.sh.

**Cycle counts that moved:** a few B2 programs ran a few cycles differently in M mode, where P1 checks nothing it could deny. With all state starting at zero, all 81 B2 programs match V2's bench to the cycle. So the change comes from the predictors' random starting contents, which shift whenever signals are added; it is not a PMP effect.

**Verification**

| Check | Result |
|---|---|
| riscv-arch-test PMP group | 81 of 82 PASS on both tops (45 failed before P1) |
| b4/dir/pmpx.S (new) | its 3 fetch access faults match Spike, including the cross-block cases |
| tb_pmp (new) | 0 mismatches over 640,000 accesses and 5.12 million single words, against a reference written from the spec |
| run_core | 12 of 12 runs PASS |
| run_front, unit regression, lock-step self-test | PASS |
| `verilator -Wall` | the same 33 warnings as before |
| CoreMark timed window | 1,211,530 cycles, unchanged to the cycle |
| Unit mutations | 179 of 179 detected (16 new) |
| Core mutations | 13 of 13 detected (8 new) |

**Estimated cost:** about +2.3k LUTs, in line with the plan's 2.5k for three checkers. Together with V1 and V2 that is about +3.4k in step 1.8's MMU and PMP work, before measurement. The new long paths are the LSU's DTLB → PMP → exception at M, and the fetch's ITLB → PMP → "may fetch" signal at F0.

The record is in Plan/OOC 29.89 (English and Japanese), STRATEGY, Doc/UARCH and the READMEs. Committed and pushed as 292bab0; Ref/ count on the remote is 0.

Next is V3: please run `synth_ooo.bat OOO_CPU` to build OOO_CPU at 20 ns with V1, V2 and P1. That run measures the timing, especially the I$ F0 path and the LSU's M stage, and the LUTs. With those numbers we can look at the LUT budget again, as recommended in 29.86.
<!-- /answer -->

## 266. 2026-11-19 15:22:42 JST

```text
Ran Vivado.
```

<!-- answer -->
**Claude Code's answer**

V3 just misses 20 ns (WNS −0.340 ns). The cause is one existing path, not the logic V and P added. The LUTs came in on plan.

**Results (against U3b)**

| Item | U3b | V3 |
|---|---|---|
| WNS | +0.216 ns | **−0.340 ns** (TNS −3.885 ns, 26 endpoints) |
| Hold | +0.028 ns | +0.028 ns (none failing) |
| LUTs | 101,637 | **106,051** (+4,414) |
| FF | 26,595 | 27,571 |
| DSP / BRAM | 42 / 284.5 | 42 / 284.5 |

**The failing path**
- All 26 are the same path: a load on LSU port 1 writing the FP register file at M. 16 levels, 81 % of the delay route.
- In order: the address at M → the store search's offset compare (`swa[i] == m_wa`, fan-out 50) → the forwarding source's index `f_idx` (fan-out 190) → the store data's mux → `align` → OR with the D$ word → NaN box → the FP file.
- The RTL is unchanged since U3b, where the same path had +1.543 ns. The LSU's surroundings grew by 4.4k and placement moved.
- `lw_d` (+0.187 ns) and the FPU's load bypass (+0.560 ns), from the same start, have almost no margin either: the load's data at M is on the edge wherever it goes.
- V2's worry, the I$'s F0 path, and P1's LSU path (DTLB → PMP) are not among the 100 worst.

**The next slowest paths**
- ROB head → IQ: +0.007 ns
- `lw_t` → integer file: +0.021 ns
- fetch → FBUF: +0.159 ns
- ITLB → shared PMP → the walker's state: +0.287 ns (new)

**LUTs**
- +4.4k for V and P. 29.76 planned 4.5k, so about on plan.
- My estimates in 29.87 to 29.89 (3.4k) were low, mainly by CORE_CSR's +1.9k:
  - the PMP masks' registers, removed before as nothing read them, are kept since P1 (FF +424);
  - Vivado places the checker logic that depends on the entries alone in u_csr (the +0.287 ns path's cells are there).
- At the end of step 1.8: about 109.4k, about 114.7k with LiteX, 7.0k above the 107.7k ceiling, as in 29.86.

**Proposal: V3b**
- Of the store search's three terms, the offset compare and the bytes' overlap depend only on E's address. Compare them at the end of E into a register per entry (16 bits a port).
- To give exactly today's M result, cycle for cycle:
  - a store writing its entry at M in the load's E cycle is compared from its M registers;
  - an SC failing in that cycle clears its bytes in the register too.
- Effect: the 9-bit compare and its fan-out of 50, about 2.5 to 3 ns, leave M; M's path should come to about 17 ns, and `lw_d` and the FPU's bypass gain the same.
- Cost: about 50 LUTs, 32 FF.
- No cycle moves, so CoreMark and the regressions should be identical.
- Remaining concerns: E's path (adder → compare) has an unknown margin in this run; after the fix the worst will be the +0.007 to +0.29 ns paths, so it meets with little margin.
- A `phys_opt_design` after routing could cover 0.34 ns, but leaves K and J no margin and LiteX's flow would need the same; not recommended.

The analysis is in Plan/OOC 29.90 (EN/JA) and STRATEGY, committed with the reports and pushed as 2a84ee0 (Ref/ on the remote: 0). The RTL is unchanged.
<!-- /answer -->

## 267. 2026-11-19 16:02:16 JST

```text
Start V3b
```

<!-- answer -->
**Claude Code's answer**

V3b is in: the entry of the path that missed 20 ns at V3, the store search's offset compare, has moved to the E stage. M's result does not change by a single cycle.

**The change (OOO_LSU4)**
- Each SQ entry used to be compared with the load entirely at M. Two of the three terms, the offset compare and the bytes' overlap, are now made at E into a 16-bit register per port, `m_om`. M keeps only the narrowing to older stores and the priority.
- So that M's result is as before, E also sees two cases as M would:
  - a store writing its entry at M (port 0) in the cycle the load is at E is compared from its M registers;
  - an SC failing in that cycle clears its entry's bit.
- Expected:
  - the 9-bit compare and its fan-out of 50 leave M, about 2.5 to 3 ns off V3's path;
  - cost: 32 FF, about 50 LUTs;
  - E's path grows, but no E path was among V3's worst.

**Verification**

| Item | Result |
|---|---|
| Cycle identity | with every state at zero, all 834 runs identical to HEAD to the cycle |
| run_core | 12 runs PASS |
| CoreMark | PASS; `OOO_CORE`'s timed window 1,211,530, unchanged |
| Unit regression | PASS (61) |
| `verilator -Wall` | the same warnings as HEAD |
| Unit mutations | 101 of 101 detected |
| Core mutations | 2 of 2 detected (261, 262 new) |

**What the verification found**
- **Cycles moving with the random start:** 251 of run_core's runs moved a few cycles (br-15 by 154 at most). With every state at zero they match HEAD exactly, so the cause is P1's: new flip-flops shift the order of the random first values, and the predictors' first contents change.
- **tb_lsu4 only looked at results:** a false match with a store that has no bytes in common only makes the load wait, its value right, so it slipped through. Each cycle, the match at M is now compared with the old search made from M's own state. Matches with a store being written in the load's E happen 2,020 and 1,550 times (floor 500).
- **The failing SC:** tb_lsu4 issues no atomic, so the core checks it. b4/dir/atomic.S has a part 7. With ten loads behind each SC at first, the case never happened:
  - a load that meets the SC's entry before its W waits, is tried again and replayed at its commit; what follows is fetched again, and the late loads' values never commit.
  - With one load an SC, lock-step fails on the mutated core.

Plan/OOC 29.91 (EN/JA), STRATEGY, Doc/UARCH and the READMEs updated; committed and pushed as d3b9087 (Ref/ on the remote: 0).

Next: please run `synth_ooo.bat OOO_CPU` at 20 ns again. The worst should then be the paths that had +0.007 to +0.29 ns at V3, so even if it meets, the margin will be small.
<!-- /answer -->

## 268. 2026-11-19 21:21:04 JST

```text
Ran Vivado.
```

<!-- answer -->
**Claude Code's answer**

V3b worked, but OOO_CPU still misses 20 ns by 0.203 ns. V3's failing LSU → FP file path is gone; now another existing path, ALU port 0's bypass, is the worst.

**Results**

| Item | V3 | with V3b |
|---|---|---|
| WNS | −0.340 ns | **−0.203 ns** (TNS −0.315 ns, 2 endpoints) |
| Hold | +0.028 ns | +0.028 ns (none failing) |
| LUTs | 106,051 | 106,056 (+5) |
| FF | 27,571 | 27,586 |

- The LSU → FP file path now has +0.984 ns.
- The LSU's worst is its own W (DTLB → D$ hit → `w_ok`), +0.277 ns: P1's worry, met.

**The failing path**
- Inside ALU port 0's EX, in order (32 levels, 73 % route):
  - the bypass: each operand's tag against the 4 ALUs' WB tags and the 2 loads', a 7-way select
  - the ALU's adder
  - port 0's write select (MDU, multiplier, FP → integer)
  - the integer register file
- The family that had +0.355 ns at U3b and +0.021 ns at V3. RTL unchanged; it closed in as the design grew.
- Ports 2 and 3 into the same write are at −0.193 and −0.025 ns: also at the edge.

**Proposal: V3c, the bypass's compare at RR**
- Both tags EX compares are registers that always take their inputs: the operand's from RR, the sources' from what enters WB (EX's `wbi_t`) and the loads' tags at M (`ld_nt`).
- So make the same compare a cycle earlier at RR, into a register (6 bits an operand). EX selects with "valid AND match" as now, so the result is the same to the bit, every cycle.
- Effect: the 7-bit compares and a level of the select leave EX, about 2 ns of the 7 ns before the operand. It acts on all 4 ports and both operands, so ports 2 and 3's paths go too.
- Cost: 48 FF; the compares are only moved.
- After it the worst should be the LSU's W at +0.277 ns: met, with a few hundred ps.

The analysis is in Plan/OOC 29.92 (EN/JA) and STRATEGY, committed with the reports and pushed as 76e5e44 (Ref/ on the remote: 0). The RTL is unchanged.
<!-- /answer -->

## 269. 2026-11-19 21:30:03 JST

```text
Start V3c
```

<!-- answer -->
**Claude Code's answer**

V3c is in: the bypass's tag compare has moved from EX to RR. The result is the same to the bit as before.

**The change (OOO_CORE)**
- The tags EX compared were all registers that take their input every cycle:
  - the operand's tag: from RR
  - the ALU results' tags: from `wbi_t`, entering WB
  - the loads' tags: from M's `ld_nt`
- So RR compares its sources with the next cycle's source tags, `byp_nt`, into a register (`ex_m1`, `ex_m2`).
- EX selects with "valid AND match", as now.
- It covers the 4 ALU ports and the bases of the 2 LSU ports. On the LSU side, E's address, where V3b added a compare, comes earlier too.
- `byp_t` and `lw_t`, no longer used, are removed.
- Expected: about 2 ns off the bypass part of EX on 29.92's path. Cost: about +46 FF.

**Verification**

| Item | Result |
|---|---|
| Cycle identity | with every state at zero, all 834 runs identical to HEAD (V3b) to the cycle, none failing |
| run_core | 12 runs PASS |
| CoreMark | PASS; all 15 timed windows as V3b's (`results/coremark.txt` unchanged) |
| `verilator -Wall` | the same warnings as HEAD |
| Core mutations | 10 of 10 detected (3 retargeted, 263 and 264 new, the 5 other bypass ones again) |

- **The random start's drift:** 252 of run_core's runs moved a few cycles, as at V3b: flip-flops added and removed shift the random first values. ls-18 and br-15 are back to their values before V3b.
- **The unit regression:** no unit bench holds OOO_CORE, so it was not run again.

Plan/OOC 29.93 (EN/JA), STRATEGY, Doc/UARCH and the READMEs updated; committed and pushed as 6d0310c (Ref/ on the remote: 0).

Next: please run `synth_ooo.bat OOO_CPU` at 20 ns again. If it works, the worst becomes the LSU's W (+0.277 ns in V3b's run), with a few hundred ps.
<!-- /answer -->

## 270. 2026-11-21 01:19:28 JST

```text
OOO_CPU合成完了した。
```

<!-- answer -->
**Claude Code's answer**

V3c fixed the bypass path (−0.203 → +0.501 ns). But this run's WNS is −0.578 ns, worse than the last. The cause is old paths that moved with placement; the RTL was not changed for them.

**Results**

| Item | with V3b | with V3c |
|---|---|---|
| WNS | −0.203 ns | **−0.578 ns** (TNS −23.0 ns, 72 endpoints) |
| Hold | +0.028 ns | +0.028 ns (none failing) |
| LUTs | 106,056 | 105,207 (−849, spread over the blocks: synthesis) |
| Bypass path | −0.203 ns | +0.501 ns |
| The LSU's W | +0.277 ns | +0.480 ns |

**The failing paths (3 families)**
- **The branch kill (70 endpoints):**
  - The common part: the branch resolution's register → the ROB's choice of the oldest misprediction (the live check, the distance from the head) → the checkpoint's decode → kill → the LSU's W drop.
  - Then two ways:
    - the D$ miss request → OOO_DMISS2's miss queue (57, −0.518 ns)
    - the store completion → the ROB's done / exc / cause (13, −0.578 ns)
  - 85 % route. The path had +0.486 ns in 29.92's run; it moves by about 0.5 ns with placement.
  - The report's start `csr_crob` is the branch resolution's register with the same value, which Vivado merged into one.
- **F0's ITLB → the fetch fault queue's write (2, −0.131 ns):** V2 / P1's worry.

**Proposal: V3d (both the same to the bit)**
- **The kill from a register at EX's end**
  - `br_valid` already drops a branch killed or flushed in EX.
  - So the ROB's live check matters only in the cycle after a trap or replay, where OOO_CTRL already holds the kill off.
  - And which of two live mispredictions is older does not depend on where the head is.
  - So make the choice and the decode at EX's end and register the kill's one-hot itself: about 6 to 7 ns off before kill.
  - The ROB's own tail and restore keep today's choice.
- **The fault queue written at F1**
  - The queue is read only at the I$'s answer, F2 at the earliest.
  - So its write goes through a register and lands at F1's end: off the back of F0's ITLB → PMP.
- **Cost:** about 25 FF.
- **Checks:**
  - with every state at zero, the 834 runs identical to the cycle;
  - a bench check that the new kill equals the old in every cycle without `flush_q`.
- As far as this run tells, the worst afterwards is the bypass at +0.501 ns and the LSU's W at +0.480 ns.

The analysis is in Plan/OOC 29.94 (EN/JA) and STRATEGY, committed with the reports and pushed as d2155a5 (Ref/ on the remote: 0). The RTL is unchanged.
<!-- /answer -->

## 271. 2026-11-21 01:30:44 JST

```text
Start V3d
```

<!-- answer -->
**Claude Code's answer**

V3d is implemented, checked and documented, committed and pushed (dbdf139). Ref/ is not on the remote (0 files).

**The changes (both the same to the bit)**
- **The kill chosen at EX's end:** the oldest misprediction is chosen at EX's end and registered as `k_v` / `k_ckpt` into OOO_CTRL. OOO_ROB used to choose it in the next cycle. This takes `live`, the distance compare and the choice off 29.94's path (−0.578 ns). OOO_ROB keeps its own choice for its tail.
- **The fault queue written at F1:** the write into `fq_f` is a cycle later, off the back of F0's ITLB and PMP. It is read only when the I$ answers, 2 cycles after the request at the earliest, so every read sees the value it saw before.
- 18 flip-flops added.

**Checks**
- **The kill matches:** the new kill against the ROB's choice in every cycle without a flush: 1,917 runs, 100,777 restores, 0 mismatches.
- **Identical at a zero start:** with every state at zero, the 834 core runs and the 5 front runs give HEAD's cycles exactly.
  - tb_front sets the random start itself (`randReset(2)`), so `+verilator+rand+reset+0` does nothing there. I checked with a copy in the scratchpad set to `randReset(0)`.
- **Moves under the random start:** 284 of run_core's runs and run_front's ma_fetch (33 cycles) moved. The added flip-flops shift Verilator's first values; not a design change.
- run_core (12 runs), run_front and CoreMark all PASS. CoreMark's timed windows are unchanged, lint's warnings the same as HEAD.
- **Mutations:** 24 of 24 detected; 265 to 269 are new.
  - The first 3 I wrote were equivalent (the mutation changes nothing) and went undetected.
  - 265 and 266: since step 1.2 D only port 0 resolves branches, so the choice between two ports never happens (`br_valid[1]` never 1, checked on B2 and B3).
  - 269: a write with no request lands on a slot nobody reads before the next request writes it.
  - All 3 were replaced with mutations that change behaviour.

Docs updated: Plan/OOC(_J) 29.95, STRATEGY(_J) 1.8, Doc/UARCH(_J)'s F1 / EX rows, the RTL README(_J).

Next, please run `synth_ooo.bat OOO_CPU` at 20 ns again. If 29.94's run holds, the next worst after the kill are the bypass (+0.501 ns) and the LSU's W (+0.480 ns).
<!-- /answer -->

## 272. 2026-11-21 18:24:04 JST

```text
Ran Vivado for OOO_CPU.
```

<!-- answer -->
**Claude Code's answer**

OOO_CPU meets 20 ns. V3, with V1, V2 and P1, is done.

**Results**
- **Timing:** WNS +0.073 ns, TNS 0, hold +0.028 ns, 0 failing endpoints.
- **timing_blocks.rpt:** written only when a path fails, so not written this time; it shows as deleted in git.
- **Resources:** 105,954 LUTs (+747 on the last run), 27,680 FF, 42 DSP, 284.5 BRAM tiles.
  - Most of the increase is OOO_CTRL (+851), with OOO_ROB −456: the restore's source moved from the ROB to the core's `k_ckpt`, so Vivado merges in other places. The rest is synthesis spreading across modules.

**What V3d did**
- The kill path, −0.578 ns last time, is gone from the worst list; `k_ckpt` to the ROB has +2.128 ns.
- The ITLB path behind the fault queue has +1.043 ns.

**The worst paths now (all met)**
- **Inside EX, +0.073 ns:** the bypass select (`ex_m1`) → the branch's 64-bit compare → the misprediction → `k_ckpt`'s choice, 31 levels. 13 of the 20 worst end at `k_ckpt`'s replicas.
- **F2's predecode → the uBTB's `pc_q`, +0.383 ns:** the old fetch loop.
- **A spare move:** only port 0 resolves branches, so taking port 1's resolution out makes `k_ckpt <= e_br_ckpt[0]`, taking the misprediction off this path entirely, the same to the bit. Not needed now; noted in 29.96 for when a later step brings this path back.

**The LUT outlook:** about 109.3k at step 1.8's end, about 114.6k with LiteX: about 6.9k above the 107.7k ceiling, as estimated at U3b. Your decision when we get there.

The analysis is in Plan/OOC(_J) 29.96 and STRATEGY(_J), committed with the reports and pushed as c3d6902. Ref/ on the remote: 0.

The next step is K1 (the PMU's events).
- Wire the OoO core's events into `CORE_CSR`'s 2 HPM counters: instructions by class at commit, mispredictions, I$ / D$ misses, TLB misses and page-table walks, and so on.
- Also Sscofpmf's overflow interrupt and what OpenSBI's perf needed on mmRISC-2.
- I make the events' list and numbering first, for you to confirm before I implement.
<!-- /answer -->

## 273. 2026-11-21 18:29:35 JST

```text
Start K1
```

<!-- answer -->
**Claude Code's answer**

K1's design (the events' list and numbering) is in Plan/OOC(_J) 29.97, committed and pushed (147baf6, Ref/ on the remote: 0). The RTL is unchanged so far.

**What is there**
- CORE_CSR already has the PMU: 2 counters, Sscofpmf's overflow interrupt (LCOFI), Smcntrpmf and the rest.
- OOO_CORE only ties the event input `hpm_ev` to 0.
- Lock-step already takes the core's value for reads of the counters and of mhpmevent.

**The main change (CORE_CSR)**
- A 4-wide core retires up to 4 µops (8 instructions) a cycle, so one bit per event cannot count them.
- So `hpm_ev` becomes a count per event (4 bits, 0 to 8), the counter adds it, and OF comes from the add's carry.

**The slots at renaming (Top-Down's first level)**
- Each of the 4 slots a cycle goes into exactly one of:
  - **used**: a µop renamed;
  - **recovery**: from a restore or trap until renaming starts again, the slots not used;
  - **back end**: a µop was there but resources were short;
  - **front end**: no µop came.
- They add up to 4 every cycle, checked by the bench every cycle.
- With µops retired, this tells where CoreMark/MHz is lost.

**The events (30)**
- 1 to 10, 15, 16, 18, 19, 27, 28 mean what they mean on mmRISC-2, so its scripts and the device tree's raw events carry over: cycles, instructions, loads, stores, branches, mispredictions, I$ / D$ / ITLB / DTLB misses, exceptions, interrupts, L2, the walker.
- The rest are for the OoO core:
  - the ROB head's waits (memory or not), replays;
  - the 4 slot classes, µops retired;
  - what dispatch waits for (ROB, issue queues, LQ / SQ);
  - what renaming waits for (physical registers, checkpoints);
  - the cycles the ROB is empty.

**The checks planned**
- tb_core checks every cycle (the slots' sum, retired counts against the commits).
- A new `b4/dir/pmu.S` for the level filters, overflow and LCOFI (M and delegated to S), scountovf, counteren, Smcntrpmf.
- Mutations on each event.
- OpenSBI's and perf's quirks are checked at L1, where OpenSBI comes onto the bench.

**The cost expected:** about +0.4k LUTs, +0.2k FF. Every event is registered where it is made, so timing hardly moves.

Tell me if you want any event's number or meaning changed.
<!-- /answer -->

## 274. 2026-11-21 18:41:03 JST

```text
Implement as is
```

<!-- answer -->
**Claude Code's answer**

Lint matches HEAD. The final chain (run_core, CoreMark, 28 core and 12 unit mutations) is running in the background. When it finishes I'll read every mutation line, fill in Plan/OOC 29.98 and the READMEs, and commit.
<!-- /answer -->

## 275. 2026-11-21 22:14:52 JST

```text
Please try again.
```

<!-- answer -->
**Claude Code's answer**

On the rerun, K1 (the PMU's events) is done. It is pushed to dev as ce3c01e, and Ref/ is not on the remote (0 files).

**Results**
- **Unit regression (ctrl / csru / rob) and run_core (12 runs):** all PASS.
- **CoreMark:** PASS; the timed windows are unchanged at 1,211,530 / 1,274,507 / 1,211,996 cycles.
- **Mutations:** all 40 detected (core 270 to 297, unit M1556 to M1567). The three the first run left:
  - **272 / 273 (loads and stores miscounted):** the bench did not check events 3 / 4 every cycle, and pmu.S has 4 loads and 4 stores, so swapping them changed nothing. The bench now checks them every cycle (LR a load, SC a store, the other AMOs both).
  - **M1559:** it cut a top-level input port to 3 bits, but Verilator does not mask its top's inputs, so simulation cannot see it. It now cuts the internal signal `ir_inc` on the same path.
- **CoreMark's Top-Down:** about 62.7 % retiring, 5.1 % bad speculation, 10.3 % front end, 21.9 % back end. Most of the back end is dispatch waiting for an issue queue.

**A mistake of mine, fixed:** an earlier commit, c3d6902, overwrote Plan/OOC.md and Plan/OOC_J.md with the 29.96 entry alone. About 6,400 lines of history were lost, unnoticed for two commits. I restored them from git: the history to 29.95, then 29.96, 29.97 and 29.98. No other file lost anything the same way, and I left a note against it happening again.

K1's LUT cost is not yet measured in Vivado; the estimate is about +0.4k LUTs.

Measure K1's cost in Vivado first, or go straight to L1 (Linux in lock-step to its prompt)?
<!-- /answer -->

## 276. 2026-11-22 02:54:15 JST

```text
Start L1
```

<!-- answer -->
**Claude Code's answer**

L1 is done and gate S1-C is met. Commit 4c2d7bf is pushed to dev, and I checked that origin/dev holds no file under Ref/.

**Results**
- **Linux boot:** it boots on `OOO_CPU` in lock-step with Spike at every instruction. The shell's prompt comes up, `uname -a`, `cat /proc/cpuinfo`, `ls /` and `free` run, then `poweroff`: PASS with exit code 0.
  - 135,186,446 instructions in 138,112,269 cycles (IPC 0.979); the simulation took about 158 minutes.
- **The image:** OpenSBI fw_jump, mmRISC-2's kernel (7.2.0-rc2 with the SBI console added) and the BusyBox initramfs in one ELF (`SIM/LINUX/build.sh`, `SIM/LINUX/bench.dts`).
- **OpenSBI's PMU (pmu_sbi):** all 17 checks PASS in lock-step. It checks K1's two counters, called as perf calls them.

**Found and fixed on the way**
- **A core bug:** the OoO core had no CBO.ZERO, so the kernel's `clear_page` hung.
  - It now takes an SQ entry. A younger load hitting the same line waits; nothing is forwarded from it.
  - The drain writes zeros over the whole 64-byte line.
  - Below M it is an illegal instruction unless menvcfg.CBZE allows it, and in U senvcfg.CBZE as well.
- **Lock-step fixes:**
  - stimecmp's reset value is the core's.
  - Reads of the trigger CSRs take the DUT's value.
  - Spike's cache block is set to 64.
  - CBO.ZERO is compared as one 64-byte store on both sides.
  - CBO.ZERO's fault tval is rs1 on both. The specification says nothing; mmRISC-2 and QEMU use rs1, Spike the block's base.

**Verification**
- The new test `cboz.S` passes on both tops, with its traps (access, page, illegal in S / U).
- run_core and the unit tests PASS. CoreMark's windows are unchanged, and lint is as HEAD.
- Mutations: 16 of 16 detected. 303 and 305 needed the test changed before they were found.
- Recorded in Plan/OOC 29.99; STRATEGY and the READMEs updated.

The LUTs that CBO.ZERO adds are not yet measured. Run Vivado on OOO_CPU first, or go on to J1?
<!-- /answer -->

## 277. 2026-11-22 11:33:24 JST

```text
Vivado first
```

<!-- answer -->
**Claude Code's answer**

I have not run Vivado: this VM has none, so as before it needs to run on your Windows machine.

**The run is ready**
- K1 and L1 changed only existing RTL files, with no new ones, so `synth_ooo.tcl`'s file list works as it is.
- `OOO_CPU`'s ports are unchanged, so the constraints are as well.
- V3d's reports (`FPGA/OOO_OOC/output/OOO_CPU/`) are in git, so they can be compared even when overwritten.

**The command** (in `FPGA/OOO_OOC`):

```bash
synth_ooo.bat OOO_CPU
```

V3d took about 15 minutes to synthesize and about 55 to finish place and route.

**What to look at when it ends**
- **LUTs:** the increase on V3d's 105,954. K1 was estimated at about +0.4k; CBO.ZERO is not estimated, but it is the SQ's `szl` and the drain's word counter, so it should be small.
- **Timing:** V3d met it at +0.073 ns. The worst path runs from EX (ALU port 0) to `k_ckpt`'s choice, with little room. If K1's event registers or LSU4's additions make WNS negative, the margin noted in 29.96 (taking out port 1's branch resolution) is there to use.

Answer 276 and prompt 277 are logged in Doc/PROMPT.md but not committed; they go in with the result.

Will you tell me when `synth_ooo.bat OOO_CPU` has finished?
<!-- /answer -->

## 278. 2026-11-22 13:00:28 JST

```text
Run finished
```

<!-- answer -->
**Claude Code's answer**

`OOO_CPU` with K1 and L1 meets 20 ns on Vivado. The result is recorded in Plan/OOC 29.100 and STRATEGY and pushed as bc2bd70; I checked that origin/dev holds no file under Ref/.

**Results**
- **Timing:** WNS +0.224 ns, TNS 0, hold +0.028 ns, no endpoint failing. V3d was +0.073 ns.
- **Resources:** 105,608 LUTs, 346 fewer than V3d (107,154 after synthesis); 27,852 FF (+172), 42 DSP, 284.5 BRAM tiles.
  - K1 and L1's own LUTs are smaller than the spread of synthesis and cannot be told apart. Blocks they did not touch moved more: `OOO_IQ` (−663), `OOO_FRONT` (−501), `OOO_FPUW` (+474).
  - The blocks they touched changed little: `CORE_CSR` +83 (+52 FF), `OOO_LSU4` −80 (+26 FF).
  - The FF increase (+172) matches K1's estimate of +0.2k plus L1's about 30.

**Paths**
- V3d's worst, the `k_ckpt` path (from ALU port 0 through the branch compare), is no longer among the 100 worst endpoints. That is placement, not the RTL.
- The worst three now:
  - the I$'s answer through F2's predecode to the uBTB's `pc_q`: +0.224 ns (21 levels);
  - `pc_q` through the ITLB to the walker's `r_ptag` reset: +0.262 ns;
  - LSU port 1's DTLB through PMP to `w_cause`: +0.409 ns. An old path; CBO.ZERO's logic is not on it.
- All within the 0.3 ns that one placement swings.

**The LUT outlook**
- At step 1.8's end (J1 about +3k) about 108.6k; with LiteX about 113.9k, about 6.2k above the ceiling of 107.7k. A little less than the about 7k over at U3b.
- The ceiling is an estimate from the Arty, not measured on this device. The budget is yours to decide when it comes.

Next is J1 (debug). Start J1?
<!-- /answer -->

## 279. 2026-11-22 15:39:34 JST

```text
Start J1
```

<!-- answer -->
**Claude Code's answer**

For J1, as with K1, I wrote the design first: Plan/OOC 29.101 (English and Japanese), pushed as 5e6429a. No RTL has changed yet. I checked that origin/dev holds no file under Ref/.

**The design in outline**
- **The DM as it is:** mmRISC-2's DM, DTM, CDC and cJTAG are copied into `RTL/CPU/DBG/` and used unchanged.
  - No program buffer, as in mmRISC-2 (progbufsize 0). The fetch from the DM's ROM planned in 29.76 is dropped. OpenOCD works without a program buffer, as mmRISC-2's SIM_OCD showed.
- **Halt, resume, step, EBREAK:** taken at the ROB head, by the same mechanism as an interrupt.
  - While stepping: no fusion, one commit, no interrupts.
  - A WFI waiting is woken by haltreq. resethaltreq is supported.

**Three points for you to decide** (the recommendation first in each)
1. **Register access:** recommended, through short sequences of instructions the core executes.
   - A GPR through `csrw` / `csrr dscratch0`; an FPR with x1 saved in dscratch1.
   - The instruction words arrive as the I$'s answer, with `OOO_DBG`'s words, for the debug address 0x800.
   - The sequences are neither counted as instructions nor traced.
   - The alternative is direct ports as in mmRISC-2, but they put muxes on the RR / WB paths that limited V3 three times, and about 0.4k more LUTs.
2. **Memory (Access Memory, SBA):** recommended, through `OOO_DMISS2`, as the walker's tables are.
   - Coherent with the write-back D$, dirty lines included, and usable while the hart runs.
   - A resume after a debugger write does FENCE.I's work first, so software breakpoints work.
   - The alternative is a bus master on the bus: simpler, but the D$'s contents are not seen while the hart runs.
3. **Triggers:** as mmRISC-2's, 4 of type 2, exact match.
   - Execute triggers compared at D2, load / store triggers at the LSU's M.

**Tests and cost**
- **Tests:**
  - a debugger model in `tb_core`, in lock-step;
  - `trig.S` and `rv64mi-p-breakpoint` on both tops;
  - OpenOCD co-simulation (`SIM/OCD`, JTAG and cJTAG) and `SIM/DBG`;
  - mutations.
- **Cost:** about +2.6k LUTs: about 108.2k at 1.8's end, about 113.5k with LiteX.
- **Order:** J1a builds the core's side; J1b joins the DM and checks it with OpenOCD. Then J2 (20 ns) completes step 1.8.

Implement this design (the three recommendations) as is, or change a choice?
<!-- /answer -->

## 280. 2026-11-22 16:04:40 JST

```text
教えてほしい。推奨案の「レジスタのアクセス: コアが実行する短い命令の列で行う案」はプログラムバッファを使う方法とは異なるのか？また、OpenOCDは対応できるのか？
```

<!-- answer -->
**Claude Code's answer**

The mechanism is almost the same as a program buffer's, but what the debugger sees is different. OpenOCD handles it the same way it handled mmRISC-2.

## How it differs from a program buffer

**What is the same:** in both, the hart executes instructions in debug mode and returns to halted at the final EBREAK. It is the mechanism by which DMs such as Rocket's carry out abstract commands (fetching from a debug ROM).

**What differs:** who writes the instructions, and whether the debugger sees them.

| | Program buffer | Recommended (a sequence made inside) |
|---|---|---|
| Who writes the instructions | the debugger (OpenOCD) writes any instructions into `progbuf0..N` and has them executed with `postexec` | `OOO_DBG` makes fixed sequences itself (`csrw dscratch0, xN` and the like) |
| What the debugger sees | `progbufsize` > 0; any instruction can be executed | `progbufsize` = 0; only the abstract command Access Register is seen |
| The DM | progbuf's registers, postexec and exceptions during execution added to `DBG_DM` | `DBG_DM` as mmRISC-2's; only how `hart_reg_*` is answered changes, inside the core |

To the DM and OpenOCD it is exactly mmRISC-2. The sequences are only the core's internal way of answering `hart_reg_*`.

## Can OpenOCD handle it

Yes. mmRISC-2 passed OpenOCD's tests without a program buffer, and this takes the same form.

- **Registers:** with progbufsize 0, OpenOCD reads and writes GPRs, FPRs and CSRs through the abstract command Access Register.
- **Memory:** through SBA, or the abstract command Access Memory.
- **The rest:** halt, step, software and hardware breakpoints, watchpoints and reset halt were all checked in mmRISC-2's `SIM_OCD`.

What cannot be done without a program buffer also shows in mmRISC-2's `openocd.log`:

- **No fence:** OpenOCD warns "We won't be able to execute fence instructions": it cannot itself execute FENCE.I after writing memory. In the recommended design the core does FENCE.I's work at the resume after a debugger write, so software breakpoints work.
- **Probing CSRs that do not exist:** OpenOCD tries to probe CSRs such as vlenb and mtopi with the program buffer. A few lines of "Unable to insert program into progbuf" errors appear, then it concludes they are absent and moves on. Harmless, as in mmRISC-2.
- **Executing any instruction:** the debugger cannot have instructions of its own executed, as with `riscv exec_progbuf`.
- **Memory by virtual address:** not through progbuf. OpenOCD translates addresses in software instead (`virt2phys_mode sw`).

## The option of a real program buffer too

In the recommended design the core already fetches `OOO_DBG`'s words from the debug address and executes them. So a real program buffer (2 words and impebreak, say) is cheap to add later.

- `DBG_DM` gets progbuf's registers, postexec, and cmderr set on an exception during execution.
- `OOO_DBG` only puts those words out on the fetch as well.
- Estimated at about +0.2k LUTs.

With it, OpenOCD could execute fences, and those errors would stop. But OpenOCD does not need it to work.

Implement J1 as it is (no program buffer), or add a program buffer too?
<!-- /answer -->

## 281. 2026-11-22 16:06:49 JST

```text
Implement as is
```

<!-- answer -->
**Claude Code's answer**

run_core passes all 14 runs, including the debugger runs with every feature on. The 26 core mutations are still running.
<!-- /answer -->

## 282. 2026-11-22 19:37:00 JST

```text
Check the zero comparison (b4xjnxllo), unit regression (bf71a1qgz) and CoreMark comparison (b35x0m9r1); then run run_core and the J1 mutations, fill Plan/OOC 29.102, commit.
```

## 283. 2026-11-22 20:48:00 JST

```text
Check run_core and the J1 core mutations (task bmdqwe8c4); read every NOT line, fill Plan/OOC 29.102 placeholders, append it, commit and push (Ref/ check), wrap up.
```

## 284. 2026-11-22 22:10:00 JST

```text
Check run_core in task bcpt4igt7 (scratchpad runcore_j1.txt); if it passed, run a debugger seed sweep (seeds 3-6, b3 + rv64mi/si -p-, both tops, -dbg 150 -dbgf 7) with obj binaries beside the mutations; then when mutations finish read every NOT line, fill Plan/OOC 29.102, append, commit, push, Ref/ check, wrap up.
```

## 285. 2026-11-23 00:27:00 JST

```text
Check run_core and the J1 core mutations (task bl97oge0v, scratchpad runcore_j1.txt / mut_j1.txt); read every NOT line; fill Plan/OOC 29.102 placeholders (update the draft for ebrk.S, -dbgf 8, the bench and lock-step fixes, the two OOO_DMISS2 RTL bugs, unit mutations 33/33), append, commit, push, Ref/ check, wrap up.
```

<!-- answer -->
**Claude Code's answer**

J1 (debug) is done. Commit 771cc3a is pushed to dev, and I checked that origin/dev holds no file under Ref/.

**What was built**
- **The Debug Module:** mmRISC-2's DM, DTM, CDC and cJTAG copied unchanged into `RTL/CPU/DBG`, with a wrapper for `OOO_CPU`, `DBG_TOP`. No program buffer.
- **Halt, resume, step, EBREAK:** taken at the ROB head by the same mechanism as an interrupt (`OOO_TRAP`).
- **Registers:** read and written through short sequences the core runs in debug mode (`OOO_DBG`); their words arrive as the I$'s answer to a fetch of 0x800. CSRs through CORE_CSR's debugger port.
- **Memory:** through `OOO_DMISS2`'s new port, coherent with the write-back D$ down to dirty lines. A resume after a debugger's write does a fence.i first.
- **Triggers:** 4. Execute triggers compared at D2, data triggers at the LSU's M, resolved at the ROB head as a breakpoint or a halt.
  - Action-0 triggers have Spike's MIE rule beside MTE (the Debug Spec allows either).

**Verification**
- **OpenOCD:** `SIM/OCD` debugs `OOO_CPU`: all 50 checks PASS, with and without authentication.
- **The bench's debugger:** `tb_core -dbg` checks halts, steps, registers, CSRs, memory, EBREAK, triggers, resethaltreq and an interrupt pending in steps, in lock-step on both tops.
- **New tests:** `b4/dir/trig.S` and `b4/dir/ebrk.S`; `rv64mi-p-breakpoint` now runs.
- **Regressions:** run_core 14 runs PASS. b4 now runs with `-exit0`, and two debugger runs were added.
- **Behaviour unchanged:** with every state at zero, 2,203 runs are identical to HEAD to the cycle. CoreMark's windows are unchanged. The unit regression PASS; lint as HEAD.
- **Mutations:** core 26 of 26, unit 33 of 33 detected.

**Found and fixed on the way**
- **Two RTL bugs (both in OOO_DMISS2):** the debugger's read data and error were chosen by a signal left set after a device access.
- **Lock-step gaps:**
  - Spike runs on to the handler's first instruction within one step of a trigger's breakpoint;
  - that trap leaves no mcause in Spike's log;
  - stepping an instruction on mie needed the reference's interrupt stopped too.
- **Bench issues:** shortcomings of the debugger model, and a mistake of mine in trig.S (a label skipping a part). All found by mutations and by runs over changed random seeds, and fixed.

**Worth knowing**
- **A reset empties the caches.** The D$ and the L2 are written back, so a reset (ndmreset) loses what memory does not have yet. Load programs after `reset halt`.
- **OpenOCD's warnings are harmless.** When OpenOCD probes CSRs that do not exist, a few "progbuf" error lines appear; harmless, as in mmRISC-2.
- **Six core mutations in mutate_core.py (61, 62, 147, 164, 220, 262) already did not apply at HEAD.** Separate from J1; to be fixed together later.

The LUTs and the 20 ns timing are not yet measured. That is J2, and it needs these two runs on the Windows side:

```bash
synth_ooo.bat OOO_CPU
```

```bash
synth_ooo.bat DBG_TOP
```

Start J2 (these two Vivado runs)?
<!-- /answer -->

## 286. 2026-11-23 01:55:00 JST

```text
Check mutation 339 and the final run_core (task bmt562yuy, scratchpad mut_339.txt / runcore_j1.txt); if both pass, append the 29.102 drafts to Plan/OOC(_J).md with cat >>, check numstat, stage all J1 files (RTL/CPU/DBG, RTL/CPU/OOO, RTL/CPU/CORE, SIM/CORE incl. dbgmodel.h, b4/dir/trig.S, ebrk.S, SIM/LOCKSTEP, SIM/OCD, SIM/OOO_UNIT, FPGA/OOO_OOC tcl and OOC_WRAP, docs, .gitignore), commit, push, Ref/ check, wrap up.
```

<!-- answer -->
**Claude Code's answer**

That check was already done: everything was finished in the previous turn and pushed to dev as commit 771cc3a (mutation 339 detected, the last run_core 14 runs PASS, Plan/OOC 29.102 appended with `cat >>`, numstat checked, HEAD equal to origin/dev, no file under Ref/). The working tree's only change is `Doc/PROMPT_J.md`, which the hook wrote for this prompt; it goes into the next commit. Next is J2: `synth_ooo.bat OOO_CPU` and `synth_ooo.bat DBG_TOP` on the Windows side. Start J2?
<!-- /answer -->

## 287. 2026-11-24 00:57:32 JST

```text
Start J2
```

<!-- answer -->
**Claude Code's answer**

J2 is prepared but Vivado has not run yet; this VM has no Vivado, so the runs are on the Windows side.

**Done this time**
- **`synth_ooo.tcl`:** for `DBG_TOP`, JTAG's TCK gets a clock of its own (100 ns), asynchronous to `clk`. Without it TCK would be taken as a data input and the DTM's side would have no clock.
- **push:** commit 0a6fe1c on dev; no file under Ref/.

**To run** (in `FPGA/OOO_OOC`)

```bash
synth_ooo.bat OOO_CPU
```

```bash
synth_ooo.bat DBG_TOP
```

**What to look at afterwards**
- **`OOO_CPU`:** last time (with K1 and L1) WNS +0.224 ns, 105,608 LUTs. J1 added mainly: the execute trigger compares at D2 (16), the data trigger compares at the LSU's M, the trigger resolution at the head, `OOO_DBG` and `OOO_DMISS2`'s debugger port. The path to watch is the LSU's M -> `w_cause` (+0.409 ns last time), which now has the trigger compare on it.
- **`DBG_TOP`:** the size of the DM, DTM, CDC and cJTAG alone; about 1.5k LUTs estimated from mmRISC-2, within J1's estimate (about +2.6k).
- **J2's verdict:** if both meet 20 ns, step 1.8 is done.

Tell me once both Vivado runs have finished?
<!-- /answer -->

## 288. 2026-11-24 02:15:25 JST

```text
Runs finished
```

<!-- answer -->
**Claude Code's answer**

J2's first run: `DBG_TOP` met 20 ns, but `OOO_CPU` is 0.022 ns short, failing on 2 endpoints.

| | LUTs | FF | WNS | hold |
|---|---|---|---|---|
| `OOO_CPU` | 107,104 (+1,496 on the last run) | 28,607 (+755) | **−0.022 ns** (2 endpoints) | +0.028 ns |
| `DBG_TOP` | 836 | 853 | **+9.170 ns** | +0.097 ns |

**LUTs**
- **J1 in all:** +2,332 with `DBG_TOP`; the estimate was +2.6k.
- **`OOO_DBG` (1,714) and `CORE_CSR` (−945):** Vivado put part of the CSR logic on `OOO_DBG`'s side; together +769.
- **The chip:** 107,940, about 113.2k with LiteX: about 5.5k above the ceiling of 107.7k (the ceiling is an estimate from the Arty, not measured on this board).

**The failing path (34 levels)**
- **Path:** ALU port 3's WB → the bypass into port 1 → port 1's 64-bit branch compare → port 1's misprediction → `k_ckpt`'s choice.
- **Cause:** V3d's path brought back by placement. Only port 0 resolves branches, so this part of port 1 never acts; Vivado cannot know that, so it stays.
- **J1's logic:** not on the worst paths.

**Proposed (J2b): port 1's branch resolution out**
- The margin noted in 29.96 for this case.
- **Change:** `g_br` for port 0 alone, `k_ckpt <= e_br_ckpt[0]`. The path itself goes, and a few hundred LUTs with it.
- **Checks:** a run with an assertion that port 1 gets no branch; then the 2,203 runs with every state at zero identical to HEAD.
- **Then:** `synth_ooo.bat OOO_CPU` once more; if it meets 20 ns, J2 and step 1.8 are done.

Recorded in Plan/OOC 29.103 and STRATEGY 1.8, pushed to dev with Vivado's reports. The RTL is unchanged so far; no file under Ref/.

Implement J2b as is ("Implement as is" or "Not now")?
<!-- /answer -->

## 289. 2026-11-24 02:20:39 JST

```text
Implement as is
```

<!-- answer -->
**Claude Code's answer**

J2b is implemented and pushed to dev (commit 9227069, no file under Ref/). The path that failed in 29.103 is gone from the logic, and the behaviour is the same as HEAD to the bit. Whether it meets 20 ns is not known yet: it needs Vivado once more.

**The change (`OOO_CORE`)**
- The branch resolution (targets, misprediction and the rest) made for port 0 alone; port 1's tied to 0.
- Port 1's ALU no longer compares for branches, and the BTB's indirect jump comes from port 0 alone.
- `k_ckpt <= e_br_ckpt[0]`: the choice of two (`k_d` and its compare) is out. The failing path went into this choice.
- The ports to other blocks stay; their values are constants, so Vivado can drop the logic behind them.

**Checks**
- **Port 1 gets no branch:** a build with a check ran 2,736 runs with 0 hits (B2 / B3 on 2 seeds, B4, -p- / -v-, the debugger, CoreMark, both tops). The same check on port 0 fires 1,315 times in `br-1` alone, so the check itself works.
- **Every state at zero:** 2,205 runs identical to HEAD.
- **CoreMark's windows:** 1,211,530 / 1,211,996, unchanged.
- **run_core:** PASS (14 runs).
- **lint:** as HEAD.
- **Mutations:** the 2 aimed at changed lines (58, 265) rewritten; all 4 related ones detected.

Recorded in Plan/OOC 29.104, STRATEGY 1.8 and `RTL/CPU/OOO`'s READMEs.

**The run to do** (in `FPGA/OOO_OOC`)

```bash
synth_ooo.bat OOO_CPU
```

If it meets 20 ns, J2 and step 1.8 are done (`DBG_TOP` met in 29.103).

Tell me "Run finished" once the OOO_CPU Vivado run has finished?
<!-- /answer -->

## 290. 2026-11-24 14:48:11 JST

```text
Run finished
```

<!-- answer -->
**Claude Code's answer**

`OOO_CPU` meets 20 ns. `DBG_TOP` met it already last time, so J2, and with it step 1.8, is done.

| | This run (with J2b) | J2's first run | Before J1 (29.100) |
|---|---|---|---|
| WNS | **+0.035 ns** (no failures) | −0.022 ns | +0.224 ns |
| hold | +0.028 ns | +0.028 ns | +0.028 ns |
| LUTs | **105,963** | 107,104 | 105,608 |
| FF | 28,429 | 28,607 | 27,852 |

**LUTs**
- **Down from last time:** J2b took 1,141 off. Vivado dropped what used port 1's branch resolution in `OOO_CTRL` (−498), `OOO_FRONT` (−409) and `OOO_ROB` (−205).
- **The chip:** 106,799 with `DBG_TOP` (79.8 %). About 112.1k with LiteX, about 4.4k above the ceiling of 107.7k. The ceiling is an estimate from the Arty, not measured on this board; the whole chip is measured at step 2.6.

**Paths**
- **Last time's failing path:** port 1's branch compare to `k_ckpt` is gone; `k_ckpt` is not even among the 100 worst endpoints.
- **The worst now (+0.035 ns):** the TAGE's update into its base table's write. The same RTL gave +0.308 ns last time, so it is placement.
- **Next:** the uBTB's `pc_q` (+0.372 ns) and the issue queue's ready (+0.931 ns). All in parts untouched since V3, within the 0.3 ns one placement swings.

Recorded in Plan/OOC 29.105 and STRATEGY 1.8, pushed to dev with Vivado's reports (commit 719a344). The first push failed on a passing DNS fault and went through on a retry. No file under Ref/.

**Left**
- **Six mutations:** six core mutations (61, 62, 147, 164, 220, 262) have had no target text in the RTL since before J1 and have not been hitting anything. They need retargeting.
- **The next step:** phase 2 (the board), starting with STRATEGY 2.0, "LiteX's own target as it is, Rocket at 100 MHz".

Retarget the six mutations next, or go on to phase 2 ("Yes, retarget them" or "Start phase 2")?
<!-- /answer -->

## 291. 2026-11-24 15:05:59 JST

```text
Yes, retarget them
```

<!-- answer -->
**Claude Code's answer**

The six stale mutations are retargeted to the RTL as it is now, and all six are detected. All 340 in `mutate_core.py` now hit somewhere in the RTL.

**Why they went stale:** step 1.8 L1 (CBO.ZERO) and J1 (triggers) added new terms to the lines they named. Since then the six had been `NOT APPLIED`, testing nothing.

| No. | Fault put in | Target now |
|---|---|---|
| 61 | ECALL not an exception | D2's `d2[j].exc` (with `trg`, `cbx`) |
| 62 | An FP instruction that traps not illegal | the same |
| 147 | An AMO without an SQ entry | D2's `d2[j].st` (with `cbo`) |
| 220 | An FP store without an SQ entry | the same |
| 164 | A younger load forwarding from an AMO or SC whose result is not decided | `OOO_LSU4`'s `f_cv` (with `!szl`) |
| 262 | A store writing its entry in the load's E not seen by the search | `e_om` (with CBO.ZERO's line compare, 2 lines) |

Recorded in Plan/OOC 29.106, pushed to dev as commit e4b4561. The push failed three times on a passing DNS fault and went through on the fourth. No file under Ref/.

Nothing is left of step 1.8. Next is phase 2, starting with STRATEGY 2.0: LiteX's own target as it is, Rocket at 100 MHz, checking the SD card and Ethernet.

Go on to phase 2 ("Start phase 2" or "Not now")?
<!-- /answer -->

## 292. 2026-11-24 15:25:57 JST

```text
Start phase 2
```

<!-- answer -->
**Claude Code's answer**

As the first step of phase 2 (2.0), I generated a SoC from LiteX's own Nexys Video target, as it is, with Rocket as the CPU. It has not been through Vivado yet, so whether it closes at 100 MHz is not known.

**The SoC** (`LitexSystem/scripts/build_stock.sh`)
- **CPU:** Rocket (the `linux` one-core configuration, RV64IMAFDC, Sv39) at 100 MHz.
- **Peripherals:** DDR3-800, the SD card on J3, Ethernet over RGMII.
- **Map:** mmRISC-2's; main RAM from 0x8000_0000, 512 MiB. The BIOS fits in 43.6 KiB.
- **Ethernet addresses:** this target has no DHCP, so they are fixed: the board 192.168.1.50, the TFTP server 192.168.1.100, both changeable at the BIOS prompt.
- **Taken from mmRISC-2:**
  - the SD card's output registers in the I/O blocks (on the Arty, Linux got CRC errors without them);
  - physical optimisation after placement and after routing.
- **Environment:** LiteX is mmRISC-2's workspace (pinned versions). Its virtual environment did not have Rocket's data registered, so the script adds the path itself; mmRISC-2's environment is unchanged.

Recorded in section 1 of `LitexSystem/docs/BRINGUP.md` and STRATEGY 2.0, pushed to dev as commit 7a5a5a6. No file under Ref/.

**The run to do** (on the Windows VM, in `LitexSystem\build_stock\gateware`)

```bash
build_nexys_video.bat
```

**When reading the result:** on the Arty, Rocket ran at 50 MHz (+0.409 ns of slack). This part is the same -1 grade, so 100 MHz may not close. A lower clock would rule out DDR3-800, though. If it does not close, the idea is to use VexRiscv at 100 MHz for the board's checks, and leave Linux on Rocket for step 2.2 (the clock crossing between the CPU and LiteX).

This Vivado run can be done before the board arrives. With the board, the BIOS, the memory test, SD and TFTP come next.

Tell me "Run finished" once the Vivado run has finished?
<!-- /answer -->

## 293. 2026-11-24 16:53:20 JST

```text
Run finished
```

<!-- answer -->
**Claude Code's answer**

Rocket does not close at 100 MHz (WNS −5.208 ns). As the fall-back planned, I generated a SoC with VexRiscv-SMP at 100 MHz. That one has not been through Vivado yet.

**Rocket's run**
- **Timing:** WNS −5.208 ns, 14,607 endpoints failing. Hold (+0.034 ns) and the other clocks (DDR3, Ethernet) are met.
- **The failing paths:** all inside Rocket. The worst is the I$'s output → decode → EX's operand registers, 14.66 ns, 15 levels. Rocket on this part tops out at about 65 MHz, consistent with the Arty (50 MHz).
- **Size and power:** 37,563 LUTs (28 %), 1.04 W, junction 28.4 °C. No cooling worry at this size.
- **Why not a lower clock:** the DDR3 is made from the same clock, so lowering it takes the DDR3 below its slowest rate (DDR3-600).

**The fall-back SoC** (`CPU=vexriscv_smp ./LitexSystem/scripts/build_stock.sh`)
- **CPU:** VexRiscv-SMP (RV32IMA, Sv32, one core), the configuration linux-on-litex-vexriscv runs on this board at 100 MHz.
- **Netlist:** the pre-generated one at hand (hardware breakpoints 0). The default would need sbt downloads to generate one.
- **Map:** VexRiscv's; main RAM from 0x4000_0000, 512 MiB. DDR3-800, SD and Ethernet as before.
- **Linux on Rocket (the 64-bit reference):** after step 2.2's clock crossing (Rocket at 50 MHz, LiteX at 100 MHz), or replaced by mmRISC-2's Linux.

**One script bug fixed:** LiteX's XDC has no newline at its end, so the appended comment ran onto the last constraint's line and Vivado dropped that constraint. No effect on this result.

Recorded in section 2 of `LitexSystem/docs/BRINGUP.md` and STRATEGY 2.0, pushed to dev as commit 2d52d77. The push failed twice on a DNS fault and went through on the third. No file under Ref/.

**The run to do** (on the Windows VM, in `LitexSystem\build_stock_vexriscv_smp\gateware`)

```bash
build_nexys_video.bat
```

Tell me "Run finished" once the VexRiscv-SMP Vivado run has finished?
<!-- /answer -->

## 294. 2026-11-24 21:31:50 JST

```text
Run finished
```

<!-- answer -->
**Claude Code's answer**

None of the VexRiscv-SMP Vivado run's results can be seen from this VM. Since I could not read them, nothing was recorded in BRINGUP and nothing committed; this time the only change is the prompt log.

**Checked**
- **In `LitexSystem\build_stock_vexriscv_smp\gateware`:** only the files generated at 17:02. No `.bit`, `vivado.log`, `vivado.jou` or `.rpt`; no sign Vivado ran in this folder.
- **Elsewhere:** in mmRISC-3 and mmRISC-2's LiteX build directories, the only file written after 17:30 is `Doc/PROMPT_J.md`.
- **Rocket's last run:** `LitexSystem\build_stock\gateware`'s results are still those of 16:52, not overwritten.

**Possible causes**
- It ran in another folder. On the Windows side the last run was in `Z:\Documents\CQ\RISCV\mmRISC\mmRISC-3\LitexSystem\build_stock\gateware`; this time the folder ends in `build_stock_vexriscv_smp\gateware`.
- Vivado stopped right at the start. Even then, a `vivado.log` is normally left in that folder.
- The share's write-back is late.

Could you check on the Windows side whether the bitstream and the log are in this folder?

```text
Z:\Documents\CQ\RISCV\mmRISC\mmRISC-3\LitexSystem\build_stock_vexriscv_smp\gateware
```

If it has not run yet, run this in that folder:

```bash
build_nexys_video.bat
```
<!-- /answer -->

## 295. 2026-11-24 22:29:33 JST

```text
Ran it, check again
```

<!-- answer -->
**Claude Code's answer**

Looked again (at 22:29), and the VexRiscv-SMP Vivado run's results still cannot be seen from this VM. With no results, nothing is recorded or committed; this time the only change is the prompt log.

**Checked**
- **`LitexSystem/build_stock_vexriscv_smp/gateware`:** only the files generated at 17:02.
- **The output files directly:** asked for `vivado.log`, `vivado.jou`, `digilent_nexys_video.bit`, `digilent_nexys_video_timing.rpt` and `digilent_nexys_video.xpr` by name one by one; each came back as not existing, so it does not look like a cached listing.
- **The whole share:** under `Documents/CQ` the only `digilent_nexys_video*.bit` is Rocket's of 16:52 (`build_stock`).
- **Unlike last time:** with Rocket, the results written on Windows into `Z:\...\mmRISC-3\LitexSystem\build_stock\gateware` were visible here at once, so the share itself works.

**Likely cause:** this time Vivado ran on the Windows side somewhere other than the share (`Z:`), for instance after copying the folder to a local drive.

**Request:** tell me the path of the folder with the bitstream on the Windows side. If it is outside the share, copy that folder's `digilent_nexys_video_timing.rpt`, `digilent_nexys_video_utilization_place.rpt`, `digilent_nexys_video_power.rpt` and `vivado.log` into the folder below, and I can read them.

```text
Z:\Documents\CQ\RISCV\mmRISC\mmRISC-3\LitexSystem\build_stock_vexriscv_smp\gateware
```

If it has not run yet, run this in that folder:

```bash
build_nexys_video.bat
```
<!-- /answer -->

## 296. 2026-11-24 22:45:00 JST

```text
下記のディレクトリで実行した。 (ls -al of ~/RISCV/mmRISC-3/LitexSystem/build_stock/gateware: digilent_nexys_video.bit and vivado.log of 22:12, vivado_4736.backup.log of 16:52; pwd /home/taka/RISCV/mmRISC-3/LitexSystem/build_stock/gateware)
```

<!-- answer -->
**Claude Code's answer**

The directory you gave explains it: this run was in `build_stock`, that is **Rocket's** folder, and VexRiscv-SMP has not been through Vivado yet.

**Found**
- **The path:** `~/RISCV/mmRISC-3` is a link to the share, so the place is the same `LitexSystem/build_stock/gateware`.
- **The contents:** this folder is the Rocket SoC: the `.v` is Rocket's of 15:28, and the tcl reads Rocket's Verilog.
- **The result:** the same as the first run of 16:52 to the digit: WNS −5.208 ns, 14,607 failing endpoints, 37,563 LUTs, 1.04 W. The build is reproducible.
- **My oversight:** when I looked at 21:33 it was still running (it finished at 22:12). At 22:29 this folder's bitstream had been rewritten, but I took it for the 16:52 one and missed it. Sorry.

**The run to do:** VexRiscv-SMP is in another folder. On the Windows VM, go to this folder (its name ends in `_vexriscv_smp`):

```text
Z:\Documents\CQ\RISCV\mmRISC\mmRISC-3\LitexSystem\build_stock_vexriscv_smp\gateware
```

and run:

```bash
build_nexys_video.bat
```

Only the prompt log changed this time; nothing committed.
<!-- /answer -->

## 297. 2026-11-24 22:58:12 JST

```text
LitexSystem\build_stock_vexriscv_smp\gatewareで実行完了した。
```

<!-- answer -->
**Claude Code's answer**

VexRiscv-SMP meets every constraint at 100 MHz, so step 2.0's Vivado part is done.

| | VexRiscv-SMP (this run) | Rocket (section 2) |
|---|---|---|
| WNS | **+0.631 ns** (no failures) | −5.208 ns |
| hold | +0.026 ns | +0.034 ns |
| LUTs | 9,262 (6.9 %) | 37,563 (28.1 %) |
| FF | 8,433 | 19,417 |
| Power | 0.76 W | 1.04 W |

- **The worst path:** LiteDRAM's, not the CPU's (a bank machine's tRAS counter, 10 levels, +0.631 ns). LiteX itself has only about 0.6 ns to spare at 100 MHz. Worth remembering for steps 2.2 and 2.6, where LiteX stays at 100 MHz around a CPU at 50 MHz.
- **The XDC fix:** last time's newline fix works; the dropped constraint is now read. The only critical warnings left are LiteX's stock ones (the Ethernet clocks' net names).
- **Reproducibility:** the mistaken second Rocket run gave the same result as the first to the digit.

Recorded in section 3 of `LitexSystem/docs/BRINGUP.md` and STRATEGY 2.0, pushed to dev as commit ebe0b78. No file under Ref/.

**What is left of step 2.0 (needs the board)**
- The BIOS prompt on the UART (115,200 baud).
- LiteDRAM's calibration and a memory test of 512 MiB.
- Reading the SD card.
- TFTP from 192.168.1.100 over the gigabit port.
- Last, Linux as the reference (linux-on-litex-vexriscv's images for this board).

If the board is not there yet, step 2.1 can come first: mmRISC-2's LitexSystem moved to this board, with mmRISC-2 at 50 MHz. 2.1 can also go as far as Vivado without the board.
<!-- /answer -->

## 298. 2026-11-24 23:06:54 JST

```text
Board is here
```

<!-- answer -->
**Claude Code's answer**

The things for the board checks of step 2.0 are ready. Nothing has been checked on the board yet.

**Found and fixed before starting**
- **IP addresses:** this LAN is 192.168.0.x and the TFTP server (this Ubuntu VM) is 192.168.0.42. The build's 192.168.1.x cannot reach it.
- **An error in my last explanation:** I wrote that the IP could be changed at the BIOS prompt; that was wrong. Its `eth_local_ip` / `eth_remote_ip` commands are not available with this target.
- **The fix:** the VexRiscv-SMP SoC regenerated with the board at 192.168.0.50 and the server at 192.168.0.42. Nothing answers at 192.168.0.50 now. Only the BIOS's constants change, so the timing result still holds.
- **The current bitstream:** its IPs are the old ones, so it cannot do TFTP, but every other check works with it.

**New**
- **`program_nexys_video.bat`:** programs the FPGA through J12 from Vivado's hardware manager. Lost at power-off.
- **`build_demo.sh`:** LiteX's bare-metal demo built for main RAM (`build_stock_vexriscv_smp\demo\demo.bin`), with `boot.json` for SD and `vex.json` for TFTP.
- **Caution:** the server's `/srv/tftp/boot.json` is for mmRISC-2's Linux. It would load to addresses that are not RAM on this SoC, so always give `vex.json` for TFTP.

**The checks**
- **Set-up:** J12 to the Windows VM (programming). J13 to a terminal (115,200 8N1, no flow control). JP4 on JTAG, and no SD card at first.
- **In order:**
  1. **Program:** `program_nexys_video.bat` in `build_stock_vexriscv_smp\gateware`. The banner `CPU: VexRiscv SMP-LINUX @ 100MHz` means success.
  2. **DDR3:** check that the calibration at boot gives `Memtest OK`. Press Q or ESC during the boot to stop at `litex>`, and run the two below; the test of all 512 MiB takes a few minutes.
     ```text
     mem_test 0x40000000 0x20000000
     mem_speed 0x40000000 0x1000000
     ```
  3. **UART load:** in the demo folder run the following and `reboot`. The demo's prompt means the UART load works (`help`, `led`, `donut`).
     ```bash
     litex_term --kernel demo.bin --kernel-adr 0x40000000 /dev/ttyUSB0
     ```
     `litex_term` is in mmRISC-2's venv. If J13 is on the Windows side, check 1, 2 and 4 with Tera Term or similar.
  4. **SD card:** write `demo.bin` and `boot.json` into the root of a spare FAT card (not mmRISC-2's `LITEXBOOT`) from the Mac. Put it in J3 under the board and run `sdcard_init`, `sdcardboot`.
  5. **TFTP:** run Vivado once more on the regenerated SoC and program that bitstream. On this VM `sudo cp demo.bin vex.json /srv/tftp/`, then at `litex>` run `netboot vex.json`.

Recorded in section 4 of `LitexSystem/docs/BRINGUP.md` and STRATEGY 2.0, pushed to dev as commit fd7eac0. No file under Ref/. If something goes wrong, paste the terminal's output as it is.
<!-- /answer -->

## 299. 2026-11-25 20:31:57 JST

```text
program_nexys_video.batを実行したがエラーになる。 (Vivado's log: open_hw_target: "ERROR: [Labtoolstcl 44-469] There is no current hw_target.") 一方で、GUIを使うと書き込めた。ターミナルの表示は下記、ここで停止した。 (the LiteX BIOS banner, CPU VexRiscv SMP-LINUX @ 100MHz, SDRAM 512 MiB 16-bit @ 800MT/s, read leveling m0 / m1 b02 delays 09+-07, Memtest OK, write 156.6 MiB/s, read 77.8 MiB/s, serial boot timeout, "Booting from SDCard in SD-Mode...", "Booting from boot.json...")
```

<!-- answer -->
**Claude Code's answer**

The BIOS runs on the board and DDR3-800 calibrates: the first big check is done. Where it stopped is down to the SD card's contents, not a board fault, I think.

**The programming error**
- **Cause:** the hw_server just launched did not yet recognise the JTAG cable. The GUI could program because it looks for the cable again.
- **Fix:** `program_nexys_video.tcl` now looks for the cable again for up to 20 s before opening it. Copied into both `gateware` folders, so try `program_nexys_video.bat` as it is next time.

**Confirmed on the board**
- **BIOS:** `CPU: VexRiscv SMP-LINUX @ 100MHz`. The board, the 100 MHz clock and the UART on J13 are fine.
- **DDR3:**
  - calibrated at `512.0MiB 16-bit @ 800MT/s`;
  - read leveling found a good window of 15 of 32 taps on both byte lanes;
  - the BIOS's 2 MiB memory test `Memtest OK`;
  - 156.6 MiB/s write, 77.8 MiB/s read. The low figures are the CPU's 32-bit bus, not the DDR3's limit.
- **Part of SD:** the card's FAT and `boot.json` were read, so the slot and the card's initialisation work.
- **The `sL5DdSMmkekro` on the way:** the BIOS's signal to `litex_term`; in another terminal it normally looks garbled like this.

**Why it stopped:** at `Booting from boot.json...`, because a card was in J3. If it was mmRISC-2's `LITEXBOOT`, its `boot.json` loads Linux at 0x8000_0000 and above. On this SoC that is not RAM (main RAM starts at 0x4000_0000), so the BIOS does not come back.

**The next checks**
1. Take the card out and program again; if not, press Q or ESC at `Press Q or ESC`.
2. At `litex>`, the memory test of all 512 MiB and the speed (a few minutes).
   ```text
   mem_test 0x40000000 0x20000000
   mem_speed 0x40000000 0x1000000
   ```
3. Then from last time's step 3 (loading the demo over the UART, the demo's SD card, TFTP). Put only `demo.bin` and `boot.json` from `build_stock_vexriscv_smp\demo` on the demo's SD card.

Recorded in section 5 of `LitexSystem/docs/BRINGUP.md` and STRATEGY 2.0, pushed to dev as commit 28ff572. No file under Ref/.

Could you paste the results of the next checks ("Will report")?
<!-- /answer -->

## 300. 2026-11-25 21:22:17 JST

```text
FPGAにGUIでは書き込めるが、スクリプトではエラーになる。 (program_nexys_video.bat's log: the retry loop ran, "ERROR: no JTAG cable found (J12 on this VM? the Vivado GUI's hardware manager closed?)")
```

<!-- answer -->
**Claude Code's answer**

Even with the script fixed, the batch Vivado did not find the JTAG cable in 20 s of waiting. Since the GUI can program, I did not chase the Windows side further and prepared a way to program from the Linux VM instead. It is not tried yet (J12 is not connected to Ubuntu yet).

**Found**
- **UART:** J13's FT232R is already connected to this Ubuntu, with `/dev/ttyUSB0` open in minicom.
- **The programming tool:** this VM has `openFPGALoader`. It supports the Nexys Video (`nexysVideo`), and the Digilent udev rules are there.
- **What is missing:** J12 (USB-JTAG, FT2232H, 0403:6010) is still connected to the Windows side.

**The new script:** `LitexSystem/scripts/program_nexys_video.sh` writes a bitstream into the FPGA with `openFPGALoader -b nexysVideo`; lost at power-off. The default is the VexRiscv-SMP bitstream. With J12 not connected, it says so and stops.

**How to use**
1. In Parallels' menu (Devices → USB), connect J12's Digilent device to Ubuntu.
2. Run:
   ```bash
   ./LitexSystem/scripts/program_nexys_video.sh
   ```

Programming and the console are then both on the Linux side, and I can program from here too. If you close minicom, I can also read the UART's output and go on with the checks.

Recorded in section 6 of `LitexSystem/docs/BRINGUP.md`, pushed to dev as commit fdaa410. No file under Ref/.

Program from Linux with J12 connected to Ubuntu, or keep programming with the GUI ("Connected J12 to Ubuntu" or "Keep using the GUI")?
<!-- /answer -->

## 301. 2026-11-25 21:27:58 JST

```text
Connected J12 to Ubuntu
```

<!-- answer -->
**Claude Code's answer**

Programming and the memory test are running (the test of all 512 MiB takes a few minutes). Waiting for the result.
<!-- /answer -->

## 302. 2026-11-25 21:46:10 JST

```text
メモリテストのコマンドは送ることができたのかな？まだメモリテスト中なのかな？
```

<!-- answer -->
**Claude Code's answer**

Yes, the command arrived, and the memory test is already over: `Memtest OK` on all 512 MiB.

**Results** (no card in J3, driven from Linux here)
- **Programming:** `openFPGALoader` from the Linux VM programmed the FPGA. J13's UART is `/dev/ttyUSB0`, J12's JTAG `/dev/ttyUSB1`.
- **Calibration:** much as last time; the 2 MiB test `Memtest OK`.
- **`mem_test 0x40000000 0x20000000`:** all 512 MiB written then read, `Memtest OK`.
- **`mem_speed` (16 MiB):** 159.6 MiB/s write, 78.0 MiB/s read.

**The DDR3 on this board works well at DDR3-800.**

**Why it looked as if still testing:** a bug in my script. The BIOS sends the `litex>` prompt with colour control codes; the script waited for a plain `litex>`, so it could not find it after the test ended, and waited its full limit (15 minutes) after each command. The script is stopped and now matches with the codes removed. The board is waiting at `litex>`.

Recorded in section 7 of `LitexSystem/docs/BRINGUP.md` and STRATEGY 2.0, pushed to dev as commit d914540. No file under Ref/.

Next is loading the demo over the UART (`litex_term --kernel demo.bin`). The UART is usable from here, so I can go on and run it.

Shall I go on, or will you run it yourself ("Yes, go on" or "I'll do it myself")?
<!-- /answer -->

## 303. 2026-11-25 21:52:37 JST

```text
I'll do it myself
```

<!-- answer -->
**Claude Code's answer**

Understood. Here are the commands to run. Nothing holds the UART (`/dev/ttyUSB0`) any more; the board is waiting at `litex>`.

**1. The demo over the UART** (in the Linux VM)
- `cd LitexSystem/build_stock_vexriscv_smp/demo`, then `litex_term --kernel demo.bin --kernel-adr 0x40000000 /dev/ttyUSB0` (mmRISC-2's venv).
- In `litex_term`, type `serialboot` at `litex>` (`reboot` also works). `demo.bin` is sent; the demo's prompt means success.
- The demo has `help`, `led`, `donut` and others. Ctrl-C ends `litex_term`.

**2. The SD card**
- Copy only `demo.bin` and `boot.json` from that folder to the root of a spare FAT card, from the Mac.
- Put it in J3 under the board, and type `sdcard_init`, `sdcardboot` at `litex>`.
- Do not use mmRISC-2's `LITEXBOOT` card; it is what stopped the boot last time.

**3. TFTP** (later: the current bitstream's IPs are 192.168.1.x)
- In the Windows VM, run `build_nexys_video.bat` in `LitexSystem\build_stock_vexriscv_smp\gateware` (about 8 minutes): the version regenerated for the LAN, 192.168.0.50 / 192.168.0.42.
- In Linux, `./LitexSystem/scripts/program_nexys_video.sh`, then `sudo cp` the demo's `demo.bin` and `vex.json` to `/srv/tftp/`.
- Type `netboot vex.json` at `litex>`. The server's `boot.json` is mmRISC-2's; do not use it.

If anything goes wrong, paste the terminal output as it is.

Will you tell me how the demo, SD and TFTP checks went ("Will report")?
<!-- /answer -->

## 304. 2026-11-25 22:54:36 JST

```text
●デモはOK。
●SD Cardは下記でOKか？
        

<pasted_content id="6b8c">
__   _ __      _  __
       / /  (_) /____ | |/_/
      / /__/ / __/ -_)>  <
     /____/_/\__/\__/_/|_|
   Build your hardware, easily!

 (c) Copyright 2012-2026 Enjoy-Digital
 (c) Copyright 2007-2015 M-Labs

 BIOS built on Nov 24 2026 23:09:14
 BIOS CRC passed (db4eabaa)

 LiteX git sha1: 6d8a38cad

--================ SoC =================--
CPU:		VexRiscv SMP-LINUX @ 100MHz
BUS:		wishbone 32-bit data/32-bit addr
CSR:		32-bit data big ordering
ROM:		128.0KiB
SRAM:		8.0KiB
SDRAM:		512.0MiB 16-bit @ 800MT/s (CL-6 CWL-5)
MAIN RAM:	512.0MiB

--=========== Initialization ===========--
Ethernet init...
Local IP: 192.168.0.50
Initializing SDRAM @0x40000000...
Switching SDRAM to software control.
Read leveling:
  m0, b00: |00000000000000000000000000000000| delays: -
  m0, b01: |10000000000000000000000000000000| delays: -
  m0, b02: |00111111111111111000000000000000| delays: 09+-07
  m0, b03: |00000000000000000001111111111111| delays: 25+-06
  m0, b04: |00000000000000000000000000000000| delays: -
  m0, b05: |00000000000000000000000000000000| delays: -
  m0, b06: |00000000000000000000000000000000| delays: -
  m0, b07: |00000000000000000000000000000000| delays: -
  best: m0, b02 delays: 09+-07
  m1, b00: |00000000000000000000000000000000| delays: -
  m1, b01: |10000000000000000000000000000000| delays: -
  m1, b02: |00111111111111110000000000000000| delays: 08+-06
  m1, b03: |00000000000000000001111111111111| delays: 25+-06
  m1, b04: |00000000000000000000000000000000| delays: -
  m1, b05: |00000000000000000000000000000000| delays: -
  m1, b06: |00000000000000000000000000000000| delays: -
  m1, b07: |00000000000000000000000000000000| delays: -
  best: m1, b02 delays: 08+-06
Switching SDRAM to hardware control.
Memtest at 0x40000000 (2.0MiB)...
  Write: 0x40000000-0x40200000 2.0MiB     
   Read: 0x40000000-0x40200000 2.0MiB     
Memtest OK
Memspeed at 0x40000000 (Sequential, 2.0MiB)...
  Write speed: 156.6MiB/s
   Read speed: 77.8MiB/s
--================ Boot ================--
Booting from serial...
Press Q or ESC to abort boot completely.
sL5DdSMmkekro
[LITEX-TERM] Received firmware download request from the device.
[LITEX-TERM] Uploading demo.bin to 0x40000000 (7072 bytes)...
[LITEX-TERM] Upload calibration... (inter-frame:  0.00us, length: 251, window: 8)
[LITEX-TERM] Upload complete (10.6KB/s).
[LITEX-TERM] Booting the device.
[LITEX-TERM] Done.
Executing booted program at 0x40000000

--============== Liftoff! ==============--

LiteX minimal demo app built Nov 24 2026 23:09:16

Available commands:
help               - Show this command
reboot             - Reboot CPU
led                - Led demo
donut              - Spinning Donut demo
helloc             - Hello C
litex-demo-app> sdcard_init
litex-demo-app> sdcardboot
litex-demo-app>
</pasted_content id="6b8c">

 

●netbootは下記でOKか？
        

<pasted_content id="6b8c">
__   _ __      _  __
       / /  (_) /____ | |/_/
      / /__/ / __/ -_)>  <
     /____/_/\__/\__/_/|_|
   Build your hardware, easily!

 (c) Copyright 2012-2026 Enjoy-Digital
 (c) Copyright 2007-2015 M-Labs

 BIOS built on Nov 24 2026 23:09:14
 BIOS CRC passed (db4eabaa)

 LiteX git sha1: 6d8a38cad

--================ SoC =================--
CPU:            VexRiscv SMP-LINUX @ 100MHz
BUS:            wishbone 32-bit data/32-bit addr
CSR:            32-bit data big ordering
ROM:            128.0KiB
SRAM:           8.0KiB
SDRAM:          512.0MiB 16-bit @ 800MT/s (CL-6 CWL-5)
MAIN RAM:       512.0MiB

--=========== Initialization ===========--
Ethernet init...
Local IP: 192.168.0.50
Initializing SDRAM @0x40000000...
Switching SDRAM to software control.
Read leveling:
  m0, b00: |00000000000000000000000000000000| delays: -
  m0, b01: |10000000000000000000000000000000| delays: -
  m0, b02: |00111111111111111000000000000000| delays: 09+-07
  m0, b03: |00000000000000000001111111111111| delays: 25+-06
  m0, b04: |00000000000000000000000000000000| delays: -
  m0, b05: |00000000000000000000000000000000| delays: -
  m0, b06: |00000000000000000000000000000000| delays: -
  m0, b07: |00000000000000000000000000000000| delays: -
  best: m0, b02 delays: 09+-07
  m1, b00: |00000000000000000000000000000000| delays: -
  m1, b01: |10000000000000000000000000000000| delays: -
  m1, b02: |00111111111111110000000000000000| delays: 08+-06
  m1, b03: |00000000000000000001111111111111| delays: 25+-06
  m1, b04: |00000000000000000000000000000000| delays: -
  m1, b05: |00000000000000000000000000000000| delays: -
  m1, b06: |00000000000000000000000000000000| delays: -
  m1, b07: |00000000000000000000000000000000| delays: -
  best: m1, b02 delays: 08+-06
Switching SDRAM to hardware control.
Memtest at 0x40000000 (2.0MiB)...
  Write: 0x40000000-0x40200000 2.0MiB     
   Read: 0x40000000-0x40200000 2.0MiB     
Memtest OK
Memspeed at 0x40000000 (Sequential, 2.0MiB)...
  Write speed: 156.6MiB/s
   Read speed: 77.8MiB/s
--================ Boot ================--
Booting from serial...
Press Q or ESC to abort boot completely.
sL5DdSMmkekro
             Cancelled

--============== Console ===============--

litex> netboot vex.json
Booting from network...
Local IP: 192.168.0.50
Remote IP: 192.168.0.42
Booting from vex.json (JSON)...
Copying demo.bin to 0x40000000... (7072 bytes)
Executing booted program at 0x40000000

--============== Liftoff! ==============--

LiteX minimal demo app built Nov 24 2026 23:09:16

Available commands:
help               - Show this command
reboot             - Reboot CPU
led                - Led demo
donut              - Spinning Donut demo
helloc             - Hello C
litex-demo-app>
</pasted_content id="6b8c">
```

<!-- answer -->
**Claude Code's answer**

The demo and netboot are fine. The SD card is not tested yet.

**netboot: OK**
- The banner shows `Local IP: 192.168.0.50`: the bitstream with the new IPs is loaded.
- With `netboot vex.json`, `demo.bin`'s 7,072 bytes came from this VM (192.168.0.42), then `Liftoff!` and the demo's prompt.
- So Ethernet and the TFTP path work.

**SD card: not tested yet**
- In the log, `sdcard_init` and `sdcardboot` were typed at the demo's prompt (`litex-demo-app>`).
- The demo does not know these two commands, so it answered nothing and printed its next prompt.
- Both are the BIOS's commands, typed at `litex>`.

**How to redo the SD card** (only `demo.bin` and `boot.json` on the card)
1. Put the card in J3.
2. Open `/dev/ttyUSB0` with `litex_term` without `--kernel`, or with minicom.
3. Reset the board (in the demo, type `reboot`).
4. Either wait at "Press Q or ESC" without pressing anything (the serial boot times out and the BIOS goes on to the SD card by itself), or press Q and type `sdcardboot` at `litex>`.
5. The demo's prompt after `Liftoff!` means success.

Recorded in section 8 of `LitexSystem/docs/BRINGUP.md` and row 2.0 of STRATEGY, pushed to dev (commit 6e3ae28). No file under Ref/.

Will you tell me how the SD card at `litex>` goes ("Will report")?
<!-- /answer -->

## 305. 2026-11-25 23:02:18 JST

```text
SDカード、下記で止まってしまう。
        

<pasted_content id="6b8c">
__   _ __      _  __
       / /  (_) /____ | |/_/
      / /__/ / __/ -_)>  <
     /____/_/\__/\__/_/|_|
   Build your hardware, easily!

 (c) Copyright 2012-2026 Enjoy-Digital
 (c) Copyright 2007-2015 M-Labs

 BIOS built on Nov 24 2026 23:09:14
 BIOS CRC passed (db4eabaa)

 LiteX git sha1: 6d8a38cad

--================ SoC =================--
CPU:            VexRiscv SMP-LINUX @ 100MHz
BUS:            wishbone 32-bit data/32-bit addr
CSR:            32-bit data big ordering
ROM:            128.0KiB
SRAM:           8.0KiB
SDRAM:          512.0MiB 16-bit @ 800MT/s (CL-6 CWL-5)
MAIN RAM:       512.0MiB

--=========== Initialization ===========--
Ethernet init...
Local IP: 192.168.0.50
Initializing SDRAM @0x40000000...
Switching SDRAM to software control.
Read leveling:
  m0, b00: |00000000000000000000000000000000| delays: -
  m0, b01: |10000000000000000000000000000000| delays: -
  m0, b02: |00111111111111111000000000000000| delays: 09+-07
  m0, b03: |00000000000000000001111111111111| delays: 25+-06
  m0, b04: |00000000000000000000000000000000| delays: -
  m0, b05: |00000000000000000000000000000000| delays: -
  m0, b06: |00000000000000000000000000000000| delays: -
  m0, b07: |00000000000000000000000000000000| delays: -
  best: m0, b02 delays: 09+-07
  m1, b00: |00000000000000000000000000000000| delays: -
  m1, b01: |10000000000000000000000000000000| delays: -
  m1, b02: |00111111111111111000000000000000| delays: 08+-06
  m1, b03: |00000000000000000001111111111111| delays: 25+-06
  m1, b04: |00000000000000000000000000000000| delays: -
  m1, b05: |00000000000000000000000000000000| delays: -
  m1, b06: |00000000000000000000000000000000| delays: -
  m1, b07: |00000000000000000000000000000000| delays: -
  best: m1, b02 delays: 08+-06
Switching SDRAM to hardware control.
Memtest at 0x40000000 (2.0MiB)...
  Write: 0x40000000-0x40200000 2.0MiB     
   Read: 0x40000000-0x40200000 2.0MiB     
Memtest OK
Memspeed at 0x40000000 (Sequential, 2.0MiB)...
  Write speed: 156.6MiB/s
   Read speed: 77.8MiB/s
--================ Boot ================--
Booting from serial...
Press Q or ESC to abort boot completely.
sL5DdSMmkekro
             Cancelled

--============== Console ===============--

litex> sdcardboot
Booting from SDCard in SD-Mode...
Booting from boot.json...
</pasted_content id="6b8c">

●SDカードの中身はMacで見ると以下。

<pasted_content id="6b8c">
Last login: Tue Nov 17 14:44:50 on console
taka@Mac ~ % cd /Volumes 
taka@Mac /Volumes % ls
Macintosh HD MMRISC-3     Recovery
taka@Mac /Volumes % cd MMRISC-3 
taka@Mac MMRISC-3 % ls
boot.json demo.bin
taka@Mac MMRISC-3 % ls -al
total 96
drwx------@ 1 taka  staff  16384 11月 25 22:22 .
drwxr-xr-x  5 root  wheel    160 11月 25 23:00 ..
drwx------  1 taka  staff   8192 11月 25 23:00 .fseventsd
drwx------  1 taka  staff   8192 11月 25 22:21 .Spotlight-V100
-rwx------  1 taka  staff     33 11月 24 23:09 boot.json
-rwx------  1 taka  staff   7072 11月 24 23:09 demo.bin
taka@Mac MMRISC-3 %
</pasted_content id="6b8c">
```

<!-- answer -->
**Claude Code's answer**

The card's contents are right. The stop is not the card's fault: it is where the BIOS first accesses the SD card.

**The earlier explanation was wrong**
- Section 5 said mmRISC-2's card stopped because it loads to addresses that are not RAM; that was wrong.
- In the BIOS's source (`boot.c`), `boot.json` is read with no message. Once read, it prints `Copying demo.bin to 0x40000000 ...` for each file; any failure on the way prints an error line.
- Neither appeared here, so it stops inside FatFs's mount or the read of `boot.json`. mmRISC-2's card stopped for the same reason.

**Two candidate causes**
- In LiteSDCard's driver, the waits for a command and a data transfer to complete (`sdcard_wait_cmd_done` / `sdcard_wait_data_done`) have no time limit; if either never completes, it stops there for ever.
- First: the card's initialisation or a block read never completes (the SD clock, the card's power, the CMD or DAT lines).
- Second: the DMA cannot write where the BIOS reads into (the BIOS's buffers are in the 8 KiB SRAM; with `--with-coherent-dma` the SD DMA goes through VexRiscv-SMP's coherent DMA port, which may reach only the main RAM).

**The commands to tell them apart** (after the reset button and Q at "Press Q or ESC", at `litex>`): `sdcard_detect`, `sdcard_init`, `sdcard_read 0 0x40000000`, `sdcard_read 0`; reset before going on if one stops.

Recorded in section 9 of `LitexSystem/docs/BRINGUP.md` and row 2.0 of STRATEGY, pushed to dev (commit 3a1b864). No file under Ref/.

Will you try the four commands and paste the output ("Will paste")? If you close minicom, I can drive it from here ("You drive it").
<!-- /answer -->

## 306. 2026-11-25 23:07:24 JST

```text
You drive it
```

<!-- answer -->
**Claude Code's answer**

The SD card's stop is explained and a fix is in; whether it works on the board is not checked yet.

**The cause**
- Since LiteSDCard's change of last June (b0d2771), each time the BIOS initialises the SD PHY, the card's power is cut for about 10 ms (V20 is the Nexys Video's card power switch), with the CMD line held at 1 meanwhile.
- The BIOS's `sdcard_init` sends CMD0 and CMD8 1 ms after the PHY's initialisation, so CMD8 reaches an unpowered card and times out (1 s) every time; each retry cuts the power again, so all 1000 tries fail.
- Let run to its end, `sdcard_init` printed **`Initialize SDCard: failed` after 1,003.3 s**, as the 1000 × 1 s predicted.

**The hardware is fine**
- Driving the SD registers with the BIOS's `mem_write`, every step of the initialisation works by hand: CMD8's answer, ACMD41 ready as SDHC, 25 MHz and the 4-bit bus, CMD6 and ACMD51 by DMA, block 0's MBR into both the main RAM and the SRAM.
- Not candidate 2 (the DMA not reaching the SRAM). By hand the commands came slowly over the UART, so the power was back in time.

**The fix** (inside mmRISC-3; LiteX's tree unchanged)
- New `LitexSystem/scripts/nexys_video_target.py` runs LiteX's target without the power cut; `build_stock.sh` uses it (`SD_CARD_RESET=1` restores it).
- The VexRiscv-SMP SoC regenerated with the LAN IPs; in the Verilog only one transition of the SD init state machine changed. The current bitstream is kept as `digilent_nexys_video_sdreset.bit`.
- The proper fix is a BIOS wait longer than 10 ms, but that is LiteX's tree in mmRISC-2's workspace, so not changed here.

**Next**: `build_nexys_video.bat` in `LitexSystem\build_stock_vexriscv_smp\gateware` on the Windows VM (about 8 minutes); then I can program it with `program_nexys_video.sh` and try `sdcardboot`.

Recorded in section 10 of `LitexSystem/docs/BRINGUP.md`, the READMEs and STRATEGY 2.0, pushed to dev (commit 7ac3186). No file under Ref/.

Will you run `build_nexys_video.bat` in `build_stock_vexriscv_smp\gateware` ("Will run it")?
<!-- /answer -->

## 307. 2026-11-26 00:15:10 JST

```text
Will run it
```

<!-- answer -->
**Claude Code's answer**

Thank you. Once Vivado is done, I will program the new bitstream with `program_nexys_video.sh`, check the banner's IP is still 192.168.0.50, check `sdcard_init` answers `OK` at once at `litex>`, then check `sdcardboot` shows the demo's prompt after `Copying demo.bin ...`.

Keep minicom closed. The card can stay as it is (`demo.bin` and `boot.json`).

The prompt log (Doc/PROMPT.md) is updated but not committed; it goes in with the SD results.

Will you tell me when Vivado is done ("Run finished")?
<!-- /answer -->

## 308. 2026-11-26 00:16:19 JST

```text
Run finished
```

<!-- answer -->
**Claude Code's answer**

The SD card boots now.

**Vivado:** met (WNS +0.758 ns, hold +0.021 ns, every clock); 9,244 LUTs, 0.757 W, about as before; the two critical warnings the same as last time.

**On the board** (programmed and driven from here)
- The banner's IP is still 192.168.0.50.
- `sdcard_init` answered **`Initialize SDCard: OK` in 0.1 s** (1,003 s and `failed` before).
- `sdcard_read 0` read the MBR (ending `55 aa`) into the SRAM.
- **`sdcardboot`** printed `Copying demo.bin to 0x40000000 (7072 bytes)...`, `Liftoff!`, and the demo's prompt.
- With nothing pressed after programming, the BIOS booted from the SD card by itself after the serial boot's timeout, and the demo came up likewise.

So step 2.0's board checks are all done but Linux: the BIOS, DDR3-800 (all 512 MiB), the UART load, TFTP over Ethernet, the SD card.

Recorded in section 11 of `LitexSystem/docs/BRINGUP.md` and row 2.0 of STRATEGY, pushed to dev (commit 004644c). No file under Ref/.

Two candidates next: **Linux** on VexRiscv-SMP as a reference (needs downloading linux-on-litex-vexriscv's images; I will ask then), or **step 2.1**, mmRISC-2's LitexSystem on the Nexys Video.

Linux first ("Linux first"), or step 2.1 ("Go to step 2.1")?
<!-- /answer -->

## 309. 2026-11-26 00:22:48 JST

```text
Linux first
```

<!-- answer -->
**Claude Code's answer**

Linux boots, and step 2.0 is done.

**What was used**
- linux-on-litex-vexriscv's pre-built images (`linux_2022_03_23.zip`, 5.4 MB): Linux 5.14, OpenSBI 0.8, Buildroot's rootfs.
- The bundled `rv32.dtb` is another SoC's (64 MiB, other interrupt numbers), so not used: the DTB was made again from this SoC's `csr.json`.
- `/srv/tftp` holds mmRISC-2's `Image` and `boot.json`, so the files went into a subfolder `vexlinux/` so as not to overwrite them.

**The boot** (`netboot vexlinux/boot.json` at `litex>`)
- `buildroot login:` 81 s after `netboot` (mostly the TFTP transfer); logged in as root.
- OpenSBI started as `LiteX / VexRiscv-SMP`; Linux sees 512 MiB; `/proc/cpuinfo` says `rv32i2p0_ma` and `sv32`.
- **SD card:** Linux's driver (`litex-mmc`) found an SDHC card at 25 MHz; the FAT partition mounted read-only, and `demo.bin`'s md5 matched the original.
- **Ethernet:** `liteeth` found; this kernel ignores the `ip=` boot parameter, so the IP was set by hand; then `ping` to this VM answered 5 of 5.
- `Initramfs unpacking failed` during boot refers to the part of the 8 MiB initrd window past the 3.8 MB archive; the rootfs itself is unpacked and works.

**A script to reproduce it**: `LitexSystem/scripts/build_linux_vexriscv.sh` downloads the zip (once), generates the DTB, and makes the TFTP (`vexlinux/`) and SD card sets; it reproduces the booted files byte for byte.

**Step 2.0 in short**: LiteX's own target ran the BIOS, DDR3-800, the UART, TFTP, the SD card and Linux on the board, on VexRiscv-SMP (Rocket does not meet 100 MHz on this part; Linux on Rocket is step 2.2's). The one change from the stock target: the SD card PHY without the card power reset.

Recorded in section 12 of `LitexSystem/docs/BRINGUP.md`, the READMEs and STRATEGY 2.0 (done), pushed to dev (commit 3d61591). No file under Ref/ or build output. The board is still running Linux.

Go on to step 2.1, mmRISC-2's LitexSystem on the Nexys Video ("Start step 2.1")?
<!-- /answer -->

## 310. 2026-11-26 00:56:58 JST

```text
Step2.1の前に、自分でもLinux起動を見たい。手順を教えてほしい。
```

<!-- answer -->
**Claude Code's answer**

Everything is ready for watching Linux boot: the FPGA holds the current bitstream, the TFTP files are in `/srv/tftp/vexlinux/`, and nothing holds the UART (`/dev/ttyUSB0`).

**Steps** (in a Linux terminal)
1. Only if the board was powered off, program the FPGA again: `./LitexSystem/scripts/program_nexys_video.sh` (from the repository).
2. Open the console (115200 bps, 8N1): `minicom -D /dev/ttyUSB0`. Linux is still running, so Enter should show `root@buildroot:~#`.
3. To watch from the start, press the board's **CPU RESET** button (the red one); the BIOS starts again.
4. At `Press Q or ESC to abort boot completely.`, press **Q** at once (otherwise the BIOS boots from the SD card, which holds the demo). The `sL5DdSMmkekro` string is the serial boot's request; ignore it.
5. At `litex>`, type `netboot vexlinux/boot.json`: four files by TFTP, then OpenSBI's logo and the kernel's messages; `buildroot login:` in about 80 s.
6. Log in as `root` (no password).

**Things to try**: `cat /proc/cpuinfo`, `free`, `dmesg | grep mmc`; Ethernet with the IP set by hand (`ip addr add 192.168.0.50/24 dev eth0; ip link set eth0 up`, then `ping -c 3 192.168.0.42`); the SD card read-only (`mount -o ro /dev/mmcblk0p1 /mnt; ls -l /mnt; umount /mnt`). Ctrl-A, X ends minicom.

**To boot from the SD card** (optional): copy the five files of `LitexSystem/build_stock_vexriscv_smp/linux/sd/` to the card's root from the Mac (the demo's `boot.json` is overwritten); Linux then boots by itself after a reset with nothing pressed.

Did it boot ("It booted"), or go on to step 2.1 ("Start step 2.1")?
<!-- /answer -->

## 311. 2026-11-26 01:06:44 JST

```text
It booted
```

<!-- answer -->
**Claude Code's answer**

Glad it booted for you too. Step 2.0 is done.

Your own boot is noted in section 12 of `LitexSystem/docs/BRINGUP.md`, pushed to dev (commit 16d284e). No file under Ref/.

Go on to step 2.1 ("Start step 2.1")? mmRISC-2's LitexSystem moves into this repository, with mmRISC-2 as the CPU at 50 MHz on LiteX's Nexys Video target.
<!-- /answer -->

## 312. 2026-11-26 01:07:44 JST

```text
Start step 2.1
```

<!-- answer -->
**Claude Code's answer**

The step 2.1 SoC is generated; Vivado is next.

**What was made**
- **`LitexSystem/cpu/mmrisc/`**: mmRISC-2's LiteX wrapper (`core.py`, the BIOS's `crt0.S` and headers) copied. Two changes: the CPU's RTL is read straight from mmRISC-2's repository (`MMRISC2_HOME`, default `../mmRISC-2`; unchanged since Rev.02), not copied; the debug port is off by default (its pins, switches and LEDs are still the Arty's; the Nexys Video's at step 2.4).
- **`LitexSystem/scripts/build_soc.sh`**: generates LiteX's Nexys Video target (through the launcher without the SD reset, as step 2.0) with `--cpu-type mmrisc`, 50 MHz, `--l2-size 0`, into `LitexSystem/build/` (not in git); the tcl's paths made relative, mmRISC-2's RTL as `../../../../mmRISC-2/RTL/...`.

**The generated SoC**
- sys 50 MHz, mmRISC-2's map, main RAM 512 MiB at 0x8000_0000; the BIOS 23.4 KiB.
- **The DDR3 runs at 4 × 50 MHz, DDR3-400**, below JEDEC's range: a trial for the BIOS's prompt only (BOARD.md option D); step 2.2 puts LiteX at 100 MHz and the CPU at 50 MHz through crossings.
- No SD card or Ethernet until step 2.3; the BIOS goes to its prompt after the serial boot's timeout.

**Next**: `LitexSystem\build\gateware\build_nexys_video.bat` on the Windows VM (longer than step 2.0, with mmRISC-2 in it); then I program it (`./LitexSystem/scripts/program_nexys_video.sh LitexSystem/build/gateware/digilent_nexys_video.bit`) and check the banner's `CPU: mmRISC-2 (RV64GC) @ 50MHz`, the DDR3's calibration at 400 MT/s and the `litex>` prompt.

Recorded in section 13 of `LitexSystem/docs/BRINGUP.md`, the READMEs and STRATEGY 2.1, pushed to dev (commit 2a09ff0). No file under Ref/.

Will you run `build_nexys_video.bat` in `LitexSystem\build\gateware` ("Will run it")?
<!-- /answer -->

## 313. 2026-11-26 01:55:34 JST

```text
合成が終わり、ボードにbitを書き込んだ。ターミナルの表示は以下のとおり。

        

<pasted_content id="6b8c">
__   _ __      _  __
       / /  (_) /____ | |/_/
      / /__/ / __/ -_)>  <
     /____/_/\__/\__/_/|_|
   Build your hardware, easily!

 (c) Copyright 2012-2026 Enjoy-Digital
 (c) Copyright 2007-2015 M-Labs

 BIOS built on Nov 26 2026 01:09:57
 BIOS CRC passed (34228a18)

 LiteX git sha1: 6d8a38cad

--================ SoC =================--
CPU:            mmRISC-2 (RV64GC) @ 50MHz
BUS:            wishbone 32-bit data/32-bit addr
CSR:            32-bit data big ordering
ROM:            128.0KiB
SRAM:           8.0KiB
SDRAM:          512.0MiB 16-bit @ 400MT/s (CL-6 CWL-5)
MAIN RAM:       512.0MiB

--=========== Initialization ===========--
Initializing SDRAM @0x80000000...
Switching SDRAM to software control.
Read leveling:
  m0, b00: |00000000000000000000000000000000| delays: -
  m0, b01: |00111111111111111111111111111111| delays: 16+-14
  m0, b02: |00000000000000000000000000000000| delays: -
  m0, b03: |00000000000000000000000000000000| delays: -
  m0, b04: |00000000000000000000000000000000| delays: -
  m0, b05: |00000000000000000000000000000000| delays: -
  m0, b06: |00000000000000000000000000000000| delays: -
  m0, b07: |00000000000000000000000000000000| delays: -
  best: m0, b01 delays: 16+-14
  m1, b00: |00000000000000000000000000000000| delays: -
  m1, b01: |00111111111111111111111111111111| delays: 16+-14
  m1, b02: |00000000000000000000000000000000| delays: -
  m1, b03: |00000000000000000000000000000000| delays: -
  m1, b04: |00000000000000000000000000000000| delays: -
  m1, b05: |00000000000000000000000000000000| delays: -
  m1, b06: |00000000000000000000000000000000| delays: -
  m1, b07: |00000000000000000000000000000000| delays: -
  best: m1, b01 delays: 16+-14
Switching SDRAM to hardware control.
Memtest at 0x80000000 (2.0MiB)...
  Write: 0x80000000-0x80200000 2.0MiB     
   Read: 0x80000000-0x80200000 2.0MiB     
Memtest OK
Memspeed at 0x80000000 (Sequential, 2.0MiB)...
  Write speed: 52.6MiB/s
   Read speed: 38.9MiB/s
--================ Boot ================--
Booting from serial...
Press Q or ESC to abort boot completely.
sL5DdSMmkekro
             Timeout
No boot medium found

--============== Console ===============--

litex>
</pasted_content id="6b8c">
```

<!-- answer -->
**Claude Code's answer**

Step 2.1's gate is met: mmRISC-2 brings up LiteX BIOS's `litex>` prompt on the board.

**Vivado:** met at 20 ns (WNS +0.387 ns, hold +0.035 ns, every clock); no critical warning; 45,954 LUTs (34.3 %), 25,949 FF, 94.5 BRAM tiles, 32 DSPs, 0.824 W.

**On the board**
- The banner says `CPU: mmRISC-2 (RV64GC) @ 50MHz`, `SDRAM: 512.0MiB 16-bit @ 400MT/s`.
- **The calibration passes at DDR3-400 too**: one window at bitslip 1 on both byte lanes, 16 ± 14 taps (30 of 32 good), wide since the bit time at 400 MT/s, 2.5 ns, is about 32 taps.
- `Memtest OK` on 2 MiB; Memspeed 52.6 MiB/s write, 38.9 MiB/s read (the BIOS's loop on mmRISC-2 at 50 MHz through its caches).
- With no SD card or Ethernet in it, `No boot medium found`, then `litex>`, as expected.

DDR3-400 is outside JEDEC's range but worked on this board's part, as on the Arty; a trial only. The memory test of all 512 MiB comes at step 2.2 with the DDR3 back at its proper speed (minicom holds the UART now, so I have not touched it).

Recorded in section 14 of `LitexSystem/docs/BRINGUP.md` and STRATEGY 2.1 (done), pushed to dev (commit b7bd6f8). No file under Ref/.

Go on to step 2.2 ("Start step 2.2")? LiteX at 100 MHz (DDR3-800 as step 2.0), the CPU at 50 MHz, the memory, peripheral and DMA buses joined through clock crossings; its gate the memory test of all 512 MiB.
<!-- /answer -->

## 314. 2026-11-26 13:18:06 JST

```text
Start step 2.2
```
<!-- answer -->**Claude Code's answer**

Step 2.2's SoC is generated: LiteX at 100 MHz (DDR3-800), mmRISC-2 at 50 MHz, joined by clock crossings. Vivado next.

**Changes** (`LitexSystem/cpu/mmrisc/core.py`)
- `--cpu-clk-freq`: when it differs from sys, a clock domain `mmrisc` at 50 MHz is added to the CRG's MMCM.
- LiteX's crossings between CPU_TOP's buses and LiteX's: the memory bus by `AXIClockDomainCrossing` (CPU to sys), the peripheral bus by `AXILiteClockDomainCrossing` (CPU to sys, then to Wishbone), the DMA bus by `AXILiteClockDomainCrossing` (sys to CPU).
- The interrupts and LiteX's CPU reset through `MultiReg` into the CPU's domain; the SoC reset resets the MMCM, so every domain.
- `mtime` stays at 500 kHz (the divider from the CPU's clock).
- The banner prints sys's clock (100 MHz), so the CPU's name carries its own (`mmRISC-2 (RV64GC, CPU 50MHz)`).
- `build_soc.sh` defaults `SYS_CLK=100e6`, `CPU_CLK=50e6`; both 50e6 gives step 2.1's SoC.

**Checked in the generated SoC**: the MMCM (VCO 1,200 MHz) gives sys 100, the DDR3's 400 and the CPU's 50 MHz (÷24), related clocks from one MMCM; the DDR3 at 800 MT/s; in the Verilog CPU_TOP on `mmrisc_clk`, the reset, the interrupts and 15 asynchronous FIFOs wired as intended. **Not simulated**: LiteX's own crossings used as they are, the wiring read in the Verilog; the check is on the board. Step 2.1's bitstream kept as `LitexSystem/build/digilent_nexys_video_step21.bit`.

**Next**: run `LitexSystem\build\gateware\build_nexys_video.bat` on the Windows VM; then on the board the banner and calibration at 800 MT/s, `mem_test 0x80000000 0x20000000` (the gate, all 512 MiB) and `mem_speed`.

Recorded in section 15 of `LitexSystem/docs/BRINGUP.md`, the READMEs and STRATEGY 2.2; pushed to dev (commit fbfd08b), no file under Ref/.

Run `build_nexys_video.bat` in `LitexSystem\build\gateware` ("Will run it")?
<!-- /answer -->

## 315. 2026-11-26 14:38:19 JST

```text
Vivado synthesis finished, but WNS seems to be strongly negative.
```
<!-- answer -->**Claude Code's answer**

The strongly negative WNS came from the interrupt crossing. Fixed and regenerated; not yet through Vivado.

**The report**: WNS −16.423 ns, 7,580 failing endpoints, all inside the CPU's own 50 MHz clock (the MMCM's CLKOUT5). sys (100 MHz) +0.342 ns and the crossings between the two clocks +6.07 ns met, so the crossings and LiteX are fine. The worst path, 46 levels (36.2 ns), from the PLIC's `threshold` through the priority choice over all sources and the interrupt request to `ex_exc_tval_r`. The same CPU met at +0.387 ns in step 2.1.

**The cause**: this SoC uses 2 of the 31 interrupt lines (uart, timer0). In step 2.1 they were wired straight, so the other 29 were constant 0 and Vivado removed most of the PLIC's choice. Step 2.2 crossed all 31 with one `MultiReg`, whose flip-flops LiteX marks `dont_touch`: the 29 constants became live and the priority tree for 31 sources stayed.

**The fix** (`LitexSystem/cpu/mmrisc/core.py`): only the lines LiteX drives cross, decided in `do_finalize` (LiteX connects the interrupts before it finalizes its submodules); the others are 0 as in step 2.1. In the regenerated Verilog `ext_irq[0]` and `[1]` come from `MultiReg`s and `[2]` to `[30]` are 0.

Step 2.3 adds two lines (SD card, Ethernet); mmRISC-2 ran at 50 MHz with them on its own boards.

Recorded in section 16 of `LitexSystem/docs/BRINGUP.md` (and the Japanese one) and STRATEGY 2.2; pushed to dev (commit 4602e67), no file under Ref/.

Run `build_nexys_video.bat` in `LitexSystem\build\gateware` again ("Will run it")?
<!-- /answer -->

## 316. 2026-11-26 19:54:22 JST

```text
The Vivado run finished. The timing fix seems to have worked.
```
<!-- answer -->**Claude Code's answer**

Timing is met, with no critical warning.

| Clock | Setup WNS | Hold WHS |
| --- | --- | --- |
| sys (100 MHz) | **+0.256 ns** (the design's worst) | +0.068 ns |
| the CPU (50 MHz) | +0.622 ns | +0.055 ns |
| sys → CPU / CPU → sys | +5.877 / +6.685 ns | +0.051 / +0.025 ns |

- The CPU side went from −16.4 ns to +0.622 ns, and the PLIC from 1,371 to 405 LUTs: the interrupt fix worked.
- 46,315 LUTs (step 2.1: 45,954), 94.5 BRAM tiles, 32 DSPs, 0.904 W.

Recorded in section 17 of `LitexSystem/docs/BRINGUP.md` (and the Japanese one) and STRATEGY 2.2; pushed to dev (commit c68f87d), no file under Ref/.

**The board check remains.** This Linux VM does not see the board's USB (`/dev/ttyUSB0`, JTAG) now. Once attached, I would program `digilent_nexys_video.bit`, check the banner (`mmRISC-2 (RV64GC, CPU 50MHz) @ 100MHz`) and the calibration at 800 MT/s, and run `mem_test 0x80000000 0x20000000` (the gate, all 512 MiB) and `mem_speed`.

Attach the board's USB to the VM ("Attached, test it"), or check it yourself ("I'll test it myself")?
<!-- /answer -->

## 317. 2026-11-26 19:58:51 JST

```text
I'll test it myself
```
<!-- answer -->**Claude Code's answer**

Understood. The steps on the board:

**1. Program** (either): from the Windows VM (J12), `program_nexys_video.bat` in `LitexSystem\build\gateware`; or from the Linux VM (USB on the Linux side), `./LitexSystem/scripts/program_nexys_video.sh LitexSystem/build/gateware/digilent_nexys_video.bit`.

**2. Terminal**: J13's UART at 115200 bps (minicom or the like). Open it before programming to see the banner from the start; if later, CPU RESET shows it again.

**3. What to check**: the banner shows `mmRISC-2 (RV64GC, CPU 50MHz)` and `@ 100MHz`; the SDRAM initialization calibrates at 800 MT/s and prints `Memtest OK`; press Q or ESC during the automatic boot to get `litex>`.

**4. At `litex>`**: `mem_test 0x80000000 0x20000000` is the gate (all 512 MiB, a few minutes; `Memtest OK` passes). `mem_speed 0x80000000 0x1000000` for reference (step 2.1, DDR3-400 all at 50 MHz: 52.6 / 38.9 MiB/s). mmRISC-2's main RAM is at 0x8000_0000, not VexRiscv's 0x4000_0000 of step 2.0.

**5. Report**: paste the terminal output and I record it in section 18 of `LitexSystem/docs/BRINGUP.md` and STRATEGY 2.2; if it passes, on to step 2.3 (SD card and Ethernet).

The prompt log is pushed to dev (commit 4f6255f), no file under Ref/.
<!-- /answer -->

## 318. 2026-11-26 20:18:30 JST

```text
The terminal shows the following.


        

<pasted_content id="6b8c">
__   _ __      _  __
       / /  (_) /____ | |/_/
      / /__/ / __/ -_)>  <
     /____/_/\__/\__/_/|_|
   Build your hardware, easily!

 (c) Copyright 2012-2026 Enjoy-Digital
 (c) Copyright 2007-2015 M-Labs

 BIOS built on Nov 26 2026 14:40:22
 BIOS CRC passed (fa0b6136)

 LiteX git sha1: 6d8a38cad

--================ SoC =================--
CPU:            mmRISC-2 (RV64GC, CPU 50MHz) @ 100MHz
BUS:            wishbone 32-bit data/32-bit addr
CSR:            32-bit data big ordering
ROM:            128.0KiB
SRAM:           8.0KiB
SDRAM:          512.0MiB 16-bit @ 800MT/s (CL-6 CWL-5)
MAIN RAM:       512.0MiB

--=========== Initialization ===========--
Initializing SDRAM @0x80000000...
Switching SDRAM to software control.
Read leveling:
  m0, b00: |00000000000000000000000000000000| delays: -
  m0, b01: |10000000000000000000000000000000| delays: -
  m0, b02: |00111111111111111000000000000000| delays: 09+-06
  m0, b03: |00000000000000000001111111111111| delays: 25+-06
  m0, b04: |00000000000000000000000000000000| delays: -
  m0, b05: |00000000000000000000000000000000| delays: -
  m0, b06: |00000000000000000000000000000000| delays: -
  m0, b07: |00000000000000000000000000000000| delays: -
  best: m0, b02 delays: 09+-07
  m1, b00: |00000000000000000000000000000000| delays: -
  m1, b01: |10000000000000000000000000000000| delays: -
  m1, b02: |00111111111111111000000000000000| delays: 08+-06
  m1, b03: |00000000000000000001111111111111| delays: 25+-06
  m1, b04: |00000000000000000000000000000000| delays: -
  m1, b05: |00000000000000000000000000000000| delays: -
  m1, b06: |00000000000000000000000000000000| delays: -
  m1, b07: |00000000000000000000000000000000| delays: -
  best: m1, b02 delays: 08+-06
Switching SDRAM to hardware control.
Memtest at 0x80000000 (2.0MiB)...
  Write: 0x80000000-0x80200000 2.0MiB     
   Read: 0x80000000-0x80200000 2.0MiB     
Memtest OK
Memspeed at 0x80000000 (Sequential, 2.0MiB)...
  Write speed: 51.7MiB/s
   Read speed: 36.2MiB/s
--================ Boot ================--
Booting from serial...
Press Q or ESC to abort boot completely.
sL5DdSMmkekro
             Timeout
No boot medium found

--============== Console ===============--

litex> mem_test 0x80000000 0x20000000
Memtest at 0x80000000 (512.0MiB)...
  Write: 0x80000000-0xa0000000 512.0MiB   
   Read: 0x80000000-0xa0000000 512.0MiB   
Memtest OK
litex> mem_speed 0x80000000 0x1000000
Memspeed at 0x80000000 (Sequential, 16.0MiB)...
  Write speed: 54.3MiB/s
   Read speed: 36.3MiB/s
litex>
</pasted_content id="6b8c">
```
<!-- answer -->**Claude Code's answer**

`Memtest OK` on all 512 MiB: step 2.2's gate is passed, and step 2.2 is done.

**Checked on the board**
- The banner `mmRISC-2 (RV64GC, CPU 50MHz) @ 100MHz`, `512.0MiB 16-bit @ 800MT/s (CL-6 CWL-5)`, as intended.
- DDR3 calibrated at 800 MT/s (bitslip 2 on both lanes, 9 ± 7 and 8 ± 6 taps): within JEDEC's range, as step 2.0.
- `mem_speed` 54.3 MiB/s write, 36.3 MiB/s read, close to step 2.1's 52.6 / 38.9 MiB/s (DDR3-400, all at 50 MHz): this BIOS loop is bound by the CPU at 50 MHz, so a faster DDR3 does not raise it; the read's 7 % is, I think, the few cycles the crossing adds to each miss.

The CPU's clock is now apart from LiteX's (100 MHz): it can be chosen without regard to the DDR3's speed.

Recorded in section 18 of `LitexSystem/docs/BRINGUP.md` (and the Japanese one) and STRATEGY 2.2 (done); pushed to dev (commit ff29131), no file under Ref/.

Next, step 2.3: the microSD card (J3) and Ethernet (RGMII, RTL8211E) on this SoC; its gate the BIOS booting from the SD card, and TFTP.

Go on to step 2.3 ("Start step 2.3")?
<!-- /answer -->

## 319. 2026-11-26 20:19:57 JST

```text
Start step 2.3
```
<!-- answer -->**Claude Code's answer**

Step 2.3's SoC is generated: step 2.2's with the microSD card (J3) and Ethernet (RGMII). Vivado next.

**Changes**
- `LitexSystem/scripts/build_soc.sh`: `--with-sdcard --with-ethernet --eth-dhcp`, the TFTP server 192.168.0.42 by default (`REMOTE_IP`); the SD card's output registers in the I/O blocks, as step 2.0.
- `LitexSystem/scripts/nexys_video_target.py`: `--eth-dhcp`, which LiteX's Nexys Video target lacks: DHCP with no fixed IP, as the Arty's target. The SD card PHY stays without the card reset.
- `LitexSystem/scripts/build_demo.sh`: a name argument; `build_demo.sh LitexSystem/build mm2` makes `mm2.json` pointing at `mm2/demo.bin` on the TFTP server, apart from the server's VexRiscv `demo.bin`.

**Checked in the generated SoC**
- Interrupts uart 0, timer0 1, ethmac 2, sdcard 3, each through its own `MultiReg`; the other 27 are 0. The PLIC's choice grows from 2 to 4 sources.
- The DHCP constants (`ETH_WITH_DHCP` and so on), the server 192.168.0.42, LiteEth's buffers at 0x3000_0000 (mmRISC-2's map), the SD card's DMA on the CPU's DMA bus.
- The PHY runs at 1 Gb/s only: a link that works is a 1 Gb/s link.
- The demo (`LitexSystem/build/demo/`) is an RV64 program running from 0x8000_0000.
- Step 2.2's bitstream kept as `LitexSystem/build/digilent_nexys_video_step22.bit`.
- **The whole board is not simulated**; only the generated Verilog and constants were checked.

**On the board after Vivado** (the gate)
1. The BIOS takes an address by DHCP at start.
2. TFTP: the demo onto the server needs sudo (`sudo mkdir -p /srv/tftp/mm2 && sudo cp LitexSystem/build/demo/demo.bin /srv/tftp/mm2/ && sudo cp LitexSystem/build/demo/mm2.json /srv/tftp/`), then `netboot mm2.json` at `litex>`.
3. SD card: replace the card's `demo.bin` and `boot.json` (VexRiscv's now) with `LitexSystem/build/demo/`'s, written from the Mac (writes from the VM have been undone before); then `sdcardboot`, and the BIOS booting from the card by itself.

Recorded in section 19 of `LitexSystem/docs/BRINGUP.md` (and the Japanese one), the READMEs and STRATEGY 2.3; pushed to dev (commit 0bcc807), no file under Ref/.

Run `build_nexys_video.bat` in `LitexSystem\build\gateware` ("Will run it")?
<!-- /answer -->

## 320. 2026-11-26 21:10:02 JST

```text
Vivado synthesis finished.
```
<!-- answer -->**Claude Code's answer**

Timing is met.

| Clock | Setup WNS | Hold WHS |
| --- | --- | --- |
| the CPU (50 MHz) | **+0.117 ns** (the design's worst) | +0.055 ns |
| sys (100 MHz) | +0.455 ns | +0.059 ns |
| sys → CPU / CPU → sys | +5.715 / +6.558 ns | +0.045 / +0.017 ns |
| Ethernet RX / TX (125 MHz) | +1.262 / +0.851 ns | +0.096 / +0.117 ns |

- The worst path is the CPU's address translation (20 levels), not the PLIC: with 4 sources the PLIC is 452 LUTs (405 with 2).
- 48,995 LUTs, 108.5 BRAM tiles (14 more: LiteEth's buffers and the SD card's FIFOs), 1.112 W.
- The two critical warnings are LiteX's: `create_clock` on Ethernet clock nets that do not exist yet during synthesis, as in step 2.0; both clocks are timed in implementation (the table).

Recorded in section 20 of `LitexSystem/docs/BRINGUP.md` (and the Japanese one) and STRATEGY 2.3; pushed to dev (commit 14282ed), no file under Ref/.

**The board checks (the gate)**
1. Program, check the BIOS banner and the DHCP address.
2. TFTP: put the demo on the server (`sudo mkdir -p /srv/tftp/mm2 && sudo cp LitexSystem/build/demo/demo.bin /srv/tftp/mm2/ && sudo cp LitexSystem/build/demo/mm2.json /srv/tftp/`), then `netboot mm2.json` at `litex>`; the demo's prompt passes.
3. SD card: replace the card's `demo.bin` and `boot.json` (VexRiscv's now) with `LitexSystem/build/demo/`'s, from the Mac; `sdcardboot`, then a reset to see the BIOS boot from the card by itself.

Check it yourself ("I'll test it myself"), or attach the board's USB to the VM for me ("Attached, test it")?
<!-- /answer -->

## 321. 2026-11-26 21:14:59 JST

```text
I'll test it myself
```
## 322. 2026-11-26 21:22:57 JST

```text
Try again
```

<!-- answer -->**Claude Code's answer**

Understood. The steps on the board:

**1. Programming and the BIOS**: program from the Windows VM (`program_nexys_video.bat` in `LitexSystem\build\gateware`) or from the Linux VM (`./LitexSystem/scripts/program_nexys_video.sh LitexSystem/build/gateware/digilent_nexys_video.bit`). On J13's UART (115200 bps): the banner `mmRISC-2 (RV64GC, CPU 50MHz) @ 100MHz`, DDR3 800 MT/s, Ethernet's initialization and the address from DHCP. The cable to a switch or router (a DHCP server is needed).

**2. TFTP** (the gate's first part): put the demo on the server (`sudo mkdir -p /srv/tftp/mm2 && sudo cp LitexSystem/build/demo/demo.bin /srv/tftp/mm2/ && sudo cp LitexSystem/build/demo/mm2.json /srv/tftp/`); Q or ESC during the automatic boot for `litex>`, then `netboot mm2.json`: `mm2/demo.bin` loaded at 0x80000000, `Liftoff!` and the demo's prompt pass (`help`, `donut` inside it).

**3. SD card** (the gate's second part): replace `demo.bin` and `boot.json` in the card's root with `LitexSystem/build/demo/`'s (mmRISC-2's, 0x80000000; VexRiscv's at 0x40000000 now), written from the Mac; the card in J3, CPU RESET, then `sdcard_init` and `sdcardboot` at `litex>`: `Copying demo.bin to 0x80000000`, `Liftoff!`, the demo's prompt. Last, CPU RESET with nothing pressed: after the serial boot's `Timeout`, the BIOS boots from the card by itself.

**4. Report**: paste the terminal output; I record it in section 21 of `LitexSystem/docs/BRINGUP.md` and STRATEGY 2.3. If it passes, step 2.3 is done and step 2.4 (JTAG / cJTAG on JA, switches and LEDs) is next.

The prompt log is pushed to dev (commit c1e2eb2), no file under Ref/.
<!-- /answer -->

## 323. 2026-11-26 21:33:53 JST

```text
netboot fails.

        

<pasted_content id="6b8c">
__   _ __      _  __                                                    
       / /  (_) /____ | |/_/                                                    
      / /__/ / __/ -_)>  <                                                      
     /____/_/\__/\__/_/|_|                                                      
   Build your hardware, easily!                                                 
                                                                                
 (c) Copyright 2012-2026 Enjoy-Digital                                          
 (c) Copyright 2007-2015 M-Labs                                                 
                                                                                
 BIOS built on Nov 26 2026 20:21:40                                             
 BIOS CRC passed (8e3f47d6)                                                     
                                                                                
 LiteX git sha1: 6d8a38cad                                                      
                                                                                
--================ SoC =================--                                      
CPU:            mmRISC-2 (RV64GC, CPU 50MHz) @ 100MHz                           
BUS:            wishbone 32-bit data/32-bit addr                                
CSR:            32-bit data big ordering                                        
ROM:            128.0KiB                                                        
SRAM:           8.0KiB                                                          
SDRAM:          512.0MiB 16-bit @ 800MT/s (CL-6 CWL-5)                          
MAIN RAM:       512.0MiB                                                        
                                                                                
--=========== Initialization ===========--                                      
Ethernet init...                                                                
Local IP: 192.168.1.50                                                          
Initializing SDRAM @0x80000000...                                               
Switching SDRAM to software control.                                            
Read leveling:                                                                  
  m0, b00: |00000000000000000000000000000000| delays: -                         
  m0, b01: |10000000000000000000000000000000| delays: -                         
  m0, b02: |00111111111111111000000000000000| delays: 09+-07                    
  m0, b03: |00000000000000000001111111111111| delays: 25+-06                    
  m0, b04: |00000000000000000000000000000000| delays: -                         
  m0, b05: |00000000000000000000000000000000| delays: -                         
  m0, b06: |00000000000000000000000000000000| delays: -                         
  m0, b07: |00000000000000000000000000000000| delays: -                         
  best: m0, b02 delays: 09+-07                                                  
  m1, b00: |00000000000000000000000000000000| delays: -                         
  m1, b01: |10000000000000000000000000000000| delays: -                         
  m1, b02: |00111111111111111000000000000000| delays: 09+-07                    
  m1, b03: |00000000000000000001111111111111| delays: 25+-06                    
  m1, b04: |00000000000000000000000000000000| delays: -                         
  m1, b05: |00000000000000000000000000000000| delays: -                         
  m1, b06: |00000000000000000000000000000000| delays: -                         
  m1, b07: |00000000000000000000000000000000| delays: -                         
  best: m1, b02 delays: 09+-07                                                  
Switching SDRAM to hardware control.                                            
Memtest at 0x80000000 (2.0MiB)...                                               
  Write: 0x80000000-0x80200000 2.0MiB                                           
   Read: 0x80000000-0x80200000 2.0MiB                                           
Memtest OK                                                                      
Memspeed at 0x80000000 (Sequential, 2.0MiB)...                                  
  Write speed: 35.0MiB/s                                                        
   Read speed: 36.2MiB/s                                                        
--================ Boot ================--                                      
Booting from serial...                                                          
Press Q or ESC to abort boot completely.                                        
sL5DdSMmkekro                                                                   
             Cancelled                                                          
                                                                                
--============== Console ===============--                                      
                                                                                
litex>                                                                         Q
Command not found                                                               
litex> netboot mm2.json                                                         
Booting from network...                                                         
Local IP: 192.168.1.50                                                          
Remote IP: 192.168.0.42                                                         
Booting from mm2.json (JSON)...                                                 
Network boot failed.                                                            
litex>
</pasted_content id="6b8c">
```

<!-- answer -->**Claude Code's answer**

The netboot failure is because DHCP never ran: the board's address is still `Local IP: 192.168.1.50`, on another network from the server (192.168.0.42). My last procedure was wrong to say it takes an address by DHCP at start.

**The cause**
- This BIOS runs DHCP only in the automatic boot's network boot, not at initialization (`Ethernet init...`).
- Q stops the whole boot at the serial boot stage, so it never reaches the network boot; DHCP did not run and LiteX's default 192.168.1.50 stayed.
- The `netboot` command does no DHCP; it reads from the server with the current address.
- The same on mmRISC-2's Arty: its notes give `eth_dhcp` → `netboot`.

**The steps**: at `litex>`, `eth_dhcp`, then `netboot mm2.json`. `Local IP: 192.168.0.x` after `eth_dhcp` means DHCP worked. The server side is fine: `/srv/tftp/mm2/demo.bin` and `/srv/tftp/mm2.json` are there, the same as built. If it still fails, see whether `ping 192.168.0.42` reaches. The SD card as the last procedure.

The prompt log had 322 and 323 mixed; put right and pushed to dev (commit 61d3def), no file under Ref/.

Try `eth_dhcp`, then `netboot mm2.json`, at `litex>` ("Will try it")?
<!-- /answer -->

## 324. 2026-11-26 21:41:23 JST

```text
Pasting from the netboot failure on.

<pasted_content id="6b8c">
litex> netboot mm2.json                                                         
Booting from network...                                                         
Local IP: 192.168.1.50                                                          
Remote IP: 192.168.0.42                                                         
Booting from mm2.json (JSON)...                                                 
Network boot failed.                                                            
litex> eth_dhcp                                                                 
Local IP: 192.168.0.10                                                          
litex> netboot mm2.json                                                         
Booting from network...                                                         
Local IP: 192.168.0.10                                                          
Remote IP: 192.168.0.42                                                         
Booting from mm2.json (JSON)...                                                 
Copying mm2/demo.bin to 0x80000000... (5784 bytes)                              
Executing booted program at 0x80000000                                          
                                                                                
--============== Liftoff! ==============--                                      
                                                                                
LiteX minimal demo app built Nov 26 2026 20:21:58                               
                                                                                
Available commands:                                                             
help               - Show this command                                          
reboot             - Reboot CPU                                                 
led                - Led demo                                                   
donut              - Spinning Donut demo                                        
helloc             - Hello C                                                    
litex-demo-app>                                                                 
        __   _ __      _  __                                                    
       / /  (_) /____ | |/_/                                                    
      / /__/ / __/ -_)>  <                                                      
     /____/_/\__/\__/_/|_|                                                      
   Build your hardware, easily!                                                 
                                                                                
 (c) Copyright 2012-2026 Enjoy-Digital                                          
 (c) Copyright 2007-2015 M-Labs                                                 
                                                                                
 BIOS built on Nov 26 2026 20:21:40                                             
 BIOS CRC passed (8e3f47d6)                                                     
                                                                                
 LiteX git sha1: 6d8a38cad                                                      
                                                                                
--================ SoC =================--                                      
CPU:            mmRISC-2 (RV64GC, CPU 50MHz) @ 100MHz                           
BUS:            wishbone 32-bit data/32-bit addr                                
CSR:            32-bit data big ordering                                        
ROM:            128.0KiB                                                        
SRAM:           8.0KiB                                                          
SDRAM:          512.0MiB 16-bit @ 800MT/s (CL-6 CWL-5)                          
MAIN RAM:       512.0MiB                                                        
                                                                                
--=========== Initialization ===========--                                      
Ethernet init...                                                                
Local IP: 192.168.1.50                                                          
Initializing SDRAM @0x80000000...                                               
Switching SDRAM to software control.                                            
Read leveling:                                                                  
  m0, b00: |00000000000000000000000000000000| delays: -                         
  m0, b01: |10000000000000000000000000000000| delays: -                         
  m0, b02: |00111111111111111000000000000000| delays: 09+-07                    
  m0, b03: |00000000000000000001111111111111| delays: 25+-06                    
  m0, b04: |00000000000000000000000000000000| delays: -                         
  m0, b05: |00000000000000000000000000000000| delays: -                         
  m0, b06: |00000000000000000000000000000000| delays: -                         
  m0, b07: |00000000000000000000000000000000| delays: -                         
  best: m0, b02 delays: 09+-07                                                  
  m1, b00: |00000000000000000000000000000000| delays: -                         
  m1, b01: |10000000000000000000000000000000| delays: -                         
  m1, b02: |00111111111111111000000000000000| delays: 09+-07                    
  m1, b03: |00000000000000000001111111111111| delays: 25+-06                    
  m1, b04: |00000000000000000000000000000000| delays: -                         
  m1, b05: |00000000000000000000000000000000| delays: -                         
  m1, b06: |00000000000000000000000000000000| delays: -                         
  m1, b07: |00000000000000000000000000000000| delays: -                         
  best: m1, b02 delays: 09+-07                                                  
Switching SDRAM to hardware control.                                            
Memtest at 0x80000000 (2.0MiB)...                                               
  Write: 0x80000000-0x80200000 2.0MiB                                           
   Read: 0x80000000-0x80200000 2.0MiB                                           
Memtest OK                                                                      
Memspeed at 0x80000000 (Sequential, 2.0MiB)...                                  
  Write speed: 35.0MiB/s                                                        
   Read speed: 36.2MiB/s                                                        
--================ Boot ================--                                      
Booting from serial...                                                          
Press Q or ESC to abort boot completely.                                        
sL5DdSMmkekro                                                                   
             Cancelled                                                          
                                                                                
--============== Console ===============--                                      
                                                                                
litex> QQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQ
Command not found                                                               
litex> sdcard_init                                                              
Initialize SDCard: OK                                                           
litex> sdcardboot                                                               
Booting from SDCard in SD-Mode...                                               
Booting from boot.json...                                                       
Copying demo.bin to 0x80000000 (5784 bytes)...                                  
[########################################]                                      
Executing booted program at 0x80000000                                          
                                                                                
--============== Liftoff! ==============--                                      
                                                                                
LiteX minimal demo app built Nov 26 2026 20:21:58                               
                                                                                
Available commands:                                                             
help               - Show this command                                          
reboot             - Reboot CPU                                                 
led                - Led demo                                                   
donut              - Spinning Donut demo                                        
helloc             - Hello C                                                    
litex-demo-app>                                                                 
        __   _ __      _  __                                                    
       / /  (_) /____ | |/_/                                                    
      / /__/ / __/ -_)>  <                                                      
     /____/_/\__/\__/_/|_|                                                      
   Build your hardware, easily!                                                 
                                                                                
 (c) Copyright 2012-2026 Enjoy-Digital                                          
 (c) Copyright 2007-2015 M-Labs                                                 
                                                                                
 BIOS built on Nov 26 2026 20:21:40                                             
 BIOS CRC passed (8e3f47d6)                                                     
                                                                                
 LiteX git sha1: 6d8a38cad                                                      
                                                                                
--================ SoC =================--                                      
CPU:            mmRISC-2 (RV64GC, CPU 50MHz) @ 100MHz                           
BUS:            wishbone 32-bit data/32-bit addr                                
CSR:            32-bit data big ordering                                        
ROM:            128.0KiB                                                        
SRAM:           8.0KiB                                                          
SDRAM:          512.0MiB 16-bit @ 800MT/s (CL-6 CWL-5)                          
MAIN RAM:       512.0MiB                                                        
                                                                                
--=========== Initialization ===========--                                      
Ethernet init...                                                                
Local IP: 192.168.1.50                                                          
Initializing SDRAM @0x80000000...                                               
Switching SDRAM to software control.                                            
Read leveling:                                                                  
  m0, b00: |00000000000000000000000000000000| delays: -                         
  m0, b01: |10000000000000000000000000000000| delays: -                         
  m0, b02: |00111111111111111000000000000000| delays: 09+-07                    
  m0, b03: |00000000000000000001111111111111| delays: 25+-06                    
  m0, b04: |00000000000000000000000000000000| delays: -                         
  m0, b05: |00000000000000000000000000000000| delays: -                         
  m0, b06: |00000000000000000000000000000000| delays: -                         
  m0, b07: |00000000000000000000000000000000| delays: -                         
  best: m0, b02 delays: 09+-07                                                  
  m1, b00: |00000000000000000000000000000000| delays: -                         
  m1, b01: |10000000000000000000000000000000| delays: -                         
  m1, b02: |00111111111111111000000000000000| delays: 09+-07                    
  m1, b03: |00000000000000000001111111111111| delays: 25+-06                    
  m1, b04: |00000000000000000000000000000000| delays: -                         
  m1, b05: |00000000000000000000000000000000| delays: -                         
  m1, b06: |00000000000000000000000000000000| delays: -                         
  m1, b07: |00000000000000000000000000000000| delays: -                         
  best: m1, b02 delays: 09+-07                                                  
Switching SDRAM to hardware control.                                            
Memtest at 0x80000000 (2.0MiB)...                                               
  Write: 0x80000000-0x80200000 2.0MiB                                           
   Read: 0x80000000-0x80200000 2.0MiB                                           
Memtest OK                                                                      
Memspeed at 0x80000000 (Sequential, 2.0MiB)...                                  
  Write speed: 35.0MiB/s                                                        
   Read speed: 36.2MiB/s                                                        
--================ Boot ================--                                      
Booting from serial...                                                          
Press Q or ESC to abort boot completely.                                        
sL5DdSMmkekro                                                                   
             Timeout                                                            
Booting from SDCard in SD-Mode...                                               
Booting from boot.json...                                                       
Copying demo.bin to 0x80000000 (5784 bytes)...                                  
[########################################]                                      
Executing booted program at 0x80000000                                          
                                                                                
--============== Liftoff! ==============--                                      
                                                                                
LiteX minimal demo app built Nov 26 2026 20:21:58                               
                                                                                
Available commands:                                                             
help               - Show this command                                          
reboot             - Reboot CPU                                                 
led                - Led demo                                                   
donut              - Spinning Donut demo                                        
helloc             - Hello C                                                    
litex-demo-app>
</pasted_content id="6b8c">
```

<!-- answer -->**Claude Code's answer**

Step 2.3's gate is passed, and step 2.3 is done.

**Checked on the board**
- **TFTP**: `eth_dhcp` got `192.168.0.10`; then `netboot mm2.json` loaded `mm2/demo.bin` at 0x80000000, `Liftoff!` and the demo's prompt. This PHY runs at 1 Gb/s only, so the link is a 1 Gb/s link.
- **SD card**: `sdcard_init` OK; `sdcardboot` loaded the demo from the card, `Liftoff!`.
- **The automatic boot from the card**: with nothing pressed after a reset, the serial boot's `Timeout`, then the BIOS booted from the card by itself.

**On DHCP**: at `litex>`, `eth_dhcp`, then `netboot <json>`. The BIOS runs DHCP only in the automatic boot's network step or by `eth_dhcp`; with Q the address stays LiteX's default. Written in BRINGUP.

**Open**: the start's Memspeed write 35.0 MiB/s, a third below step 2.2's 51.7; the read unchanged at 36.2. CPU, crossings and DDR3 are as step 2.2, only LiteEth and the SD card added. Not looked into; step 2.5 measures DRAM latency through the crossing and could take it.

Recorded in section 21 of `LitexSystem/docs/BRINGUP.md` (and the Japanese one) and STRATEGY 2.3 (done); pushed to dev (commit c97d724), no file under Ref/.

Next is step 2.4 (JTAG / cJTAG on JA, switches and LEDs). Go on to step 2.4 ("Start step 2.4"), or look at the write speed first ("Write speed first")?
<!-- /answer -->

## 325. 2026-11-26 21:44:06 JST

```text
Write speed first
```

<!-- answer -->**Claude Code's answer**

The write speed drop is not the DRAM or the hardware getting slower: the BIOS's `memspeed` loop moved, and reads its instructions from the ROM more times.

**Why**
- The BIOS runs from LiteX's ROM at 0x1000_0000.
- mmRISC-2 does not cache instructions below 0x8000_0000; it reads them 8 bytes at a time over the peripheral bus, now through the clock crossing each time.
- So `memspeed`'s loops run as fast as the number of 8-byte words they span allows; the DRAM's speed hides behind it.

**The two BIOS builds compared** (step 2.2's SoC regenerated into the scratch folder): `memspeed` is the same code, only at another address (the BIOS grew with LiteEth and the SD card).

| Loop | Step 2.2 | Words | Step 2.3 | Words | Speed (MiB/s) |
| --- | --- | --- | --- | --- | --- |
| Write | 0x…2C68–0x…2C77 | **2** | 0x…43AE–0x…43BD | **3** | 51.7 → 35.0 |
| Read | 0x…2D12–0x…2D21 | 3 | 0x…4446–0x…4455 | 3 | 36.2 → 36.2 |

- Step 2.3's write loop starts at a 2-byte boundary (0x…AE), so it spans 3 words and reads the ROM 1.5 times as often as step 2.2's; the speeds' ratio 51.7 / 35.0 = 1.48 matches.
- A 3-word loop gives about 36 MiB/s, write or read; back-calculated, one word from the ROM takes about 14 CPU cycles.

**Note**
- This is derived from the code and the speeds measured so far; no extra measurement on the board.
- On this CPU the BIOS's `mem_speed` cannot measure the DDR3. DRAM's own throughput and latency need a program in the main RAM running from the cache; that is step 2.5 (DRAM latency through the crossing).

Recorded in section 22 of `LitexSystem/docs/BRINGUP.md` (and the Japanese one) and STRATEGY 2.3; pushed to dev (commit 334b2f9), no file under Ref/.

Go on to step 2.4 (JTAG / cJTAG on JA, switches and LEDs) ("Start step 2.4")?
<!-- /answer -->

## 326. 2026-11-26 21:48:23 JST

```text
Start step 2.4
```

<!-- answer -->**Claude Code's answer**

Step 2.4's SoC is generated: mmRISC-2's JTAG / cJTAG debug port on the Nexys Video's Pmod JA. Vivado next.

**Changes**
- **`LitexSystem/cpu/mmrisc/core.py`** (`add_jtag`): the Pmod positions are the Arty's, so mmRISC-2's cable and OpenOCD configurations work as they are (JA1 TCK AB22, JA2 TDI AB21, JA3 TDO AB20, JA4 TMS AB18, JA7 nTRST Y21, JA8 nSRST AA21; 3.3 V in bank 14). The status LEDs: no RGB LEDs on the Nexys Video, so LD0 halted, LD1 running, LD2 dmactive, LD3 cJTAG online; the Arty keeps its RGB LEDs. The JTAG clocks (TCK, TMSC), asynchronous to sys only so far, are now asynchronous to the CPU's clock too, where the debug module runs.
- **`LitexSystem/scripts/nexys_video_target.py`**: the switches and buttons LVCMOS12 (they run at 1.2 V, VADJ; LiteX's default LVCMOS25 would read a raised switch as low). LiteX's LED chaser takes LEDs from 0 up and would find none with LD0-LD3 taken by the CPU, so it takes the LD4-LD7 left.
- **`LitexSystem/scripts/build_soc.sh`**: `--cpu-jtag pmoda`.
- **`LitexSystem/scripts/jtag_check.tcl`**: mmRISC-2's script, accepting this SoC's identifier ("LiteX SoC on Nexys Video") too.

**Checked in the generated SoC**: in the Verilog and XDC, SW3 (G22) switching cJTAG, SW2 (G21) authentication, nSRST into the CPU's reset, LD0-LD3 the debug status, LD4-LD7 the LED chaser, the JTAG clocks' constraints. The pins' banks and voltages match Digilent's master XDC (JA bank 14 at 3.3 V, LEDs bank 13 at 2.5 V, switches bank 16 at 1.2 V). Step 2.3's bitstream kept as `LitexSystem/build/digilent_nexys_video_step23.bit`. Not simulated.

**On the board after Vivado (the gate)**: the external FT2232H wired to JA as on the Arty, its USB to the Linux VM (the configurations choose it by name, "Dual RS232", not the board's own USB-JTAG); from `LitexSystem/`, `openocd -f ../../mmRISC-2/FPGA/ARTY_A7_100T/openocd/ft2232h_jtag.cfg -f scripts/jtag_check.tcl`. `JTAG CHECK RESULT : PASS` in all 4 cases passes: SW3 down (4-wire JTAG) with SW2 (authentication) down and up, SW3 up (2-wire cJTAG, `ft2232h_cjtag.cfg`, through the adapter) with SW2 down and up. SW2 up before OpenOCD starts; a wrong key rejected as well.

Recorded in section 23 of `LitexSystem/docs/BRINGUP.md` (and the Japanese one), the READMEs and STRATEGY 2.4; pushed to dev (commit e2ed34c), no file under Ref/.

Run `build_nexys_video.bat` in `LitexSystem\build\gateware` ("Will run it")?
<!-- /answer -->

## 327. 2026-11-28 01:38:25 JST

```text
Will run it
```

<!-- answer -->**Claude Code's answer**

Thank you. Tell me when the Vivado run is done.

**What I check after it**
- The timing report, above all whether the JTAG clocks' constraints (TCK / TMSC, 100 ns) take effect.
- No critical warning around `CLOCK_DEDICATED_ROUTE`.
- If the report is fine, I give the board checks (`jtag_check.tcl` in the 4 cases) again.

The prompt log is pushed to dev (commit 795d5d9), no file under Ref/.
<!-- /answer -->

## 328. 2026-11-28 01:40:52 JST

```text
Vivado synthesis finished.
```

<!-- answer -->**Claude Code's answer**

Timing is met.

| Clock | Setup WNS | Hold WHS |
| --- | --- | --- |
| the CPU (50 MHz) | **+0.129 ns** (the design's worst) | +0.037 ns |
| sys (100 MHz) | +0.138 ns | +0.024 ns |
| sys → CPU / CPU → sys | +6.173 / +6.715 ns | +0.016 / **+0.007 ns** (the worst hold) |
| Ethernet RX / TX | +0.729 / +0.267 ns | +0.070 / +0.156 ns |
| JTAG TCK / TMSC (10 MHz) | +40.861 / +96.600 ns | +0.117 / +0.816 ns |

- No path between the JTAG clocks and sys or the CPU's clock is timed, as intended; TCK's +40.9 ns are its half-period paths (TDO on the falling edge).
- `CLOCK_DEDICATED_ROUTE FALSE` takes effect on both JTAG clock nets.
- 50,683 LUTs (about 1,700 more than step 2.3: the debug module, TAP, cJTAG), 1.072 W.
- Two critical warnings, LiteX's Ethernet clock constraints as in step 2.3.

Recorded in section 24 of `LitexSystem/docs/BRINGUP.md` (and the Japanese one) and STRATEGY 2.4; pushed to dev (commit 4127ebe), no file under Ref/.

**The board checks (the gate)**: program; the external FT2232H wired to JA as on the Arty, its USB to the Linux VM; from `LitexSystem/`, `openocd -f ../../mmRISC-2/FPGA/ARTY_A7_100T/openocd/ft2232h_jtag.cfg -f scripts/jtag_check.tcl` (LD1 on while the BIOS runs, LD0 while halted). `JTAG CHECK RESULT : PASS` in all 4 passes: SW3 down (4-wire JTAG) with SW2 down (no authentication); SW3 down with SW2 up (raised before OpenOCD starts; and a wrong key such as `AUTH_KEY=0x12345678` gives `examination failed`); SW3 up (2-wire cJTAG, LD3 on; `ft2232h_cjtag.cfg` through the 4-wire → 2-wire adapter) with SW2 down; SW3 up with SW2 up.

Check it yourself ("I'll test it myself"), or attach the FT2232H and the board's USB to the VM for me ("Attached, test it")?
<!-- /answer -->

## 329. 2026-11-28 01:46:57 JST

```text
The JTAG adapter I use has no nSRST, so please take that into account. I will do the checks myself, so please tell me the procedure.
```

<!-- answer -->**Claude Code's answer**

I made two OpenOCD configurations for this board, for an adapter without nSRST. The checks:

**Without nSRST**
- No hardware change: leave JA8 (nSRST) open. The FPGA pulls it up, so the CPU is not reset.
- mmRISC-2's configurations drive nSRST, so new ones (`LitexSystem/openocd/nexys_jtag.cfg`, `nexys_cjtag.cfg`): no reset line (`reset_config none`), the nSRST pin left an input, driving nothing; the rest (choosing the adapter, speed, the authentication key) as mmRISC-2's.
- OpenOCD's `reset halt` goes through the debug module's reset (`ndmreset`), which in mmRISC-2 resets only the CPU, as nSRST does. `jtag_check.tcl` uses no reset.
- Both load into OpenOCD with the FT2232H attached to this VM; the scan read all ones, as the board is not yet on step 2.4's bitstream or not wired.

**The checks**
1. Program step 2.4's bitstream (`LitexSystem/build/gateware/digilent_nexys_video.bit`).
2. The FT2232H on JA with the Arty's wiring (JA8 open), the BIOS at `litex>` or the demo running.
3. From `LitexSystem/`, five cases: (1) SW3 down, SW2 down, `openocd -f openocd/nexys_jtag.cfg -f scripts/jtag_check.tcl` gives `JTAG CHECK RESULT : PASS`; (2) SW2 up, the same command, PASS (the configuration writes the right key); (2a) SW2 up, `AUTH_KEY=0x12345678 openocd -f openocd/nexys_jtag.cfg`, `Debugger is not authenticated ... (dmstatus=0x3)` and `examination failed`; (3) SW3 up (LD3 on), SW2 down, `openocd -f openocd/nexys_cjtag.cfg -f scripts/jtag_check.tcl` through the 4-wire → 2-wire adapter, PASS; (4) SW3 up, SW2 up, the same, PASS. Switches before starting OpenOCD; Ctrl-C between cases; LD1 while running, LD0 while halted, LD2 with the debug module active. Optionally `reset halt` in `telnet localhost 4444` stops before the BIOS's first instruction, `resume` restarts it.

All four PASS is the gate; paste the results and I record them in section 26 of `LitexSystem/docs/BRINGUP.md` and STRATEGY 2.4. The procedure is in section 25 (and the Japanese one); pushed to dev (commit 02eaca5), no file under Ref/.
<!-- /answer -->

## 330. 2026-11-28 01:59:55 JST

```text
How do I program the bit from Ubuntu?
```

<!-- answer -->**Claude Code's answer**

From Ubuntu, run this script at the top of the repository; it uses `openFPGALoader`: `./LitexSystem/scripts/program_nexys_video.sh LitexSystem/build/gateware/digilent_nexys_video.bit`.
- It programs through J12 (PROG, the board's own USB-JTAG); J12's USB must be on the Ubuntu VM (it is now).
- Volatile: program again after each power-off.
- When done, the BIOS's start appears on J13's UART.

**One fix to the script**
- J12's FT2232H and the external debug FT2232H have the same USB ID (0403:6010). Both are on this VM now, so the old script could have had `openFPGALoader` choose the external one.
- So it looks for the product name "Digilent USB Device" (J12) and gives its USB bus and device numbers.
- Choosing by serial number was tried too, but the external FT2232H has none, and that stopped it with an error.
- After the fix, a read through J12 (`--detect`) sees the XC7A200T. Nothing was programmed, so the board is unchanged.

After programming, start with `openocd -f openocd/nexys_jtag.cfg -f scripts/jtag_check.tcl` in `LitexSystem/` as the last procedure (section 25 of `LitexSystem/docs/BRINGUP.md`).

The fix is added to section 25 and pushed to dev (commit 8d3ac37), no file under Ref/.
<!-- /answer -->

## 331. 2026-11-28 02:21:41 JST

```text
Cases 1, 2, 2a, 3 and 4 were all OK. reset halt, resume, step, reg pc and so on over telnet also worked.
```

<!-- answer -->**Claude Code's answer**

Step 2.4's gate is passed, and step 2.4 is done.

| Case | Switches | Result |
| --- | --- | --- |
| 1 | SW3 down (JTAG), SW2 down | **PASS** |
| 2 | SW3 down, SW2 up (authentication) | **PASS** |
| 2a | SW3 down, SW2 up, a wrong key | rejected, as expected |
| 3 | SW3 up (cJTAG), SW2 down | **PASS** |
| 4 | SW3 up, SW2 up | **PASS** |

- `reset halt`, `resume`, `step` and `reg pc` from telnet work too: with an adapter without nSRST, the debug module's reset (`ndmreset`) stops and restarts the CPU.

**Where this stands**: mmRISC-2's LiteX SoC now runs on the Nexys Video with the Arty's functions: the BIOS, DDR3-800's 512 MiB, booting from the SD card, Ethernet with DHCP and TFTP, the JTAG / cJTAG debug port. LiteX at 100 MHz, the CPU at 50 MHz, joined by clock crossings.

Recorded in section 26 of `LitexSystem/docs/BRINGUP.md` (and the Japanese one) and STRATEGY 2.4 (done); pushed to dev (commit a8c7b68), no file under Ref/.

**Next, step 2.5**: the bring-up written up as a record; the DRAM latency measured through the crossing, by a program in the main RAM running from the cache (section 22: the BIOS's `mem_speed` cannot measure the DDR3); the values fed back to the simulation's memory model.

Go on to step 2.5 ("Start step 2.5")?
<!-- /answer -->

## 332. 2026-11-28 02:23:11 JST

```text
Start step 2.5
```

<!-- answer -->**Claude Code's answer**

Step 2.5 is done: the DRAM's latency measured on the board, and the simulation's memory model set to it.

**Measured on the board** (mmRISC-2, CPU 50 MHz, LiteX 100 MHz, DDR3-800)
- The BIOS's `mem_speed` cannot measure the DRAM (section 22), so a program in the main RAM running from the cache, `LitexSystem/software/dramlat`, measures it: a pointer chase, each load's address the previous load's data, so the loads go one at a time and each one's cycles are its latency.
- Run from this VM, loaded by the BIOS's serial boot (`scripts/run_dramlat.py`); twice, the same to the second decimal.

| Range | D$ hit (4–16 KB) | L2 hit (128–256 KB) | DRAM (random) | DRAM (in address order) |
| --- | --- | --- | --- | --- |
| Cycles a load | 2.12 | 11.00 | 32.2 | 27.9 |

- The DRAM costs 21.2 cycles over an L2 hit in random order, 16.9 in address order (DDR3's open row). This includes the clock crossing, LiteDRAM and the DDR3.
- Throughput: read 54.6 MiB/s, write 62.5 MiB/s.

**Fed back to the simulation**
- The model was `-mlat 25` (the DRAM's first data 25–45 cycles after the address), from an estimate for the Arty without a crossing.
- The same chase on the simulated OOO_CPU: one cycle more on the model's mean gives one cycle more on the result, so the model maps directly onto the board.
- A new option `-mspread` (the spread), and `run_coremark.sh` now `-mlat 16 -mspread 5` (16–21 cycles): the DRAM then adds 19.0, between the board's 16.9 and 21.2.
- `-mspread` defaults to 20, as before: earlier runs are unchanged.
- CoreMark/MHz 8.244 -> **8.249** (CoreMark runs almost all in the caches). `run_coremark.sh` PASS.

**Found on the way, not looked into yet**
In the simulated OOO_CPU, a load that misses the D$ and hits the L2 takes about 42 cycles; mmRISC-2 with the same L2 takes 11 on the board, about 4 times less. To the DRAM, about 61 (mmRISC-2 32). Not in CoreMark, but it should matter for code that misses the D$ (Linux, a large memcpy).

Recorded in section 27 of `LitexSystem/docs/BRINGUP.md`, 29.107 of `Plan/OOC.md` (both with Japanese versions), STRATEGY's 2.5 row, README and UARCH; pushed to dev (commit 78fd9f8), no file under Ref/.

Look into this 42-cycle L2 hit before step 2.6 (mmRISC-3 in place) ("Look into it"), or go on to step 2.6 ("Start step 2.6")?
<!-- /answer -->

## 333. 2026-11-28 18:06:21 JST

```text
Look into it
```

<!-- answer -->**Claude Code's answer**

The main cause of the 42-cycle L2 hit is the "replay at commit" that every load missing the D$ makes: at its commit it throws away everything after it and starts again from fetch. The L2 itself is not slow.

**One miss (43 cycles), broken down**
Without changing the RTL, a tracing file `probe.sv` is bound into the LSU (`OOO_LSU4`) and the miss handler (`OOO_DMISS2`), and the 256 KB chase followed cycle by cycle.

| Stretch | Cycles |
| --- | --- |
| The load before replayed (the pipeline thrown away) → this load's issue | 10 |
| Missed on port 1 → tried again on port 0 (only port 0 asks for a line) | 6 |
| The try → the miss request → the L2's read begins | 3 + 4 |
| The L2's answer: first data 2, the whole line's 8 beats waited for 7, taken 2 | 11 |
| The try → completion → commit → replay | 3 + 3 + 2 + 1 |

- The L2 itself is 11 cycles, about mmRISC-2's.
- The replay costs 13, port 1's way round 6, the handshakes 13.
- A load's dependents are woken 2 cycles after its issue without looking at the hit, and nothing cancels that. So a load that ran more than once always replays at its commit. The next load is thrown away with the rest, so misses are only ever handled one at a time.

**Independent loads, the same**
- Reading in address order costs 42.7 cycles a line from the L2, 73.7 from the DRAM.
- That is **41.4 MiB/s**, below mmRISC-2's 54.6 MiB/s measured on the board.

**On Linux's boot** (simulation, the memory model set to the board)
- 141.6M cycles, IPC 0.955.
- **820k replays**; their restarts alone use about 7.5 % of all cycles.
- The ROB's head waits for memory 31.7 % of the time.
- CoreMark has only 536 replays (about 0.6 %), so 8.249 is unchanged.

**Options to improve it** (none started)
- **A**: the replay kept, the miss path shortened.
  - port 1's misses no longer go round through port 0 (−6)
  - the try as soon as the word asked for arrives (early restart, −7)
  - one state less in the miss handler (−1 to −2)
  - An L2 hit then about 28 cycles instead of 43, a DRAM miss about 46 instead of 61. A few hundred LUTs more.
- **B**: replay only when needed. Needs a cancel of the issue queue's wakeup, or a miss predictor, and touches the tightest loop at 20 ns. Large.
- **C**: several misses at once. Large, and of little use without B.
- **D**: as it is (CoreMark/MHz first, as the strategy says).

The whole chip's LUTs are already expected about 4.4k over the ceiling, and the real number can only be measured at step 2.6. So step 2.6 first, to see the margin in LUTs and timing, then A, seems the better order.

Recorded in `Plan/OOC.md` 29.108 (with the Japanese version), BRINGUP 27, STRATEGY 2.5. The tracing `SIM/CORE/lat/probe.sv`, `build_core.sh`'s `PROBE=` option and `gen_chase.py`'s stream mode are in the repository. Pushed to dev (commit c4f3cf7), no file under Ref/.

Go on to step 2.6 ("Start step 2.6"), or take option A first ("Do option A now")?
<!-- /answer -->

## 334. 2026-11-28 19:56:21 JST

```text
Start step 2.6
```

<!-- answer -->**Claude Code's answer**

Step 2.6 is generated up to just before Vivado: the SoC with mmRISC-3 is built, and in simulation its BIOS starts to `litex>` and answers `help`. Vivado for the whole chip and the board check are still to do.

**What was made**
- **`RTL/CPU/TOP/CPU_TOP.sv`** (new): one top with `OOO_CPU`, the debug logic `DBG_TOP`, the start after reset and a DMA port for the SD card. `OOO_CPU` itself is unchanged.
  - The DMA shares the debugger's memory port with the debug module and goes through the D$: data only in the D$ is read right, and what the DMA writes the core sees at once (the idea of mmRISC-2's `DMA_CACHE`).
  - Checked: the DMA bench `SIM/TOP/run_top.sh` PASS; OpenOCD's 50 checks through `CPU_TOP` PASS with and without authentication.
- **`LitexSystem/cpu/mmrisc3/`** (new): mmRISC-3's LiteX wrapper. The clock crossings, interrupts and Pmod JA debug port as mmRISC-2's; mmRISC-2's wrapper is kept.
- **`build_soc.sh`**: with `CPU=mmrisc3`, the mmRISC-3 SoC into `LitexSystem/build3/`.
- **OpenOCD's configurations** and `jtag_check.tcl` pass with either mmRISC-2 or mmRISC-3 (the IDCODE and misa differ).

**A problem found on the way, fixed**
- The first simulation stopped without printing anything.
  - mmRISC-3's I$ caches every fetch, so the ROM's instructions come on the memory bus too.
  - The core reads ahead wherever a prediction points. Here it fetched address 0, and LiteX's bus, with nothing at that address, held it until its timeout (1M cycles).
- The fix splits the memory bus by address in three: main RAM to LiteDRAM, the ROM's range to the SoC bus, anything else to a new error-answer block that answers at once.
- So a read-ahead can neither hang nor read I/O by mistake.

**Checked in simulation**
- LiteX's own simulator needs a library (libevent) not on this VM, so LiteX only generates the Verilog, run by a small harness (`LitexSystem/sim/run_sim.sh`).
- Result: `litex>` at cycle 3.39M; the memory test OK; `help`'s list printed and `litex>` again.

Recorded in section 28 of `LitexSystem/docs/BRINGUP.md`, 29.109 of `Plan/OOC.md` (both with Japanese versions), STRATEGY's 2.6 row and the READMEs; the top README's stale status updated too. Pushed to dev (commit 6db078c), no file under Ref/.

**Next, the author's**
- On the Windows VM, `build_nexys_video.bat` in `LitexSystem\build3\gateware\`.
- The whole chip's LUTs can be measured here for the first time: about 112k of 133,800 (84 %) estimated, about 4.4k above the ceiling estimated from the Arty (107.7k).
- The CPU alone meets 20 ns (+0.035 ns); the whole chip's placement may change that.
- Then `program_nexys_video.sh LitexSystem/build3/gateware/digilent_nexys_video.bit` and the BIOS at J13's terminal: gate S2.

Run Vivado on `build3` ("Will run it")?
<!-- /answer -->

## 335. 2026-11-28 21:00:33 JST

```text
Vivado has run. Is it short of resources?
```

<!-- answer -->**Claude Code's answer**

**Not short of resources.** Synthesis went to the end and the chip fits; the run stopped at a DRC error before placement, whose cause is found and fixed. Vivado needs to run again.

**After synthesis**

| Item | Used | Share |
| --- | --- | --- |
| LUT | 114,778 | 85.3 % |
| FF | 35,247 | 13.1 % |
| Block RAM tiles | 313 | 85.8 % |
| DSP | 42 | — |

- Of the LUTs, `CPU_TOP` 108,113 and LiteX 6,665.
- The CPU alone lost about 1,400 LUTs from synthesis to routing; the same here gives about 113.4k (84 %) after routing.
- Synthesis's timing estimate is WNS +0.383 ns, no violation.

**Why it stopped**
- The DRC reported two drivers on the net of JTAG's TMS pin: synthesis had put a LUT1 between the TMS pin and its IOBUF (seen in synthesis's timing report).
- LiteX marks a clock-constrained signal "not to be optimized away" (`dont_touch`). TMS is a bidirectional pin, input and output in cJTAG.
- The clock constraint on it brought the mark, and synthesis kept the net with a LUT1.
- mmRISC-2's run, with the same constraint, did not have it; nothing in mmRISC-3's RTL drives the pin.

**Fix**
- `cpu/mmrisc3/core.py` puts TMSC's clock constraint on the IOBUF's input net, not on the pin; TCK stays on its pin.
- `build3` regenerated: the mark is off the bidirectional pin and the clock-group constraint names the new net.
- mmRISC-2's wrapper unchanged.
- The first run's log and reports, which the next run overwrites, are kept outside the repository.

Recorded in section 29 of `LitexSystem/docs/BRINGUP.md` (with its Japanese version) and STRATEGY's 2.6 row. Pushed to dev (commit 2bac033), no file under Ref/.

Run `LitexSystem\build3\gateware\build_nexys_video.bat` again ("Will run it")?
<!-- /answer -->

## 336. 2026-11-29 09:22:37 JST

```text
Vivado has run. WNS seems to be negative. Since it is large, would a hierarchical design be better, placing and routing only the CPU core physically and fixing it as a cluster, then synthesizing, placing and routing the periphery? Or would it be better to synthesize the whole thing flat and place and route it? What do you think?
```

<!-- answer -->**Claude Code's answer**

**Flat, the whole chip synthesized, placed and routed at once, is better, I think.** Placing and routing the CPU alone first and locking it would likely work against us here.

**This run**
- Every net routed and a bitstream written.
- Only the CPU's clock fails: WNS −0.443 ns, 238 endpoints; hold met.
- Every other clock met; LiteX's 100 MHz at +0.003 ns, with almost no margin.
- After placement: LUT 113,251 (84.6 %), block RAM 313 tiles (85.8 %), slices 92.2 %.

**Lost in the router, to congestion**
- Just after placement the estimate was +0.006 ns, met.
- The router warned of congestion, took 3 h 16 min and reached −1.176 ns; the post-route optimization brought it back to −0.443 ns.
- The worst paths are 87 to 97 % route, spread over the whole core rather than one loop:
  - the L2's write data into the D$ and I$
  - the issue queue into busy
  - the FP map's checkpoints
  - the writes into the integer register file

**Why not a locked CPU**
- The CPU is 79 % of the LUTs and 78 % of the block RAM; it met +0.035 ns alone only because the whole device was free.
- Locked, LiteX (6.4k LUTs, 31 block RAMs) and the DDR3 PHY (fixed to its I/O banks, 400 MHz) can only go into the CPU's scattered gaps; LiteX's side, at +0.003 ns now, would fail instead.
- Vivado's hierarchical flow gives the CPU a region (Pblock), smaller than the whole device, so worse than the CPU alone, which had no margin to give.
- Alone the clock was ideal; in the chip it goes through the MMCM and a BUFG, which adds its share.
- Locking buys a shorter run and a result that stays as the periphery changes; here it is the CPU that keeps changing.

**Proposed for the next run** (about 4.5 hours each, so together)
- **A (no RTL change)**: congestion settings in `build_soc.sh`: place `AltSpreadLogic_high`, route `AggressiveExplore`, opt_design `Explore`.
- **B (a small RTL change)**: the L2's read data from a register output instead of a mux reading the 4-entry FIFO, the latency unchanged; the cross-chip write into the D$ and I$ then starts at a flip-flop. Checked in lock-step before the run.
- If still short, the routed checkpoint for where the congestion is and the 238 endpoints by block.

Recorded in section 30 of `LitexSystem/docs/BRINGUP.md` (with its Japanese version) and STRATEGY's 2.6 row; pushed to dev, no file under Ref/. A and B not made yet.

Both A and B in the next run, or A only?
<!-- /answer -->

## 337. 2026-11-29 09:37:15 JST

```text
I want to do A and B together, but the earlier open item "A: keep the replay and shorten the miss path" — has it already been dealt with? Or would it be better to put it in this time too?
```

<!-- answer -->
**Claude Code's answer**

**The earlier open item "A: keep the replay and shorten the miss path" has not been done.** Last time it was left to be decided after the resources were measured, and none of options A to D was taken. I suggest not putting it in this run either, but after gate S2 (the BIOS on the board).

**Why not in this run**
- It changes port 1's load → the miss request, the path `OOO_LSU4`'s header names as a timing risk, and right where the router is now short of wires.
- The next run is to show whether A and B close the timing. With a functional change mixed in, a failure could not be traced to its cause.
- CoreMark does not see it (8.249 unchanged: it runs in the caches). It helps memory-heavy work such as Linux: an L2 hit goes from 43 to about 28 cycles.
- It would need the whole lock-step regression and Linux's boot in simulation (about 2.6 hours), and a few hundred LUTs more, with the slices at 92 %.
- The order I have in mind: close the timing with A and B → the BIOS on the board (S2) → this improvement, with its own Vivado run → Linux on the board (step 3).

**A and B are in**
- **B**: the L2's read data from a register output instead of a mux reading the 4-entry FIFO (`CPU_L2.sv`). The pointer `f_rp`, fan-out 134 and the start of the last worst path, now drives only the L2's inside. The same to the cycle as before.
- **A**: `build_soc.sh` gives Vivado congestion settings for mmRISC-3 only (opt `Explore`, place `AltSpreadLogic_high`, route `AggressiveExplore`); mmRISC-2's build unchanged. `build3` regenerated; its tcl differs from the last one in these 3 lines only.

**Checks (all PASS)**
- The L2's bench, 6 configurations.
- The whole lock-step regression, 14 sets and 3,327 runs. On the first try 6 sets did not run, because CoreMark's build running alongside rebuilt the binaries; rerun with nothing alongside.
- With every state at zero, 1,242 runs on `OOO_CPU` identical to HEAD's output.
- CoreMark's windows unchanged at 1,211,996 / 1,212,298 cycles.
  - In the result files only the sflto build's numbers moved, because the random initialization is drawn in a new order.
- `CPU_TOP`'s DMA bench, OpenOCD's 50 checks (without and with authentication).
- The BIOS in simulation to `litex>` at 3,391,542 cycles, the same as HEAD's.
  - The BIOS carries its build date, which moves it by about a hundred cycles from build to build, so the date was fixed for the comparison.

Recorded in `Plan/OOC.md` 29.110, section 31 of `LitexSystem/docs/BRINGUP.md` (both with Japanese versions) and STRATEGY's 2.6 row; pushed to dev (286af8f), no file under Ref/. The last run's log, reports and routed checkpoint are kept outside the repository. With congestion settings the run may take longer than the last one's 4 h 28 min.

Will you run Vivado a third time (`LitexSystem\build3\gateware\build_nexys_video.bat`) ("Will run it")?
<!-- /answer -->

## 338. 2026-11-29 14:09:34 JST

```text
The Vivado run finished. Timing was met.
```

<!-- answer -->
**Claude Code's answer**

I checked that in the third Vivado run the whole chip meets every timing constraint. The CPU's 50 MHz clock went from WNS −0.443 ns last time to +0.218 ns.

| Clock | Third run | Second run |
|---|---|---|
| CPU (50 MHz) WNS | **+0.218 ns**, 0 failing | −0.443 ns, 238 failing |
| sys (100 MHz) WNS | +0.394 ns | +0.003 ns |
| Hold WHS (all) | +0.014 ns | +0.012 ns |
| Run time | **2 h 01 min** | 4 h 28 min |

**How the routing went**
- Just after placement it was +0.339 ns.
- The router's first pass met congestion again and ended at −0.365 ns.
- `AggressiveExplore` then corrected the placement from the routing's result, and the second pass reached +0.218 ns. The congestion remains, but no longer costs the timing.

**Utilization and worst paths**
- 113,157 LUTs (84.6 %), 313 block RAM tiles (85.8 %).
- Slices 94.5 %, up from 92.2 %, because `AltSpreadLogic_high` spreads the logic.
- The tightest now is the front end's branch prediction (the fetch's history → the uBTB). The L2's `f_rp`, the last worst path, is gone from the top paths.

**Warnings in the reports**
- DRC: warnings only, the same rules and counts as the second run.
- 3 critical warnings, the same as the second run: `create_clock` on nets that do not exist yet at synthesis; they are applied in implementation (the 3 clocks are in the timing report).

Recorded in section 32 of `LitexSystem/docs/BRINGUP.md`, `Plan/OOC.md` 29.111 (both with Japanese versions), STRATEGY and the READMEs; pushed to dev (9e373e2), no file under Ref/. The log and reports are kept outside the repository.

**Next is gate S2, the BIOS on the board.** Not done yet.
- **Program**: with J12 connected to this VM, `./LitexSystem/scripts/program_nexys_video.sh LitexSystem/build3/gateware/digilent_nexys_video.bit`; Vivado on Windows works too.
- **Console**: J13 (`/dev/ttyUSB0`, 115200 baud).
- **Expected**: the banner with `CPU: mmRISC-3 (RV64GC, CPU 50MHz)`, the DRAM's initialization, Memtest OK, `litex>`.
- **Then**: type `help` and `mem_speed 0x80000000 0x1000000` (mmRISC-2: write 54.3 MiB/s, read 36.3 MiB/s).

Will you program it yourself, or connect J12 and J13 to this VM and have me program it and check the UART?
<!-- /answer -->

## 339. 2026-11-29 14:23:02 JST

```text
I'll program it
```

<!-- answer -->
**Claude Code's answer**

All right, the programming and the BIOS check are yours. The steps are as I gave them last time, also in section 32 of `LitexSystem/docs/BRINGUP.md`.

**What to look at**
- The bitstream to load is `LitexSystem/build3/gateware/digilent_nexys_video.bit` (md5 `fedd34f4…`).
- The console is J13's `/dev/ttyUSB0`, 115200 baud.
- If the banner's `CPU: mmRISC-3 (RV64GC, CPU 50MHz)`, the DRAM's calibration, **Memtest OK** and **`litex>`** appear, gate S2 is passed.
- Then please type `help` and `mem_speed 0x80000000 0x1000000` too.

**If it does not work**
- Please paste the console's output as it is.
- If nothing appears, tell me whether the DONE LED is on and what happens when you press the CPU RESET button.

I added answer 338 and prompt 339 to `Doc/PROMPT.md`; not committed yet, it goes with the next record. Waiting for the result.
<!-- /answer -->

## 340. 2026-11-29 14:27:57 JST

```text

__   _ __      _  __
       / /  (_) /____ | |/_/
      / /__/ / __/ -_)>  <
     /____/_/\__/\__/_/|_|
   Build your hardware, easily!

 (c) Copyright 2012-2026 Enjoy-Digital
 (c) Copyright 2007-2015 M-Labs

 BIOS built on Nov 29 2026 09:41:53
 BIOS CRC passed (38766982)

 LiteX git sha1: 6d8a38cad

--================ SoC =================--
CPU:            mmRISC-3 (RV64GC, CPU 50MHz) @ 100MHz
BUS:            wishbone 32-bit data/32-bit addr
CSR:            32-bit data big ordering
ROM:            128.0KiB
SRAM:           8.0KiB
SDRAM:          512.0MiB 16-bit @ 800MT/s (CL-6 CWL-5)
MAIN RAM:       512.0MiB

--=========== Initialization ===========--
Ethernet init...
Local IP: 192.168.1.50
Initializing SDRAM @0x80000000...
Switching SDRAM to software control.
Read leveling:
  m0, b00: |00000000000000000000000000000000| delays: -
  m0, b01: |00000000000000000000000000000000| delays: -
  m0, b02: |00011111111111100000000000000000| delays: 08+-05
  m0, b03: |00000000000000000001111111111110| delays: 24+-05
  m0, b04: |00000000000000000000000000000000| delays: -
  m0, b05: |00000000000000000000000000000000| delays: -
  m0, b06: |00000000000000000000000000000000| delays: -
  m0, b07: |00000000000000000000000000000000| delays: -
  best: m0, b03 delays: 24+-05
  m1, b00: |00000000000000000000000000000000| delays: -
  m1, b01: |00000000000000000000000000000000| delays: -
  m1, b02: |00111111111111100000000000000000| delays: 08+-06
  m1, b03: |00000000000000000011111111111100| delays: 24+-05
  m1, b04: |00000000000000000000000000000000| delays: -
  m1, b05: |00000000000000000000000000000000| delays: -
  m1, b06: |00000000000000000000000000000000| delays: -
  m1, b07: |00000000000000000000000000000000| delays: -
  best: m1, b02 delays: 08+-06
Switching SDRAM to hardware control.
Memtest at 0x80000000 (2.0MiB)...
  Write: 0x80000000-0x80200000 2.0MiB
   Read: 0x80000000-0x80200000 2.0MiB
Memtest OK
Memspeed at 0x80000000 (Sequential, 2.0MiB)...
  Write speed: 52.9MiB/s
   Read speed: 62.5MiB/s
--================ Boot ================--
Booting from serial...
Press Q or ESC to abort boot completely.
sL5DdSMmkekro
             Cancelled

--============== Console ===============--

litex> help

LiteX BIOS, available commands:

leds                     - Set LEDs value
flush_cpu_dcache         - Flush CPU data cache
crc                      - Compute CRC32 of a part of the address space
ident                    - Identifier of the system
help                     - Print this help

sdcardboot               - Boot from SDCard
netboot                  - Boot via Ethernet (TFTP)
serialboot               - Boot from Serial (SFL)
reboot                   - Reboot
boot                     - Boot from Memory

mem_cmp                  - Compare memory content
mem_speed                - Test memory speed
mem_test                 - Test memory access
mem_copy                 - Copy address space
mem_write                - Write address space
mem_read                 - Read address space
mem_list                 - List available memory regions

sdram_mr_write           - Write SDRAM Mode Register
sdram_cal                - Calibrate SDRAM
sdram_test               - Test SDRAM
sdram_init               - Initialize SDRAM (Init + Calibration)
sdram_force_wrphase      - Force write phase
sdram_force_rdphase      - Force read phase

ping                     - Ping the given IP address
eth_dhcp                 - Get local IP address from DHCP
eth_mac_addr             - Set the MAC address
eth_remote_ip            - Set the remote IP address
eth_local_ip             - Set the local IP address
mdio_dump                - Dump MDIO registers
mdio_read                - Read MDIO register
mdio_write               - Write MDIO register

sdcard_write             - Write SDCard block
sdcard_read              - Read SDCard block
sdcard_freq              - Set SDCard clock freq
sdcard_init              - Initialize SDCard
sdcard_detect            - Detect SDCard

litex> mem_speed 0x80000000 0x1000000
Memspeed at 0x80000000 (Sequential, 16.0MiB)...
  Write speed: 54.0MiB/s
   Read speed: 70.8MiB/s
litex>
```

<!-- answer -->
**Claude Code's answer**

**Gate S2 is passed. The BIOS runs on the board with mmRISC-3, and step 2.6 is done with that.**

**What the log shows**
- **Start**: the BIOS's CRC passed; the banner is `CPU: mmRISC-3 (RV64GC, CPU 50MHz) @ 100MHz`.
- **DDR3-800 512 MiB calibration**: m0 bitslip 3 at 24 ± 5 taps, m1 bitslip 2 at 8 ± 6 taps. The same PHY as mmRISC-2, with windows about as wide.
- **Memtest OK**: 2 MiB written and read back through the D$ and the L2.
- **`litex>`**: the prompt came up and `help` answered.

**Memspeed**

| 16 MiB | Write | Read |
|---|---|---|
| mmRISC-3 | 54.0 MiB/s | **70.8 MiB/s** |
| mmRISC-2 (section 18) | 54.3 MiB/s | 36.3 MiB/s |

- The read nearly doubled, but it is not a like-for-like comparison. mmRISC-2 fetched the ROM uncached, a word at a time, so it measured the BIOS's own fetch. mmRISC-3's I$ caches the ROM too, so this figure is the memory's.
- One thing stands out. 70.8 MiB/s is about 43 CPU cycles a line. In the simulation's model a stream from the DRAM took 73.7 cycles and an L2 hit 42.7. So the board measures as fast as the model's L2 hit.
  - The model may be pessimistic for sequential accesses (consecutive accesses to the same DRAM row are fast), or the BIOS's loop may just read differently from the simulation's.
  - The pending "shorten the miss path" improvement (29.108's option A) was estimated with the simulation's figures. Before putting it in, the real cost of a miss on the board should be measured with `dramlat`, which needs rebuilding for 64 bits.

**Not yet checked on the board with mmRISC-3**
- The SD card (`sdcardboot`): the DMA's path changed from mmRISC-2's and now goes through `CPU_TOP`'s DMA port and the D$.
- Ethernet (`netboot`, `ping`).
- The debug port through JA (OpenOCD).

Recorded in section 33 of `LitexSystem/docs/BRINGUP.md`, `Plan/OOC.md` 29.112 (both with Japanese versions), STRATEGY and the READMEs; pushed to dev (03304c0), no file under Ref/.

Next, the three points above and the `dramlat` measurement on the board first ("Board checks first"), or straight on to Linux (step 3) ("Straight to Linux")?
<!-- /answer -->

## 341. 2026-11-29 14:32:18 JST

```text
Board checks first
```

<!-- answer -->
**Claude Code's answer**

I built everything for the board checks. The procedure is in section 34 of `LitexSystem/docs/BRINGUP.md` (with its Japanese version). The bitstream can stay as it is; no new Vivado run is needed. None of the board checks has been run yet.

**What I prepared** (all under `LitexSystem/build3/`)
- **`dramlat/dramlat.bin`**: the program that measures the DRAM's latency and throughput. It was written in 64 bits from the start, so it built for mmRISC-3 without changing the source. Also `dramlat.json`, to load it by TFTP.
- **`demo/demo.bin`, `boot.json`, `mm3.json`**: LiteX's demo and the boot files for the SD card and TFTP. Its content differs from mmRISC-2's `demo.bin`, so the files on the card and on the TFTP server need replacing.

**The procedure** (starting at `litex>` after CPU RESET)
1. **The DRAM measurement**: connect J13 to this VM, close minicom, then in LiteX's Python environment (`source ../mmRISC-2/LitexRocket/.venv/bin/activate`) run the following. It takes about a minute.
   ```bash
   python3 LitexSystem/scripts/run_dramlat.py LitexSystem/build3/dramlat/dramlat.bin 0x80000000 dramlat3.log
   ```
   - With minicom, it can also be run by `eth_dhcp` and `netboot dramlat.json` after step 3's copy.
2. **The SD card**: write `demo.bin` and `boot.json` into the card's root from the Mac. At `litex>`, `sdcard_init` then `sdcardboot`; success is the demo's prompt after `Liftoff!`. Then press CPU RESET with nothing else and see whether the BIOS boots from the card by itself.
3. **Ethernet**: on this VM (needs sudo):
   ```bash
   sudo mkdir -p /srv/tftp/mm3
   ```
   ```bash
   sudo cp LitexSystem/build3/demo/demo.bin LitexSystem/build3/dramlat/dramlat.bin /srv/tftp/mm3/
   ```
   ```bash
   sudo cp LitexSystem/build3/demo/mm3.json LitexSystem/build3/dramlat/dramlat.json /srv/tftp/
   ```
   Then at `litex>`: `eth_dhcp`, `ping 192.168.0.42`, `netboot mm3.json`.
4. **The debug port**: step 2.4's four cases (JTAG / cJTAG × without / with authentication) on mmRISC-3, with `openocd -f openocd/nexys_jtag.cfg -f scripts/jtag_check.tcl` and the like.

Pushed to dev (d2e181d), no file under Ref/.

Will you run the checks yourself ("I'll run them"), or connect J12, J13 and the FT2232H to this VM and have me run them from here ("Run from the VM")?
<!-- /answer -->

## 342. 2026-11-29 14:47:33 JST

```text
First, the results of No. 1.

taka@ubuntu:/media/psf/Home/Documents/CQ/RISCV/mmRISC/mmRISC-3$ source ../mmRISC-2/LitexRocket/.venv/bin/activate
(.venv) taka@ubuntu:/media/psf/Home/Documents/CQ/RISCV/mmRISC/mmRISC-3$ python3 LitexSystem/scripts/run_dramlat.py LitexSystem/build3/dramlat/dramlat.bin 0x80000000 dramlat3.log
[run_dramlat] loading dramlat.bin (4672 bytes) at 0x80000000
Executing booted program at 0x80000000

--============== Liftoff! ==============--

DRAMLAT: pointer chase and throughput from the main RAM
clock: 10000093 CPU cycles in 20000160 sys cycles (sys 100000000 Hz)
lat random        4 KB  1.99 cycles/load
lat random        8 KB  2.00 cycles/load
lat random       12 KB  1.99 cycles/load
lat random       16 KB  1.99 cycles/load
lat random       32 KB  2.00 cycles/load
lat random       64 KB  2.00 cycles/load
lat random      128 KB  2.34 cycles/load
lat random      192 KB  25.58 cycles/load
lat random      256 KB  33.49 cycles/load
lat random      384 KB  38.84 cycles/load
lat random      512 KB  40.42 cycles/load
lat random     1024 KB  59.62 cycles/load
lat random     4096 KB  60.31 cycles/load
lat random    16384 KB  60.47 cycles/load
lat random    65536 KB  60.51 cycles/load
lat linear    16384 KB  55.80 cycles/load
lat linear    65536 KB  55.84 cycles/load
bw  read      16384 KB  44.22 MiB/s  (69.00 cycles/line)
bw  write     16384 KB  54.17 MiB/s  (56.33 cycles/line)
bw  read      16384 KB  44.10 MiB/s  (69.18 cycles/line)
DRAMLAT DONE

[run_dramlat] done
(.venv) taka@ubuntu:/media/psf/Home/Documents/CQ/RISCV/mmRISC/mmRISC-3$
```

<!-- answer -->
**Claude Code's answer**

I analysed No. 1 (dramlat). **The simulation's memory model matches the board's measurement within about 1 cycle.**

**Pointer chase** (cycles a load)

| Size | Board (mmRISC-3) | Model | mmRISC-2 (board) |
|---|---|---|---|
| 4-64 KB (D$ hits) | **2.00** | | 2.12 |
| 256 KB | 33.49 | 32.50 | 11.00 |
| 512 KB (the L2's size) | **40.42** | 40.21 | |
| 4-64 MB (DRAM) | **60.3-60.5** | 61.15 | 32 |
| Sequential 16 / 64 MB | 55.8 | 61.15 | 27.9 |

**Throughput** (16 MB): read **44.2 MiB/s** (69.0 cycles a line; the model 73.7), write 54.2 MiB/s. mmRISC-2 read at 54.6 MiB/s.

**What it shows**
- **The model is confirmed.** The breakdown of a miss (29.108) and the estimate of the miss-path improvement (option A) both came from this model, so both stand.
- **mmRISC-3's slowness is in the CPU's miss path.** An L2 hit costs about 40 cycles, nearly four times mmRISC-2's 11. The DRAM adds about 20 cycles in both CPUs, no difference there. The causes are the replay, port 1's way round, and waiting for the whole line before the retry.
- **The only thing the model lacks is the DRAM's row hits.** Consecutive accesses to the same row are about 5 cycles faster on the board. That also explains the stream's 69.0 against 73.7.

**Why the BIOS's mem_speed was as fast as 70.8 MiB/s**
- The reason is the loop's shape. The BIOS loop as compiled for mmRISC-3 is "4 loads into the same register, 32 bytes an iteration".
- Added to the simulation (`gen_chase.py`'s new `bios`), it takes 37.2 cycles a line, half of dramlat's loop.
- In this shape the next line's miss is already asked for before the replay happens, so the misses overlap. In dramlat's loop they do not.
- On the board it is 43.1 cycles, a little slower than the model. My guess is that overlapping requests wait in LiteDRAM, not checked.
- Which load asks for the line on which port decides this difference, and option A's port 1 part is exactly there. To be followed in detail when option A is taken up.

Recorded in section 35 of `LitexSystem/docs/BRINGUP.md`, `Plan/OOC.md` 29.113 (both with Japanese versions) and STRATEGY; pushed to dev (20b915c), no file under Ref/.

Waiting for the results of No. 2 (the SD card) to No. 4 (the debug port).
<!-- /answer -->

## 343. 2026-11-29 15:02:20 JST

```text
No. 2, No. 3 and No. 4 were all OK on my side. Could you also run No. 2 and No. 3 — not No. 4, the debugger — from your side to check them?
```

<!-- answer -->
**Claude Code's answer**

I checked No. 2 (the SD card) and No. 3 (Ethernet) by driving the board from this VM. **Both PASS.** No. 4 (the debug port) was OK in your own check, so all the board checks planned before Linux are done.

**What was checked**

| Check | What | Result |
|---|---|---|
| 2a | `sdcard_init` then `sdcardboot`: `demo.bin` loaded from the SD card, the demo's prompt after `Liftoff!`, `help` answered | PASS |
| 2b | A reset with nothing pressed: after the serial boot's timeout the BIOS boots from the card by itself | PASS |
| 3 | `eth_dhcp` got 192.168.0.10, `ping 192.168.0.42` answered, `netboot mm3.json` started the demo | PASS |
| 3b | `netboot dramlat.json` loaded dramlat over TFTP and ran it to the end; the figures within 0.04 of No. 1 | PASS |

**Notes**
- On the script's first run, 6 of 14 items FAILed. The cause was on the script's side: the BIOS's prompt has colour codes between `litex` and `>`, so the string did not match. The log shows the board behaved correctly throughout. After the match was fixed, three runs in a row PASS.
- The SD card's DMA path changed from mmRISC-2's (it goes through `CPU_TOP`'s DMA port and the D$). This new path is confirmed on the board too.
- The script is kept as `LitexSystem/scripts/board_check.py`. After a new bitstream the same checks can be repeated with one command.

Recorded in section 36 of `LitexSystem/docs/BRINGUP.md`, `Plan/OOC.md` 29.114 (both with Japanese versions) and STRATEGY; pushed to dev (b3e4b84), no file under Ref/. The board is left at `litex>`.

**On what comes next**
I had proposed "the miss-path improvement (option A) → Linux" before, but now I think Linux should come first.
- Option A is a speed improvement and has nothing to do with correctness. It helps only Linux's speed; CoreMark does not change.
- Option A touches a timing-tight path and adds a Vivado run. The current bitstream works on the board throughout, so booting Linux on it first and flushing out the problems only the real hardware shows is the safer order.
- Option A can go in after Linux runs on the board without any loss.

Next, Linux (step 3) first ("Linux first"), or the miss-path improvement first ("Miss path first")?
<!-- /answer -->

## 344. 2026-11-29 15:11:04 JST

```text
Linux first
```

<!-- answer -->
**Claude Code's answer**

I built the files for booting Linux (step 3.1) on the board. **It has not been tried on the board yet.** The bitstream stays as it is; no Vivado run is needed.

**Reused from mmRISC-2** (mmRISC-2's Linux has run on its board)
- **The kernel**: mmRISC-2's `Image` as it is. It has the drivers for LiteUART, the SD card and Ethernet. The same kernel booted on `OOO_CPU` in step 1.8's simulation.
- **OpenSBI**: built the same way with mmRISC-2's patches.
- **BusyBox**: mmRISC-2's, with the same start-up files on top (the mounts, DHCP on eth0, the console's shell).

**New this time**
- **`LitexSystem/software/boot/mmrisc3_nexys.dts`**: the device tree for the Nexys Video. What differs from the Arty: 512 MiB of memory, LiteX's clock at 100 MHz, mmRISC-3's caches and TLBs, 2 performance counters. The peripherals' addresses and interrupt numbers were checked against `build3/csr.csv` and are the same as the Arty's.
- **`LitexSystem/scripts/build_linux.sh`**: makes two OpenSBI images, one with the root file system on the SD card's second partition and one with it in an initramfs in memory (no card needed). It also writes the JSONs for TFTP.
- **`LitexSystem/scripts/linux_check.py`**: drives the boot from this VM over J13. At the shell it checks `uname`, the CPU's information, the memory size, ping and mounting the SD card, then goes back to `litex>` with `reboot`.

**The order of the boot tries**
1. **A**: the kernel and the initramfs loaded by TFTP. Without the card, it checks the CPU, the MMU, the interrupts, the UART and Ethernet.
2. **B**: the kernel by TFTP, the root file system from the card. Needs a card with mmRISC-2's two partitions.
3. **C (the gate)**: everything booted from the card.

Recorded in section 37 of `LitexSystem/docs/BRINGUP.md`, `Plan/OOC.md` 29.115 (both with Japanese versions) and STRATEGY; pushed to dev (93fd880), no file under Ref/.

Copying to the TFTP server needs sudo, so could you run these two lines on this VM?
```bash
sudo cp LitexSystem/build3/linux/{Image,fw_jump.bin,fw_jump_initrd.bin,initrd.cpio.gz} /srv/tftp/mm3/
```
```bash
sudo cp LitexSystem/build3/linux/{mm3linux.json,mm3linux_sd.json} /srv/tftp/
```
Once they are copied, I will run A's boot check from here. Have you copied them ("Copied")?
<!-- /answer -->

## 345. 2026-11-29 15:27:33 JST

```text
Copied
```

<!-- answer -->
**Claude Code's answer**

I checked the files you copied. The four files on the TFTP server (`Image`, `fw_jump.bin`, `fw_jump_initrd.bin`, `initrd.cpio.gz`) all have the same md5 as the ones built.

But I have not started the Linux boot (A) yet, because minicom (`minicom -D /dev/ttyUSB0`, PID 331814) still has J13's UART (`/dev/ttyUSB0`) open. If two programs read the same port at once, each received character reaches only one of them and the log has gaps. I left minicom running as it is.

Could you close minicom (Ctrl-A, X)? Once it is closed, `linux_check.py` loads the initramfs from TFTP and runs the boot to BusyBox's shell and the checks on the shell.

Have you closed minicom ("Closed")?
<!-- /answer -->

## 346. 2026-11-29 15:28:28 JST

```text
Closed
```

<!-- answer -->
**Claude Code's answer**

**Linux booted to BusyBox's shell on mmRISC-3 on the board (step 3.1 A).** Neither the hardware nor mmRISC-2's kernel was changed, and it booted at the first try.

**How the boot went**
- **The BIOS**: loaded the initramfs, the kernel and OpenSBI by TFTP. The 15 MB kernel takes about 2 minutes to load.
- **OpenSBI v1.9**: sees the board name `mmRISC-3 on Digilent Nexys Video`, the timer at 500 kHz, 2 performance counters and Sstc.
- **Linux 7.2**: init (the first user process) ran 2.4 seconds after the start, and the shell's prompt came after an IP address was obtained by DHCP.

**Checks on the shell** (all PASS)

| Check | Result |
|---|---|
| `uname -a` | `riscv64 GNU/Linux` |
| `/proc/cpuinfo` | the ISA string includes Zba/Zbb/Zbc/Zbs, `mmu: sv39`, `uarch: mmrisc,mmrisc-3` |
| `free` | 500,672 KB in total |
| Interrupts | the timer, the UART, Ethernet, the SD card, the PMU |
| Network | 192.168.0.10 obtained; `ping` of the TFTP server answers `is alive!` |
| SD card | the 28.8 GiB card and its two partitions seen; the FAT partition read |
| `reboot` | LiteX's reset restarted the BIOS from the beginning, back to `litex>` |

**Fixes to the check script**
- On the first and second runs some items FAILed, both times from `linux_check.py`'s side; Linux behaved correctly.
  - First run: while waiting for the boot messages one by one it read past the next message, missing OpenSBI's, Linux's and the shell's start. It now checks the whole boot log at once.
  - Second run: this BusyBox's `ping` has no `-c` option, so only the ping item FAILed.
- After the fixes the third run PASSes every item.

**About the card's second partition**
- Looking inside, it holds a whole other distribution, not BusyBox (`/bin/7z` is there, `/etc/inittab` is not).
- I only mounted it read-only, but because it had not been unmounted cleanly before, the kernel replayed its journal on mounting. That replay is the only write made to the card.

Recorded in section 38 of `LitexSystem/docs/BRINGUP.md`, `Plan/OOC.md` 29.116 (both with Japanese versions), STRATEGY and the READMEs; pushed to dev (b770be3), no file under Ref/.

**Next (B and C)**
- To use the root file system from the card, BusyBox has to be on the second partition.
- It is written with mmRISC-2's `scripts/sd_rootfs.sh`, which needs sudo, with the card in a reader on this VM.
- For C, `Image`, `fw_jump.bin` and `boot.json` also go on the first partition, written from the Mac.

The steps depend on whether the card's present contents are to be kept. Will you prepare a new card ("Write a new card"), or may the present card's second partition be overwritten ("Overwrite this one")?
<!-- /answer -->

## 347. 2026-11-29 15:50:50 JST

```text
Overwrite this one
```

<!-- answer -->
**Claude Code's answer**

`linux_check.py` now checks that the root is mounted read-write from the card and writes a file there. Waiting for the card preparation to finish.
<!-- /answer -->

## 348. 2026-11-29 16:26:39 JST

```text
What is the situation now?
```

<!-- answer -->
**Claude Code's answer**

The SD card's preparation is still under way.

**Done so far**
- Linux (the initramfs version) booted from the BIOS by TFTP up to the shell (about 15:56).
- The card's second partition was mounted read-write. 4.08 GB of its 4.7 GB (91 %) is in use, and it holds a whole distribution that looks like Debian.

**Running now**
- Everything on the second partition except `lost+found` is being deleted. At 16:27 about 30 minutes have passed and it has not ended.
- It takes long because 4 GB of files are deleted one by one; the CPU is at 50 MHz and the card is reached through LiteX's SD controller.
- Meanwhile the shell is busy with the deletion, so how much is left cannot be seen from outside.
- The wait for the deletion is capped at 60 minutes, so about 30 more minutes can be waited.

**What follows** (each short once the deletion ends)
1. The running BusyBox root (about 1 MB) is copied onto the second partition.
2. The first partition's present files are moved into `old/` (nothing deleted). Then `Image`, `fw_jump.bin` and `boot.json` are fetched by TFTP and their md5s checked.
3. `reboot` back to `litex>`.
4. Then B (the kernel by TFTP, the root on the card) and C (everything from the card = step 3.1's gate).

**What I am watching for**
Past 60 minutes the script would send the next commands without waiting for the deletion to end. They would run in order after the deletion, so the card would not be damaged, but the checks' results would be out of step and show FAIL. In that case I would read the log and redo it if needed.

I will report when it is done.
<!-- /answer -->

## 349. 2026-11-29 16:30:07 JST

```text
I have to step away now and want to power the FPGA board OFF, so I want to suspend the current work for now. (After that, next I want to write the SD card from the Mac and continue the checks.)
```

<!-- answer -->
**Claude Code's answer**

You may power the board off. The work is suspended and its state recorded.

**What happened before stopping**
- While waiting for the second partition's deletion, the board's UART console stopped answering. Ctrl-C or Enter got nothing back, not even the echo of the characters typed.
- Linux itself was still running.
  - `ping 192.168.0.10` from this VM answered all three times.
  - Halting the CPU through the debug port (JTAG) showed the kernel in its idle loop, with the timer advancing.
- It runs but only the console is silent, so I suspect the UART's path under Linux (a lost interrupt or the like). **Recorded as an open problem.**
- How to look next time: BusyBox has `telnetd`, so with a shell over the network ready, the UART's state can be read from inside even when the console is silent.

**The card's state when powered off**
- The first partition is untouched; it was never mounted this time.
- The second partition was mounted, with the deletion part way. ext4's journal covers it, and it is to be rewritten anyway, so no problem.
- Whether the deletion finished could not be checked, since the console was silent.

**Next time: writing the card from the Mac**
A layout the Mac alone can write is ready in `LitexSystem/build3/linux/sdcard_initrd/`.
- It holds `Image`, `fw_jump_initrd.bin`, `initrd.cpio.gz` and a `boot.json` that loads those three.
- The root file system is put in RAM, so the second partition is not used. It still meets step 3.1's gate "boots to BusyBox from J3".

The steps on the Mac. `<name>` is the volume name of the card's first partition. The present files are moved into `old/` and kept.
```bash
cd /Volumes/<name> && mkdir -p old && mv Image boot.json demo.bin opensbi.bin rootfs.cpio rv32.dtb old/ 2>/dev/null
```
```bash
cp ~/Documents/CQ/RISCV/mmRISC/mmRISC-3/LitexSystem/build3/linux/sdcard_initrd/* /Volumes/<name>/ && sync
```
```bash
md5 /Volumes/<name>/{Image,fw_jump_initrd.bin,initrd.cpio.gz,boot.json}
```
The md5s should begin `Image` 1d886448, `fw_jump_initrd.bin` 00fe6528, `initrd.cpio.gz` cc86ed6e, `boot.json` 5f7377e8. Once written, put the card back in J3, power the board on, and tell me with minicom closed. I will then run C's boot check with `linux_check.py` from here.

Recorded in section 39 of `LitexSystem/docs/BRINGUP.md`, `Plan/OOC.md` 29.117 (both with Japanese versions). The steps are in BRINGUP too. Pushed to dev (a9d23a5), no file under Ref/.
<!-- /answer -->

## 350. 2026-11-29 20:01:16 JST

```text
I have set up the board.
```

<!-- answer -->
**Claude Code's answer**

**Step 3.1's gate is passed. Linux boots from the SD card in J3 to BusyBox's shell.** The root file system is in an initramfs loaded from the card (in RAM).

**What I did first**
After the power came back, the FPGA was running Digilent's demo from its flash, since the bitstream is lost at power-off. So I loaded section 32's bitstream again from this VM over J12. J13's UART had changed its number to `/dev/ttyUSB2`, but the scripts find it by name, so they worked as they were.

**What was confirmed**
- **The boot by itself**: with nothing pressed after the load, the BIOS booted Linux from the card's `boot.json` on its own. When the script started, the shell was already there.
- **The boot by `sdcardboot`**: the shell came 15 seconds after the command. With TFTP it took about 2 minutes, so the card is much faster.
- **The card's files**: the md5s of the 4 files all match the ones copied on the Mac.
- **Others**: `uname`, the CPU's information, the memory size, writing and reading back a file on the root, and `reboot` back to `litex>` all PASS.

**There were 2 FAILs, neither of them mmRISC-3's problem**
- **Ethernet**: there was no link. The PHY's registers show the link down and no partner. In the BIOS too DHCP and ARP fail, so it is the cable or the switch port. The same Ethernet worked in this evening's boot (A).
- **Where the root is**: this card layout puts the root in RAM by design, but the script FAILed it as "not on the card's second partition". It now decides the root's place from the kernel's command line.

**What is still left**
- The layout with the root on the card's second partition (ext4) is not done yet. The second partition is still part way through its deletion.
- Last time's silent console did not appear this time. But it ran only a short while, so it stays open.

Recorded in section 40 of `LitexSystem/docs/BRINGUP.md`, `Plan/OOC.md` 29.118 (both with Japanese versions), STRATEGY and the READMEs; pushed to dev (5366646), no file under Ref/.

Could you check the Ethernet cable? Once it is connected, I will run the check again for a full PASS. Have you connected the cable ("Cable connected"), or skip Ethernet this time ("Skip Ethernet")?
<!-- /answer -->

## 351. 2026-11-29 20:47:04 JST

```text
Cable connected
```

<!-- answer -->
**Claude Code's answer**

With the cable connected, the rerun gave **all 14 checks PASS.** So step 3.1's gate is passed with every check in place.

**Results**
- **Boot**: BusyBox's shell came 6 seconds after `sdcardboot`.
  - Last time it was 15 seconds, but about 9 of them were DHCP retrying three times with no link.
  - Loading from the card (16.5 MB) takes about 3 seconds, about 40 times as fast as the BIOS's TFTP (about 2 minutes). I wrote "about 8 times" last time, which was wrong; the record is corrected.
- **Ethernet**: 192.168.0.10 obtained by DHCP, and `ping` of the TFTP server answered `is alive!`. No errors in the received packets.
- **The root**: as the kernel's command line asks, the initramfs in RAM. A file could be written and read back, and `reboot` went back to `litex>`.
- **The second partition** (only looked into): just `lost+found`, `usr` and `var` were left. The deletion before stopping last time had nearly finished.

Recorded in section 41 of `LitexSystem/docs/BRINGUP.md`, `Plan/OOC.md` 29.119 (both with Japanese versions) and STRATEGY; pushed to dev (98ffa41), no file under Ref/.

**What could come next**
- **CoreMark on the board**: the top goal of this project. Linux boots from the card and the network works, so we are at the point of running CoreMark on the board and taking the real number.
  - The TFTP server has CoreMark binaries built for mmRISC-2.
  - Gate S3's target is 7.8 or more on the board.
- **Looking into the silent console**: a problem to clear before long runs (Debian, the stress test).
  - It did not appear this time, so it would start from reproducing it. With BusyBox's `telnetd`, it could be looked into from inside through a shell over the network.

My recommendation is to take CoreMark's real number first. If the silence appears during CoreMark, it can be looked into then.

Next, run CoreMark on the board ("CoreMark on board"), or look into the silent console first ("Console silence")?
<!-- /answer -->

## 352. 2026-11-29 20:53:21 JST

```text
CoreMark on board
```

<!-- answer -->
**Claude Code's answer**

CoreMark for Linux is ready, but **it has not been measured on the board yet.** It stopped at moving the binaries to the board.

**What I prepared**
- **`LitexSystem/software/bench/build_coremark.sh`** (new): builds under the same conditions as the simulation's 8.249: Debian 13's gcc 14, `-O2`, `-march=rv64imafdc_zba_zbb_zbs_zicond`. The difference is that it is for Linux (CoreMark's standard POSIX port), not bare metal.
  - `coremark_o2_zbsc`: the same build as 8.249.
  - `coremark_sflto_zbsc`: the most optimized build (`-O3` and so on plus `-flto`).
  - Both were run under qemu and print "Correct operation validated".
- For comparison, mmRISC-2's build (gcc 13, rv64gc, `-O2`; the one that gave 2.794 on mmRISC-2) runs on the same board too. It is already on the TFTP server.
- **`LitexSystem/scripts/coremark_board.py`** (new): runs the following by itself.
  1. Boots Linux from the SD card.
  2. Fetches the 3 binaries into `/tmp` and runs them in turn.
  3. Checks each result is correct (validated) and computes CoreMark/MHz.
  4. Finally `reboot`.

**Why it stopped**
At first I set up an HTTP server on this VM for the board's `wget` to fetch from, but the connection timed out. This VM's firewall (ufw) seems to let TFTP through but not other ports. I left the firewall's settings alone and changed the script to fetch by TFTP. The board stayed healthy meanwhile, and its console answers.

Copying to the TFTP server needs sudo, so could you run this on this VM?
```bash
sudo cp LitexSystem/build3/bench/coremark_o2_zbsc LitexSystem/build3/bench/coremark_sflto_zbsc /srv/tftp/mm3/
```
Once copied, I will run CoreMark from here. Have you copied them ("Copied")?
<!-- /answer -->

## 353. 2026-11-29 21:05:58 JST

```text
Copied
```

<!-- answer -->
**Claude Code's answer**

**CoreMark measured under Linux on the board is 8.189 CoreMark/MHz.** It is above gate S3's target of 7.8. The measurement used the same bitstream that runs Linux.

| Build | CoreMark/MHz (50 MHz) | To compare |
|---|---|---|
| gcc 14, `-O2`, Zba/Zbb/Zbs/Zicond (the same build as the simulation) | **8.189** | simulation 8.249 (−0.7 %) |
| gcc 14, `-O3 … -flto` (the strongest optimization) | **8.824** | |
| mmRISC-2's own binary (gcc 13, rv64gc, `-O2`) | **6.736** | mmRISC-2's board 2.794 |

All three ran 6,000 iterations (13.6 to 17.8 seconds) and print "Correct operation validated".

**What it shows**
- **The difference from the simulation is 0.7 %.** The simulation measures only the timed part on bare metal, while the board runs a process under Linux, which adds the kernel's timer interrupts and the like. The difference stays at that size, so the simulation's model of the core, the caches and the memory holds on the board as it is.
- **Against mmRISC-2**: even mmRISC-2's binary as it is runs 2.41 times as fast per MHz. With the compiler and extensions mmRISC-3 was tuned for, 2.93 times.

**What happened on the way**
At first I tried handing the binaries over by HTTP from this VM, but the VM's firewall stopped it. So I changed to fetching them from the TFTP server you copied them to, and measured that way. The firewall's settings were not changed.

**New files**
- `LitexSystem/software/bench/build_coremark.sh`: builds CoreMark with Debian's gcc 14.
- `LitexSystem/scripts/coremark_board.py`: boots Linux from the card, runs the CoreMarks in turn, and returns with `reboot`.

Recorded in section 42 of `LitexSystem/docs/BRINGUP.md`, `Plan/OOC.md` 29.120 (both with Japanese versions) and STRATEGY. The README's goal table has a new column with mmRISC-3's board number. Pushed to dev (a5dbfc9), no file under Ref/.

**What is left for gate S3**
The 120-minute stress test, loading the memory, Ethernet and the SD card at once. If the silent console seen before comes back, I think it will be during this long run.

Next, go on to preparing the stress test ("Stress test next"), or stop here for now ("Not now")?
<!-- /answer -->

## 354. 2026-11-29 21:11:39 JST

```text
Stress test next
```

<!-- answer -->
**Claude Code's answer**

A 10-minute trial is running first (with the wait for the random generator's seeding, about 20 minutes in all). I will continue once it is done.
<!-- /answer -->

## 355. 2026-11-29 21:40:17 JST

```text
What is the situation now?
```

<!-- answer -->
**Claude Code's answer**

The 10-minute trial is over. **There was not a single data error, but the board was stopped for about 24 minutes in the middle.** Until this is understood, gate S3's 120-minute run is held.

**The trial's results**

| Check | Rounds | OK | NG |
|---|---|---|---|
| Memory (64 MB) | 12 | 12 | 0 |
| SD card (2 MB written and read back) | 20 | 20 | 0 |
| Network (a 15 MB TFTP transfer) | 3 | 2 | 1 (timeout) |

No kernel warning was printed. The one network NG is a timeout caused by the stop below.

**What happened on the way**
- From about 21:17, when the trial started, the console stopped answering. Unlike last time, the network did not answer either (neither ping nor telnet got through).
- Looking at the CPU by JTAG at about 21:40, the kernel was going round inside the timer interrupt's handling with interrupts masked. The next timer was not set.
  - It looks as if it tried to catch up on delayed timer ticks and could not get out of that loop.
  - Why it fell behind, and why it could not get out, are not known yet.
- About a minute after that JTAG look, at 21:41, the board came back by itself. It printed the trial's results and `reboot` worked normally. The board's clock had advanced correctly.
- Whether stopping and resuming by JTAG triggered the recovery is not known.

**Where I suspect**
- mmRISC-2 passed the same stress test for 240 minutes with the same kernel. I think mmRISC-3's timer hardware should be suspected before the software.
  - The candidates: the `time` CSR, Sstc's `stimecmp`, raising and delivering the timer interrupt (STIP), and the CLINT's `mtime` through the crossing.
- Last time's silent console (about 16:40) is probably the same kind of problem.

Recorded in section 43 of `LitexSystem/docs/BRINGUP.md`, `Plan/OOC.md` 29.121 (both with Japanese versions) and STRATEGY. Including the new `LitexSystem/scripts/stress_board.py`, pushed to dev (1016124). No file under Ref/. The board is at `litex>`.

Look into the stop's cause from the timer path ("Look into it"), or run the 120 minutes once first ("Run 120 min anyway")?
<!-- /answer -->

## 356. 2026-11-29 21:53:40 JST

```text
Look into it
```

<!-- answer -->
**Claude Code's answer**

I have paused just after starting the investigation.

**What is known so far**
- The kernel's timer setting is the periodic tick (`HZ_PERIODIC`, `HZ=100`, no high-resolution timers). So the `tick_handle_periodic` it was stuck in is not an unusual path but the normal tick handling itself.
- This loop exits once the next tick's time is later than the present time. That it could not exit for 24 minutes means either the next time never caught up with the present, or one turn of the processing took 10 ms or more.
- To tell which, I wrote `LitexSystem/scripts/tick_probe.tcl`. During a stop it reads these values by JTAG every few seconds and compares which advance and how:
  - the `time` CSR and `stimecmp`
  - `jiffies`
  - `tick_next_period`
  - the timer's `next_event` and `retries`
- The kernel has no debug information, so the variables' addresses are given directly from the symbol table.

**An apology**
When I opened the UART to check the probe's addresses on a normally running Linux, it collided with minicom (opened about a minute before). My script had already sent `Ctrl-U`, Enter and `reboot` to the board's Linux shell. If you were working at the shell, the reboot may have interrupted it. I am sorry. I am not touching the UART now.

**What comes next**
1. Run the stress test again to reproduce the stop.
2. Measure with `tick_probe.tcl` during the stop.
3. From the result, narrow down whether the cause is in the hardware (`time`, `stimecmp`, the timer interrupt) or the processing is too heavy.

Reproducing needs the UART. If you close minicom I will go ahead ("Minicom closed"). Or will you drive the board yourself ("I'll drive it")?
<!-- /answer -->

## 357. 2026-11-29 21:57:38 JST

```text
Minicom closed
```

<!-- answer -->
**Claude Code's answer**

**The freeze's cause is found. Inside the CPU, one load instruction had stopped without completing.**

**The state at the captured moment** (23:41, about 6 minutes after the stress test began)
- The CPU had not stopped; it was in the "running" state.
- What could not go on was an ordinary memory read, `lw t0,256(a0)`, in the kernel's `__fstate_restore`, part of switching tasks.
- Interrupts were masked then, and the timer interrupt was pending, 5.9 seconds late.
- Sending one halt request and resuming made the load run again and complete. The kernel caught up on its delayed ticks and went back to normal.

**It explains every observation so far**
- When an issued load stops at the ROB's head, by the CPU's design not even an interrupt can flush it. Only a debug halt request can flush the pipeline.
- The board recovering "by itself" after the earlier JTAG looks was my operations acting as halt requests. OpenOCD halts the hart for a moment when it connects, and that was fixing it.
- I take the cause to be a fault in the D$'s miss handling (`OOO_LSU4` and `OOO_DMISS2`): I think the event that should wake a waiting load gets lost under the mixed load, which is the SD card's DMA through the D$, the network, and the memory streams.
- `OOO_DMISS2` serves DMA before the core's own misses. The lock-step regression never ran DMA and the core's misses at the same time.

**A problem from my own work, found on the way**
- When OpenOCD connects it sets the bits `dcsr.ebreakm/s/u`, and does not clear them when it exits.
- So booting Linux after using OpenOCD without a reset halts the hart at OpenSBI's semihosting check at boot (`ebreak`). Once the boot actually stopped before OpenSBI's banner.
- As a measure, I reset before booting Linux after an OpenOCD session. Since reloading the FPGA I use only a dedicated script that does not halt.

**New tools**
- `LitexSystem/scripts/hang_dpc.tcl` and `LitexSystem/openocd/nexys_jtag_raw.cfg`: drive the debug module directly, without OpenOCD's usual connect (examine). They capture the stopped moment's state without halting the hart from here.
- Also `tick_probe.tcl`, `tick_watch.tcl`, `board_shell.py`.

Recorded in section 44 of `LitexSystem/docs/BRINGUP.md`, `Plan/OOC.md` 29.122 (both with Japanese versions) and STRATEGY; pushed to dev (955a48f), no file under Ref/. **The fault is not fixed yet.** On the board the 60-minute stress test is still running, and it goes back to `litex>` by itself when done.

**How to go on**
- **A simulation bench**: in `CPU_TOP`, make the core load and store at the same time on the same lines that DMA is reading and writing. Finding and fixing the cause needs this in the end, so I recommend it. Once fixed, the whole regression, then a Vivado run.
- **Isolating on the board**: run the stress test's jobs (SD card, network, memory) one at a time and see which one sets it off. Each takes about 30 minutes.

Next, build the simulation bench ("Simulation bench"), or isolate on the board first ("Board isolation")?
<!-- /answer -->

## 358. 2026-11-30 00:21:10 JST

```text
For reasons of my own work I have powered the board off for now.
Please go ahead with the simulation bench and the regression.
```

<!-- answer -->**Claude Code's answer**

I built a stress bench in simulation, fixed a bug it found, and finished the regression. **But the cause of the board's freeze (a cacheable load that stops) is not reproduced in simulation yet.**

**The bench I built (`SIM/STRESS`, new)**
- On `CPU_TOP` it runs a self-checking program and DMA at the same time.
- The program comes in two kinds, M-mode and S-mode (Sv39). It includes streams over three times the cache, uncached reads, atomics, `cbo.zero`, FP, a context switch's FP save and restore, and the timer's interrupt.
- The DMA reads lines the core uses and also writes lines the core reads.
- So that a stop is not missed, "the ROB's head not moving for 3,000 cycles" also counts as a failure.
- 100 runs, about 1.8 billion cycles, and this stall never happened.

**The bug found and fixed**
- **What happened**: a load to a device (uncached) could be cancelled by an interrupt after it had sent its read to the device.
  - The cancelled load runs again after the interrupt, so it reads the device twice.
  - The first read's late answer is taken by the next device load that went into the same LQ entry, which gets a wrong value.
- **Cause**: `ns_busy`, which holds off interrupts, covered only instructions known at decode to need special care. Whether a load goes to a device is known only when it runs, so these were left out.
- **Effect on the board**: the UART, Ethernet and SD card drivers read their registers this way, so data could be lost or wrong values read. The earlier silent console is likely explained by this.
- **Fix**: `uc_hold` in `OOO_LSU4` makes interrupts and halt requests wait from the device read's issue until that load commits.
  - The first version missed the very cycle of the issue and still failed 2 of 8 seeds. The fix covers that cycle too.
  - That cycle is decided from flip-flops only, so the interrupt decision's path gets no longer, since the last Vivado run's slack was only 0.218 ns.
- **Result**: with the same bench and seeds, the RTL before the fix failed 7 of 8 seeds and the fix passed all 8.

**Regression (all PASS)**
- The same results as HEAD: lint warnings (the same 31), lock-step 14 sets 3,277 runs, CoreMark (still 8.249), the cycle at which the BIOS reaches `litex>` (3,391,542).
- With every internal state zeroed and compared with HEAD, 6 of 7 sets are identical. The only difference is one run in the debugger's set, 26 cycles longer: a halt request waited for a device load to commit, an intended change.
- Also PASS: Linux's boot (lock-step), the stress bench 16 seeds, `SIM/TOP`, OpenOCD 50+50 checks, `SIM/L2`.

**On the cause of the board's freeze**
This bug does not explain the stopped cacheable load: a late answer completes only an entry marked as a device load. Whether the freeze is fixed must be checked with a new bitstream.

Recorded in `LitexSystem/docs/BRINGUP.md` section 45, `Plan/OOC.md` 29.123, `SIM/STRESS/README.md` (all with Japanese versions), UARCH and STRATEGY. Pushed to dev (b65cd88), no file under Ref/.

**Next**
A bitstream with the fix is needed. `build3` reads the repository's RTL directly, so just run `LitexSystem\build3\gateware\build_nexys_video.bat` with nothing regenerated. The last reports are saved. On the board, I plan to rerun the stress test with `hang_dpc.tcl` watching.

Will you run Vivado ("Will run it"), or shall I first go on trying to reproduce it in simulation ("Keep simulating")?
<!-- /answer -->

## 359. 2026-11-30 17:05:21 JST

```text
I ran Vivado.
```

<!-- answer -->**Claude Code's answer**

I checked the Vivado results. **Routing finished, but the CPU clock (50 MHz) misses timing by 0.553 ns.** 175 endpoints fail (TNS −33.430 ns); last time it met with WNS +0.218 ns. The bitstream was written, but I have not loaded it on the board.

**The failing paths are not the fix's**
- All ten reported paths are the front end's loop that decides the next PC (fetch decoder → the I$'s answer → predecode → micro-BTB).
- 18–21 logic levels, about 82 % of the delay in routing.
- The same family as last time's worst path (+0.218 ns).
- `uc_hold` added two flip-flops and a few LUTs, and its path is not among the failing ones.

**Why it got 0.77 ns worse than last time**
- The change is a few gates, but synthesis moved logic across the stage boundaries: +420 LUTs in the core overall.
- So the placement changed a lot. Right after placement it was −1.377 ns this time against +0.339 ns last time.
- At 94.5 % of the slices both runs hit routing congestion. The result spreads by about ±0.8 ns, and I think last time's +0.218 ns was a good draw.

**If this bitstream is used**
- The miss is at the worst condition (highest temperature, lowest voltage), so on a board at room temperature it usually works.
- But it cannot be used for gate S3, and if a fault shows up with it, timing and logic cannot be told apart.

Recorded in `LitexSystem/docs/BRINGUP.md` section 46 and `Plan/OOC.md` 29.124 (both with Japanese versions) and STRATEGY. Pushed to dev (b93f201), no file under Ref/. The reports are kept in the scratchpad's `gw4`.

**Candidate ways on**
1. **Try the board with this bitstream**: go ahead, as a diagnostic, with checking that the fix stops the console from freezing and with watching for the stuck load.
2. **Run Vivado again**: change the placement directive for a bitstream that meets timing (about 3.5 hours). If chosen, I prepare `build3`'s settings.

A margin that does not depend on the draw needs a shorter next-PC loop in the front end, the root measure. But CoreMark must be measured again, so I see it as a later task.

Try the board with this bitstream ("Board run now"), or run Vivado again first ("Rerun Vivado")?
<!-- /answer -->

## 360. 2026-11-30 17:15:43 JST

```text
In the current synthesis, did we put in measures against routing congestion?
```

<!-- answer -->**Claude Code's answer**

They are in, **but only in the placement and routing steps; nothing is in the synthesis step.** This run also used those settings as they were.

**The measures in** (29.110, from the run that last met timing)
- Actually in `build3`'s tcl:
  - `opt_design -directive Explore`
  - `place_design -directive AltSpreadLogic_high` (spreads logic to reduce congestion)
  - `route_design -directive AggressiveExplore`
  - `phys_opt_design -directive AggressiveExplore` (twice: after placement and after routing)
- In the RTL, the L2's R channel comes out of registers (cutting the source of long routes).

**The measures not in**
- Synthesis is still `synth_design -directive default`. The congestion-oriented `AlternateRoutability` (fewer MUXF7/F8 and CARRYs) is not used. After this run's placement there are 3,547 MUXF7 and 1,029 MUXF8.
- No constraints placing logic in given regions (pblocks), and no keeping of hierarchy (`keep_hierarchy`). Synthesis "moving logic across stages for a change of a few gates" this time is because the latter is missing.

**How bad the congestion is**
- About the same as last time: north and east in 16x16 regions, routing peaks of 90–93 %. Both runs gave the warning that the router put finishing the routing ahead of timing because of congestion (Route 35-447).
- This run got worse not because congestion grew, but because the front end's loop was placed badly. The failing path has a 3.08 ns route crossing 67 columns of the chip and a 2.17 ns one.
- `AltSpreadLogic_high` reduces congestion by spreading logic, which can also stretch loops like this one that should stay compact.

**What can be tried next**
- LiteX has `--vivado-synth-directive`, but `build_soc.sh` does not pass it yet.
- Adding `SYNTH_DIR`, setting synthesis to `AlternateRoutability`, and regenerating `build3` is the synthesis-side measure not yet tried.
- Adding `keep_hierarchy` to the front end as well may damp swings across stages like this one, at the cost of less room to optimize.

This turn's only change is the addition to `Doc/PROMPT.md`, not committed yet.

Shall I add the synthesis-side measure and prepare `build3` for a rerun ("Yes, prepare it"), or try the board with the current bitstream first ("Board run first")?
<!-- /answer -->

## 361. 2026-11-30 17:18:41 JST

```text
Yes, prepare it
```

<!-- answer -->**Claude Code's answer**

I remade `build3` with a setting that avoids routing congestion in synthesis too. The fifth Vivado run is, as usual, just running `LitexSystem\build3\gateware\build_nexys_video.bat`.

**What changed**
- [build_soc.sh](LitexSystem/scripts/build_soc.sh) now passes LiteX's `--vivado-synth-directive`, changeable by `SYNTH_DIR`.
- mmRISC-3's default is `AlternateRoutability`: synthesis uses fewer MUXF7/F8 and CARRY4, which eases routing. The last design had 3,547 MUXF7, 1,029 MUXF8 and 2,700 CARRY4.
- mmRISC-2's build stays `default`.

**Checks on the remade `build3`**
- Remade with the BIOS's date pinned to the last one.
- The tcl differs from last time in one line: `synth_design -directive AlternateRoutability`.
- The SoC's Verilog is the same code; only the header's date and the order of the hierarchy-list comment differ.
- The BIOS, the ROM and SRAM init values, `.xdc` and `.bat` are byte-identical.
- The RTL is the repository's, with the `uc_hold` fix.

**What I did not put in this time**
`keep_hierarchy` on the front end is not in. The last worst path runs through logic synthesis moved into `u_icache`'s hierarchy, so fixing the hierarchy could make that path longer instead. To check one change at a time, I kept it as the next move if this run does not meet.

The −0.553 ns bitstream is saved at `/tmp/claude-1001/-media-psf-Home-Documents-CQ-RISCV-mmRISC-mmRISC-3/ddf026d1-6071-4c66-889b-a5187e347f13/scratchpad/gw4/digilent_nexys_video.bit`. The one in `build3` is overwritten by the next run.

Recorded in `LitexSystem/docs/BRINGUP.md` section 47, `Plan/OOC.md` 29.125 (both with Japanese versions) and STRATEGY. Pushed to dev (f88cc30), no file under Ref/.

Will you run the fifth Vivado ("Will run it"), or try the board first with the saved bitstream ("Board run first")?
<!-- /answer -->

## 362. 2026-11-30 19:01:45 JST

```text
The Vivado run finished. WNS became positive; it seems to have worked.
```

<!-- answer -->**Claude Code's answer**

As you say, it worked. **The fifth run meets timing on every clock.** It also took 1 h 30 min, much shorter than last time's 4 hours.

| | Third | Fourth | **Fifth** |
| --- | --- | --- | --- |
| Synthesis directive | default | default | **AlternateRoutability** |
| CPU clock WNS | +0.218 | −0.553 | **+0.193** |
| sys 100 MHz WNS | +0.394 | +0.022 | +0.147 |
| WHS | +0.014 | +0.005 | +0.012 |
| WNS right after placement | +0.339 | −1.377 | −0.160 |
| Routing time | 1 h 18 min | 2 h 49 min | **48 min** |
| MUXF7 / MUXF8 | — | 3,547 / 1,029 | **96 / 24** |

(in ns)

**What worked**
- Synthesis now builds wide multiplexers from LUTs instead of MUXF7/F8, and uses fewer carry chains. That costs about 590 more LUTs; slice use stays at 94.7 %.
- The congestion itself remains: still 16x16 regions after placement, and the routing congestion warning came. Still, the timing right after placement was 1.2 ns better than last time, and routing took under a third of the time.
- The front end's loop that failed last time (fetch → micro-BTB) is at +0.380 ns this time.
- But it is one result against a spread of about ±0.8 ns, so this margin may not stay when the RTL changes later.

**The worst paths now**
- CPU clock: ALU 3's write-back → the PRF's write port, +0.193 ns.
- Next, the L2's state → its data RAM's address, +0.361 ns.
- sys clock: the CPU's bus bridge → the SRAM, +0.147 ns.

Recorded in `LitexSystem/docs/BRINGUP.md` section 48 and `Plan/OOC.md` 29.126 (both with Japanese versions) and STRATEGY. Pushed to dev (d694f27), no file under Ref/. The reports and the bitstream (md5 `6e9db79e...`) are also kept in the scratchpad's `gw5`.

**Next, check the board with this bitstream**
1. First the BIOS and Linux's boot.
2. Then the stress test again with `hang_dpc.tcl` watching for the stuck load, also checking that the silent console is fixed.
3. If all is well, on to gate S3's 120-minute run.

Will you power on the board and program the new bitstream ("Board ready"), or later ("Later")?
<!-- /answer -->

## 363. 2026-11-30 19:35:13 JST

```text
Board ready
```

<!-- answer -->**Claude Code's answer**

Brief status while the run continues:

- **The freeze happened again** at 19:42, about 5 minutes into the stress run. The hart was running, but stood at the cacheable load `ld ra,0(a4)` in `add_interrupt_randomness` (inside the timer interrupt, interrupts masked).
  - It is the fourth load in a chain of dependent loads: `tp` → `__per_cpu_offset` → `__irq_regs` → `pt_regs`.
  - The halt request freed it and the kernel caught up (683 ticks).
- **The `uc_hold` fix does not cover this.** As expected, it is a separate fault in the cacheable load path.
- **This run cannot count for gate S3**, because the watch's halt rescues the board.
- **I am letting it continue to collect more freezes.** The watch now re-arms after each one and records all registers and `satp`, so the next snapshot gives the stuck load's address for a page-table walk by hand.

I'll report when the run ends (about 21:40) or at the next freeze.
<!-- /answer -->

## 364. 2026-11-30 20:12:12 JST

```text
What is the situation now?
```

<!-- answer -->**Claude Code's answer**

During the 120-minute stress test with the new bitstream, **the board froze twice.** The BIOS and Linux from the SD card passed all 14 checks, but the freeze in the stress test is not fixed. This run cannot count for gate S3.

**First (19:42, about 5 minutes into the stress)**
- In the timer interrupt's handling, interrupts masked. The cacheable load `ld ra,0(a4)` (`add_interrupt_randomness`) stood at the ROB's head.
- It is the fourth in a chain of four dependent loads (`tp` → `__per_cpu_offset` → `__irq_regs` → `pt_regs`).
- The watch script's (`hang_dpc.tcl`) halt request got it going, and the kernel caught up on the ticks it had missed.

**Second (from about 19:45:50, for 26 minutes)**
- It froze right after I swapped the watch. The new watch was made to "start watching only after it has seen `jiffies` move once", so it did not notice.
- Meanwhile the console was silent, and telnet did not reach it.
- A state taken by hand at 20:12 stood at `__fstate_restore`'s `lw t0,256(a0)`: **exactly the same instruction and address as on November 29 (BRINGUP 44)** (0xffffffd6014cb068, the same task's FP state).
- The halt request got it going, and it now runs as usual.

**What is known**
- The `uc_hold` fix works for the fault with device loads. But this "cacheable load not completing at the ROB's head" fault is another one, not fixed yet. It happens with a bitstream that meets timing too, so timing is not the cause.
- The watch's halt request rescues the board every time, so the test's pass or fail cannot be judged.

**Improvements to the watch** (`hang_dpc.tcl`, not committed)
- At a snapshot it now also reads every integer register and `satp`.
- After catching a freeze it goes on watching (`REARM=1`).
- It can start watching from the beginning (`ARMED=1`).
- This watch is running now.

**Next (proposed)**
I intend to let the test go on until 21:40 and collect the freezes.
- Once the stuck loads' addresses are collected, the page tables and that memory's contents can be examined.
- The aim is to carry the clue "it repeats at the same address" into the simulation bench.
- When the test ends, I record the results and the watch's changes in BRINGUP and elsewhere and commit.

Go on until 21:40 collecting freezes ("Keep running"), or stop now ("Stop it now")?

(Then, as the run went on: a third freeze at 20:13:38, `ld ra,0(a4)` in `add_interrupt_randomness` again, a4 = 0xffffffc600343c10, `pt_regs` on a kernel stack in the vmalloc area; and a fourth at 20:14:10 in an external interrupt, `update_se`'s `lw a5,368(a3)` with a3 loaded by `ld a3,1824(s4)` three instructions earlier. In each, the stuck load's address register was loaded a few instructions before it. A guess not yet checked: a load issued early on the assumption that the load producing its address would hit, set to replay when that one missed, and the replay's wake-up lost; the simulation bench has no such load-after-load chains under misses with DMA. Freezes about every half minute at times; the watch frees the board each time.)
<!-- /answer -->

## 365. 2026-11-30 20:16:50 JST

```text
Keep running
```

<!-- answer -->**Claude Code's answer**

The 120-minute stress test ended at 21:42. **It froze 34 times in 2 hours, so gate S3 failed.** The board is back at `litex>`.

- Each worker's successes: memory 184/184, SD 314/314, network 38/40. The network's two failures are TFTP timeouts during the two long freezes (26 and 7 minutes) that the watch missed. No data error, no kernel warning.
- All 34 are the same: in S mode with interrupts masked, a **cacheable load** does not leave the ROB's head. The watch's halt request released it every time.
- The new bitstream meets timing, so timing is not the cause; it is also not what `uc_hold` fixed (loads from devices).

Where it stopped (7 places in the kernel): `add_interrupt_randomness` 11 (`ld ra,0(a4)`, a4 loaded two instructions before), `__fstate_restore` 11 (`lw t0,256(a0)`, four addresses repeating, one 6 times), `update_se` 5 (`lw a5,368(a3)`, the same address 4 times), `__schedule` 3 (the next task's `pt_regs->status`), `kick_pool`, `kthread_is_per_cpu`, `crng_fast_key_erasure` 1 each. Hints only, no cause yet: in 5 of the 7 places the address register was loaded a few instructions before, and in most of them stores come just before.

The simulation got, one at a time, a pointer chase, Linux's interrupt entry and 280 KB of code that misses the I$: 640M cycles, about 134,000 interrupts, all PASS, no stall. The board stops once in billions of cycles, so the simulation's speed cannot reproduce it in practice.

The watch now records every register, keeps watching after a capture, and catches a freeze already in progress at its start; the two long freezes were missed because of my script's faults.

Recorded in BRINGUP 49, Plan/OOC 29.127 and SIM/STRESS's README; pushed to dev (598fd32), no file under Ref/.

Next proposal: an on-chip recorder. The halt request washes away the stuck load's state, while the system bus can be read without stopping the hart. So a small recorder in the core rings OOO_LSU4's recent events and freezes when the ROB head has not moved for 2^16 cycles; it is read by MMIO without a halt. The board freezes within minutes, so one bitstream should give data that points at the cause. Needed: RTL, the regression and a Vivado run; kept small and removable by a parameter (slices at 94.7 %).

Build the recorder ("Build the recorder"), or run the simulation longer ("Simulate longer")?
<!-- /answer -->

## 366. 2026-11-30 23:04:22 JST

```text
I'm now running the board with minicom connected, booted from the SD card, and I don't see anything like a hang. What commands or conditions make a hang more likely?
```

<!-- answer -->**Claude Code's answer**

An idle shell hardly ever freezes. The 120-minute run froze about every 3-4 minutes under a load that **makes many interrupts, system calls and context switches while using memory widely**.

What the 34 freezes were entering the kernel for (`scause`): timer interrupt 0x...05, 17 times (`add_interrupt_randomness`, `update_se`); `ecall` from user 0x...08, 13 times (`__fstate_restore`, `__schedule`); external interrupt (Ethernet/SD) 0x...09, 4 times (`__fstate_restore`, `kick_pool`). All of them in trap handling, a load following a pointer loaded just before; likely the more task switches, FP state restores and I/O interrupts overlap.

Loads that reproduce it:
1. The same as the test (surest): `mount /dev/mmcblk0p2 /mnt/sd`, then `STRESS_SD=/mnt/sd/stress.d sh /root/stress.sh 192.168.0.42 120` (the host's TFTP server must be up).
2. Split into parts, to see which load matters:
   - memory: `while :; do dd if=/dev/zero of=/tmp/z bs=1M count=64 2>/dev/null; md5sum /tmp/z; rm /tmp/z; done &`
   - SD: `while :; do dd if=/dev/urandom of=/mnt/sd/r bs=64k count=32 2>/dev/null; sync; echo 3 > /proc/sys/vm/drop_caches; md5sum /mnt/sd/r; done &`
   - several FP processes at once: `for i in 1 2 3; do awk 'BEGIN{for(;;)x+=1.5}' & done`
   - network interrupts from the host: `sudo ping -f -s 1400 <board IP>`

When it freezes, the console and ping stop and it does not recover by itself; a JTAG halt and resume releases it and records the place and every register (minicom can stay connected): from `LitexSystem/`, `ARMED=1 REARM=1 WATCH_S=7200 openocd -f openocd/nexys_jtag_raw.cfg -f scripts/hang_dpc.tcl`.
<!-- /answer -->

## 367. 2026-11-30 23:16:48 JST

```text
stress.sh reproduced the hang, and I confirmed that the debugger's halt-resume restarts it.

Please build the recorder.
```

<!-- answer -->**Claude Code's answer**

I built the stall recorder (`OOO_REC`) and the regression all passed. It is pushed to dev, with Ref/ not included. `LitexSystem/build3` is regenerated for the sixth Vivado run. Neither the Vivado synthesis nor the board has been tried yet.

#### How the recorder works
- **What it records**: the memory side's events: loads and stores (both ports), the tries, the miss handler's and the page walk's answers, the stores' drain, device accesses, the recoveries, commits, traps, the pending interrupt, `uc_hold` and so on.
- **The ring**: 512 entries in one block RAM. After the ROB's head last moved it writes at most 256 entries, so the stall's own events do not push its start out.
- **When it freezes**: when the head has a load or a store, the hart is not in debug mode, and the head has not moved for 2^16 cycles (1.3 ms at 50 MHz). The debugger can also freeze it by request.
- **The state kept at the freeze**: 512 bits:
  - every LQ / SQ entry's state;
  - each load's history from its allocation (8 bits an LQ entry);
  - the ROB's head, the page walker, `OOO_DMISS2`, each bus's valid / ready.
- **How it is read**: through the Debug Module's custom registers 0x70 to 0x76, with the hart running; not MMIO as proposed before. So LiteX needs no change, and it can be read even with the buses stuck.
- **Size** (Yosys estimate): 570 LUTs, 719 FFs, one RAMB36, 128 FFs more in the LSU. About +0.5 % against the fifth run; `REC=0` removes it.

#### Checked in simulation
- **OpenOCD**: 14 checks of the recorder's read, freeze and re-arm added; 64/64 on both tops, with and without authentication.
- **SIM/STRESS** (the freeze's threshold lowered to 256 cycles): one natural freeze, and its log decoded: the head's load kept missing for 257 cycles, with `OOO_DMISS2` reading that load's line.
- **Regression**:
  - lint as HEAD;
  - `run_core` 3,277 runs all PASS, and the seven every-state-at-zero sets all identical to HEAD;
  - CoreMark's timed windows unchanged;
  - Linux's boot, `SIM/TOP`, `SIM/L2` PASS; the BIOS at the same cycle as HEAD;
  - 16 stress seeds PASS, never a freeze at the normal threshold.

#### On the board after the sixth Vivado run
1. Program the bitstream, boot Linux from the card and start `stress.sh` as before.
2. Watch from `LitexSystem/`:

```bash
ARMED=1 REARM=1 WATCH_S=7200 openocd -f openocd/nexys_jtag_raw.cfg -f scripts/hang_dpc.tcl 2>&1 | tee hang_rec.log
```

   - It checks the recorder every second, and when it is frozen dumps it (2,064 words) with the hart running.
   - If the stall goes on, it halts, reads the registers and resumes as before, and re-arms the recorder each time.
   - The dump took about 9 seconds in simulation; the board's JTAG may differ.
3. Decode it; it shows what the LQ, the miss handler, the walker and the buses did in the few hundred cycles before the stop:

```bash
python3 scripts/rec_decode.py hang_rec.log
```

One caveat: it adds a little to 94.7 % of the slices, so whether timing is met can only be seen in Vivado's result. Details in BRINGUP section 50 and Plan/OOC 29.128.
<!-- /answer -->

## 368. 2026-12-01 15:02:42 JST

```text
The Vivado synthesis has finished. I have not set up the board connection yet.
```

<!-- answer -->**Claude Code's answer**

The sixth Vivado run met timing with the recorder in, so the bitstream is ready for the board. Its md5 is `6b596648...`.

| | Fifth | **Sixth (with the recorder)** |
| --- | --- | --- |
| CPU clock 50 MHz WNS | +0.193 ns | **+0.314 ns** |
| sys 100 MHz WNS | +0.147 ns | +0.492 ns |
| WHS (all) | +0.012 ns | +0.006 ns |
| LUTs / slices | 114,777 / 94.7 % | 115,666 / 95.5 % |
| Whole run (of which routing) | 1 h 30 min (48 min) | 2 h 59 min (2 h 16 min) |

- **The recorder after placement**: 289 LUTs, 711 FFs, one RAMB36, smaller than Yosys's estimate (570 LUTs). None of its paths is among the tight ones.
- **Routing met it on the second try**:
  - The first pass ended after about 2 hours at −0.016 ns, with the same congestion as before.
  - Then Vivado (`route_design -directive AggressiveExplore`) re-placed cells by itself, and a 9-minute re-route reached +0.314 ns.
  - With the slices at 95.5 %, any logic added from now on must stay small.
- **The worst path**: the same front-end next-PC loop that failed in section 46 (`c_v` → `OOO_FBUF3`'s `hj` reset, 23 levels).

Recorded in BRINGUP section 51 and Plan/OOC 29.129, pushed; Ref/ not pushed.

When the board is ready, proceed as follows.
1. Program it, and check the BIOS and Linux booting from the card.
2. Start `stress.sh`, and watch from `LitexSystem/`:

```bash
ARMED=1 REARM=1 WATCH_S=7200 openocd -f openocd/nexys_jtag_raw.cfg -f scripts/hang_dpc.tcl 2>&1 | tee hang_rec.log
```

3. When it freezes and the recorder has been dumped, decode it:

```bash
python3 scripts/rec_decode.py hang_rec.log
```

When the log is there, we will read together what the LQ, the miss handler and the buses did just before the stop.
<!-- /answer -->

## 369. 2026-12-01 20:40:21 JST

```text
Linux has booted from the SD card. Tell me how to start stress.sh.
```

<!-- answer -->**Claude Code's answer**

Now that Linux is up, you can start `stress.sh` by typing the following in order at minicom's shell. They are the commands the earlier stress test (`scripts/stress_board.py`) sent automatically.

**1. A spare network shell** (so you can telnet in if the console goes silent)
```bash
telnetd -l /bin/sh && echo telnetd started
```

**2. Mount the card's second partition** (for the SD load)
```bash
mkdir -p /mnt/sd && mount -t ext4 /dev/mmcblk0p2 /mnt/sd && df /mnt/sd && rm -rf /mnt/sd/stress.d
```
If `df` shows a `/dev/mmcblk0p2` line, it is mounted.

**3. Start stress.sh** (the arguments are the TFTP server and the minutes; 120 minutes here)
```bash
STRESS_SD=/mnt/sd/stress.d sh /root/stress.sh 192.168.0.42 120
```
- Three loads run at once, each checking its data:
  - net: fetches `Image` by TFTP and checks its md5
  - sd: writes 2 MB and reads it back
  - mem: writes 64 MB in `/tmp` and checks it
- It may first wait up to 10 minutes for the random generator (`crng init done`); last time about 4 minutes.
- It prints a line every 10 minutes, and at the end the counts and `=== PASS ===` or `=== FAILED ===`.
- The TFTP server runs on this VM (192.168.0.42), and `Image` is there (checked).

**4. Start the watch on the VM** (from `LitexSystem/`, right after starting stress.sh)
```bash
ARMED=1 REARM=1 WATCH_S=7200 openocd -f openocd/nexys_jtag_raw.cfg -f scripts/hang_dpc.tcl 2>&1 | tee hang_rec.log
```
It watches over JTAG, so minicom can stay connected. When the recorder freezes, a block of `REC ...` lines appears in the log.

**5. When it freezes, decode it**
```bash
python3 scripts/rec_decode.py hang_rec.log
```

When it ends, run `sync; umount /mnt/sd; sync` before `reboot`. Tell me when `hang_rec.log` is there, and we will read it together.
<!-- /answer -->

## 370. 2026-12-01 22:48:43 JST

```text
The openocd output seems to have finished. The python3 result is below. stress.sh on the board is still running.

(rec_decode.py's output on hang_rec.log, pasted: 173 dumps, the last one frozen with an empty ring; LQ head 5 tail 14, L5 the oldest load waiting with a walk in its history and 3 tries; L6-L13 waiting to retry; SQ S10-S15 valid with data; ROB head 1 a load, ns 1, irq_pend 1, ns_busy 1, priv 1, tr_on 1; PTW IDLE, asker 32 (the fetch), level 2; DMISS2 IDLE; buses d_bready p_arready m_arready)
```

<!-- answer -->
**Claude Code's answer**

Thanks to the recorder, the cause of the board's freezes so far is found and fixed. The whole regression passes, and it is pushed to dev (Ref/ not included). No bitstream with the fix yet.

## The board has already stopped
- From 22:07:54 the hart never moved again. `jiffies` stays still, so whatever the console showed last, `stress.sh` is no longer running.
- From 22:08:01 every halt request from the debugger failed too (that is why `cmderr4` repeated).
- A reset (power cycle or reprogramming) is needed.

## What the log showed
- **Freezes**: 87 in 2 hours, about one a minute. 38 ended by themselves, 48 by a halt request. Only the last one could not be ended by anything.
- **All 87 have the same shape**:
  - the load at the ROB's head waits after asking for a page walk;
  - the walker (`OOO_PTW`) and the miss handler (`OOO_DMISS2`) are both idle, and nothing can wake the load.
- **The sequence just before is the same each time**:
  1. a `flush_all` (a missed load's replay at its commit);
  2. 18 cycles later on average (at most 46), the load fetched again asks for a walk;
  3. no walk's end ever follows.

## The cause
- The walker handles one walk at a time and drops an ask that comes while it is busy. The asker waits for an event and retries, but only the walk's answer (`tlb_done`) was an event.
- When a flush cancels a walk whose page-table read is out, the walker waits for the read in `S_DROP`, then goes idle with no answer, so with no event.
- In those tens of cycles the reloaded load asks and is dropped. If nothing follows, it waits forever.
- If the load is non-speculative (`ns`), the halt request waits for it too: a deadlock only a reset ends. That was the 22:07:54 freeze.

## The fix
- **The core of it** (2 lines of logic): when the walker goes idle with no answer, it gives the LSU an event a cycle later. `OOO_PTW`'s new output `ended` is ORed into the LSU's `tlb_done` input in `OOO_CORE`.
- **Fixed along the way**:
  - the recorder: the stall's length is right for a freeze right after a re-arm;
  - `hang_dpc.tcl`: says so when a halt request fails;
  - `rec_decode.py`: `-s` (a line a dump) and `-d K` (read dump K).

## Checked in simulation
- **Why it was not found before**: in the bench another event (another load's fill, say) always came soon after and rescued the load, so about 2.4 billion cycles never stalled. A directed stimulus (the new `PROG=walk`) did not reproduce the stall either.
- **The new check**: instead of waiting for a stall, the bench now checks directly that "after an ask is dropped, when the walker goes idle with no answer, an event reaches the LSU at once".
  - HEAD's RTL fails it in every seed tried, within 830k cycles.
  - With the fix, the event comes in every one of over 110,000 such cases.
- **Regression**: all PASS.
  - The 7 every-state-at-zero sets are cycle-identical to HEAD, and the CoreMark windows are unchanged.
  - Linux's boot, the stress test, OpenOCD, L2 and the BIOS pass too.

## Next
1. The seventh Vivado run: `build3` reads the RTL by path, so it runs as it is with no regeneration. The sixth run's bitstream and reports are saved in `build3/gateware/run6/`.
2. On the board, the 120-minute `stress.sh` again, `hang_dpc.tcl` watching. If no freeze comes, that is gate S3's run.

May I go on to the seventh Vivado run with this fix ("Run Vivado")?
<!-- /answer -->

## 371. 2026-12-02 13:36:20 JST

```text
The Vivado run has finished. The board is not set up yet.
```

<!-- answer -->
**Claude Code's answer**

The seventh Vivado run (with the fix) met every timing constraint. But the margin is +0.016 ns, the thinnest so far, and it was met only at the optimization after routing. This bitstream can be used on the board; it has not been on the board yet.

## Results (against the sixth run)
| | Sixth | **Seventh** |
| --- | --- | --- |
| CPU clock WNS | +0.314 ns | **+0.016 ns** |
| sys 100 MHz WNS | +0.492 ns | +0.048 ns |
| WHS | +0.006 ns | +0.016 ns |
| Routing time | 2 h 16 min | **8 h 00 min** |
| Start to bitstream | 2 h 59 min | 11 h 51 min |
| LUTs / slices | 115,666 / 95.5 % | 115,670 / 94.9 % |

- **How it routed**: both routing passes missed timing because of congestion (level 4): −0.553 ns, then −0.398 ns. The last post-route optimization reworked 4 places in `OOO_FBUF3` and `OOO_BUSY` and reached +0.016 ns.
- **About the 11 h 51 min**: Vivado's commands add up to 8 h 41 min. The remaining 3 hours or so may be the Windows side stopping (sleep or the like).
- **Worst paths**:
  - the I$'s response → `OOO_FBUF3`'s `hj` reset (+0.016 ns), the same family since section 46;
  - the issue queue → `OOO_BUSY` (+0.024 ns).
- **The fix's size**: only 4 LUTs more than the sixth run.

## Points to watch
- Only 4 LUTs were added, yet the run took about four times as long.
- At 95 % of the slices, the router's result varies more from run to run than with the RTL changes.
- Any further RTL addition risks a run of many hours, or one that misses timing.

## Next steps on the board
1. Program the bitstream in `build3/gateware` (md5 `669a9246...`) and check the BIOS and Linux from the card.
2. Start `stress.sh`, then start the watch from `LitexSystem/`:
   ```bash
   ARMED=1 REARM=1 WATCH_S=7200 openocd -f openocd/nexys_jtag_raw.cfg -f scripts/hang_dpc.tcl 2>&1 | tee hang_rec.log
   ```
3. If the fix works, you should see the following; together they make gate S3's stress test:
   - the recorder never freezes (no `REC FROZEN` line);
   - `jiffies` moves every second;
   - `stress.sh` ends with `=== PASS ===`.
4. If it freezes, list the dumps with `python3 scripts/rec_decode.py -s hang_rec.log` and look at dump K with `-d K`.

It is written in BRINGUP 53, Plan/OOC 29.131 and STRATEGY 3.4, in English and Japanese, and pushed to dev (Ref/ not included). The bitstream and reports are copied to `build3/gateware/run7/` (not in git). When the board is ready, let's read `hang_rec.log` together.
<!-- /answer -->

## 372. 2026-12-02 17:42:04 JST

```text
The run has finished. REC FROZEN did not appear.

- hang_rec.log is as follows.

(hang_rec.log's head and tail, pasted: OpenOCD's start, dtmcs 0x00101071 abits 7, then a line every second from 15:36:07 (mtime 96.004 s, jiffies 0xffffae36) to 17:36:06 (mtime 7295.021 s, jiffies 0x1000aaa54), the recorder "-" throughout, then "shutdown command invoked")

- The board's stress.sh result is as follows. PASS.

(the board's console, pasted: telnetd started, /dev/mmcblk0p2 mounted on /mnt/sd, stress.d removed, "STRESS_SD=/mnt/sd/stress.d sh /root/stress.sh 192.168.0.42 120"; crng init done at 244.9 s; a line every 10 minutes from 65 OK, 0 NG to 801 OK, 0 NG at 02:04:10; the result: mem 268 268 0, net 56 56 0, sd 479 479 0; new kernel messages that look like trouble: none; === PASS ===)
```

<!-- answer -->
**Claude Code's answer**

Gate S3 is passed. On the seventh bitstream the 120-minute stress test passed with no freeze, which confirms on the board that section 52's fix works. CoreMark has not been re-measured on this bitstream yet (the figure is section 42's).

## The stress test's result (`=== PASS ===`)
| Worker | Fifth run (34 freezes) | **This run** |
| --- | --- | --- |
| mem | 184 / 184 | **268 / 268** |
| sd | 314 / 314 | **479 / 479** |
| net | 38 / 40 | **56 / 56** |
| Kernel messages that look like trouble | none | **none** |

With no time lost in freezes, the counts are about half again the fifth run's.

## The watch's log (checked as a whole)
- 7,076 samples in 2 hours, about one a second, with no gap.
- `jiffies` moved at every sample: 100.0 Hz overall, exactly `HZ`.
- The recorder never froze. The previous run froze 87 times in 81 minutes.
- The `authdata_write is not implemented` error at the start comes from OpenOCD's raw JTAG configuration and does not affect the watch.

## Gate S3 (`-O2` ≥ 7.8, stress test PASS)
- **CoreMark**: 8.189 CoreMark/MHz under Linux on the board (section 42), measured with section 32's bitstream.
  - The later fixes (sections 45 and 52) have not changed the simulation's CoreMark windows (1,212,298 / 1,275,571 cycles).
- **The stress test**: PASS, as above.
- With this, step 3.4 is done. Step 3.3 (Debian 13 and gcc on the board) remains.

It is written in BRINGUP 54, Plan/OOC 29.132, STRATEGY 3.4 and the summary's item 7, in English and Japanese, and pushed to dev (Ref/ not included). The bitstream that passed is kept with its reports in `build3/gateware/run7/`.

Shall I re-measure CoreMark on this bitstream, to close gate S3 on one bitstream ("Measure CoreMark" or "Not needed")?
<!-- /answer -->

## 373. 2026-12-02 17:45:43 JST

```text
Measure CoreMark
```

<!-- answer -->
**Claude Code's answer**

The CoreMark measurement is ready and waiting for minicom to close. Nothing is measured yet. It uses section 42's script, `scripts/coremark_board.py`, run from this VM over the board's UART (J13).

**What I ask you to do** (in order):
1. On the board's console, unmount the card (the current Linux still has `/mnt/sd` mounted, so this is needed before the reboot):
   ```
   sync; umount /mnt/sd; sync
   ```
2. Close minicom (Ctrl-A, X). minicom holds `/dev/ttyUSB2` now, so the script cannot use the UART.

**After that it goes by itself**:
- When minicom closes, the script starts.
- It reboots the board to the BIOS with `reboot` and starts Linux with `sdcardboot`.
- It fetches the three builds by TFTP, runs them in turn, and goes back to the BIOS (about 10 minutes in all):
  - `coremark_o2_zbsc` (the gate's figure; last time 8.189)
  - `coremark_sflto_zbsc` (last time 8.824)
  - `coremark_mm2_o2` (last time 6.736)
- All three on the TFTP server are checked to be the same files as in section 42.

When the results are in, I record and push them and close gate S3 on one bitstream.

When the card is unmounted and minicom is closed, tell me "Done".
<!-- /answer -->

## 374. 2026-12-02 17:47:21 JST

```text
Done
```

<!-- answer -->
**Claude Code's answer**

CoreMark on gate S3's bitstream (`669a9246...`) was measured again: **8.187 CoreMark/MHz** at `-O2`. All three builds print `Correct operation validated`, and `COREMARK BOARD RESULT : PASS`. With this, both of the gate's conditions (CoreMark ≥ 7.8, the stress test PASS) hold on the same bitstream.

| Build | **This time** | Section 42 (section 32's bitstream) |
| --- | --- | --- |
| `-O2` Zba/Zbb/Zbs/Zicond (the gate's figure) | **8.187** | 8.189 |
| `-O3 ... -flto` | **8.818** | 8.824 |
| mmRISC-2's binary (rv64gc `-O2`) | **6.720** | 6.736 |

- All three are 0.02 to 0.23 % below section 42.
- In simulation CoreMark runs in the same cycles before and after the fixes of sections 45 and 52, so the core has not become slower.
- I take the difference to be the run's own conditions: for example the timer interrupts during the run, where the pages land in the caches, and the millisecond clock's granularity.
- But the spread over many runs on the same bitstream has not been measured.

The board went back to the BIOS (`litex>`) at the end. Its log is `LitexSystem/coremark_board_run7.log` (not in git). It is written in BRINGUP 55, Plan/OOC 29.133, STRATEGY 3.4 and the summary's item 7, in English and Japanese, and pushed to dev (Ref/ not included).

What remains of STRATEGY's steps is only step 3.3 (Debian 13 on the card's second partition, and CoreMark built with gcc on the board).
<!-- /answer -->

## 375. 2026-12-02 19:15:25 JST

```text
I want to run CoreMark and Dhrystone on the board myself and see what they print, at -O2 and -O3. Please show me how.
```

<!-- answer -->
**Claude Code's answer**

CoreMark and Dhrystone are built at `-O2` and `-O3`, so you can run them on the board and watch their output. All four were checked under qemu, but they have not run on the board yet. Putting them on the TFTP server needs sudo, so only step 1 is yours.

## What is ready
- **The binaries** (`LitexSystem/build3/bench/`): `coremark_o2`, `coremark_o3`, `dhrystone_o2`, `dhrystone_o3`.
  - The compiler is section 42's gcc 14.2, with Zba/Zbb/Zbs/Zicond. The only optimization option is `-O2` or `-O3`.
  - `coremark_o2` is byte for byte the binary measured for the gate.
  - Dhrystone is built as for mmRISC-2: Linux's clock in microseconds, and the count multiplied by 10 until a run lasts 2 seconds.
- **`bench3.sh`** (for the board): runs the four in turn, showing each one's output as it is on the console, and at the end sums up CoreMark/MHz and DMIPS/MHz. About 2 minutes in all.

## Steps
**1. Put them on the TFTP server** (on the VM, from the top of the repository)
```bash
sudo cp LitexSystem/build3/bench/{coremark_o2,coremark_o3,dhrystone_o2,dhrystone_o3} LitexSystem/software/bench/bench3.sh /srv/tftp/mm3/
```
```bash
sudo chmod 644 /srv/tftp/mm3/{coremark_o2,coremark_o3,dhrystone_o2,dhrystone_o3,bench3.sh}
```

**2. Start Linux on the board**: in minicom, type `sdcardboot` at `litex>` (as usual). When the shell comes, check the network to be safe:
```
ifconfig eth0
```
If no `inet addr` shows, type `udhcpc -i eth0`.

**3a. Run them all**
```
cd /tmp && tftp -g -r mm3/bench3.sh 192.168.0.42 && sh bench3.sh 192.168.0.42
```
- They run in this order, each one's whole output shown: `coremark_o2` → `dhrystone_o2` → `coremark_o3` → `dhrystone_o3`.
- `=== summary` comes at the end. The log also stays in `/tmp/bench3.log`.

**3b. Run one by hand** (for example `dhrystone_o3`)
```
cd /tmp && tftp -g -r mm3/dhrystone_o3 192.168.0.42 && chmod 755 dhrystone_o3 && ./dhrystone_o3
```

## How to read the output
- **CoreMark**:
  - `Iterations/Sec` divided by 50 is CoreMark/MHz.
  - If `Correct operation validated` shows, the result is valid.
  - `-O2` should come out at about 8.19.
- **Dhrystone**:
  - `Dhrystones per Second` ÷ 1757 ÷ 50 is DMIPS/MHz.
  - The `should be:` lines before it are the checked values that say whether the computation was right.
  - The "Using rdcycle()" at the start is text written in the source; the clock actually used is Linux's.
- Run them on a quiet system. If `stress.sh` or anything else is running, its share is counted in the time too.

This is written in BRINGUP 56 and Plan/OOC 29.134, in English and Japanese, and pushed to dev (Ref/ not included). When the results come, paste them and we will read them together.
<!-- /answer -->

## 376. 2026-12-02 19:26:28 JST

```text
The summary is below. CoreMark is worse with -O3.

(bench3.sh's summary from the board, pasted: gcc 14, rv64imafdc_zba_zbb_zbs_zicond, 50 MHz; -O2 CoreMark 409.389 iterations/s, 8.188 CoreMark/MHz (validated), Dhrystone 328934 per second, 3.744 DMIPS/MHz; -O3 CoreMark 389.055 iterations/s, 7.781 CoreMark/MHz (validated), Dhrystone 413333 per second, 4.705 DMIPS/MHz)
```

<!-- answer -->
**Claude Code's answer**

`-O3`'s lower CoreMark is not `-O3` itself being bad. Where the code lands changes the number of branch mispredictions, and the board's `-O3` binary happened to land at a bad place.

## It is not noise
`-O2` has measured 8.189, 8.187 and 8.188 in three runs so far. The board's run-to-run spread is about 0.02 %, so `-O3` being 5 % lower is a real difference.

## What I looked into
1. **`-O3` runs fewer instructions, not more**
   - Counted on Spike, `-O3` runs 296,881 instructions an iteration and `-O2` 311,890: `-O3` has 4.8 % fewer.
   - In the board's `-O3` binary, CoreMark's functions have exactly the sizes of the simulation build; only the addresses differ.
   - So the slowness is not in the instruction count but in how many instructions go through per cycle.
2. **Shifting the code a little moves CoreMark by 3.4 %**
   - The same program was placed 18 ways, shifted by 0 to 30 bytes, and run in the RTL simulation.

   | Build | CoreMark/MHz range | Branch mispredictions (per 10 iterations) |
   | --- | --- | --- |
   | `-O2` | 8.020 to 8.295 | 4,810 to 7,421 |
   | `-O3` | 7.971 to 8.246 | 4,933 to 7,659 |

   - The speed moves exactly with the number of mispredictions.
   - The front end predicts branches per 32-byte block, so which branches fall in the same block changes how well they are predicted.
   - Averaged over the 18, `-O3` is only 0.9 % slower than `-O2`: what it gains in instructions it loses to about 7 % more mispredictions.
3. **The board's placement reproduced**
   - With every `-O3` function at the address it has in the board's binary, it comes out at 7.925, lower than any of the 18 shifts. The board's `-O3` landed at a bad place.
   - But the 1.8 % between that and the board's 7.781 is not reproduced. The higher address bits that differ between the simulation and the board, or Linux's own activity, may explain it; not checked.
   - `-O2` could not be placed exactly the same, because one function comes out 6 bytes different in size.

## What it means
- On this core, CoreMark/MHz changes by about ±1.7 % with placement for the same build. The board's `-O2` landed at a good place and `-O3` at a bad one, so an average gap of 0.9 % looked like 5 %.
- The gate's 8.188 is a good-place value, but every placement measured stays above 7.8 (the lowest 7.971).
- To compare compiler options or the like, compare over several placements, not one binary each.

**Dhrystone**: `-O2` 3.744 and `-O3` 4.705 DMIPS/MHz; `-O3` is 26 % faster, mostly from inlining functions within the same file, which its rules allow.

It is written in BRINGUP 57 and Plan/OOC 29.135, in English and Japanese, and pushed to dev (Ref/ not included). The experiment scripts `Plan/icount/pad.sh` and `place.sh` are in the repository too.

Next, shall I try in simulation whether alignment options such as `-falign-loops=32` can control the placement ("Try alignment" or "Not now")?
<!-- /answer -->

## 377. 2026-12-02 19:54:08 JST

```text
How did you measure the CoreMark value of 8.818 with -O3 ... -flto that you reported earlier?
```

<!-- answer -->
**Claude Code's answer**

8.818 is the figure of a different build from today's `-O3`: `-O3` plus loop unrolling, inlining, LTO and the like, measured the same way as `-O2`'s 8.188. Abbreviating it as "`-O3 ...`" in the report made it easy to mistake for the plain `-O3` build.

## The build
- It is `coremark_sflto_zbsc`, made by `software/bench/build_coremark.sh`.
- Its options are what mmRISC-2 called "maximum optimization", with `-flto` added.
- The binary itself prints every option it was built with at the end of its output (from today's run on the board):
  ```
  CoreMark 1.0 : 440.884709 / GCC14.2.0 -march=rv64imafdc_zicsr_zifencei_zba_zbb_zbs_zicond -mabi=lp64d
    -O3 -funroll-all-loops -finline-functions --param max-inline-insns-auto=20
    -falign-functions=4 -falign-jumps=4 -falign-loops=4 -flto -fno-pie -no-pie -fno-stack-protector -static / Heap
  ```
- The compiler (gcc 14.2) and march (Zba/Zbb/Zbs/Zicond) are the same as the `-O2` build's; only the optimization options differ.

## How it was measured
- The same way as `-O2`'s 8.188.
- `scripts/coremark_board.py` drives the board from this VM over J13's UART.
- It boots Linux from the card, fetches the binary by TFTP into `/tmp`, and runs it on a quiet system.
- 6,000 iterations, about 13.6 seconds, and `Correct operation validated` shows.
- 8.824 in section 42 (the 29th) and 8.818 in section 55 (today).

## Why it is faster (instructions an iteration, counted on Spike)
| Build | Instructions / iteration | CoreMark/MHz on the board |
| --- | --- | --- |
| `-O2` | 311,890 | 8.188 |
| `-O3` (alone) | 296,881 (−4.8 %) | 7.781 |
| `-O3 -funroll-all-loops ... -flto` | 280,958 (−9.9 %) | 8.818 |

- Unrolling and inlining across files (`-flto`) bring the instruction count about a tenth below `-O2`'s.
- But section 57's placement effect (about ±1.7 %) applies to this build too: 8.818 is also the value of one placement that happened to come out.

To see it on the board yourself, it is already in the TFTP server's `mm3/`, so this at Linux's shell runs it:
```
cd /tmp && tftp -g -r mm3/coremark_sflto_zbsc 192.168.0.42 && chmod 755 coremark_sflto_zbsc && ./coremark_sflto_zbsc
```
<!-- /answer -->

## 378. 2026-12-02 20:01:21 JST

```text
It came out as below. I make this value the official -O3 (+ optimization) value for this core.

(the board's console, pasted: ./coremark_sflto_zbsc: 2K performance run, CoreMark Size 666, Total ticks 13613, Total time 13.613 s, Iterations/Sec 440.755161, Iterations 6000, GCC14.2.0, seedcrc 0xe9f5, crclist 0xe714, crcmatrix 0x1fd7, crcstate 0x8e3a, crcfinal 0xa14c, Correct operation validated)

Let's set the alignment effect aside for now. I want to move on to Debian 13.
```

<!-- answer -->
**Claude Code's answer**

The official figures are recorded and Debian 13 is ready. But nothing is written to the card yet: from here, the writing needs sudo and a card reader, so I ask you to do it.

## The official figures (README's table, BRINGUP 58)
| Build | CoreMark/MHz (50 MHz) |
| --- | --- |
| `-O2` | **8.188** |
| `-O3 -funroll-all-loops ... -flto` | **8.815** (this run's 440.755 iterations/s) |

Both are on gate S3's bitstream. Over three runs each the spread was 0.02 % for `-O2` and 0.10 % for the `-O3` build.

## Debian 13 prepared (BRINGUP 59)
- mmRISC-2's working procedure moved to mmRISC-3 as it is; the kernel and OpenSBI are the same, so it applies as it is.
  - `scripts/build_debian.sh`, `scripts/sd_debian.sh`: with the host name `mmrisc3`.
  - The Debian 13.8 tree was made here in 6 minutes (`~/mmlitex_build/debian-riscv64-mm3.tar`, about 1 GB). It has gcc 14.2 / make / gdb / git, and gcc was checked to work inside the tree.
- For switching the first partition, three files are ready in `build3/linux/sdcard_debian/`.
  - The BusyBox boot files stay on the card; only `boot.json` is replaced.
  - Copying `boot_initrd.json` over `boot.json` goes back to BusyBox.
- The script to build CoreMark on the board, `software/bench/coremark_onboard.sh`, is ready too.
  - Tried with Debian's same gcc (14.2.0-19), it made the measured binaries byte for byte.
  - So if the md5s of the board's build equal `46b62c2f...` / `2e69b5cc...`, the board's gcc made the same CoreMark as was measured.

## The steps I ask you to do
1. Power the board off and take the card out.
2. **On the VM**: put the card in a USB reader and connect the reader to the VM.
   - Find the mount point of partition 2 (ext4, about 4.7 GB) with `lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT`.
   - Run this and answer `y`; it takes several minutes:
     ```bash
     sudo ./LitexSystem/scripts/sd_debian.sh <mount point>
     ```
   - This removes partition 2's old leftovers (`usr`, `var`, 3.7 GB).
   - When done, `sync`, `sudo umount` both partitions, and disconnect the reader from the VM.
3. **On the Mac**: copy these to partition 1 (`/Volumes/<name>`), then eject it:
   ```
   cp ~/Documents/CQ/RISCV/mmRISC/mmRISC-3/LitexSystem/build3/linux/sdcard_debian/* /Volumes/<name>/ && sync
   ```
4. **On the VM**: put the script for step 6 on the TFTP server:
   ```bash
   sudo cp LitexSystem/software/bench/coremark_onboard.sh /srv/tftp/mm3/ && sudo chmod 644 /srv/tftp/mm3/coremark_onboard.sh
   ```
5. **On the board**: put the card in, connect Ethernet, power on, and type `sdcardboot` at `litex>`.
   - The login takes about 3 minutes to come, waiting for the random generator.
   - Log in as `root` (no password).
   - Look around with `cat /etc/debian_version`, `free -m`, `gcc --version`, `date`.
6. **CoreMark on the board** (`git clone` needs the Internet):
   ```
   busybox tftp -g -r mm3/coremark_onboard.sh 192.168.0.42 && sh coremark_onboard.sh
   ```

Everything is pushed to dev (Ref/ not included).

Will you write the card with these steps and boot Debian? When it is written, tell me with "Writing the card".
<!-- /answer -->

## 379. 2026-12-02 20:47:54 JST

```text
- Debian 13 booted.

(the board's console, pasted: "Debian GNU/Linux 13 mmrisc3 ttyLXU0", login root, Linux mmrisc3 7.2.0-rc2; /etc/os-release Debian GNU/Linux 13 (trixie), DEBIAN_VERSION_FULL=13.8; /proc/cpuinfo isa rv64imafdc_zicboz_zicntr_zicond_zicsr_zifencei_zihintntl_..., mmu sv39, uarch mmrisc,mmrisc-3; free -m: Mem 488 total, Swap 511; gcc version 14.2.0 (Debian 14.2.0-19); date Wed Dec 2 11:32:16 UTC 2026)

- The CoreMark results are below.

(the board's console, pasted: busybox tftp of mm3/coremark_onboard.sh; sh coremark_onboard.sh: git clone of CoreMark (551 objects); coremark_o2 built in 202 s, coremark_sflto built in 283 s; md5 b7365cd48fc1044e9f02e66376dded0b coremark_o2, 198a2caef2ede2a617ec95740a641c70 coremark_sflto; ./coremark_o2: Total ticks 14834, Iterations/Sec 404.476203, 6000 iterations, crcfinal 0xa14c, Correct operation validated; ./coremark_sflto: Total ticks 14120, Iterations/Sec 424.929178, 6000 iterations, crcfinal 0xa14c, Correct operation validated)
```

<!-- answer -->
**Claude Code's answer**

Debian 13 runs on the board, and CoreMark was built with the board's gcc and passed its validation. With this, step 3.3 is done, and every step of STRATEGY's work order is finished. But under Debian CoreMark reads lower, and why is not confirmed yet.

## Why the md5s did not match (not a problem of the board's gcc)
- The binaries are static, so the C library (glibc) goes inside them.
- The board's Debian made this time has glibc 2.41-12+**deb13u5**. The older environment on the VM that built the official binaries had **deb13u4**. gcc and binutils are the same versions in both.
- Built on the VM inside the same Debian as the board's, the md5s are the board's (`b7365cd4…`, `198a2cae…`). The board's gcc makes the same thing as the VM's.
- The expected values `coremark_onboard.sh` prints are corrected to these md5s. The copy on the TFTP server is still the old one, so to replace it, please `sudo cp` it once more.

## Why CoreMark reads lower (a hypothesis, not checked yet)
| Build | Debian (built on the board) | Official (BusyBox) |
| --- | --- | --- |
| `-O2` | 8.090 | 8.188 |
| `-O3 ... -flto` | 8.499 | 8.815 |

- **It is not where the code sits.** In the two binaries every CoreMark function has the same address and size, and the data and heap sit at the same places too. Only glibc's own code moved, and in the `-flto` build nothing moved. Yet it reads 3.6 % slower.
- **The suspect is the clock.**
  - CoreMark times itself with `clock_gettime(CLOCK_REALTIME)`.
  - Under Debian chrony keeps that clock on NTP, and closes the offset after boot by changing how fast the clock runs (up to 8.3 %).
  - The BusyBox environment has no NTP.
  - Measured while the clock runs fast, the run looks longer, so the value reads lower.
- **How to check** (5 lines on the board):
  ```
  chronyc tracking
  /etc/init.d/chrony stop
  cd ~/coremark && ./coremark_o2 && ./coremark_sflto
  busybox tftp -g -r mm3/coremark_o2_zbsc 192.168.0.42 && chmod 755 coremark_o2_zbsc && ./coremark_o2_zbsc
  /etc/init.d/chrony start
  ```
  If they come back to 8.19 and 8.81 with chrony stopped, the hypothesis holds. If not, the next suspects are Debian's processes and where the pages land in physical memory.

It is written in BRINGUP 60, Plan/OOC 29.138, STRATEGY 3.3 (done) and the README, in English and Japanese, and pushed to dev (Ref/ not included).

Shall the check with chrony stopped be run on the board ("Run the check" or "Not now")?
<!-- /answer -->

## 380. 2026-12-02 21:01:50 JST

```text
The results with chrony stopped are below.

(the board's console, pasted, in ~/coremark: ./coremark_o2: Total ticks 14836, Iterations/Sec 404.421677, validated; ./coremark_sflto: Total ticks 13658, Iterations/Sec 439.302973, validated; ./coremark_o2_zbsc: Total ticks 14828, Iterations/Sec 404.639871, validated; all crcfinal 0xa14c)
```

<!-- answer -->
**Claude Code's answer**

The chrony hypothesis was only half right. The large drop of the `-O3` + optimization build looks explained by chrony, but `-O2` stays 1.2 % low with chrony stopped. And it does so with the very same binary, so the cause is not the binary but Debian's environment.

| Binary (under Debian) | chrony running | **chrony stopped** | BusyBox (official) |
| --- | --- | --- | --- |
| board-built `-O2` | 8.090 | **8.088** | |
| the measured `-O2` (`46b62c2f…`) | | **8.093** | 8.188 |
| board-built `-O3 ... -flto` | 8.499 | **8.786** | 8.815 |

## What was learned
1. **The glibc difference does not slow it down.** Under Debian the board-built `-O2` and the binary of the official figure read the same (8.088 and 8.093). The board's gcc makes a CoreMark as fast as the official one.
2. **chrony explains only the `-O3 ... -flto` drop.**
   - With chrony stopped it went from 8.499 to 8.786, and the gap to the official figure shrank to 0.33 %.
   - The first run (about 10 minutes after boot) was likely in the middle of chrony adjusting the clock.
   - But `chronyc tracking`'s numbers were not taken, so it is not proven.
3. **`-O2` is 1.2 % slower under Debian, even with the same binary.**
   - Three runs read the same, so it is not spread.
   - The loss is not uniform (1.2 % for `-O2`, 0.33 % for the `-O3` build). If other processes took CPU time, both would slow by about the same. So it looks like an effect of the addresses data sits at.
   - Two candidates: the start of the stack and the heap, which change with the environment variables and how the program is started; and where the program lands in physical memory (from the SD card's ext4 under Debian, from `/tmp` in RAM under BusyBox).
   - Neither is checked.

The official figures stay BusyBox's 8.188 / 8.815. Under Debian, with chrony stopped, 8.09 / 8.79. Benchmarks under Debian are best run with chrony stopped, or well after boot.

It is written in BRINGUP 61 and Plan/OOC 29.139, in English and Japanese, and pushed to dev (Ref/ not included).

To check the remaining 1.2 % of `-O2`, two things would be tried on the board: running it with an empty environment (`env -i ./coremark_o2_zbsc`), and copying it to `/tmp` and running it there. Shall I do this check ("Run the check" or "Not now")?
<!-- /answer -->

## 381. 2026-12-02 21:04:48 JST

```text
Run the check
```

<!-- answer -->
**Claude Code's answer**

Please type these on the board, in order; about a minute in all. The same binary (the official figure's `coremark_o2_zbsc`) runs four times, changing "where it runs from" and "whether there are environment variables", to tell which one matters.

```
/etc/init.d/chrony stop
cd ~/coremark
cat /proc/sys/kernel/randomize_va_space
env | wc -c
./coremark_o2_zbsc | grep Iterations/Sec
env -i ./coremark_o2_zbsc | grep Iterations/Sec
cp coremark_o2_zbsc /tmp && cd /tmp
./coremark_o2_zbsc | grep Iterations/Sec
env -i ./coremark_o2_zbsc | grep Iterations/Sec
/etc/init.d/chrony start
```

| Line | Runs from | Environment | What it checks |
| --- | --- | --- | --- |
| 3 | | | Whether address randomization (ASLR) is on; 2 means on |
| 4 | | | How much environment there is (it moves the stack's start) |
| 5 | the SD card's ext4 | the login shell's | The same conditions as last time (should read 8.09) |
| 6 | the SD card's ext4 | empty | The environment's effect |
| 7 | `/tmp` in RAM | the login shell's | The effect of where it lands in physical memory |
| 8 | `/tmp` in RAM | empty | The closest to the BusyBox conditions |

**How to read the results**
- If line 8 comes back to 8.19 (`Iterations/Sec` about 409), the gap to BusyBox is explained by the running conditions.
- If line 6 comes back, it is the environment; if line 7, where it lands in physical memory.
- If all stay at 8.09, another cause is to be looked for, such as Debian's other processes.

Can you paste the four `Iterations/Sec` lines and the two numbers of lines 3 and 4? When pasting, tell me with "Pasting results".
<!-- /answer -->

## 382. 2026-12-02 21:10:28 JST

```text
(the board's console, pasted: chrony stopped; randomize_va_space 1; env | wc -c 217; in ~/coremark: ./coremark_o2_zbsc 404.912944, env -i 404.994938; in /tmp: 405.159025, env -i 404.885620 iterations/s; chrony started again)
```

<!-- answer -->
**Claude Code's answer**

All four read the same, 8.098 to 8.103. Neither the environment variables nor where it runs from causes the gap.

| Runs from | Environment | CoreMark/MHz |
| --- | --- | --- |
| `~/coremark` (ext4) | yes | 8.098 |
| `~/coremark` | none | 8.100 |
| `/tmp` (RAM) | yes | 8.103 |
| `/tmp` | none | 8.098 |

## What was learned
- The stack's position and the physical pages change randomly on every run (`randomize_va_space` is 1), yet the values agree within 0.07 %. So CoreMark's value is not set by where its data lands.
- My earlier reading, that it "looks like an effect of the addresses", is wrong after this.
- The −1.1 % to BusyBox (8.188) is not a difference of the binary or the addresses, but of the running system.

## Remaining suspect: the clock rate chrony left
- chrony adjusts the clock's rate through the kernel's `adjtimex` (`tick` and `freq`).
- Even with chronyd stopped, that setting may stay in the kernel. If so, every run after it would be timed off by the same amount. Since chrony was stopped, every `-O2` run reads the same 1.1 % low.
- The BusyBox side was quiet: about 100 timer interrupts a second (as `HZ`), 54 tasks, no NTP, no swap.
- What Debian runs more of is about `getty`, `sshd`, `dhclient` and chronyd (stopped now).

**The check on the board** (Debian's busybox has `adjtimex`):
```
busybox adjtimex
busybox adjtimex -t 10000 -f 0
cd /tmp && ./coremark_o2_zbsc | grep Iterations/Sec
cat /proc/interrupts; ps -e | wc -l
```
- If line 1 shows `tick` 10000 and `freq` 0, the clock is not adjusted, and line 2 need not be typed.
- If an adjustment is left and line 3 reads about 409 after line 2 undoes it, the remaining gap was the clock's error.
- If it does not come back to 409, line 4's interrupt and task counts are compared with BusyBox's.

It is written in BRINGUP 62 and Plan/OOC 29.140, in English and Japanese, and pushed to dev (Ref/ not included).

Shall this check be run on the board? Tell me with "Pasting results" when pasting the results, or "Not now" to pass for now.
<!-- /answer -->

## 383. 2026-12-02 21:14:22 JST

```text
(the board's console, pasted: busybox adjtimex: offset 0, freq.adjust 156817 (65536 = 1ppm), tick 10000 us, clock synchronized; busybox adjtimex -t 10000 -f 0: freq.adjust 0; cd /tmp && ./coremark_o2_zbsc: Iterations/Sec 404.667161; /proc/interrupts: riscv-timer 282107, liteuart 40326, eth0 4856, litex-mmc 31151, riscv-pmu 0; ps -e | wc -l 61)
```

<!-- answer -->
**Claude Code's answer**

The clock is not the cause either. The gap of `-O2` under Debian (8.09 against 8.19) is still unexplained.

## What this check showed
- **chrony left almost no clock correction.**
  - `freq.adjust` is 156,817; in ppm, 156,817 ÷ 65,536 = **2.4 ppm**, orders of magnitude too small to explain a 1.1 % gap.
  - Run again with the correction set back to 0, it read 8.093; no change.
- **The interrupt rate is the same as under BusyBox.**
  - The timer runs at about 100 a second (282,107 in about 47 minutes since boot).
  - 60 tasks, hardly different from BusyBox's 54.

The nine runs so far read 8.088 to 8.103 under Debian and 8.187 to 8.189 under BusyBox. Ruled out as the cause:
- the binary (the glibc difference)
- the environment variables and the stack's position
- the file system it runs from
- the clock's rate
- the timer interrupt rate

Two possibilities remain:
- **other work takes CPU time** (the kernel's, for example)
- **the user code itself runs slower** (the caches and the branch predictor going cold after the kernel's work, for example)

## The next check: count user and kernel cycles apart with perf
- The TFTP server has a `perf` for the board, made for mmRISC-2.
- mmRISC-3's kernel and device tree have the PMU, and the core has Smcntrpmf, so user-mode and kernel-mode cycles should be countable apart.

**Under Debian:**
```
cd /tmp && busybox tftp -g -r perf 192.168.0.42 && chmod 755 perf
./perf stat -e cycles:u,instructions:u,cycles:k,instructions:k ./coremark_o2_zbsc
```

**Under BusyBox (the card untouched):** typing `netboot mm3linux.json` at `litex>` starts BusyBox over TFTP. Then:
```
cd /tmp && tftp -g -r perf 192.168.0.42 && tftp -g -r mm3/coremark_o2_zbsc -l coremark_o2_zbsc 192.168.0.42 && chmod 755 perf coremark_o2_zbsc
./perf stat -e cycles:u,instructions:u,cycles:k,instructions:k ./coremark_o2_zbsc
```

**How to read it:**
- If `cycles:u` is the same in both and only Debian's `cycles:k` is larger, other work takes the time.
- If `instructions:u` is the same but Debian's `cycles:u` itself is larger, the user code runs slower under Debian.

It is written in BRINGUP 63 and Plan/OOC 29.141, in English and Japanese, and pushed to dev (Ref/ not included).

Shall this perf measurement be run under both Debian and BusyBox? Tell me with "Pasting results" when pasting the results, or "Not now" to pass for now.
<!-- /answer -->

## 384. 2026-12-02 21:23:08 JST

```text
Booting BusyBox gave the error below.

(the BIOS console, pasted: litex> netboot mm3linux.json; Booting from network...; Local IP: 192.168.1.50; Remote IP: 192.168.0.42; Booting from mm3linux.json (JSON)...; Network boot failed.)
```

<!-- answer -->
**Claude Code's answer**

My steps were missing `eth_dhcp`. Without typing `eth_dhcp` first, the BIOS uses its fixed IP address 192.168.1.50. That is on a different network from the TFTP server (192.168.0.42), so `netboot` fails.

Type these at `litex>`, in order:
```
eth_dhcp
netboot mm3linux.json
```
- Line 1 gets an address by DHCP; it worked if `Local IP` becomes 192.168.0.x.
- Line 2 boots BusyBox over TFTP; the card is not touched.

When BusyBox's shell comes, measure with these two lines:
```
cd /tmp && tftp -g -r perf 192.168.0.42 && tftp -g -r mm3/coremark_o2_zbsc -l coremark_o2_zbsc 192.168.0.42 && chmod 755 perf coremark_o2_zbsc
./perf stat -e cycles:u,instructions:u,cycles:k,instructions:k ./coremark_o2_zbsc
```

If the Debian measurement is not done yet, boot Debian from the card and type:
```
cd /tmp && busybox tftp -g -r perf 192.168.0.42 && chmod 755 perf
./perf stat -e cycles:u,instructions:u,cycles:k,instructions:k ./coremark_o2_zbsc
```
`coremark_o2_zbsc` should be in `/tmp`, but Debian's `/tmp` is in RAM and is gone after a reboot. If so, fetch it again with `busybox tftp -g -r mm3/coremark_o2_zbsc -l coremark_o2_zbsc 192.168.0.42 && chmod 755 coremark_o2_zbsc`.

`eth_dhcp` is added to BRINGUP 63's steps too, and pushed to dev (Ref/ not included).

Will you type it again from `eth_dhcp` and run perf stat under both? Tell me with "Pasting results" when pasting the results, or "Not now" to pass for now.
<!-- /answer -->

## 385. 2026-12-02 21:29:03 JST

```text
(the board's console, pasted: under Debian, perf stat ./coremark_o2_zbsc: Total ticks 15082, Iterations/Sec 397.825222, validated; cycles:u 440588544, instructions:u 1113196711, cycles:k 443295302, instructions:k 1113346816; 17.920051278 s elapsed, 17.878804 user, 0.029981 sys. Under BusyBox: Total ticks 15097, Iterations/Sec 397.429953, validated; cycles:u 441893122, instructions:u 1115127811, cycles:k 443066688, instructions:k 1118627181; 17.938072 s elapsed, 17.887633 user, 0.039950 sys)
```

<!-- answer -->
**Claude Code's answer**

With perf running, Debian and BusyBox ran at the same speed (7.957 and 7.949, within 0.1 %). So the gap of Debian being slower does not show within the same session after the power cycle.

| | Debian | BusyBox (netboot) |
| --- | --- | --- |
| CoreMark/MHz (with perf) | 7.957 | 7.949 |
| Cycles (u + k) | 883.9 M | 885.0 M |
| Instructions (u + k) | 2,226.5 M | 2,233.8 M |
| Instructions per cycle | 2.519 | 2.524 |

## How to read perf's numbers
- **The user / kernel split does not work.**
  - `cycles:u` and `cycles:k` are nearly equal and add up to the whole run's cycles (17.9 s × 50 MHz = 896 M).
  - So each event counted everything, regardless of mode, for half the time each. The kernel's real share (`sys` 0.03 s) should be far below half.
  - Why the filter does not work was not looked into this time.
- **The totals are right.**
  - The 2,227 M instructions match about 7,111 iterations × 311,890 instructions, including the trial runs CoreMark makes to choose its count.
  - The 2.52 instructions per cycle match the simulation's 2.50.
- perf itself makes both about 2.8 % slower.

## A new suspect: the power cycle
- Between the BusyBox runs that measured the official figures (sections 55-58) and the Debian runs (section 60 on), the board was powered off to swap the card.
- `program_nexys_video.tcl` only writes the FPGA over JTAG, not the flash. After a power cycle, unless written again over JTAG, the FPGA loads the bitstream in its flash.
- If Debian and this BusyBox ran on a different bitstream from the one of the official figures, that alone could make the gap.

**Two things to check:**
1. After swapping the card and powering on again, did you write the bitstream (the seventh, md5 `669a9246…`) over JTAG again?
2. The value without perf in the present BusyBox session:
   ```
   cat /proc/uptime; ./coremark_o2_zbsc | grep Iterations/Sec
   ```
   - About 409 (8.19): the gap is on Debian's side.
   - About 405 (8.09): the gap is in the board's state since the power cycle.

It is written in BRINGUP 64 and Plan/OOC 29.142, in English and Japanese, and pushed to dev (Ref/ not included).

Can you tell me whether the bitstream was written again over JTAG after the power cycle, and BusyBox's value without perf? Tell me with "Pasting results" when pasting the results.
<!-- /answer -->

## 386. 2026-12-02 21:36:47 JST

```text
- The board was configured as below.
$ md5sum ./LitexSystem/build3/gateware/digilent_nexys_video.bit
669a9246a949662fcd5858e96c9d5862  ./LitexSystem/build3/gateware/digilent_nexys_video.bit
$ ./LitexSystem/scripts/program_nexys_video.sh LitexSystem/build3/gateware/digilent_nexys_video.bit

- The value without perf
# cat /proc/uptime; ./coremark_o2_zbsc | grep Iterations/Sec
391.40 365.10
Iterations/Sec   : 404.858300
```

<!-- answer -->
**Claude Code's answer**

The cause is found. It was not Debian: the core's **load wait table** is never cleared and had filled with what ran before. With the FPGA written again over JTAG, the same BusyBox gives **8.197 / 8.828**.

#### The order of the checks
1. **BusyBox was slow too**: after the power cycle, BusyBox without perf gave 8.097, the same as Debian.
2. **Not the time since boot**: the script was changed to boot BusyBox over TFTP, and runs at 31 s and 664 s after boot both gave 8.09.
3. **Not the boot files**: the TFTP server's and the card's `Image` / OpenSBI / initrd have the same md5s. The DRAM leveling and memory speed are as before.
4. **Writing the FPGA again restores it**: the same bitstream written again over JTAG from this VM, the BIOS stopped before the card's Debian booted by itself, measured with BusyBox over TFTP.

| Build | Right after writing | After Debian | Official (sections 55-58) |
| --- | --- | --- | --- |
| `-O2` | **8.197** | 8.087 to 8.103 | 8.188 |
| `-O3 ... -flto` | **8.828** | 8.785 to 8.789 | 8.815 |
| mmRISC-2's binary | **6.743** | 6.672 / 6.714 | 6.720 |

#### The cause (`OOO_CORE.sv:476`)
- The load wait table is a 256-bit table looked up by part of the instruction's address (`pc[8:1]`), with no tag telling which instruction an entry belongs to.
- A load that had to wait for a store's data sets its bit. A load at a set bit then waits for the data of every older store.
- As its RTL comment says, it is "never cleared": only writing the FPGA again empties it, not Linux's `reboot`.
- One program in simulation is no problem. But Debian's boot, `git` and gcc (a large compiler) on the board set many bits, and CoreMark's loads that fall on them wait without need.
- The loss differs by build (1.1 %, 0.3 %, 0.4 %), by how many hot loads fall on set bits.
- The 2-hour stress test before the official figures ran only a few BusyBox programs and hardly filled it.
- **A full table in simulation**: CoreMark +3.41 % slower at `-O2`, +3.45 % at `-O3 ... -flto`. The board was partly filled.

#### What it means
- Debian, chrony, glibc, the environment and the clock, suspected in sections 60 to 64, are none of them the cause.
- The official 8.188 / 8.815 agree within 0.15 % with the values right after writing (8.197 / 8.828).
- For board measurements from now on, writing the bitstream again first is the sure way. `coremark_board.py` gains `BOOT=net` (BusyBox over TFTP, the card untouched) and `LATE=<s>` (the runs again later).
- **A fix in the RTL**:
  - In a cycle with no write to the table, write 0 to one entry every 256 cycles: the whole table in 65,536 cycles (about 1.3 ms).
  - The logic is a counter and a switch of the write address and data.
  - A load that really has to wait learns it again after one replay.
  - It needs the regression, a check of CoreMark in simulation, and a Vivado run at 95 % of the slices (8 hours last time).

It is written in BRINGUP 65 and Plan/OOC 29.143, in English and Japanese, and pushed to dev (Ref/ not included). The board is at the BIOS (`litex>`) of the freshly written bitstream.

Shall I put a fix that clears this table now and then into the RTL and verify it, or leave it as is ("Fix the RTL" or "Leave it as is")?
<!-- /answer -->

## 387. 2026-12-02 22:11:25 JST

```text
How about removing the recorder logic added to debug the earlier deadlock, and adding the table-clearing logic instead?
```

<!-- answer -->
**Claude Code's answer**

The table clearing is in, and the recorder is off the board. The full regression passed throughout and is pushed to dev (20b2a48, Ref/ not included). Not yet checked on the board: the eighth Vivado run is needed.

**What changed**
- **The table clearing** (`OOO_CORE`'s parameter `WT_SWEEP`, default 10)
  - In a cycle with no write to the table, 0 is written to one entry every 1,024 cycles. The whole table goes round in 5.2 ms.
  - The added logic is about 20 LUTs.
- **The recorder off** (`CPU_TOP`'s parameter `REC`, default 0)
  - The 332 LUTs, 743 flip-flops and 1 block RAM the recorder used in the seventh placement come back to the board.
  - The recorder's registers 0x70 to 0x76 read 0, and `hang_dpc.tcl` shows "no recorder".
  - The code stays, so one parameter brings it back.

**Simulation starting from a full table (checked in addition)**

| | `-O2` (timed window) | `-O3 ... -flto` |
| --- | --- | --- |
| Empty table, swept | 1,210,515 | 1,190,740 |
| Full table, swept | 1,216,147 (+0.32 %) | 1,197,442 (+0.56 %) |
| Full table, not swept | 1,253,579 (+3.4 %) | 1,230,652 (+3.4 %) |

- The loss left with the sweep is during the first round (262,144 cycles).
- CoreMark on the board runs about 700 M cycles (14 s), so this loss does not show in the figure.

**The regression**
- All PASS:
  - run_core: 14 sets, 3,277 runs, 0 failures
  - Linux boot, SIM/TOP, L2, BIOS
  - stress tests: vm / m / walk and REC_TH=8
- OpenOCD tests: 64/64 on both tops with the recorder, 51/51 with `REC=0`.
- Every state at zero against HEAD: 2 sets identical, the other 5 differ only in cycle counts, every test PASS.
- Lint unchanged.

**The eighth Vivado run**
- `build3` reads the RTL by path and takes `REC`'s default, so it can run as it is without regenerating.
- When it is done, I will write the bitstream again and measure CoreMark right away. Then I will run Debian and gcc and check that the figure does not drop.

It is written in BRINGUP 66 and Plan/OOC 29.144 (English and Japanese), and STRATEGY 3.3.

Will you do the eighth Vivado run with `build3` as it is ("Run Vivado" or "Not yet")?
<!-- /answer -->

## 388. 2026-12-04 00:32:22 JST

```text
Vivado synthesis is done.
```

<!-- answer -->
**Claude Code's answer**

I am waiting for the Linux boot simulation to finish (about 50 more minutes). The board measurements and the drafts of the records are done.
<!-- /answer -->

## 389. 2026-12-04 00:59:48 JST

```text
I'm waiting. Meanwhile, I want to measure CoreMark on the board myself too. Please show me how.
```

<!-- answer -->
**Claude Code's answer**

The board is at the BIOS (`litex>`) with the eighth bitstream. During the simulation I do not use the board's serial port, so measure freely.

**Careful: do not switch the power off**
- The eighth bitstream was written over JTAG and is lost when the power goes off. Powered on again, the old one in the flash is loaded.
- If the power went off, or you are not sure which one runs, write it again first.

```bash
./LitexSystem/scripts/program_nexys_video.sh LitexSystem/build3/gateware/digilent_nexys_video.bit
```

- When it is written, press Q when minicom shows "Press Q or ESC". Otherwise the card's Debian boots by itself.

**1. Open the console**

```bash
minicom -D /dev/ttyUSB0 -b 115200
```

Press Enter; when `litex>` shows, it is ready.

**2a. Measure under BusyBox (the conditions of the official figures)**

At `litex>`:

```
eth_dhcp
netboot mm3linux.json
```

At the shell (`#`):

```
cd /tmp
tftp -g -r mm3/coremark_o2_zbsc -l coremark_o2_zbsc 192.168.0.42
tftp -g -r mm3/coremark_sflto_zbsc -l coremark_sflto_zbsc 192.168.0.42
chmod 755 coremark_*
./coremark_o2_zbsc
./coremark_sflto_zbsc
```

- Each takes 15 to 20 s.
- `Iterations/Sec` divided by 50 is CoreMark/MHz.
- I measured 419.874 (8.397) at `-O2` and 456.170 (9.123) at `-O3 ... -flto`.
- Once a run read about 1 % low (415.6). Run them a few times.

**2b. Measure under Debian (from the card)**

At `litex>` type `sdcardboot`, and at `login:` enter `root` (no password).

```
cd ~/coremark
./coremark_o2
./coremark_sflto
```

- These two were built a little while ago by my script with the board's gcc. I measured 8.389 and 8.923.
- To measure the same binaries as the official figures, fetch them as in 2a with `busybox tftp` in place of `tftp`. I measured 8.382 and 9.052.

**3. When done**
- Type `reboot` and press Q at "Press Q or ESC" to return to `litex>`.
- Close minicom with Ctrl-A X. My scripts use the same port, so they collide if it stays open.
- Paste the results and I will add them to the record (BRINGUP 67).
<!-- /answer -->

## 390. 2026-12-04 01:32:57 JST

```text
Here are the results of five runs each in both. As this core's official CoreMark figures, I will list the highest value run for each of -O2 and -O3 (sflto). Please record the results below.
I closed minicom.

(the results: BusyBox coremark_o2_zbsc 420.197493, 420.374133, 417.681866, 420.462509, 414.364641; coremark_sflto_zbsc 455.304295, 456.308465, 455.615461, 455.823141, 456.204380; Debian coremark_o2 412.796698, 419.521745, 420.226923, 419.815281, 418.731244; coremark_sflto 455.097087, 446.993966, 455.857772, 450.518096, 455.028060)
```

<!-- answer -->
**Claude Code's answer**

All the results are recorded, and the official figures are now **`-O2` 8.409, `-O3` (sflto) 9.126**. Pushed to dev (9197136, Ref/ not included).

**The official figures (the best board runs)**

| Build | CoreMark/MHz | Iterations/Sec | Old official (section 58) |
| --- | --- | --- | --- |
| `-O2` | **8.409** | 420.462509 | 8.188 |
| `-O3 ... -flto` | **9.126** | 456.308465 | 8.815 |

- Both were measured on the eighth bitstream (md5 `67c3f703...`) under netboot BusyBox.
- Recorded in README (English and Japanese) table and text, STRATEGY's summary, BRINGUP 67 and Plan/OOC 29.145.

**Five runs each (CoreMark/MHz)**

| | Range | Median |
| --- | --- | --- |
| BusyBox `-O2` | 8.287 to 8.409 | 8.404 |
| BusyBox `-O3 ... -flto` | 9.106 to 9.126 | 9.116 |
| Debian `coremark_o2` (board-built) | 8.256 to 8.405 | 8.390 |
| Debian `coremark_sflto` (board-built) | 8.940 to 9.117 | 9.101 |

- The spread is always downward from a ceiling; no run jumps above it. I think it depends on where the pages land in the L2, but this is not checked.
- Under Debian too, the board-built binaries come within 0.1 % of BusyBox's best.

**What the eighth run showed**
- **Vivado**: timing met at the routing step (CPU clock +0.624 ns).
  - Routing 2 h 28 min, the whole 3 h 12 min; the seventh took 8 h and 11 h 51 min.
  - 862 fewer flip-flops and 1 block RAM fewer. LUTs went up by 149 although the recorder is gone, within the run-to-run variation.
- **The clock is right**: 14.366 s by this VM's wall clock, 14.289 s by CoreMark's own; the difference is loading and output.
- **No drop after gcc under Debian**: `-O2` 8.382, back from the previous Debian's 8.090.
- **Why the earlier figures were lower**: Linux's boot itself filled the wait table before CoreMark.
  - Simulating the Linux boot on the RTL without the sweep: 144 of 256 bits set at 30 M cycles, 211 (82 %) at the end.
  - So even the old official figures measured right after programming carried this loss.

The board is now stopped at `litex>`.
<!-- /answer -->

## 391. 2026-12-04 01:47:52 JST

```text
Measure Dhrystone too and record it.
```

<!-- answer -->
**Claude Code's answer**

The Dhrystone run on the board is in progress (about 5 minutes).
<!-- /answer -->

## 392. 2026-12-04 01:50:00 JST

```text
Can the display of the terminal you are running be shown in the pane or a tab on the right side of this window? I want to watch it.
```

<!-- answer -->
**Claude Code's answer**

Dhrystone measures **3.953** DMIPS/MHz at `-O2` and **5.087** at `-O3` (the best of five runs each). Recorded and pushed to dev (9a06df7, Ref/ not included).

| Build | Five runs (per second) | DMIPS/MHz (best) | Seventh bitstream (section 57) | Gain |
| --- | --- | --- | --- | --- |
| `-O2` | 347,201 to 347,264 | **3.953** | 3.744 | +5.6 % |
| `-O3` | 446,256 to 446,892 | **5.087** | 4.705 | +8.1 % |

- **Conditions**: the eighth bitstream, BusyBox booted over TFTP. 1 DMIPS is 1,757 per second, the clock 50 MHz.
- **The results are correct**: all 210 values with a fixed expectation match.
  - `Ptr_Comp` is an address and may differ.
  - One line had a kernel message (`random: crng init done`) printed into it, not a wrong value.
- **Small spread**: 0.02 % at `-O2`, 0.14 % at `-O3`. Unlike CoreMark's `-O2` (up to 1.5 %), nearly the same value every time.
- **Why the gain is larger than CoreMark's**: Dhrystone writes structure fields and reads them back soon after, so many of its loads come right after stores. The boot-filled wait table made those loads wait needlessly, I think.
- **Where it is recorded**: BRINGUP 68, Plan/OOC 29.146, README's paragraph on the board's state (English and Japanese), STRATEGY's summary.

The [board console] tab still shows the log. To stop it, press Ctrl-C in that tab. The board is stopped at `litex>`.
<!-- /answer -->

## 393. 2026-12-04 01:56:18 JST

```text
Record Dhrystone as an official figure too.
```

<!-- answer -->
**Claude Code's answer**

Dhrystone's official figures are recorded as **`-O2` 3.953, `-O3` 5.087 DMIPS/MHz** and pushed to dev (0f734e9, Ref/ not included). As for CoreMark, they are the best board runs.

**README (English and Japanese) gains a Dhrystone table**

| Build | mmRISC-3 (board, 2026-12-04) | mmRISC-2 Rev.02 (board) |
|---|---|---|
| `-O2` | **3.953 DMIPS/MHz** (347,264 per second, five runs 3.952 to 3.953) | 1.501 |
| `-O3` | **5.087 DMIPS/MHz** (446,892 per second, five runs 5.080 to 5.087) | 1.545 (its fastest options) |

Below the table are the conditions: riscv-tests' Dhrystone 2.2 built by gcc 14.2, its two files compiled apart without `-flto` as its rules ask. Every checked value is correct, and 1 DMIPS is 1,757 per second.

**README places that had gone stale, also fixed**
- The CoreMark table's heading date: 2026-12-02 to 2026-12-04.
- The note under the table still named gate S3's bitstream (BRINGUP 55, 57, 58). It now says the figures were measured on the eighth bitstream (BRINGUP 67), and states the author's decision that the best is official.

BRINGUP 68, Plan/OOC 29.146 and STRATEGY's summary also say they are official.
<!-- /answer -->

## 394. 2026-12-04 01:59:28 JST

```text
I want to write the bitstream to the FPGA board's QSPI ROM s25fl256xxxxxx0 so that it runs at power-on.
```

<!-- answer -->
**Claude Code's answer**

The eighth bitstream is written to the QSPI flash (S25FL256S) and verified by reading it back. On the reset after the write, the board loaded it from the flash and mmRISC-3 started. Switching the power off and on is not checked yet; please check that start.

**Steps and results**
- **A new script**: `LitexSystem/scripts/flash_nexys_video.sh [bitstream] [backup file]`
  - openFPGALoader erases the flash, writes it and reads it back to check.
  - With a second argument it dumps the flash's first 16 MB into that file before writing.
- **The old content was Digilent's factory demo**
  - On the reset after the dump, the UART printed "Nexys Video demo application".
  - The backup is `~/mmlitex_build/flash_backup_20261204.bin` (outside the repository). Giving this file to `flash_nexys_video.sh` puts it back.
- **Time**: about 29 minutes in all (the dump 7, the erase, write and read-back 22). It can be watched in the [flash write] tab.
- **It started from the flash**: after the reset the FPGA read the flash, and the BIOS booted the card's Debian by itself.
- **Checking it is the eighth design**: the BIOS banner cannot tell the two designs apart (both built Nov 29), so CoreMark checked it.
  - `-O2` 8.357, `-O3 ... -flto` **9.131**: the eighth's figures.
  - The bitstream was not changed. `build3` already makes it 4 bits wide (SPI_BUSWIDTH 4), so it could be written as it is.

**Power-on from now**
- At power-on the DONE LED lights within seconds and the BIOS starts. After its countdown, the SD card's Debian boots.
- To stay at `litex>`, press Q at "Press Q or ESC".
- To try another bitstream, load it over JTAG with `program_nexys_video.sh` as before; the flash is not rewritten.
- **Please**: switch the power off and on once and check that mmRISC-3's BIOS shows.
  - If it does not, check that the mode jumper JP4 is on QSPI.
  - The reset after the write did start from the flash, though, so JP4 should be on QSPI.

It is written in BRINGUP 69, Plan/OOC 29.147 and LitexSystem/README's script table (English and Japanese), and pushed to dev (7f357ad, Ref/ not included).

This run's `-O3 ... -flto` 9.131 is above the official 9.126. Make it the new official figure ("Make it official" or "Keep 9.126")?
<!-- /answer -->

## 395. 2026-12-04 02:39:23 JST

```text
Make it official
```

<!-- answer -->
**Claude Code's answer**

The official `-O3` (sflto) figure is now **9.131**; `-O2` stays 8.409. Pushed to dev (8d94d50, Ref/ not included).

**This core's official figures**

| Build | CoreMark/MHz | The run |
| --- | --- | --- |
| `-O2` | **8.409** | 420.462509 iterations/s (section 67, the best of the author's five) |
| `-O3 ... -flto` | **9.131** | 456.551514 iterations/s (section 69, the eighth bitstream loaded from the flash) |

Dhrystone's official figures (3.953 / 5.087 DMIPS/MHz) are unchanged.

**What was changed**
- README (English and Japanese): the table's value and note (the author's five runs 9.106 to 9.126 kept), the paragraph on the board's state
- STRATEGY's summary (English and Japanese)
- BRINGUP 69 and Plan/OOC 29.147: that it is now official

Whether mmRISC-3's BIOS shows after switching the power off and on is not checked yet. Tell me the result when you try it.
<!-- /answer -->

## 396. 2026-12-04 02:43:30 JST

```text
After switching the power off and on, mmRISC-3's BIOS started. The SD card's Debian also booted.

(the console: Debian GNU/Linux 13 mmrisc3 ttyLXU0, root login, Linux mmrisc3 7.2.0-rc2-g4929f78c004e-dirty, cat /proc/cpuinfo: isa rv64imafdc_zicboz_zicntr_zicond_zicsr_zifencei_zihintntl_zihi..., mmu sv39, uarch mmrisc,mmrisc-3)
```

<!-- answer -->
**Claude Code's answer**

Thank you for checking. The board now starts mmRISC-3 just by switching it on.

**What was recorded**
- BRINGUP 69 (English and Japanese): "the power cycle not checked" is replaced by the result.
  - After the power cycle, mmRISC-3's BIOS started from the flash.
  - The BIOS then booted the card's Debian 13, and root could log in.
  - `/proc/cpuinfo` showed `uarch mmrisc,mmrisc-3`, `mmu sv39`.
- The same is added to Plan/OOC 29.147 (English and Japanese).
- Pushed to dev (3617c7b, Ref/ not included).

**The board now**
- At power-on it starts from the flash's eighth bitstream and goes into the SD card's Debian by itself.
- For BusyBox, press Q during the BIOS countdown, then type `eth_dhcp` and `netboot mm3linux.json`.
<!-- /answer -->

## 397. 2026-12-04 11:02:39 JST

```text
Search recursively for every markdown .md document in the repository's dev, and update their contents to the latest state.
```

<!-- answer -->
**Claude Code's answer**

All 66 .md files in dev were searched recursively and checked, and the 30 that had gone stale (15 English / Japanese pairs) now describe 2026-12-04. Pushed to dev (e7c1da4, Ref/ not included). The edited tables were checked to have matching column counts.

**Not rewritten (the three chronological logs)**
- Doc/PROMPT, Plan/OOC and LitexSystem/docs/BRINGUP record what happened in order. Their past sections are not rewritten, only appended to (their latest sections are already the present state).

**Rewritten substantially**

| Document | What changed |
|---|---|
| README (root) | Its "Status" was still 2026-11-29. Rewritten: Linux running from the flash at power-on, the official figures, the eighth run's chip figures, the way here. The documents table gains LitexSystem, RTL and SIM |
| Doc/UARCH section A | Still 2026-11-15: "no F/D yet", "next is step 1.8", "80k LUTs". Now with the FPU, debug, the PMU, the wait table's sweep, the resources and timing in the chip (`OOO_CPU` 108,316 LUTs, +0.624 ns); CoreMark the official figures and 8.261 in simulation |
| Doc/BOARD | Still "no board has been tried yet". Section 11 added: what the board showed (programming, the flash, DDR3, SD, Ethernet, the debug port, UART, power) |
| Doc/STRATEGY | The status summary (section 0 item 7) rewritten; step 3.2 done, the official figures in 3.4; decisions R2 (the best is official), R12 (the recorder and the sweep), R13 (the flash); the risks noted as behind |
| LitexSystem/README | The 18 scripts and files missing from its table (build_linux, coremark_board, stress_board, hang_dpc, the Debian ones, software/bench and more), the present state and how to use the board |

**Small fixes**
- RTL/CPU/TOP: the `REC` parameter (default 0) and the OpenOCD test counts (64 / 51).
- RTL/CPU/DBG, SIM/STRESS: the board's build has no recorder.
- SIM/CORE: a section "since step 1.8" (14 sets, 3,277 runs; simulated CoreMark 8.261).
- Plan/README: the work is done; `pad.sh` / `place.sh`.
- "History" banners: Plan/CORE, ICOUNT, MODEL, TRACE (past studies, with pointers to today's results) and FPGA/FPU_C1 (the FPU taken as it is, so C2 / C3 were not needed).

**Not changed**
- The READMEs of RTL CACHE / CORE / FPU / MMIO and SIM LINUX / LOCKSTEP / TOP / MMIO: their blocks have not changed, so they are still right.
- The past plans that already carry a "History" banner (Plan/STRATEGY_A100T, STRATEGY_100MHz, ISSUES, REDUCE, PRESTUDY).
<!-- /answer -->

## 398. 2026-12-04 11:22:33 JST

```text
I want to add, as a new document under Doc, a comparison table of mmRISC-3's specifications and performance against other cores of the same class (RISC-V, ARM, others), and an objective commentary on mmRISC-3's position. State the source for the other cores' specifications and performance.
```

<!-- answer -->
**Claude Code's answer**

A document comparing mmRISC-3 with other cores is added as [Doc/COMPARE.md](../Doc/COMPARE.md) and [Doc/COMPARE_J.md](../Doc/COMPARE_J.md). Every figure of another core carries its source (19 sources). README's documents table links it; pushed to dev (6d29edf, Ref/ not included).

**Contents**
1. **How to read the numbers**: CoreMark/MHz is work per cycle, not speed; it moves a lot with the compiler flags, the ISA extensions, who measured and how (a vendor's claim or not), and the clock.
2. **mmRISC-3 in brief**
3. **Work per cycle compared** (about 18 cores)
   - Open RISC-V: SonicBOOM 6.15, NaxRiscv about 5, CVA6, VexRiscv, mmRISC-2
   - Commercial RISC-V: C910 (vendor claim 7.1), SiFive U74 / U54 / P550
   - Arm: Cortex-A53 to A76, Cortex-M7 5.01
   - FPGA vendors' soft cores: MicroBlaze, Nios V/m
4. **FPGA soft cores in absolute terms**: clock, LUTs, CoreMark a second
5. **Commentary on where it stands**
6. **Sources**

**Main points of the commentary**
- **More work per cycle than any core that publishes CoreMark/MHz** (8.409 at `-O2`).
- But it is **bought with a 50 MHz clock and large caches**: the low clock lets a cycle do much, and DRAM is only about 32 cycles away; and the micro-architecture was chosen with CoreMark as the target.
- **No broad workload such as SPEC is measured**, so there is nothing to compare with the P550 or XiangShan.
- **Absolute speed is a soft core's**.
  - mmRISC-3 does 420 a second at 50 MHz; NaxRiscv about 680 to 780 at 137 to 155 MHz on a faster -3 part.
  - mmRISC-3's LUTs are about 108k, about 8 times NaxRiscv RV32's 13.3k.
- Its strengths: an open design, verified in lock-step with Spike, running up to Debian.

**Caveats**
- **Some figures could not be confirmed**.
  - Arm publishes no CoreMark/MHz for the Cortex-A cores, and WikiChip's table refused the connection, so the Cortex-A cores have only DMIPS/MHz from a secondary source (Wikipedia).
  - Where a vendor's claim and an independent measurement disagree, both are given; for example the U74: 4.9 claimed, 2.63 measured by a user on a board.
- **Some values are this document's arithmetic**: NaxRiscv's per-second figures and XiangShan's per-GHz figure, computed from the sources' numbers and marked so in the tables.
<!-- /answer -->

## 399. 2026-12-04 11:24:04 JST

```text
(Not a prompt of the author: a subagent's report delivered into the session while Doc/COMPARE was being written, recorded by the hook. WikiChip's CoreMark/MHz table refused the connection; the SonicBOOM paper came back as raw PDF. The Japanese log keeps the report as it came.)
```

## 400. 2026-12-04 11:25:34 JST

```text
(Not a prompt of the author: a subagent's report, recorded by the hook. Wikipedia's "Comparison of ARM processors": the DMIPS/MHz of the Cortex-A cores; WikiChip failed again. The Japanese log keeps the report as it came.)
```

## 401. 2026-12-04 11:37:44 JST

```text
As a general argument: if mmRISC-3 as run on a speed "-1" FPGA were ported with this logic as it is to TSMC's 2 nm process (the performance-oriented process), what would its estimated operating frequency be? TSMC publishes the relative speed of each generation, I think, so can it be estimated from that? Please also keep this topic as a document under Doc.
```

<!-- answer -->
**Claude Code's answer**

The estimate for the logic ported as it is to TSMC N2 is **about 450 to 850 MHz, about 0.6 GHz in the middle**: 9 to 17 times the FPGA's 50 MHz, well short of 1 GHz. No ASIC synthesis was run; it is a general estimate multiplying published ratios. The document is [Doc/ASIC_N2.md](../Doc/ASIC_N2.md) and [Doc/ASIC_N2_J.md](../Doc/ASIC_N2_J.md), linked from README; pushed to dev (f17fac4, Ref/ not included).

**The method (two steps)**

| Step | Factor | Basis |
|---|---|---|
| ① FPGA to ASIC on the same process | × 3.0 to 4.6 → 150 to 230 MHz at 28 nm | Kuon and Rose (IEEE TCAD 2007): an FPGA's critical path 3 to 4 times an ASIC's, 3.4 to 4.6 on average in the thesis. The Artix-7 is TSMC 28 nm HPL |
| ② TSMC's gain per generation (at the same power) | × 2.98 to 3.67 | 28HPM→16FF+ above 65 %, →N7 about 30 %, →N5 15 %, →N3 10 to 15 % (N3E about 20 %), →N2 10 to 15 % |

- Multiplied: 50 MHz × (3.0 to 4.6) × (2.98 to 3.67), about 450 to 850 MHz.
- CoreMark would then be about 3,800 to 7,100 a second (at `-O2`'s 8.409/MHz).

**Why the clock does not rise (from the eighth run's timing report)**
- The worst path is the loop from the issue queue's wakeup and select into the busy bits: 24 entries and 6 issues in one cycle, the core of mmRISC-3's "work per cycle".
- 13 to 25 LUT levels a cycle, 86 to 88 % of the delay routing. Routing dominates, so the ASIC's gain is likely in the upper part of ①'s range.
- Still, an RTL made for a 20 ns cycle, ported as it is, has its clock set by this loop. Cores designed for ASICs reach GHz even on older processes (C910 2.5 GHz on 12 nm, P550 about 2.4 GHz on 7 nm); the difference is how the pipeline is cut.
- Approaching GHz would need re-pipelining, a redesign, and CoreMark/MHz would fall.

**On the sources**
- TSMC's own technology pages could not be read, so each generation's gain is taken from reports of TSMC's announcements (Tom's Hardware, AnandTech, IEEE Spectrum, WikiChip Fuse and others), as the document says.
- 28HPL is not faster than 28HPM, so counting from HPL the gain would be somewhat larger; on this point the estimate is on the cautious side.
- Power, area, corners and SRAM timing are not in the estimate.
<!-- /answer -->


## 402. 2026-12-04 11:39:43 JST

```text
(Not a prompt of the author: a subagent's report, recorded by the hook. TSMC's eight logic-technology pages loaded but gave no speed figures in their returned text. The Japanese log keeps the report as it came.)
```

## 403. 2026-12-04 11:40:07 JST

```text
(Not a prompt of the author: a subagent's report, recorded by the hook. Two AnandTech articles redirected to its forums; STATNANO gave 16FF+ against 28HPM. The Japanese log keeps the report as it came.)
```

## 404. 2026-12-04 11:48:51 JST

```text
As with mmRISC-2, please make a white paper (English and Japanese) under Doc.

- The content and structure basically follow the mmRISC-2 version: ../mmRISC-2/Doc/20261020_WhitePaper_mmRISC-2*
- The major milestones of the development to show outside: the time from the start of development until the logic verification of the whole CPU core passes, and the time until Linux's BusyBox and Debian run.
- In the purpose, I also want to include how the author's mind changed during the development: CoreMark, the number of issues, the operating frequency, the FPGA board.
- Include a description of each block of the CPU core's block diagram. If a name is an abbreviation, give its full name too. Include descriptions (purpose, function, effect) that let people who do not know superscalar or OoO get an image of it.
- State that all the exchanges of the author's prompts and the AI's answers are recorded in documents.
- Write the story of stumbling on the hang-ups so that people who do not know superscalar or OoO can get an image of the cause and the fix.
- Likewise for the change of the benchmark values by the initialization state inside the FPGA.
- I want to include the comparison of mmRISC-3's specification and performance with other similar cores and the commentary on its position.
- As a topic, I also want to include the consideration of what the operating frequency would be if mmRISC-3 were ported to the TSMC 2 nm process.
```

<!-- answer -->
**Claude Code's answer**

The white paper is made in English and Japanese and placed in Doc:
- [Doc/20261204_WhitePaper_mmRISC-3_J.pdf](../Doc/20261204_WhitePaper_mmRISC-3_J.pdf) (17 pages)
- [Doc/20261204_WhitePaper_mmRISC-3.pdf](../Doc/20261204_WhitePaper_mmRISC-3.pdf) (18 pages)

It is made and designed as mmRISC-2's: HTML and SVG figures printed to PDF by headless Chrome. The sources are in `Doc/src/` and `make_pdf.sh` makes it again. There are 11 figures, both languages made by `figs.py`. The board photo you provided is used too. Pushed to dev (259cfd5, Ref/ not included).

**Each request and where it is**

| Request | Where and what |
|---|---|
| The milestones to show outside | The cover's abstract and "mmRISC-3 in numbers": **32 days** to the whole CPU core's logic verification (lock-step with Spike, Linux in simulation), **37 days** to BusyBox on the board, **40 days** to Debian 13 |
| How the author's mind changed | Section 1.2: a table of how the four items (CoreMark target, width, clock, board) moved 10-23 → 10-24 → 11-02 → 11-05 → 12-04, quoting the prompts that turned them |
| The block diagram and each block | Section 3.1 compares in order and out of order in a figure; section 3.2's block diagram comes with about 25 blocks explained, each abbreviation with its full name, with purpose, function and effect (for example ROB = ReOrder Buffer, TAGE = TAgged GEometric-history-length predictor) |
| That every prompt and answer is recorded | Section 2.5 and the cover's numbers (400 exchanges, Doc/PROMPT_J.md and PROMPT.md) |
| The hang | Section 5.1, with a librarian picture: from a cancelled lookup the librarian went back without calling "free". A figure and the 2-line fix are included |
| The benchmark changing with the FPGA's initial state | Section 5.2, with a picture of a notebook of marks never erased; a figure and the values before and after the fix |
| The comparison with other cores and the position | Chapter 6: the comparison figure, a table of soft cores in absolute terms, the commentary |
| The TSMC 2 nm consideration | Chapter 7: about 450 to 850 MHz |

Following mmRISC-2's, it also has the AI's mistakes and the environment's traps, verification, an evaluation of design by Claude Code, and the human's role.

**To check**
- **How the author is referred to**: the text avoids pronouns for the author (they in English). The author's profile is mmRISC-2's as it is.
- **What the token counts cover**: the sums over the main conversation logs only (subagents' web searches not included), as the text says.
- **The English version's last page**: only the final note's line goes to page 18. If it matters, I will tighten it to 17 pages.
<!-- /answer -->

## 405. 2026-12-04 11:52:07 JST

```text
I placed the FPGA board's photo at Doc/mmRISC-3_FPGA_Board.png.
```

## 406. 2026-12-04 12:38:09 JST

```text
Thank you. It turned out well.
Please commit to main. Please also update the content of the About at the top right of the GitHub repository's top page to the latest.
```

## 407. 2026-12-04 12:40:20 JST

```text
Thank you. It turned out well. Please tighten the English version's last note to make it 17 pages.
Then please commit to main. Please also update the content of the About at the top right of the GitHub repository's top page to the latest.
```

## 408. 2026-12-04 12:42:24 JST

```text
Thank you. It turned out well. Add a row to the table of "2.5 Records and scale" saying that Claude is on the Pro plan. Please tighten the English version's last note to make it 17 pages.
Then please commit to main. Please also update the content of the About at the top right of the GitHub repository's top page to the latest.
```

<!-- answer -->
**Claude Code's answer**

main is moved up to 2ca10ca, the same as dev, and pushed (Ref/ not included). Next, the GitHub About is updated.
<!-- /answer -->

## 409. 2026-12-04 12:51:56 JST

```text
Tag main as Rev.01.
```

<!-- answer -->
**Claude Code's answer**

The tag Rev.01 points to 2ca10ca and is pushed. The record is committed to dev; main stays at the tag.
<!-- /answer -->

## 410. 2026-12-04 12:55:56 JST

```text
Make the Rev.01 release too.
```

<!-- answer -->
**Claude Code's answer**

The release is published (Latest, with both PDFs, identical to the tagged files). I'll commit the record to dev.
<!-- /answer -->

## 411. 2026-12-04 12:59:58 JST

```text
Move main up to the same place as dev too.
```

## 412. 2026-12-04 13:01:55 JST

```text
Please write a post for LinkedIn in English.
For mmRISC-2 I posted the two below, but this time the white paper is already made, so I want one post. I will paste the link when posting.
Make it eye-catching: fully automatic design by AI, the development period, 4 instructions issued at once, out of order, 9.131 CoreMark/MHz, the JTAG/cJTAG debugger (4 triggers) and so on. Also say that readers should refer to the white paper. The FPU's MFLOPS can be left out if there is no data now. Say that the FPU processes add / subtract / multiply and multiply-add at a 1-cycle pitch. Claim that the AI accomplished designing an advanced CPU automatically.

(Then mmRISC-2's two posts, pasted as they were posted, in English: the first on designing a 64-bit RISC-V core with Claude Code and booting Linux on an FPGA board in a month (RV64GC, L1/L2 caches, MMU, BTB, FPU, JTAG/cJTAG debugger; 50 MHz with WNS = 0.664 ns; single-issue in-order, 3.025 CoreMark/MHz on real hardware; 65.6 MFLOPS on FIR and 41.2 MFLOPS on dgemm), with a link; the second announcing the 18-page white paper in the Doc folder of the mmRISC-2 repository, with a link.)
```

<!-- answer -->
**Claude Code's answer**

It is 2,398 characters, within the limit of 3,000. The record is committed to dev.
<!-- /answer -->

## 413. 2026-12-04 13:16:59 JST

```text
Move main up to the same place as dev too.
```

## 414. 2026-12-04 17:15:34 JST

```text
Thank you very much. It was fun.
```
