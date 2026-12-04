# LitexSystem

The LiteX SoC on the Digilent Nexys Video (XC7A200T), phase 2 of `Doc/STRATEGY.md` (`Doc/BOARD.md` for the board).
Japanese: `README_J.md`.

**Where it stands (2026-12-04)**: mmRISC-3 (`cpu/mmrisc3`, `build3/`) runs on the board from the Quad-SPI flash at
power-on: the BIOS on J13's UART (115200 baud), then Linux, BusyBox by TFTP or Debian 13 from the card. Official
CoreMark 8.409 (`-O2`) / 9.131 (`-O3` + optimization), Dhrystone 3.953 / 5.087 DMIPS/MHz (`docs/BRINGUP.md` 67 to 69).

| Path | What |
|---|---|
| `scripts/build_stock.sh` | Step 2.0: LiteX's own Nexys Video target as it is (Rocket, 100 MHz, DDR3-800, SD card, Ethernet), generated here; Vivado on the Windows VM |
| `scripts/nexys_video_target.py` | The target as `build_stock.sh` runs it: LiteX's own, but the SD card PHY without LiteSDCard's card reset (`docs/BRINGUP.md` 10: the BIOS's `sdcard_init` hangs otherwise); `SD_CARD_RESET=1` keeps it; `--eth-dhcp` (step 2.3), which the target lacks: Ethernet with DHCP and no fixed local IP, as the Arty's target; the switches and buttons LVCMOS12, the LED chaser on the LEDs left (step 2.4) |
| `scripts/build_nexys_video.bat` | The Windows side's run, copied next to the tcl |
| `CPU=vexriscv_smp scripts/build_stock.sh` | The same with VexRiscv-SMP (RV32, 100 MHz) into `build_stock_vexriscv_smp/`: Rocket does not close 100 MHz on this part (`docs/BRINGUP.md` 2) |
| `scripts/program_nexys_video.bat` / `.tcl` | The bitstream into the FPGA over J12 (Vivado's hardware manager), copied next to the tcl |
| `scripts/program_nexys_video.sh` | The same from this Linux VM with openFPGALoader (J12 connected to the VM) |
| `scripts/flash_nexys_video.sh` | The bitstream into the Quad-SPI flash (S25FL256S) from this VM with openFPGALoader, verified, so that the FPGA loads it at power-on (JP4 on QSPI); optionally the flash dumped first (`docs/BRINGUP.md` 69) |
| `scripts/build_demo.sh` | LiteX's bare-metal demo for a build, with `boot.json` (SD card) and `vex.json` (TFTP) in `<build>/demo/`; with a name (`build_demo.sh LitexSystem/build mm2`), `mm2.json` for `mm2/demo.bin` on the TFTP server |
| `scripts/build_linux_vexriscv.sh` | Linux for the VexRiscv-SMP SoC: linux-on-litex-vexriscv's pre-built images (downloaded once) with the SoC's own DTB, as a TFTP folder (`vexlinux/`) and an SD card's files (`docs/BRINGUP.md` 12) |
| `scripts/build_soc.sh` | Steps 2.1 to 2.4: the SoC around mmRISC-2 (`cpu/mmrisc/`, its RTL from mmRISC-2's repository) on LiteX's Nexys Video target, LiteX at 100 MHz and the CPU at 50 MHz through crossings (`SYS_CLK` / `CPU_CLK`; both 50e6 is step 2.1's), the SD card and Ethernet with DHCP (TFTP server `REMOTE_IP`, default 192.168.0.42), the debug port on Pmod JA (`--cpu-jtag pmoda`), into `build/`; Vivado on the Windows VM (`docs/BRINGUP.md` 13, 15, 19, 23); `CPU=mmrisc3`: mmRISC-3 (`cpu/mmrisc3/`) into `build3/` (step 2.6, `docs/BRINGUP.md` 28) |
| `openocd/nexys_jtag.cfg`, `nexys_cjtag.cfg` | OpenOCD for the debug port on Pmod JA (FT2232H, 4-wire JTAG / 2-wire cJTAG) with an adapter without nSRST: mmRISC-2's configurations with `reset_config none` (`docs/BRINGUP.md` 25); either IDCODE, mmRISC-2's or mmRISC-3's (step 2.6) |
| `software/dramlat/` | The memory's latency and throughput as the CPU sees them: a bare-metal pointer chase (4 KB to 64 MB) and 16 MB read / write, run from the main RAM (`docs/BRINGUP.md` 27) |
| `scripts/build_dramlat.sh`, `scripts/run_dramlat.py` | `dramlat` built against a build's BIOS (`<build>/dramlat/`); loaded by the BIOS's serial boot over J13 and its output printed (from `litex>`, LiteX's demo by `reboot`, or after CPU RESET) |
| `scripts/jtag_check.tcl` | mmRISC-2's check of the debug port, for this SoC's identifier too: halt, misa, dcsr, a read through the system bus, a register written and put back, three steps, resume (`docs/BRINGUP.md` 23) |
| `cpu/mmrisc/` | mmRISC-2's LiteX wrapper (from mmRISC-2 Rev.02): the RTL read from `MMRISC2_HOME` (default `../mmRISC-2`); the CPU's own clock domain and crossings (step 2.2); the debug port on Pmod JA of either board, its status on the Nexys Video's LD0-LD3 (step 2.4) |
| `cpu/mmrisc3/` | Step 2.6: mmRISC-3's LiteX wrapper (`--cpu-type mmrisc3`): `RTL/CPU/TOP`'s `CPU_TOP` (`OOO_CPU`, `DBG_TOP`, a DMA port through the D$) from this repository; the clock domain, crossings and debug port as `cpu/mmrisc`; the memory bus split by address (main RAM to LiteDRAM, the ROM's lines onto the SoC bus, anything else answered with DECERR at once: the core fetches speculatively) (`docs/BRINGUP.md` 28) |
| `sim/run_sim.sh`, `sim/sim_main.cpp` | Step 2.6: LiteX's BIOS on `cpu/mmrisc3` in simulation: LiteX generates `litex_sim`'s SoC (LiteDRAM with its SDRAM model, the UART), Verilator builds it with `sim_main.cpp` (the clock, the UART to stdout, a command typed at `litex>`), without `litex_sim`'s own modules (libevent) (`docs/BRINGUP.md` 28) |
| `build_stock/` | The output (not in git): `gateware/` (Verilog, XDC, tcl, the bitstream), `software/bios/`, `csr.csv`, `csr.json` |
| `scripts/build_linux.sh` | Step 3.1: Linux for mmRISC-3 (OpenSBI `fw_jump` with `software/boot/mmrisc3_nexys.dts`, the kernel, BusyBox's initramfs) into `build3/linux/`: the TFTP folder (`mm3linux.json`), the SD card's files (`sdcard_initrd/`, `sdcard_ext4/`, `sdcard_debian/`) (`docs/BRINGUP.md` 37, 59) |
| `software/boot/mmrisc3_nexys.dts` | The device tree of mmRISC-3 on the Nexys Video (mmRISC-2's for the Arty, changed where the board and the CPU differ) |
| `scripts/linux_check.py`, `scripts/board_check.py` | Linux on the board (`mm3linux.json` by TFTP or the root on the card), the SD card and Ethernet, from this VM over J13's UART (`docs/BRINGUP.md` 34, 37) |
| `scripts/sd_linux.py` | Makes the card in J3 boot Linux, written from Linux on the board itself (`docs/BRINGUP.md` 39) |
| `scripts/build_debian.sh`, `scripts/sd_debian.sh` | Step 3.3: a Debian 13 root file system (sysvinit, gcc, git, gdb) by mmdebstrap, and its writing to the card's second partition (sudo) (`docs/BRINGUP.md` 59) |
| `scripts/board_shell.py` | Commands on Linux on the board from this VM over J13's UART, booting it first if needed (`docs/BRINGUP.md` 44) |
| `scripts/coremark_board.py` | Step 3.4: CoreMark under Linux on the board (the binaries by TFTP, each run validated); `BOOT=net` boots BusyBox by netboot with the card untouched, `LATE=<s>` runs again later (`docs/BRINGUP.md` 42, 65) |
| `software/bench/` | `build_coremark.sh` (CoreMark for Linux: the official builds), `build_bench.sh` and `bench3.sh` (CoreMark and Dhrystone at `-O2` / `-O3`, `dhry_shim.c`), `coremark_onboard.sh` (CoreMark built by gcc on the board under Debian) (`docs/BRINGUP.md` 42, 56, 59) |
| `scripts/stress_board.py` | Gate S3: the long stress test under Linux on the board (memory, Ethernet and SD at once; 120 minutes by default) (`docs/BRINGUP.md` 43) |
| `scripts/hang_dpc.tcl`, `openocd/nexys_jtag_raw.cfg` | Where the hart is at a freeze, by the Debug Module's registers over raw DMI scans, watching for a freeze; it also dumps the stall recorder when the bitstream has one (`docs/BRINGUP.md` 44, 50) |
| `scripts/rec_decode.py` | The stall recorder's dump made readable (`OOO_REC`, `docs/BRINGUP.md` 50; the board's bitstream has no recorder since BRINGUP 66) |
| `scripts/tick_probe.tcl`, `scripts/tick_watch.tcl` | Linux's tick looked at through the debug port, halting the hart or not (`docs/BRINGUP.md` 44) |
| `docs/BRINGUP.md` / `_J` | The bring-up record, a section a step from step 2.0 to the official figures and the flash (69 sections) |

The LiteX workspace and its Python environment are mmRISC-2's (`../mmRISC-2/LitexRocket`, the versions pinned by its
`LitexSystem/scripts/setup_litex.sh`); `LITEX_HOME` points elsewhere.

```bash
./LitexSystem/scripts/build_stock.sh
```

Then, on the Windows VM, in `LitexSystem\build_stock\gateware`: `build_nexys_video.bat`.

**Using the board** (mmRISC-3, `build3/`):
- Power on: the FPGA loads the flash's bitstream (written by `scripts/flash_nexys_video.sh`); the BIOS counts down and
  boots the SD card. Press Q at "Press Q or ESC" to stay at `litex>`.
- BusyBox by TFTP (the card untouched): at `litex>`, `eth_dhcp` then `netboot mm3linux.json` (the TFTP server
  192.168.0.42). Debian from the card: `sdcardboot`, then `root` at `login:`.
- Another bitstream for a trial: `scripts/program_nexys_video.sh <bit>` over JTAG (volatile; the flash stays).
- From this VM, with minicom closed: `coremark_board.py`, `board_shell.py`, `stress_board.py` drive the console.
