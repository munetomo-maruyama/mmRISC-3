# SIM/OCD: OpenOCD with OOO_CPU (step 1.8 J1)

[日本語](README_J.md)

OpenOCD (riscv-openocd) debugs `OOO_CPU` through its debug logic (`RTL/CPU/DBG`'s `DBG_TOP`), both in RTL under
Verilator, as mmRISC-2's `SIM/SIM_OCD` did its core (`Plan/OOC.md` 29.102).

```
OpenOCD --remote_bitbang (TCP)-- jtag_rbb.cpp (DPI-C) -- tb_OCD.sv:
    DBG_TOP (JTAG, the DTM, the DM) -- OOO_CPU's hart_*, reg_*, bm_*
    OOO_CPU's memory bus  -> AXI4_RAM at 0x8000_0000 (512 KB)
    OOO_CPU's peripheral bus (beyond CPU_MMIO's CLINT and PLIC) -> AXIL_RAM at 0x1200_0000 (4 KB)
```

Each remote_bitbang command is applied every 7 ns while the 50 MHz system clock runs on its own (`--timing`), so
the DTM's clock crossing meets a real debugger. After a reset (power-on, OpenOCD's SRST, ndmreset, hartreset) the
hart is started at 0x8000_0000 (`OOO_CPU` boot), and until then the DM shows it unavailable.

```bash
./run_ocd.sh
```

builds `tb_OCD` (`obj/`), runs it with OpenOCD and `test_ocd.tcl`, then again with authentication on (the key
0xbeefcafe, `riscv authdata_write`); PASS when both are. `test_ocd.tcl` is mmRISC-2's (50 checks): halt, GPRs, FPRs
and CSRs (misa, mhartid, dpc, dcsr), memory by every size on both buses, a block of 256 words, `load_image` /
`verify_image`, steps, a software breakpoint (the EBREAK written through the D$, fetched after the resume's
`fence.i`), a hardware breakpoint (an execute trigger, dcsr.cause 2), watchpoints on a store and a load (the
access not done when the hart halts; the store's line read while it is dirty in the D$), a free run and a halt, and
`reset halt` (before the first instruction).

`./run_ocd.sh top` (step 2.6) runs the same through `RTL/CPU/TOP`'s `CPU_TOP`, which joins `DBG_TOP` and `OOO_CPU`
as `tb_OCD` does, starts the hart itself and puts the DM's memory accesses through its arbiter with the DMA port
(idle here): **50 of 50 with and without authentication** (2026-11-28).

Since `LitexSystem/docs/BRINGUP.md` 50, 14 more checks on `OOO_CPU`'s stall recorder (`OOO_REC`), through the DM's
custom registers 0x70 to 0x7f with OpenOCD's `riscv dmi_read` / `dmi_write`, the second loop running: CONF, STATUS
not frozen, frozen by the debugger with the hart still running, the ring wrapped, FCYC before CYCLE, INDEX going on
at each DATA, the last entry a W of port 0 written within 200 cycles before the freeze, the ring standing while
frozen, the LQ's valid entries in the latched state equal to the ring from its head to its tail, re-armed and
running again: **64 of 64** with and without authentication, both tops (2026-11-30).

Since `LitexSystem/docs/BRINGUP.md` 66 the board's `CPU_TOP` has no recorder (its parameter `REC` 0 by default; its
deadlock found and fixed, the LUTs back for the board), and 0x70 to 0x76 read 0. `tb_OCD` takes `REC` (1 by default)
and gives it to both tops; `run_ocd.sh` passes the environment's `REC` (1 when unset) to Verilator and to
`test_ocd.tcl`, which with `REC=0` checks instead that the seven registers read 0: `REC=0 ./run_ocd.sh top` gives
**51 of 51** with and without authentication (2026-12-03). The benches that use the recorder (`run_ocd.sh` itself,
`SIM/STRESS`) keep it on.

Changed from mmRISC-2's: misa (0x800000000014112f), IDCODE (0x36d6d001), an FPR read back, and the reset: the
write-back caches lose what memory does not have yet (`RTL/CPU/DBG/README.md`), so memory is written and read after
`reset halt` instead of kept over it. The `Unable to insert program into progbuf` lines are OpenOCD probing CSRs
the core does not have (vlenb, mtopi) with a program buffer it does not have either: harmless, as in mmRISC-2.

Files: `tb_OCD.sv`, `openocd_sim.cfg`, `test_ocd.tcl`, `run_ocd.sh`; `jtag_rbb.cpp`, `AXI4_RAM.sv` and `AXIL_RAM.sv`
are mmRISC-2's, unchanged (a line in each header says so).
