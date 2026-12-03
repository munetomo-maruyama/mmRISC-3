# Bring-up of the Nexys Video

The record of phase 2 (`Doc/STRATEGY.md` 2.0 to 2.6), one section per step, newest at the end. Japanese:
`BRINGUP_J.md`. The board's facts and the plan for each part are in `Doc/BOARD.md`.

## 1. Step 2.0: LiteX's own target as it is (2026-11-24)

**What**: the most proven CPU first, before mmRISC-2 and mmRISC-3: litex-boards' `digilent_nexys_video.py` with
Rocket (variant `linux`, one core: `LitexConfig_linux_1_1`, RV64IMAFDC, Sv39, 16 KiB L1 caches), 100 MHz,
`A7DDRPHY` with the MT41K256M16 at DDR3-800, LiteSDCard on J3, LiteEth over RGMII. It checks the board, its DDR3 at
100 MHz, the SD slot and the gigabit port with nothing of ours in the way, and gives a Linux to compare with.

**Generated** (`scripts/build_stock.sh`, in the VM): the SoC's Verilog, XDC and Vivado tcl, the BIOS (43.6 KiB of the
128 KiB ROM). Map (as mmRISC-2's): ROM 0x1000_0000, SRAM 0x1100_0000 (8 KiB), CSRs 0x1200_0000, Ethernet buffers
0x3000_0000, CLINT 0x0200_0000, PLIC 0x0C00_0000, **main RAM 0x8000_0000, 512 MiB**; the clock 100 MHz.

**Taken from mmRISC-2's bring-up, not from the stock target**: the SD card's output registers in the I/O blocks
(mmRISC-2's BRINGUP 13: without it a build read the card in the BIOS but got CRC errors in Linux); physical
optimisation after placement and after routing (AggressiveExplore), as mmRISC-2's builds. **Left as they are for
this step** (`Doc/BOARD.md` 2, taken up at 2.1): the switches' `LVCMOS25` (not used by the stock SoC), the LED
chaser on all 8 LEDs, the static addresses (the target has no DHCP: the board 192.168.1.50, the TFTP server
192.168.1.100, both changeable at the `litex>` prompt with `eth_local_ip` / `eth_remote_ip`, or by `ETH_IP` /
`REMOTE_IP` when generating).

**Found**: mmRISC-2's venv lacks `pythondata-cpu-rocket` (the repository is in its workspace, not installed);
`build_stock.sh` finds it through `PYTHONPATH` and leaves the venv as it is.

**Next**: the Vivado run (the author's, `build_nexys_video.bat`): timing at 100 MHz (Rocket at 50 MHz on the Arty
had +0.409 ns; at 100 MHz on the -1 part it may not close: then Rocket at a lower clock is no use for DDR3-800, and
the fall-back for this step is VexRiscv at 100 MHz for the board's checks, with Linux on Rocket left to the CPU's
own crossing at 2.2), the LUTs, `report_power` (`Doc/BOARD.md` 10, 13). On the board: the BIOS prompt, LiteDRAM's
memory test, `sdcardboot` / reading the card, TFTP; then Linux on Rocket (linux-on-litex-rocket supports this board).

## 2. Step 2.0: Rocket at 100 MHz does not close; VexRiscv-SMP generated (2026-11-24)

**The run** (by the author, `build_nexys_video.bat` on section 1's output, Vivado 2025.1, 33 minutes): bitstream
written, but **WNS −5.208 ns, TNS −31,934 ns, 14,607 endpoints failing** (of 59,393 in the 100 MHz domain); hold
+0.034 ns. Every other clock met: the 100 MHz input +7.755 ns, the DDR3's `clkout3` +1.246 ns, Ethernet's RX +1.272
ns. **37,563 LUTs (28.1 %)**, 19,417 FF, 40.5 BRAM tiles, 15 DSP; `report_power` **1.04 W** on chip (0.87 W
dynamic), junction 28.4 °C at 25 °C ambient: no cooling question at this size (`Doc/BOARD.md` 10, 13).

**The path**: all inside Rocket: the I$'s output (`frontend/icache/s2_dout`) → the decode → the enables of EX's
operand registers (`core/ex_reg_rs_msb`), 14.66 ns, 15 levels, 84 % route. Rocket's pipeline needs about 15 ns
on the -1 part (about 65 MHz), as its 50 MHz on the Arty (+0.409 ns) suggested. A lower system clock is no way
out: the DDR3 runs from it (1:4), and below 75 MHz it is under DDR3's lowest data rate with the DLL on (DDR3-600,
`Doc/BOARD.md` 4); Rocket at its own clock behind a crossing is step 2.2's work, not LiteX's target as it is.

**Found in `build_stock.sh`**: LiteX's XDC ends without a newline, and the appended comment ran onto its last line,
so Vivado dropped `set_clock_groups ... sys_clk ... main_crg_clkin_signal -asynchronous` (CRITICAL WARNING 17-170).
No effect on this result (the one path between the two met by +2.717 ns, the failures are inside the 100 MHz
domain); fixed (a newline first). Stock warnings left as they are: `create_clock` on `eth_rx_clk` / `eth_tx_clk`
nets that synthesis renamed.

**So, as section 1 planned**: the board's checks with **VexRiscv-SMP at 100 MHz** (`CPU=vexriscv_smp
./LitexSystem/scripts/build_stock.sh`, into `build_stock_vexriscv_smp/`): RV32IMA with Sv32, one core, 4 KiB L1
caches, on LiteDRAM's 128-bit port directly, coherent DMA (the SD card's), what linux-on-litex-vexriscv runs on
this board at 100 MHz; its netlist pre-generated (`..._Ldw128_Cdma_Ood`, with `--hardware-breakpoints 0`: with the
default 1 LiteX would run SpinalHDL through sbt, which downloads). Its map is VexRiscv's: ROM 0x0000_0000, SRAM
0x1000_0000, main RAM **0x4000_0000, 512 MiB**, CSRs 0xF000_0000, Ethernet 0x8000_0000. The rest as section 1
(DDR3-800, SD, Ethernet at 192.168.1.50 / .100, the SD registers in the I/O blocks). Linux on Rocket, the
64-bit reference, waits for 2.2's crossing (Rocket at 50 MHz, LiteX at 100 MHz) or is dropped for mmRISC-2's own.

**Next**: the Vivado run of `build_stock_vexriscv_smp` (the author's, `build_nexys_video.bat` there).

## 3. Step 2.0: VexRiscv-SMP at 100 MHz: met (2026-11-24)

**The run** (by the author, `build_nexys_video.bat` in `build_stock_vexriscv_smp/gateware`, 8 minutes): **all
constraints met: WNS +0.631 ns, TNS 0, hold +0.026 ns**; the 100 MHz input +7.914 ns, the DDR3's `clkout3` +1.215
ns, Ethernet's RX +1.272 ns. **9,262 LUTs (6.9 %)**, 8,433 FF, 27.5 BRAM tiles, 4 DSP; `report_power` **0.76 W**
(0.60 W dynamic), junction 27.5 °C. The only critical warnings are the stock ones (`create_clock` on the renamed
`eth_rx_clk` / `eth_tx_clk` nets); section 2's dropped `set_clock_groups` is now read (the newline fix works).

**The worst path is LiteDRAM's, not the CPU's**: a bank machine's command address → its tRAS counter's reset
(`bankmachine7 ... trascon_count`), 10 levels, +0.631 ns. LiteX's own logic at 100 MHz has about 0.6 ns to spare;
worth remembering at 2.2 and 2.6, where LiteX stays at 100 MHz around a CPU at 50 MHz.

Also seen: the author's second run of section 1's Rocket build (in `build_stock/`, by mistake for this one) gave the
same result to the digit (WNS −5.208 ns, 14,607 endpoints, 37,563 LUTs, 1.04 W): the flow is reproducible.

**Step 2.0's Vivado part is done**: a bitstream of LiteX's own SoC on this part at 100 MHz with DDR3-800, the SD
card and Ethernet (`build_stock_vexriscv_smp/gateware/digilent_nexys_video.bit`). **Next, on the board** (when it is
there): the BIOS prompt on the UART (115,200 baud), LiteDRAM's calibration and memory test of 512 MiB, the SD card
(`sdcardboot`, reading a block), TFTP from 192.168.1.100 over the gigabit port; then Linux (linux-on-litex-vexriscv's
images for this board) as the reference.

## 4. Step 2.0 on the board: the procedure (2026-11-24)

The board is here. **Found before starting**: the LAN is 192.168.0.0/24 (the TFTP server, this Ubuntu VM bridged,
is 192.168.0.42), not 192.168.1.x; and the BIOS's `eth_local_ip` / `eth_remote_ip` commands exist only with a dynamic
IP, which this target cannot give (`Doc/BOARD.md` 2), so section 1 was wrong to call them changeable at the prompt.
`build_stock_vexriscv_smp` is generated again with **the board at 192.168.0.50** (no answer to ARP there before) and
**the server at 192.168.0.42** (`CPU=vexriscv_smp ETH_IP=192.168.0.50 REMOTE_IP=192.168.0.42`); only the BIOS's
constants change, so section 3's timing holds, but the bitstream needs Vivado again for TFTP. Section 3's bitstream
(192.168.1.x) serves for everything but TFTP.

**New here**: `scripts/program_nexys_video.bat` / `.tcl` (the bitstream into the FPGA over J12 from Vivado's hardware
manager, volatile), `scripts/build_demo.sh` (LiteX's bare-metal demo linked at main RAM, with `boot.json` for the SD
card and `vex.json` for TFTP: the server's `boot.json` is mmRISC-2's Linux, at addresses that on this SoC are not
RAM, so it must not be taken).

**The checks, in order** (J12 to the Windows VM for programming, J13 to a terminal at 115,200 8N1, no flow control;
JP4 on JTAG; no SD card at first):
1. **Program**: `program_nexys_video.bat` in `build_stock_vexriscv_smp\gateware`. Expected: the LiteX banner, `CPU: VexRiscv SMP-LINUX @ 100MHz`, the
   identifier `LiteX SoC on Nexys Video` with its build date.
2. **DDR3**: the BIOS calibrates at boot (`Initializing SDRAM @0x40000000...`, write leveling, read leveling per
   module, `Memtest OK`, the speeds). Then at `litex>`: `mem_test 0x40000000 0x20000000` (all 512 MiB, a few
   minutes) and `mem_speed 0x40000000 0x1000000`. Press Q or ESC at the boot to stop the automatic boot.
3. **UART load** (needs no card or network): `litex_term --kernel demo.bin --kernel-adr 0x40000000 /dev/ttyUSB0`
   from the demo folder, then `reboot`: the demo's prompt (`help`, `led`, `donut`).
4. **SD card**: a spare FAT card (not mmRISC-2's `LITEXBOOT`) with `demo.bin` and `boot.json` in its root, written
   from the Mac (the stale-mount problem of mmRISC-2), in J3 under the board; `sdcard_init`, `sdcardboot`: the demo.
5. **TFTP** (after the Vivado run of the regenerated SoC): `sudo cp demo.bin vex.json /srv/tftp/` on this VM,
   the RJ-45 on the gigabit switch; `netboot vex.json`: the demo.

Then Linux as the reference (linux-on-litex-vexriscv's images for this board, to be fetched).

## 5. Step 2.0 on the board: the BIOS and the DDR3 (2026-11-25)

**Programming**: `program_nexys_video.bat` failed at `open_hw_target` ("There is no current hw_target"): the
hw_server it had just launched did not list the cable yet. Programmed from the Vivado GUI instead. The tcl now looks
for the targets again for up to 20 s (`refresh_hw_server`) and opens the first.

**The BIOS** (section 3's bitstream, the BIOS of 2026-11-24 17:02, local IP 192.168.1.50): the banner, `CPU: VexRiscv
SMP-LINUX @ 100MHz`, `SDRAM: 512.0MiB 16-bit @ 800MT/s (CL-6 CWL-5)`, **the board, the 100 MHz clock, the UART on
J13 and the BIOS work**.

**The DDR3**: read leveling found its window in bitslip 2 for both byte lanes (m0, m1: delays 9 ± 7 taps, 15 good of
32), with a second window in bitslip 3 (from tap 19 to the end); `Memtest OK` on the BIOS's 2 MiB; **156.6 MiB/s
write, 77.8 MiB/s read** (sequential, the CPU's 32-bit Wishbone; not the DDR3's limit). **DDR3-800 calibrates on
this board's part** (`Doc/BOARD.md` 4, concern 4).

**Where it stopped**: after the serial boot's timeout (the `sL5DdSMmkekro` is its request to `litex_term`, normal
in another terminal), `Booting from SDCard in SD-Mode...`, `Booting from boot.json...`, then nothing. A card was in
J3 and the BIOS read its FAT partition and its `boot.json` (so the SD slot, the card's initialisation and LiteSDCard's
reads work); if the card was mmRISC-2's `LITEXBOOT`, its `boot.json` loads `Image` (15 MB) to 0x8020_0000 and
`fw_jump.bin` to 0x8000_0000, which on this SoC are not RAM (the Ethernet buffers at 0x8000_0000, nothing above
0x8000_2000): the load goes to no memory, and the BIOS does not come back. Section 4 asked for no card at first;
the card's own `boot.json` must be the demo's (`build_demo.sh`).

**Next**: without the card (or Q / ESC at "Press Q or ESC"), `mem_test 0x40000000 0x20000000`; then the UART load,
the demo's card, TFTP, as section 4.

## 6. Programming from the Linux VM (2026-11-25)

Section 5's retry did not help: the batch Vivado's hw_server listed no cable for 20 s (`ERROR: no JTAG cable
found`), while the GUI programs the board. Not pursued further on the Windows side (the GUI stays the fall-back).

**From this VM instead**: `scripts/program_nexys_video.sh` runs `openFPGALoader -b nexysVideo <bit>` (installed in
`/usr/local/bin`, its board list has `nexysVideo` on the `digilent_b` cable; the Digilent udev rules are there). J12's
FT2232H (0403:6010) has to be connected to this VM in Parallels; J13's FT232R (0403:6001) already is
(`/dev/ttyUSB0`, the author's minicom). With both here, programming and the console are on one side.

## 7. Step 2.0 on the board: programmed from Linux, 512 MiB tested (2026-11-25)

J12 connected to this VM: `openFPGALoader -b nexysVideo` loaded section 3's bitstream into the FPGA (rc 0; J12's port
B appears as `/dev/ttyUSB1`, J13's UART as `/dev/ttyUSB0`). **Programming from Linux works** (`program_nexys_video.sh`).
The console was driven from here (pyserial at 115,200: Q at "Press Q or ESC", then commands); no card in J3 this
time.

- Calibration as section 5 (m0 bitslip 2, 9 ± 7 taps; m1 8 ± 6), `Memtest OK` on 2 MiB.
- **`mem_test 0x40000000 0x20000000`: `Memtest OK` on all 512 MiB** (write then read of the whole of it).
- `mem_speed 0x40000000 0x1000000` (16 MiB): 159.6 MiB/s write, 78.0 MiB/s read.

**The DDR3 at DDR3-800 is good on this board.** (The script waited for the prompt as plain `litex>`, but the BIOS
colours it with ANSI codes, so it waited its full time after each command; it now strips them.)

**Next**: the demo over the UART (`litex_term --kernel`), the demo's SD card, TFTP after the regenerated SoC's Vivado run.

## 8. Step 2.0 on the board: the demo over the UART and over TFTP (2026-11-25)

The author's runs, with the regenerated SoC's bitstream (Vivado rerun; the banner shows `Local IP: 192.168.0.50`).

- **The demo over the UART: OK.** `litex_term --kernel demo.bin --kernel-adr 0x40000000 /dev/ttyUSB0`: the BIOS's
  serial boot asked for it, 7,072 bytes uploaded at 10.6 KB/s, `Liftoff!`, the demo's prompt `litex-demo-app>` and
  its commands (`help`, `led`, `donut`, `helloc`).
- **TFTP: OK.** At `litex>` (Q at "Press Q or ESC"): `netboot vex.json`: Local IP 192.168.0.50, Remote IP
  192.168.0.42 (this VM's tftpd-hpa), `Copying demo.bin to 0x40000000... (7072 bytes)`, `Liftoff!`, the demo's
  prompt. **Ethernet (the RGMII PHY) and the TFTP path work.**
- **SD card: not yet tested.** `sdcard_init` and `sdcardboot` were typed at the demo's prompt `litex-demo-app>`,
  which does not know them (it answers nothing); they are the BIOS's commands, at `litex>`. Again: the card with
  `demo.bin` and `boot.json` in J3, then either let the serial boot time out (the BIOS goes on to the SD card by
  itself: "Booting from SDCard in SD-Mode...") or press Q and type `sdcardboot` at `litex>`.

**Next**: the SD card at `litex>`; then Linux on VexRiscv-SMP as a reference (linux-on-litex-vexriscv's images).

## 9. Step 2.0 on the board: the SD card hangs before any file is loaded (2026-11-25)

With the demo's card (`boot.json` 33 bytes, `demo.bin` 7,072 bytes, written from the Mac), `sdcardboot` at `litex>`
printed `Booting from SDCard in SD-Mode...`, `Booting from boot.json...`, then nothing: **the same stop as section 5**.

**Section 5's explanation was wrong.** In the BIOS (`boot.c`), `boot.json` itself is read with no message
(`fatfs_load_file(..., progress 0)`); each image of it then prints `Copying <file> to <addr> (<n> bytes)...`, and
every error on the way prints a line (`filesystem mount failed`, `cannot open`, `invalid boot JSON`). Here not even
`Copying demo.bin` appeared, nor an error: **the BIOS hangs inside the SD card's first accesses** (FatFs's mount,
or the read of `boot.json`), before any address of `boot.json` is used. It did not read the card's FAT and
`boot.json`, as section 5 said; mmRISC-2's card stopped for the same reason, not for its load addresses.

Where it can hang in LiteSDCard's driver (`liblitesdcard/sdcard.c`): `sdcard_wait_cmd_done()` and
`sdcard_wait_data_done()` poll the core's events with no time limit (only the DMA's wait has one, 1 s). So either:

1. **a command or a data transfer never completes** (the card's initialisation or a block read: the SD clock, the
   card's power on `rst` V20, the CMD / DAT lines), or
2. **the DMA cannot write where the BIOS reads into.** The BIOS's buffers (FatFs's sectors, `boot_json_buffer`) are
   in the 8 KiB SRAM at 0x1000_0000; with `--with-coherent-dma`, LiteSDCard's `block2mem` DMA goes through
   VexRiscv-SMP's coherent DMA port (`soc.h`: `CONFIG_CPU_HAS_DMA_BUS`), which may reach only the main RAM; a
   stalled DMA would back up the data path and leave `sdcard_wait_data_done()` waiting for ever.

**The check** (at `litex>`, after the reset button and Q at "Press Q or ESC"), in this order:

| Command | Tells |
|---|---|
| `sdcard_detect` | the card-detect pin (`inserted`) |
| `sdcard_init` | the initialisation: `Initialize SDCard: OK` / `Failed`, or a hang (case 1) |
| `sdcard_read 0 0x40000000` | block 0 by DMA into the main RAM: a dump ending in `55 aa` |
| `sdcard_read 0` | block 0 by DMA into the SRAM (the command's stack buffer): a hang here alone is case 2 |

## 10. Step 2.0 on the board: the SD card's hang found: LiteSDCard's card reset against the BIOS's timing (2026-11-25)

Driven from this VM (the author's minicom closed): the board programmed by `openFPGALoader`, the console by pyserial,
with the BIOS's `mem_read` / `mem_write` on the SD core's CSRs (0xF000_4000) to run the card by hand.

**What hangs: `sdcard_init`.** `sdcard_detect`: `SDCard inserted.`; `sdcard_init`: no answer in 240 s (more than
any of its bounded loops should take), the board then answering again only after a new bitstream. Not case 2 of
section 9: the DMA works into both memories (below).

**By hand, every step of the initialisation works** (the PHY initialised, then each command's events read back):

| Step | Result |
|---|---|
| CMD0, CMD8 (0x1AA) at 400 kHz | done; R7 `08 000001AA`: the card answers, a ver2.00 card |
| CMD55 + ACMD41 (0x70FF8000) | the second ACMD41 `C0FF8000`: ready, CCS = 1 (SDHC); also with the clock at 25 MHz from CMD8 on, as the BIOS |
| CMD2, CMD3, CMD9, CMD7, CMD16 (512) | done; CID `SMT02...`, RCA 0x13AB |
| CMD6 (switch to SDR25, 64 bytes by DMA into the main RAM) | done, DMA done, the status `00 C8 80 01 ...` |
| `sdcard_freq 25000000`, `sdcard_read 0 0x40002000` | the MBR (a FAT32 partition, type 0x0C, at LBA 8192 and a Linux one, 0x83), `55 AA` |
| CMD55 + ACMD51 (SCR, 8 bytes by DMA) | `02 85 80 83 ...`: 1- and 4-bit buses |
| CMD55 + ACMD6 (4-bit), the PHY at 4X, `sdcard_read 0 0x40004000` | the MBR again |
| `sdcard_read 0` (into the SRAM, 0x1000_1CE0) | the MBR again: **the coherent DMA reaches the SRAM** |

So the card, the pins, the PHY, the core and the DMA all work; what the BIOS does differently is its timing.

**The cause.** LiteSDCard b0d2771 (2026-06-19, "phy: Reset SD card during initialization when available") gave
`SDPHYInit` a `RESET` state, entered on each write of `phy_init_initialize` on boards with an `rst` pad (the Nexys
Video's V20, the card's power switch): 4096 SD clocks with `card_reset` high (the card unpowered) and CMD / DAT
driven high, about 10 ms at the 400 kHz of initialisation, then the 80 clocks of `INITIALIZE`. The PHY ORs every
submodule's pad outputs, so a command sent meanwhile goes out as all ones, to an unpowered card. The BIOS's
`sdcard_init()` (unchanged) writes `phy_init_initialize`, waits 1 ms (`busy_wait(1)`), sends CMD0 and CMD8: CMD8
times out (the command timeout is 1 s: `cmd_timeout=10e-1` in `add_sdcard`), and the loop tries again up to 1000
times, each try a new write of `phy_init_initialize`, so a new reset: **some 1000 × 1 s, 17 minutes, before
`sdcard_init` gives up**; `sdcardboot` (FatFs's `disk_initialize`) likewise. By hand the UART's own pace put tens of
milliseconds between the write and CMD0, so the reset was over.

**Measured: `sdcard_init` let run to its end printed `Initialize SDCard: failed` after 1,003.3 s**: 1000 tries
of the 1 s timeout plus the 3 ms of `busy_wait` in each, as computed: every CMD8 of the loop went into a reset.

**The fix (mmRISC-3's side).** `scripts/nexys_video_target.py` runs LiteX's target with `SDPHYInit` built without the
reset (`with_reset=False`): the state machine goes from `IDLE` to `INITIALIZE` as before b0d2771, `card_reset` stays
0 (the `rst` pad low, the card powered from the configuration on). `build_stock.sh` now runs it (`SD_CARD_RESET=1`
keeps the stock PHY). The VexRiscv-SMP SoC regenerated (LAN IPs as before): in the Verilog only the state machine's
`IDLE` transition differs (`next_state = 2'd2`, not `1'd1`). It needs Vivado again; the last bitstream is kept as
`digilent_nexys_video_sdreset.bit`. (A fix in the BIOS, waiting > 10 ms after `phy_init_initialize`, would be the
upstream one; it is LiteX's tree, mmRISC-2's workspace, so not changed here.)

## 11. Step 2.0 on the board: the SD card boots (2026-11-26)

**Vivado (the author's run of section 10's SoC): met**: WNS +0.758 ns, TNS 0, hold +0.021 ns, every clock met; 9,244
LUTs, 27.5 BRAM tiles, 0.757 W (section 3: 9,262 LUTs, 0.76 W; the PHY's reset counter gone). The two critical
warnings are the same as section 3's run.

**On the board** (programmed from this VM, the demo's card as in section 9):

- The banner: `Local IP: 192.168.0.50`.
- `sdcard_detect`: `SDCard inserted.` **`sdcard_init`: `Initialize SDCard: OK` in 0.1 s** (1,003 s and `failed` before).
- `sdcard_read 0` (into the SRAM): the MBR, `55 AA`.
- **`sdcardboot`**: `Booting from boot.json...`, `Copying demo.bin to 0x40000000 (7072 bytes)...`, `Liftoff!`, the
  demo's prompt.
- **With nothing pressed after programming**: the serial boot's `Timeout`, then `Booting from SDCard in SD-Mode...`
  and the same load and `Liftoff!`: the BIOS boots from the card by itself.

**Step 2.0's board checks done** but Linux: the BIOS, DDR3-800 (all 512 MiB), the UART load, TFTP over Ethernet, the
SD card. **Next**: Linux on VexRiscv-SMP as a reference (linux-on-litex-vexriscv's images, to download), or step 2.1.

## 12. Step 2.0 on the board: Linux on VexRiscv-SMP (2026-11-26)

**The images**: linux-on-litex-vexriscv's pre-built ones (its issue 164, `linux_2022_03_23.zip`, 5.4 MB, downloaded
with the author's leave): Linux 5.14.0 (Buildroot 2021.08, GCC 10.3), Buildroot's `rootfs.cpio`, OpenSBI v0.8
(`LiteX / VexRiscv-SMP` platform). The archive's `rv32.dtb` is not this SoC's (64 MiB, other interrupt numbers), so
the device tree is generated from this SoC's `csr.json` (`litex_json2dts_linux`): 512 MiB, the UART at 0xF000_1000,
`liteeth` (interrupt 3), `litex,mmc` (interrupt 4, 4-bit), PLIC at 0xF0C0_0000, CLINT at 0xF001_0000.
`scripts/build_linux_vexriscv.sh` does it all (the download once) and puts the files in a TFTP folder `vexlinux/`
(the server's `Image` and `boot.json` are mmRISC-2's) and in an SD card's set; it reproduces the booted files byte
for byte. The author copied `vexlinux/` to `/srv/tftp` (sudo).

**The boot** (programmed from this VM, `netboot vexlinux/boot.json` at `litex>`):

- TFTP: `Image` 7,531,468 bytes, `rv32.dtb`, `rootfs.cpio` 3,781,632 bytes, `opensbi.bin`; `Liftoff!` at 0x40F0_0000.
- OpenSBI v0.8: `Platform Name: LiteX / VexRiscv-SMP`, `Boot HART ISA: rv32imas`, firmware at 0x40F0_0000.
- Linux: `Machine model: digilent_nexys_video`, memory 0x4000_0000 to 0x5FFF_FFFF, `Memory: 503476K/524288K
  available`, SBI v0.2 (TIME, IPI, RFENCE, HSM), PLIC 32 interrupts, the timer at 100 MHz, 200 BogoMIPS, one CPU.
- `liteeth f0002000.mac eth0: irq 2 slots: tx 2 rx 2`; `litex-mmc`: `mmc0: new SDHC card at address 13ab`,
  `mmcblk0: mmc0:13ab SE032 28.8 GiB`, `p1 p2`, the card clocked at 25 MHz.
- `Initramfs unpacking failed: invalid magic` is the 8 MiB initrd window past the 3.8 MB archive (the archive itself
  unpacked: `/init` runs); the kernel line's `ip=` is ignored (no IP autoconfiguration in this kernel).
- **`Welcome to Buildroot`, `buildroot login:` 81 s after `netboot`** (most of it TFTP); root logged in.

**Checked at the shell**:

| Command | Result |
|---|---|
| `uname -a` | `Linux buildroot 5.14.0 #1 SMP ... riscv32 GNU/Linux` |
| `cat /proc/cpuinfo` | `isa: rv32i2p0_ma`, `mmu: sv32` |
| `free` | 511,872 kB total, 501,592 kB free |
| `ip addr add 192.168.0.50/24 dev eth0`, `ip link set eth0 up` | `UP,LOWER_UP`; an IPv6 address from the LAN's router too |
| `ping -c 5 192.168.0.42` | 5 of 5, 8.5 to 45 ms |
| `cat /proc/partitions` | `mmcblk0` 30,220,288 blocks, `p1` 512 MiB, `p2` 4.7 GiB |
| `mount -o ro /dev/mmcblk0p1 /mnt` | `boot.json`, `demo.bin`; `demo.bin`'s md5 the same as the file it was copied from |
| `cat /proc/interrupts` | `eth0` 29, `litex-mmc` 80, `riscv-timer` (the UART polled) |

**Step 2.0 done**: LiteX's own target on the board with the BIOS, DDR3-800, the UART, TFTP, the SD card and Linux,
the CPU VexRiscv-SMP (Rocket does not close 100 MHz on this part, section 2; Linux on Rocket waits for 2.2's
crossing). One change from the stock target is needed: the SD card PHY without LiteSDCard's card reset (section 10).

The author booted it again by hand (2026-11-26): minicom on `/dev/ttyUSB0`, the CPU RESET button, Q at "Press Q or
ESC", `netboot vexlinux/boot.json`, Buildroot's login.

## 13. Step 2.1: mmRISC-2 on the Nexys Video, generated (2026-11-26)

**What**: LiteX's own Nexys Video target (through `nexys_video_target.py`, as step 2.0) with **mmRISC-2 as the CPU**
(Rev.02), the whole SoC at 50 MHz: the first light of the board with the project's own CPU.

- `cpu/mmrisc/`: mmRISC-2's LiteX wrapper (`core.py` and the BIOS's `crt0.S`, `boot-helper.S`, headers) copied from
  `mmRISC-2/LitexSystem/cpu/mmrisc`. Two changes: the RTL is read from mmRISC-2's repository (`MMRISC2_HOME`, by
  default `../mmRISC-2`; its RTL unchanged since Rev.02), not copied; the debug port defaults to `none` (its pins,
  switches and LEDs are the Arty's; the Nexys Video's at step 2.4).
- `scripts/build_soc.sh`: `--cpu-type mmrisc --sys-clk-freq 50e6 --l2-size 0`, AggressiveExplore after placement and
  routing (as mmRISC-2's), out to `LitexSystem/build/` (not in git); the tcl's paths relative (to this repository,
  mmRISC-2's RTL: `../../../../mmRISC-2/RTL/...`); the Windows side's `build_nexys_video.bat` copied beside it.
- Not yet: the SD card and Ethernet (step 2.3), the debug port (2.4). The BIOS goes to its prompt after the serial
  boot's timeout.

**The generated SoC**: the MMCM gives sys 50 MHz, sys4x and sys4x_dqs 200 MHz, IDELAYCTRL 200 MHz; mmRISC-2's map
(ROM 0x1000_0000, SRAM 0x1100_0000, CSRs 0x1200_0000, CLINT 0x0200_0000, PLIC 0x0C00_0000), **main RAM 0x8000_0000,
512 MiB**; the CPU's DMA bus declared (`CONFIG_CPU_HAS_DMA_BUS`); the memory bus 64 bits to LiteDRAM's 128; the BIOS
23.4 KiB. **The DDR3 runs at 4 × 50 MHz, DDR3-400** (CL 6, CWL 5), below JEDEC's range: option D of `Doc/BOARD.md` 4,
a trial for the BIOS's prompt only; step 2.2 puts LiteX at 100 MHz and the CPU at 50 MHz through crossings.

**Next**: Vivado on the Windows VM (`LitexSystem\build\gateware\build_nexys_video.bat`), then the board
(`program_nexys_video.sh LitexSystem/build/gateware/digilent_nexys_video.bit`): the banner, `CPU: mmRISC-2 (RV64GC)
@ 50MHz`, the DDR3's calibration at 400 MT/s, the prompt.

## 14. Step 2.1 on the board: mmRISC-2's BIOS prompt (2026-11-26)

**Vivado (the author's run of section 13's SoC): met**: WNS +0.387 ns at 20 ns (sys, 78,032 endpoints), TNS 0, hold
+0.035 ns, every clock met; no critical warning. **45,954 LUTs (34.3 %)**, 25,949 FF, 94.5 BRAM tiles, 32 DSPs,
0.824 W.

**On the board** (the author programmed it; minicom on J13):

- The banner: `CPU: mmRISC-2 (RV64GC) @ 50MHz`, `SDRAM: 512.0MiB 16-bit @ 400MT/s (CL-6 CWL-5)`, `MAIN RAM:
  512.0MiB`, the BIOS of 2026-11-26 01:09:57.
- **The DDR3 at 400 MT/s calibrates**: one window, bitslip 1 on both byte lanes, delays 16 ± 14 taps (30 of 32 good:
  at 400 MT/s the bit time, 2.5 ns, is about all 32 taps of 78 ps). `Memtest OK` on 2 MiB at 0x8000_0000.
- Memspeed: 52.6 MiB/s write, 38.9 MiB/s read (the BIOS's loop on mmRISC-2 at 50 MHz through its caches; VexRiscv's
  at 100 MHz, section 5: 156.6 / 77.8).
- The serial boot's `Timeout`, `No boot medium found` (no SD card or Ethernet in this SoC), **`litex>`**.

**Gate of step 2.1 met: the LiteX BIOS's prompt on the board with mmRISC-2.** The DDR3 at DDR3-400 is outside
JEDEC's range and worked on this board's part, as on the Arty (a trial only, `Doc/BOARD.md` 4 option D). **Next**:
step 2.2, LiteX at 100 MHz (DDR3-800, as step 2.0) and the CPU at 50 MHz through crossings; its gate the memory test
of all 512 MiB.

## 15. Step 2.2: LiteX at 100 MHz, the CPU at 50 MHz through crossings, generated (2026-11-26)

**What** (`Doc/BOARD.md` 4, option A): LiteX at its default 100 MHz on this board, so LiteDRAM runs the DDR3 at
DDR3-800 as step 2.0, within JEDEC's range on every part the board may carry; mmRISC-2 at 50 MHz in a clock domain of
its own; its three buses cross in its wrapper.

**`cpu/mmrisc/core.py`**:

- `--cpu-clk-freq` (`build_soc.sh`: `CPU_CLK`, default 50e6; `SYS_CLK` default 100e6). When it differs from sys,
  `add_soc_components` adds a clock domain `mmrisc` to the CRG's MMCM (`create_clkout`, its reset from the MMCM's
  lock as every LiteX domain); with equal clocks nothing crosses (`SYS_CLK=50e6 CPU_CLK=50e6` is step 2.1's SoC).
- CPU_TOP's buses now have names of their own (`cpu_mem`, `cpu_mmio`, `cpu_dma`, in the CPU's domain) beside the ones
  LiteX sees (`mem_axi`, `mmio_axil` → Wishbone, `dma_bus`, in sys), joined by LiteX's crossings: the memory bus by
  `AXIClockDomainCrossing` (CPU → sys, then LiteX's 64 → 128-bit converter to LiteDRAM), the peripheral bus by
  `AXILiteClockDomainCrossing` (CPU → sys, then `AXILite2Wishbone`), the DMA bus by `AXILiteClockDomainCrossing`
  (sys → CPU). Each channel is an `AsyncFIFO` of 4 (gray pointers through `MultiReg`).
- The interrupts (LiteX's event managers' levels) and LiteX's CPU reset (ctrl's `cpu_rst`, a level) through
  `MultiReg` into the CPU's domain; the SoC reset (`soc_rst`) resets the MMCM, so every domain. CPU_TOP's `clk`,
  `rst_n`, `rst_dbg_n` from the `mmrisc` domain.
- `CLINT_TICK_DIV` from the CPU's clock (`cpu_clk / 500 kHz` = 100): `mtime` stays at 500 kHz.
- The BIOS's banner prints sys's clock, so the CPU's name says its own: `mmRISC-2 (RV64GC, CPU 50MHz)`.

**The generated SoC**: the MMCM (VCO 1,200 MHz) gives sys 100 MHz (÷12), sys4x and sys4x_dqs 400 MHz (÷3, the second
at 90°), IDELAYCTRL 200 MHz (÷6), clk100 (÷12), **mmrisc 50 MHz (÷24)**: one MMCM, so the two clocks are related
and Vivado times the FIFOs' data paths (10 ns), while the `MultiReg`s are false paths (LiteX's `mr_ff`
constraint). `CONFIG_CLOCK_FREQUENCY` 100 MHz (the BIOS's timer and UART), the DDR3 at 800 MT/s (CL 6, CWL 5), the
map unchanged. In the Verilog: CPU_TOP on `mmrisc_clk`, `rst_n = ~(mmrisc_rst | cpu_reset)`, `CLINT_TICK_DIV` 100,
the interrupts through a `MultiReg`, 15 asynchronous FIFOs (the memory bus's 5 channels, the peripheral and DMA buses'
5 each). Step 2.1's bitstream kept as `LitexSystem/build/digilent_nexys_video_step21.bit`.

Not simulated as a whole (LiteX's crossings are its own, used as they are; the wiring checked in the Verilog); the
gate is on the board.

**Next**: Vivado, then the board: the banner, the DDR3 at 800 MT/s, then `mem_test 0x80000000 0x20000000` (the gate,
all 512 MiB) and `mem_speed`.

## 16. Step 2.2's first run: −16.4 ns inside the CPU, from the interrupt crossing (2026-11-26)

**The run** (the author's Vivado 2025.1): WNS **−16.423 ns**, TNS −15,629.8 ns, 7,580 failing endpoints, all in the
CPU's own clock (`main_basesoc_clkout`, the MMCM's CLKOUT5, 50 MHz); hold met (+0.015 ns). sys (`main_crg_clkout0`,
100 MHz) met at +0.342 ns, the crossings between the two at +6.072 / +6.667 ns, LiteX's asynchronous group at
+4.451 ns: **the crossings and LiteX are fine; the CPU is not**. 48,085 LUTs (step 2.1: 45,954).

**The worst path**: 46 levels (36.2 ns) from the PLIC's `threshold` register through its priority choice over the
sources (`u_plic/pending[...]_i_*`) to `irq_s_ext`, the CSR unit's interrupt request and `ex_exc_tval_r`. The same CPU
met 50 MHz in step 2.1 (+0.387 ns).

**The cause**: step 2.1 drove CPU_TOP's `ext_irq` straight from LiteX's interrupt vector, of which this SoC uses two
lines (uart 0, timer0 1); the other 29 were constant 0, so Vivado removed their sources and most of the PLIC's choice.
Step 2.2 took the whole 31-bit vector across with one `MultiReg`, whose flip-flops LiteX marks
`async_reg, dont_touch`: the 29 constant lines became live flip-flops, and the PLIC's tree for all 31 sources stayed
(PLIC 1,371 LUTs).

**The fix** (`cpu/mmrisc/core.py`): the interrupts cross line by line, in `do_finalize`, only the lines LiteX drives.
LiteX's `SoC.finalize` connects the interrupts (`_finalize_irq`) before it finalizes its submodules, so `soc.irq.locs`
is complete when the CPU's `do_finalize` runs. A `MultiReg` for each used line; every other line a constant 0, as in
one clock domain. Regenerated: `ext_irq[0]` and `[1]` from two `MultiReg`s, `[2]` to `[30]` 0. Not yet through Vivado.

Step 2.3 adds the SD card's and Ethernet's lines (two more), as mmRISC-2 had on its own boards at 50 MHz.

**Next**: Vivado again, then the board as section 15.

## 17. Step 2.2's second run: met (2026-11-26)

With only the used interrupt lines crossed (section 16), the author's Vivado run **meets timing**, no critical warning:

| Clock | Setup WNS | Hold WHS |
| --- | --- | --- |
| sys (`main_crg_clkout0`, 100 MHz) | **+0.256 ns** (the design's worst) | +0.068 ns |
| the CPU (`main_basesoc_clkout`, 50 MHz) | +0.622 ns | +0.055 ns |
| sys → CPU / CPU → sys | +5.877 / +6.685 ns | +0.051 / +0.025 ns |
| IDELAYCTRL (200 MHz) / clk100 | +1.215 / +8.578 ns | |

46,315 LUTs (first run 48,085, step 2.1 45,954), 26,740 flip-flops, 94.5 BRAM tiles, 32 DSPs, 0.904 W. The PLIC
1,371 → **405 LUTs**. The bitstream is `LitexSystem/build/gateware/digilent_nexys_video.bit`.

**Next**: the board (section 15): the banner, the DDR3 at 800 MT/s, `mem_test 0x80000000 0x20000000`, `mem_speed`.

## 18. Step 2.2 on the board: all 512 MiB at DDR3-800 from the CPU at 50 MHz, step 2.2 done (2026-11-26)

The author programmed section 17's bitstream and ran the BIOS over the UART:

- The banner: `CPU: mmRISC-2 (RV64GC, CPU 50MHz) @ 100MHz`, `SDRAM: 512.0MiB 16-bit @ 800MT/s (CL-6 CWL-5)`.
- Read leveling at 800 MT/s: bitslip 2 on both lanes, m0 9 ± 7 taps, m1 8 ± 6 taps (bitslip 3 also passes at 25 ± 6).
- The BIOS's own `Memtest OK` (2 MiB); Memspeed 51.7 MiB/s write, 36.2 MiB/s read.
- **`mem_test 0x80000000 0x20000000`: `Memtest OK` on all 512 MiB: the gate of step 2.2.**
- `mem_speed 0x80000000 0x1000000` (16 MiB): 54.3 MiB/s write, 36.3 MiB/s read.
- No SD card or Ethernet in this SoC, so `No boot medium found`, then `litex>`.

The speeds stay close to step 2.1's (52.6 / 38.9 MiB/s at DDR3-400, all at 50 MHz): the BIOS's loop is bound by the
CPU at 50 MHz, and the crossings add a few cycles to each miss (read −7 %). The DDR3 now runs within JEDEC's range
(DDR3-800), as step 2.0's.

**Step 2.2 done.** Next, step 2.3: the microSD card (J3) and Ethernet (RGMII, RTL8211E) on this SoC; its gate the
BIOS booting from the SD card, and TFTP.

## 19. Step 2.3: the SD card and Ethernet on mmRISC-2's SoC, generated (2026-11-26)

**What** (`Doc/STRATEGY.md` 2.3): step 2.2's SoC (LiteX 100 MHz, the CPU 50 MHz through crossings) with the microSD
slot J3 and Ethernet (RGMII, RTL8211E); the gate: the BIOS boots from the SD card, and TFTP with DHCP.

**`scripts/build_soc.sh`**: `--with-sdcard --with-ethernet --eth-dhcp --remote-ip ${REMOTE_IP:-192.168.0.42}`, and
the SD card's output registers in the I/O blocks (the XDC line of `build_stock.sh` and mmRISC-2).

**`scripts/nexys_video_target.py`**: `--eth-dhcp`, which LiteX's Nexys Video target lacks (`Doc/BOARD.md` 2): taken
off the command line, it makes `add_ethernet` build with `with_dhcp=True` and no local IP, as the Arty's target
(`--eth-dynamic-ip` alone fails on the target's default `eth_ip`). The SD card PHY stays without the card reset
(section 10).

**The generated SoC**:

- Interrupts: uart 0, timer0 1, **ethmac 2, sdcard 3**; in the Verilog `ext_irq[0]` to `[3]` each from its own
  `MultiReg`, `[4]` to `[30]` 0 (section 16's rule; the PLIC's tree grows from 2 to 4 sources).
- `ETH_WITH_DHCP`, `ETH_DYNAMIC_IP`, `ETH_UDP_BROADCAST`; `REMOTEIP` 192.168.0.42; LiteEth's packet buffers at
  0x3000_0000 (8 KiB, mmRISC-2's map), reached through the CPU's peripheral bus. The RGMII PHY runs at 1 Gb/s only
  (125 MHz clocks, `eth_clocks_rx` 8 ns): a link that works is a 1 Gb/s link.
- The SD card's two DMA masters (`sdcard_block2mem`, `sdcard_mem2block`) on the CPU's DMA bus, through the sys → CPU
  crossing (`CONFIG_CPU_HAS_DMA_BUS`).
- The BIOS 48.5 KiB (of 128 KiB).

**The demo** for mmRISC-2's map: `build_demo.sh LitexSystem/build mm2` (a name now makes `<name>.json` for
`<name>/demo.bin` on the TFTP server, whose `demo.bin` is VexRiscv's): `LitexSystem/build/demo/demo.bin` (RV64, at
0x8000_0000), `boot.json` for the card, `mm2.json` for `netboot mm2.json`.

Step 2.2's bitstream kept as `LitexSystem/build/digilent_nexys_video_step22.bit`.

**Next**: Vivado; then on the board: DHCP's address in the BIOS, `netboot mm2.json` (the demo in the server's
`mm2/`), the card with the demo's `demo.bin` and `boot.json` (written from the Mac), `sdcardboot` and the BIOS's own
boot from the card.

## 20. Step 2.3's Vivado run: met (2026-11-26)

The author's run of section 19's SoC **meets timing**:

| Clock | Setup WNS | Hold WHS |
| --- | --- | --- |
| the CPU (50 MHz) | **+0.117 ns** (the design's worst) | +0.055 ns |
| sys (100 MHz) | +0.455 ns | +0.059 ns |
| sys → CPU / CPU → sys | +5.715 / +6.558 ns | +0.045 / +0.017 ns |
| Ethernet RX / TX (125 MHz) | +1.262 / +0.851 ns | +0.096 / +0.117 ns |
| IDELAYCTRL (200 MHz) / clk100 | +1.215 / +8.135 ns | |

The worst path is inside the CPU, its address translation (`ma_size` → `mr_paddr`, 20 levels), not the PLIC: four
sources cost 452 LUTs (two, 405). 48,995 LUTs (step 2.2: 46,315), 29,000 flip-flops, 108.5 BRAM tiles (94.5; LiteEth's
buffers and the SD card's FIFOs), 1.112 W. The two critical warnings are LiteX's own (`create_clock` on the nets
`eth_rx_clk` / `eth_tx_clk`, unknown during synthesis, as in step 2.0's runs); both clocks are timed in
implementation (the table above).

**Next**: the board: DHCP, `netboot mm2.json`, the SD card.

## 21. Step 2.3 on the board: TFTP with DHCP and the SD card boot, step 2.3 done (2026-11-26)

The author programmed section 20's bitstream and ran the BIOS over the UART:

- The banner as step 2.2's; `Ethernet init...`, `Local IP: 192.168.1.50` (LiteX's default: the BIOS asks DHCP only
  inside its boot sequence's network step, see below); DDR3-800 calibrated (bitslip 2, 9 ± 7 taps on both lanes).
- **TFTP**: at `litex>`, `netboot mm2.json` first failed (`Network boot failed.`, still 192.168.1.50, not on the
  server's network); **`eth_dhcp`: `Local IP: 192.168.0.10`**; then `netboot mm2.json`: `Copying mm2/demo.bin to
  0x80000000... (5784 bytes)`, `Liftoff!`, the demo's prompt. The RGMII PHY runs at 1 Gb/s only, so the link is a
  1 Gb/s link.
- **The SD card** (the demo's `demo.bin` and `boot.json`, written from the Mac): `sdcard_init` OK, **`sdcardboot`**:
  `Copying demo.bin to 0x80000000 (5784 bytes)`, `Liftoff!`, the demo's prompt.
- **With nothing pressed after a reset**: the serial boot's `Timeout`, then `Booting from SDCard in SD-Mode...` and
  the same load and `Liftoff!`: **the BIOS boots from the card by itself**.

**Where DHCP runs**: LiteX's BIOS calls `dhcp_get_ip()` only in its network boot method (and in the `eth_dhcp`
command), not at Ethernet's initialization, and the `netboot` command does not ask either. Q or ESC stops the boot
sequence at the serial boot, before the network step, so at `litex>` the address is LiteX's default until `eth_dhcp`.
The order at `litex>` is therefore `eth_dhcp`, then `netboot <json>` (mmRISC-2's notes on the Arty say the same).
Without Q, with no card, the BIOS would ask DHCP itself and then netboot the server's `boot.json`.

**An observation, open**: the BIOS's own Memspeed at the start gave 35.0 MiB/s write, 36.2 MiB/s read (step 2.2: 51.7
/ 36.2): the write about a third lower with the same CPU, crossings and DDR3, only LiteEth and the SD card added.
Not looked into here; step 2.5 measures DRAM latency through the crossing anyway.

**Step 2.3 done**: the gate passed (the BIOS boots from the SD card; TFTP with DHCP). Next, step 2.4: JTAG / cJTAG
on JA, the switches and LEDs (`Doc/BOARD.md` 7, 8).

## 22. The BIOS's Memspeed write, 51.7 → 35.0 MiB/s: the uncached fetch from the ROM, not the DRAM (2026-11-26)

**The question** (section 21): the BIOS's Memspeed write fell from 51.7 MiB/s (step 2.2) to 35.0 MiB/s (step 2.3), the
read stayed at 36.2 MiB/s, with the same CPU, crossings and DDR3.

**What mmRISC-2 does with LiteX's ROM**: everything below `MEM_BASE` (0x8000_0000) is uncached, and the I$ fetches
from there one 64-bit word at a time over the peripheral bus (AXI4-Lite), without its arrays (mmRISC-2's
`ICACHE.sv`, `CPU_CACHE_SPEC.md` 4: "to run LiteX's ROM"). The BIOS runs from the ROM at 0x1000_0000, so every 8-byte
word of a loop is an uncached read through the CPU → sys crossing, `AXILite2Wishbone` and the ROM, every iteration.

**The two BIOS builds** (step 2.2's regenerated for the comparison): `memspeed` is the same code, only placed
elsewhere (0x1000_2BC8 / 0x1000_4320, the BIOS grew with LiteEth and the SD card). Its loops (four 8-byte accesses,
`addi`, branch; 16 bytes) span:

| Loop | Step 2.2 | Words | Step 2.3 | Words | Speed 2.2 → 2.3 (MiB/s) |
| --- | --- | --- | --- | --- | --- |
| Write | 0x…2C68–0x…2C77 | **2** | 0x…43AE–0x…43BD | **3** | 51.7 → 35.0 |
| Read | 0x…2D12–0x…2D21 | 3 | 0x…4446–0x…4455 | 3 | 36.2 → 36.2 |

The speed follows the number of fetched words, not the memory: the write loop of step 2.3 starts at a half-word
(0x…AE) and spans three words where step 2.2's spanned two; 51.7 / 35.0 = 1.48, against 3 / 2. Every 3-word loop gives
about 36 MiB/s, write or read. 32 bytes per iteration at 36.2 MiB/s are 42 CPU cycles, about **14 CPU cycles (28 sys
cycles) per uncached fetch** from the ROM through the crossing; the DRAM's part hides under it.

**So**: nothing got slower in the hardware. The BIOS's Memspeed on this CPU measures the instruction fetch from the
ROM, not the DDR3, and moves with where the linker puts the loop. The DRAM's own throughput and latency need a
program running from the main RAM, in the I$ (step 2.5: DRAM latency through the crossing). Not measured on the board
for this section: the cause is read from the two builds' code and the speeds of section 18 and 21.

## 23. Step 2.4: the debug port on Pmod JA, switches and LEDs, generated (2026-11-26)

**What** (`Doc/STRATEGY.md` 2.4, `Doc/BOARD.md` 7, 8): mmRISC-2's JTAG / cJTAG debug port as on the Arty, on the
Nexys Video's Pmod JA; the gate: `jtag_check.tcl` PASS in the 4 combinations (JTAG / cJTAG × without / with
authentication).

**`cpu/mmrisc/core.py`** (`add_jtag`):

- The same Pmod positions on both boards (`pmoda:0` to `pmoda:5` in LiteX's platforms), so the cable and mmRISC-2's
  OpenOCD configurations do not change: JA1 TCK/TCKC AB22, JA2 TDI AB21, JA3 TDO AB20, JA4 TMS/TMSC AB18, JA7 nTRST
  Y21, JA8 nSRST AA21; LVCMOS33, bank 14 (3.3 V, with the SD card and the UART), pulls and keeper as on the Arty.
- The status LEDs: on the Arty the dimmed RGB LEDs as before; where the platform has no `rgb_led` (the Nexys Video),
  **LD0 halted, LD1 running, LD2 dmactive, LD3 cJTAG online** (100 Ω, 2.5 V, undimmed).
- The JTAG clocks (TCK, TMSC; 100 ns) were asynchronous to sys only; the debug module meets the core in the CPU's own
  clock, an MMCM sibling of sys (step 2.2), so now **also asynchronous to `mmrisc`** (`set_clock_groups`).

**`scripts/nexys_video_target.py`**:

- **Switches and buttons LVCMOS12** (Digilent's master XDC; VADJ is 1.2 V by the board's resistors, `SET_VADJ` left
  alone): the platform's LVCMOS25 would read SW2 / SW3 up as low (`Doc/BOARD.md` 10, concern 9). `user_btn` 5 (G4, CPU
  RESET's pin in the DDR3's 1.5 V bank) is left as it is.
- **The LED chaser on the LEDs left**: the target's `request_all("user_led")` asks by index from 0 and would find none
  once LD0-LD3 are the CPU's; `request_remaining` gives LD4-LD7 (ports `user_led`, `user_led_1` to `_3` in the
  Verilog, on V15, W16, W15, Y13).

**`scripts/build_soc.sh`**: `--cpu-jtag pmoda`. **`scripts/jtag_check.tcl`**: mmRISC-2's, with this SoC's identifier
("LiteX SoC on Nexys Video ...", at 0x1200_2000 as on the Arty) accepted too; run with mmRISC-2's configurations
(`mmRISC-2/FPGA/ARTY_A7_100T/openocd/ft2232h_jtag.cfg`, `ft2232h_cjtag.cfg`), which pick the external FT2232H by its
description ("Dual RS232"), not the board's own USB-JTAG.

**In the generated SoC**: CPU_TOP's `cjtag_en` from `user_sw3` (G22), `dbg_auth_en` from `user_sw2` (G21), both
LVCMOS12; `rst_n = ~(mmrisc_rst | cpu_reset) & mmrisc_jtag_srst_n`, `rst_dbg_n = ~mmrisc_rst`; `user_led0` to `3` from
`dbg_halted`, `dbg_running`, `dbg_dmactive`, `cjtag_online`; the LED chaser on LD4-LD7; `jtag_tck` and `jtag_tmsc` at
100 ns in clock groups against `sys_clk`, `mmrisc_clk` and each other; `CLOCK_DEDICATED_ROUTE FALSE` on both. Step
2.3's bitstream kept as `LitexSystem/build/digilent_nexys_video_step23.bit`.

**Next**: Vivado; then on the board (the FT2232H wired to JA as on the Arty, its USB passed to the Linux VM; from
`LitexSystem/`):

1. SW3 down, SW2 down: `openocd -f ../../mmRISC-2/FPGA/ARTY_A7_100T/openocd/ft2232h_jtag.cfg -f scripts/jtag_check.tcl`
   (`AUTH_KEY=none` too); LD1 on while the BIOS runs, LD0 while halted.
2. SW2 up (before OpenOCD starts): the same, the configuration writing the right key; and a wrong key rejected
   (`AUTH_KEY=0x12345678`: `examination failed`).
3. SW3 up (LD3 on): `ft2232h_cjtag.cfg` (through the 4-wire → 2-wire adapter), SW2 down and up.

## 24. Step 2.4's Vivado run: met (2026-11-28)

The author's run of section 23's SoC **meets timing**:

| Clock | Setup WNS | Hold WHS |
| --- | --- | --- |
| the CPU (50 MHz) | **+0.129 ns** (the design's worst) | +0.037 ns |
| sys (100 MHz) | +0.138 ns | +0.024 ns |
| sys → CPU / CPU → sys | +6.173 / +6.715 ns | +0.016 / **+0.007 ns** (the worst hold) |
| Ethernet RX / TX (125 MHz) | +0.729 / +0.267 ns | +0.070 / +0.156 ns |
| JTAG TCK / TMSC (10 MHz) | +40.861 / +96.600 ns | +0.117 / +0.816 ns |
| IDELAYCTRL (200 MHz) / clk100 | +1.215 / +8.594 ns | |

No path is timed between the JTAG clocks and sys or the CPU's clock (the clock groups of section 23); TCK's +40.9 ns
are its half-period paths (TDO on the falling edge). `CLOCK_DEDICATED_ROUTE FALSE` taken on both JTAG nets (Vivado
moves the TMSC one to its parent net, an INFO). 50,683 LUTs (step 2.3: 48,995; the debug module, the TAP, cJTAG),
30,497 flip-flops, 108.5 BRAM tiles, 1.072 W. The two critical warnings are LiteX's own (`create_clock` on the nets
`eth_rx_clk` / `eth_tx_clk` during synthesis), as in section 20.

**Next**: the board: `jtag_check.tcl` in the 4 combinations (section 23).

## 25. Step 2.4: OpenOCD for an adapter without nSRST, and the board procedure (2026-11-28)

**The author's adapter has no nSRST.** mmRISC-2's configurations drive it: `ft2232h_jtag.cfg` has
`reset_config trst_and_srst` with nSRST on ACBUS1 (open drain), `ft2232h_cjtag.cfg` `reset_config srst_only`.

**What the hardware needs**: nothing. JA8 (AA21, nSRST) has the FPGA's pull-up (section 23), so left open it holds
the CPU out of reset; JA7 (nTRST) likewise, and OpenOCD resets the TAP through TMS anyway.

**`openocd/nexys_jtag.cfg`, `openocd/nexys_cjtag.cfg`** (new, this board's): mmRISC-2's two configurations with
`reset_config none`, no nSRST signal and ACBUS1 left an input (the 4-wire one keeps ACBUS0, nTRST, driven high,
released, so a cable that has it changes nothing); the rest as mmRISC-2's (the FT2232H by "Dual RS232", 1 MHz, the
IDCODE 0x26D6D001, system bus access, physical addresses, the key 0xBEEFCAFE or `AUTH_KEY`). OpenOCD's `reset` /
`reset halt` then reset the CPU through the debug module's `ndmreset`, which in mmRISC-2 resets only the CPU, as nSRST
does (mmRISC-2's `LitexSystem/docs/JTAG.md` 2); `jtag_check.tcl` uses no reset at all. Both parsed by this VM's
riscv-openocd with the FT2232H attached (the scan read all ones: the board not yet on step 2.4's bitstream or not
wired).

**The board procedure** (from `LitexSystem/`; the FT2232H on JA as the Arty's wiring, JA8 open; the BIOS at
`litex>` or the demo running):

| Case | Switches | Command | Expected |
| --- | --- | --- | --- |
| 1 | SW3 down, SW2 down | `openocd -f openocd/nexys_jtag.cfg -f scripts/jtag_check.tcl` | `JTAG CHECK RESULT : PASS` |
| 2 | SW3 down, SW2 up (before OpenOCD starts) | the same | PASS (the configuration writes the key) |
| 2a | SW3 down, SW2 up | `AUTH_KEY=0x12345678 openocd -f openocd/nexys_jtag.cfg` | `Debugger is not authenticated ... (dmstatus=0x3)`, `examination failed` |
| 3 | SW3 up (LD3 on), SW2 down | `openocd -f openocd/nexys_cjtag.cfg -f scripts/jtag_check.tcl` (through the 4-wire → 2-wire adapter) | PASS |
| 4 | SW3 up, SW2 up | the same | PASS |

LD1 is on while the CPU runs, LD0 while halted, LD2 with the debug module active. Each OpenOCD stays running after its
result (Ctrl-C to end it before the next case). Optional, without nSRST: `reset halt` in `telnet localhost 4444`
stops the CPU before the BIOS's first instruction (through `ndmreset`), `resume` restarts the BIOS.

**Programming with the debug adapter attached** (added the same day): J12's FT2232H ("Digilent USB Device") and the
debug port's external FT2232H ("Dual RS232") have the same 0403:6010, and `openFPGALoader -b nexysVideo` takes the
first it finds. `scripts/program_nexys_video.sh` now picks J12 by its product name in sysfs and passes its USB bus and
device numbers (`--busdev-num`); the FTDI serial cannot be used, as libftdi stops at the external FT2232H, which has
none ("unable to fetch serial number"). With all three FTDI devices on this VM, `--detect` through J12 sees the
XC7A200T (IDCODE 0x3636093).

## 26. Step 2.4 on the board: the debug port in all 4 combinations, step 2.4 done (2026-11-28)

The author programmed section 24's bitstream from this VM (`program_nexys_video.sh`, J12 picked by name, section 25)
and ran section 25's cases with the FT2232H on JA, JA8 (nSRST) open, `openocd/nexys_jtag.cfg` / `nexys_cjtag.cfg`:

| Case | Switches | Result |
| --- | --- | --- |
| 1 | SW3 down (JTAG), SW2 down | **PASS** |
| 2 | SW3 down, SW2 up (authentication) | **PASS** |
| 2a | SW3 down, SW2 up, a wrong key | rejected, as expected |
| 3 | SW3 up (cJTAG), SW2 down | **PASS** |
| 4 | SW3 up, SW2 up | **PASS** |

And by hand in `telnet localhost 4444`: `reset halt` (through `ndmreset`, no nSRST), `resume`, `step`, `reg pc` work.

**Step 2.4 done**: the gate passed (`jtag_check.tcl` PASS in the 4 combinations of JTAG / cJTAG × without / with
authentication). mmRISC-2's LiteX SoC is now on the Nexys Video as on the Arty (BIOS, DDR3-800 512 MiB, SD card,
Ethernet with DHCP and TFTP, the debug port), LiteX at 100 MHz and the CPU at 50 MHz through crossings. Next, step 2.5:
the bring-up record, and DRAM latency measured through the crossing (a program in the main RAM, section 22), fed back
to the simulation's memory model.

## 27. Step 2.5: the DRAM latency through the crossing, measured, and the simulation's memory model (2026-11-28)

**Why a program of its own**: the BIOS's `mem_speed` measures the uncached fetch from the ROM, not the DRAM (section
22). **`software/dramlat/dramlat.c`** runs from the main RAM (its code in the I$), every timed loop in asm with its
values in registers (the stack and data are in LiteX's SRAM, uncached), interrupts off while timing:

- **Pointer chase**: one 8-byte load at the start of each 64-byte line, each load's address the previous load's data,
  so the loads go one at a time and the cycles of one are its latency; the lines in a random single cycle (Sattolo)
  over 4 KB to 64 MB, and in address order over 16 and 64 MB (the DRAM's rows hit).
- **Throughput**: 16 MB read with 8 loads a line, written with 8 stores a line.
- The cycles are the CPU's (`rdcycle`), checked against LiteX's timer0: 10,000,053 CPU cycles in 20,000,104 sys
  cycles, 50 MHz against 100 MHz.

`scripts/build_dramlat.sh` builds it against the build's BIOS (as LiteX's demo); `scripts/run_dramlat.py` loads it by
the BIOS's serial boot over J13 (from `litex>`, or `reboot` from LiteX's demo) and prints its output. Run from this
VM on step 2.4's bitstream (mmRISC-2 at 50 MHz, LiteX at 100 MHz, DDR3-800), twice, the same to the hundredth:

| Chase (random) | 4-16 KB | 32 KB | 64 KB | 128-256 KB | 384 KB-64 MB | linear 16 / 64 MB |
| --- | --- | --- | --- | --- | --- | --- |
| Cycles / load | **2.12** (D$ hit) | 9.12 | 10.84 | **11.00** (L2 hit) | **31.90-32.17** (DRAM) | **27.92** |

Throughput: read 54.6 MiB/s (55.9 cycles a line), write 62.5 MiB/s (48.9 cycles a line). mmRISC-2's D$ is 16 KB
and its L2 256 KB; a cyclic walk over more than a cache misses it nearly every time (pseudo-LRU), hence the steps.

**So, on the board**: a load that misses the L2 costs **21.2 cycles more** than one that hits it with the lines in
random order (a DRAM row miss nearly every time), **16.9 more** in address order (row hits): the crossing (50 → 100
MHz and back), LiteDRAM and the DDR3 at 800 MT/s together, at the CPU's 50 MHz.

**Against the simulation's model.** `tb_core`'s `Axi4Mem` (behind `OOO_CPU`'s L2) gave a read's first beat
`-mlat` to `-mlat` + 20 cycles after its address; `run_coremark.sh` used `-mlat 25` (25 to 45), from mmRISC-2 on the
Arty with no crossing ("30 to 50 cycles for an L1 fill through the L2", Plan/OOC 29.58). The same chase on
`OOO_CPU` (`SIM/CORE/lat/`: `gen_chase.py` writes it as assembly, `run_lat.sh` runs it; 64 KB in the D$ of 128 KB,
256 KB in the L2 of 512 KB, 2 MB past it):

| `OOO_CPU`, tb_core | 64 KB | 256 KB (L2 hits) | 2 MB, `-mlat 5` | 2 MB, `-mlat 25` | 2 MB, `-mlat 16 -mspread 5` |
| --- | --- | --- | --- | --- | --- |
| Cycles / load | 2.0 | 42.15 (per D$ miss) | 57.66 | 77.50 | 61.15 |

(256 KB: the timed pass had 3,140 D$ misses, all L2 hits, and 956 hits: (134,256 − 956 × 2.0) / 3,140.) The 2 MB
cost moves one for one with the model (42.66 + the model's mean), so in the simulation memory adds **the model's
mean + 0.5** over an L2 hit (the L2 is mmRISC-2's in both). The board's 16.9 to 21.2 thus asks for a mean of 16.4 to
20.7 at the L2's port, against the 35 used, and a spread of about 4, against 20.

**The model now**: `-mspread s` (new; the first beat `-mlat` to `-mlat` + s, a write's answer `-mlat` / 2 to
`-mlat` / 2 + s / 2; 20 by default, so every run before is unchanged: the same random draws); `run_coremark.sh` uses
**`-mlat 16 -mspread 5`** (16 to 21, mean 18.5): the chase then gives 19.0 more over an L2 hit, between the board's
16.9 and 21.2. CoreMark on the board's memory: g14-o2's timed window 1,213,063 → **1,212,298 cycles, 8.244 → 8.249
CoreMark/MHz** (g13-o2 1,276,322 → 1,275,571); CoreMark's misses are a few hundred line reads, so the model barely
shows. `run_coremark.sh` PASS (5 runs); its other runs unchanged in their timed windows (g14-sflto's total cycles,
which follow the earlier programs of the same run, moved since `results/coremark.txt` was last written at K1, not by
this).

**An observation on `OOO_CPU`, open**: in the simulation, a load that misses `OOO_CPU`'s D$ and hits the L2 costs
**about 42 cycles**, against mmRISC-2's 11 on the board with the same L2; a DRAM miss about 61 (board's model) against
32. CoreMark does not see it (its data stays in the D$), but code that misses the D$ often would (Linux, memcpy over
large buffers). Looked into in `Plan/OOC.md` 29.108: each D$ miss of a load replays at its commit (a flush and
refetch, about 13 of the 43 cycles), and port 1's misses go round through port 0 (6); a sequential read from the
DRAM gives 41.4 MiB/s in the simulation against mmRISC-2's 54.6 here; options A to D there.

## 28. Step 2.6: mmRISC-3 in place of mmRISC-2, generated; the BIOS in simulation (2026-11-28)

**The CPU as one block: `RTL/CPU/TOP/CPU_TOP.sv`** (new; `RTL/CPU/TOP/README.md`): `OOO_CPU` with `DBG_TOP` (as
`SIM/OCD`'s bench joins them), the start (`OOO_CPU`'s boot at `RESET_VECTOR` a few cycles after its reset; the hart
unavailable to the DM until then), and **a DMA port** for LiteX's DMA masters (the SD card): an AXI4-Lite slave that
goes through `OOO_CPU`'s bus master port (`OOO_DMISS2`'s debugger port), so it reads and writes memory through the
D$, coherent with the core and the L2, as mmRISC-2's `DMA_CACHE` did; one access at a time, shared with the DM's
Access Memory and SBA (the DM first). A write is cut by its strobes into aligned pieces of 8, 4, 2, 1 bytes.
`verilator -Wall` clean on `CPU_TOP` (two waivers: the DMA addresses' low 3 bits, `rst_bus_n` used as a level).

- `SIM/TOP/run_top.sh` (new): the DMA port against the D$: a word the core left dirty in the D$ read by DMA, two
  writes in pieces seen by the core in its D$ line, a write with no strobe, a device word, SLVERR: **PASS**.
- `SIM/OCD/run_ocd.sh top` (new mode): OpenOCD's 50 checks through `CPU_TOP` (its start, its arbiter): **PASS with
  and without authentication**; the old mode as before (PASS).

**The LiteX wrapper: `cpu/mmrisc3/`** (new, `--cpu-type mmrisc3`; `cpu/mmrisc` stays for mmRISC-2). As
`cpu/mmrisc`: the CPU at 50 MHz in its own domain, the three buses crossed (`AXIClockDomainCrossing`,
`AXILiteClockDomainCrossing` × 2), only the interrupt lines LiteX drives through `MultiReg` (16), the debug port on
Pmod JA with LD0-LD3 (23), the map (ROM 0x1000_0000, SRAM 0x1100_0000, CSRs 0x1200_0000, main RAM 0x8000_0000).
What is new:

- **The fetch from the ROM goes over the memory bus.** `OOO_ICACHE` caches every fetch (its header: "a boot ROM
  outside memory waits for the SoC"), so the L2's AXI4 carries the ROM's lines too. In sys, after the crossing, the bus
  is split by address (`AXIDecoder`): main RAM to LiteDRAM (`memory_buses`), **the ROM's region** onto the SoC bus
  (`AXI2Wishbone`, a Wishbone master `mmrisc3_fetch`), **anything else to `AXIErrorSlave`** (new in `core.py`:
  DECERR at once). mmRISC-2 fetched the ROM uncached, a word at a time on the peripheral bus (about 14 CPU cycles a
  word, 22); mmRISC-3 caches it in the I$ and the L2.
- **Why the error slave**: the first simulation printed nothing. Its trace: the BIOS reached `litex_startup_init`'s
  return, the front end fetched address 0 speculatively (a prediction, before the return's `ld ra` came back from the
  SRAM), the line went onto the SoC bus, where no slave decodes 0, and the bus held it until its timeout (1M cycles)
  while the I$, one miss at a time, waited. An out-of-order core fetches from wherever a prediction points; a
  speculative fetch must neither hang nor read a device (a CSR with a side effect on read). With the split, only the
  ROM is fetched from the SoC bus, and the rest answers at once (the I$ and the L2 keep no line with an error answer).
- The D$'s cacheable memory is `OOO_CPU`'s `[0x8000_0000, 0x1_0000_0000)`; the rest (SRAM, CSRs, Ethernet buffers,
  the ROM's read-only data) goes on the peripheral bus, uncached, as on mmRISC-2.
- The BIOS's headers are mmRISC-2's (`fence.i` writes the D$ back into the L2 and invalidates the I$, all a flush
  needs here: the L2 is the CPU's and the DMA goes through the D$).
- The configuration for the device tree: I$ and D$ 128 KB, 8 ways, 64-byte lines; TLBs 64 entries, 2 ways.
- OpenOCD (`openocd/nexys_jtag.cfg`, `nexys_cjtag.cfg`) accepts both IDCODEs (mmRISC-2 0x26d6d001, mmRISC-3
  0x36d6d001); `scripts/jtag_check.tcl` both misa values (mmRISC-3's has B: 0x800000000014112f).

**The BIOS in simulation: `sim/run_sim.sh`** (new). LiteX's `litex_sim` needs libevent for its own modules, not on
this VM; so LiteX only generates its simulation SoC (the same `cpu/mmrisc3`, LiteDRAM with its SDRAM model, the
UART as a stream; one clock, no crossing), and `sim/sim_main.cpp` (new) clocks it and prints the UART, types a
command at the first `litex>` and ends at the next. The BIOS on mmRISC-3: the banner (`CPU: mmRISC-3 (RV64GC)`), the
BIOS's CRC passed (its ROM read through the peripheral bus), LiteDRAM initialized, **Memtest OK** (8 KB at 0x8000_0000
in simulation: written, flushed by `fence.i`, read back), the serial boot's wait, **`litex>` at cycle 3,391,565**;
`help` typed and its list printed, `litex>` again at cycle 4,177,047: **PASS** (about 40k cycles a second, under 2
minutes).

**Generated**: `CPU=mmrisc3 ./LitexSystem/scripts/build_soc.sh` (new: `CPU=mmrisc3`, into `LitexSystem/build3/`;
`CPU=mmrisc`, the default, mmRISC-2 into `build/` as before): the BIOS 48.6 KB, the rest of the SoC as step 2.4 (SD
card, Ethernet with DHCP, the debug port, 100 / 50 MHz).

**Next, the author's**: Vivado on the Windows VM, `LitexSystem\build3\gateware\build_nexys_video.bat`. The whole
chip's LUTs are measured for the first time here: `OOO_CPU` 105,963 and `DBG_TOP` 836 out of context (`Plan/OOC.md`
29.105), LiteX's SoC about 5.3k (29.105's estimate, from the Arty), so about 112k of 133,800 (84 %), about 4.4k
above the ceiling of 107.7k estimated from the Arty. Timing: the CPU met 20 ns out
of context (+0.035 ns), which a whole-chip placement may move. Then on the board (gate S2): the bitstream by
`program_nexys_video.sh LitexSystem/build3/gateware/digilent_nexys_video.bit`, the BIOS at J13's terminal.

## 29. Step 2.6's first Vivado run: the chip fits; stopped at a DRC on the TMS pad (2026-11-28)

**Not a lack of resources.** Synthesis finished (18 minutes): **114,778 LUTs (85.3 % of 134,600; 97,297 logic + 17,481
LUT RAM and shift registers), 35,247 FF (13.1 %), 313 block RAM tiles (85.8 % of 365; 293 RAMB36 + 40 RAMB18), 42
DSP**. `CPU_TOP` 108,113 of them (`OOO_CPU` 107,158 against 107,332 after synthesis out of context, `Plan/OOC.md`
29.105; the start, the arbiter and `DBG_TOP` the rest), LiteX's SoC 6,665. Out of context the LUTs went down by
1,369 from synthesis to the routed design, so about 113.4k (84 %) are expected after routing. The timing estimate after
synthesis: WNS +0.383 ns, hold +0.015 ns, no failing endpoint (before placement: a guess).

**What stopped it**: `opt_design`'s DRC, **MDRV-1: the net `mmrisc_jtag_tms_iobuf/IO` has two drivers**, the IOBUF's
OBUFT and `mmrisc_jtag_tms_inst/O`. The synthesis timing report shows what that is: a **LUT1** that synthesis put
between the TMS pad (`mmrisc_jtag_tms`) and the IOBUF's IO pin. The pad is an inout, and LiteX marks every signal given
a period constraint `dont_touch`; the TMSC clock (cJTAG's escape detector, section 23) was constrained on the pad, so
the inout port carried `dont_touch`, and synthesis kept the port's net by buffering it. mmRISC-2's run of step 2.4,
with the same pad, the same constraint and the same XDC and script, had no LUT1 there (its synthesis decided
otherwise); nothing in mmRISC-3's RTL drives the pad.

**The fix** (`cpu/mmrisc3/core.py`): TMSC's clock on the IOBUF's input net (`tms_i`, the net that clocks the escape
detector) instead of the pad; TCK stays on its pad (an input, as before). The regenerated SoC: the inout port has no
`dont_touch`, `create_clock -name jtag_tmsc ... [get_nets main_basesoc_mmrisc3_mmrisc3_tms_i]`, and the clock groups
against sys and the CPU's clock name that net. `cpu/mmrisc` (mmRISC-2) unchanged.

**Next, the author's**: Vivado again, `LitexSystem\build3\gateware\build_nexys_video.bat` (the first run's log and
reports are kept outside the repository; they are overwritten).

## 30. Step 2.6's second Vivado run: routed, WNS −0.443 ns from congestion; flat kept, not a locked CPU (2026-11-29)

**The run** (by the author, the SoC of 2bac033, 4 h 28 min): the DRC of section 29 gone, every net routed, a
bitstream written, but **the CPU's clock fails: WNS −0.443 ns, TNS −40.676 ns, 238 endpoints**; hold met (+0.012
ns). Every other clock met: sys 100 MHz +0.003 ns, the Ethernet clocks +0.102 / +0.131 ns, JTAG +42 ns; the crossings
+2.554 / +6.196 ns. After placement: **113,251 LUTs (84.6 %; 95,858 logic + 17,393 LUT RAM), 35,232 FF, 313 block RAM
tiles (85.8 %), 30,844 slices (92.2 %)**; `OOO_CPU` 105,906 LUTs (105,963 out of context), LiteX 6,418.

**Where it was lost: the router, by congestion.** After placement and `phys_opt_design` the estimate was +0.006 ns;
the placer's congestion estimate East 32x32 (global); the router warned `Route 35-447` (congestion before timing),
took 3 h 16 min and ended at −1.176 ns; the post-route `phys_opt_design` brought it to −0.443 ns. The 10 worst paths
are 87 to 97 % route and spread over the core, not one loop:
- the L2's read data → the D$'s data RAMs (`u_l2/f_rp` → 2 LUTs → `u_dch` RAMB36 DI, 19.5 ns of route; the L2's R
  channel is its 4-entry FIFO read through `f_rp`, not a register, fan-out 134), and the same into the I$;
- `OOO_CTRL`'s `ns_ok` / the issue queue → `OOO_BUSY` and the queue's ready bits (12 to 15 levels);
- `OOO_FREN`'s checkpoints, port 1's destination → the integer file's LUT RAM, the LSU's E.

**Hierarchical (the CPU placed and routed alone, locked, then the rest) or flat: flat.**
- The CPU is 79 % of the LUTs and 78 % of the block RAM; out of context it met by +0.035 ns only with the whole device
  free. Locking that placement leaves LiteX's 6.4k LUTs, 26 RAMB36 + 5 RAMB18 and the DDR3 PHY (fixed to its I/O
  banks, 400 MHz) the holes between the CPU's cells, scattered over a chip at 92 % slices: sys at +0.003 ns now would
  fail instead. Vivado's hierarchical flow (UG905) gives the module a Pblock; the CPU in less than the whole device
  places worse than it did out of context, which had no margin to give.
- Out of context the clock was an ideal port; here it comes through the MMCM and a BUFG (uncertainty 0.074 ns).
- What a locked block buys is run time and the same result while the rest changes; here the CPU is what changes.

**Proposed for the next run** (the author's choice):
- **A, no RTL change**: directives for congestion through `build_soc.sh` (LiteX's `--vivado-*-directive`): place
  `AltSpreadLogic_high`, route `AggressiveExplore`, opt `Explore`; the phys_opt passes already `AggressiveExplore`.
- **B, a small RTL change**: the L2's R channel from a register (the FIFO's head registered, the same latency), so
  the cross-chip fill into the D$ and the I$ starts at a flip-flop with no `f_rp` mux; checked in lock-step before
  the run.
- Then the routed checkpoint, if still short: `report_design_analysis -congestion` and the 238 endpoints by block.

## 31. Step 2.6: A and B for the third Vivado run (2026-11-29)

The author chose both proposals of section 30 (`Plan/OOC.md` 29.110):
- **A**: `build_soc.sh` with `CPU=mmrisc3` gives Vivado `opt_design -directive Explore`, `place_design -directive
  AltSpreadLogic_high`, `route_design -directive AggressiveExplore` (`OPT_DIR`, `PLACE_DIR`, `ROUTE_DIR` change them;
  mmRISC-2's build keeps `default`).
- **B**: `CPU_L2`'s R channel from registers (the FIFO's head registered), the same to the cycle: the fill into the
  D$ and the I$ starts at a flip-flop, not at `f_rp`'s mux.
- Checked: `SIM/L2` 6 of 6, `run_core.sh` (3,327 runs in lock-step), 1,242 runs on `OOO_CPU` with every state at zero identical to HEAD's, CoreMark's windows unchanged (8.249), `SIM/TOP`, OpenOCD's 50 + 50 through `CPU_TOP`, the BIOS in simulation at the same cycle as HEAD's: all PASS.
- `build3` regenerated; the second run's log, reports and routed checkpoint are kept outside the repository.
- 29.108's option A (the miss path) is not in this run: after timing closure and gate S2, with its own run.

**Next, the author's**: Vivado again, `LitexSystem\build3\gateware\build_nexys_video.bat` (AltSpreadLogic and
AggressiveExplore may take longer than the second run's 4 h 28 min).

## 32. Step 2.6's third Vivado run: every timing constraint met (2026-11-29)

The author ran `build3` again with section 31's A and B (`Plan/OOC.md` 29.111). **Routed, every timing constraint
met**, in 2 h 01 min (the second run 4 h 28 min): synthesis 20 min, placement 12 min, routing 1 h 18 min, the
bitstream 2 min.

| Clock | Setup WNS | Hold WHS | Second run |
| --- | --- | --- | --- |
| CPU, `main_basesoc_mmrisc3_clkout` (50 MHz) | **+0.218 ns** (222,123 endpoints) | +0.032 ns | −0.443 ns, 238 failing |
| sys, `main_crg_clkout0` (100 MHz) | +0.394 ns | +0.028 ns | +0.003 ns |
| Ethernet RX / TX (125 MHz) | +0.443 / +0.273 ns | +0.077 / +0.121 ns | +0.102 / +0.131 ns |
| CPU ↔ sys crossings | +6.074 / +6.621 ns | +0.021 / +0.014 ns | |
| The whole design | +0.218 ns, TNS 0 | +0.014 ns | |

**How the router got there** (`route_design -directive AggressiveExplore`):
- Placement ended at +0.339 ns and +0.307 ns after its `phys_opt_design`.
- The router's first pass met congestion again (Route 35-447) and ended at −0.365 ns.
- AggressiveExplore then changed the placement where the routing showed it (+0.273 ns) and routed again: +0.218 ns. The post-route `phys_opt_design` had nothing to fix.
- The congestion is still there (East 16x16 at 91 %, South 8x8 at 91 % after routing), but no longer costs the timing.

**After placement**: 113,157 LUTs (84.6 %; 17,392 as memory), 35,392 flip-flops, 313 block RAM tiles (85.8 %), 42
DSPs; slices 31,625 (94.5 %; 92.2 % in the second run, since AltSpreadLogic spreads the logic). `CPU_TOP` 106,764
LUTs (`OOO_CPU` 105,835), LiteX 6,394.

**The worst paths now**:
- The front end: the fetch's history (`hge`) into the uBTB's `pc_q` (+0.218 ns, 21 levels, 81 % route), and the uBTB's `pc_q` into the PTW's `r_ptag` reset (+0.221 ns, 22 levels).
- The issue queue into `OOO_BUSY` (+0.316 ns).
- The L2's `f_rp` (B) is gone from them.

**Others**:
- DRC: warnings only, the same rules and counts as the second run.
- The 3 critical warnings are `create_clock` on nets that synthesis does not know yet (`jtag_tmsc`, `eth_rx_clk`, `eth_tx_clk`). Implementation applies them: all three clocks are in the timing report. The second run had the same 3.
- Power 1.658 W estimated, junction 30.5 °C.
- `digilent_nexys_video.bit` (md5 `fedd34f4…`). The log and reports are kept outside the repository.

**Next, gate S2 (the author's, or from this VM)**: the BIOS on the board.
1. **Program**: from this VM with J12 connected (Parallels: Devices > USB):
   `./LitexSystem/scripts/program_nexys_video.sh LitexSystem/build3/gateware/digilent_nexys_video.bit`.
   Or from Vivado's hardware manager on Windows.
2. **Console**: J13's UART (`/dev/ttyUSB0`, 115200 baud).
3. **Expected**:
   - the banner with `CPU: mmRISC-3 (RV64GC, CPU 50MHz)`;
   - the BIOS's CRC passed;
   - LiteDRAM's initialization and calibration;
   - **Memtest OK** at 0x8000_0000;
   - the serial boot's wait, then **`litex>`**.
4. **Then**: `help`, and `mem_speed 0x80000000 0x1000000` (mmRISC-2 gave 54.3 MiB/s write and 36.3 MiB/s read, section 18).

## 33. Gate S2 passed: the BIOS on the board with mmRISC-3, step 2.6 done (2026-11-29)

The author programmed section 32's bitstream and pasted J13's console:
- The banner: BIOS built on Nov 29 2026 09:41:53, **BIOS CRC passed**, `CPU: mmRISC-3 (RV64GC, CPU 50MHz) @ 100MHz`, ROM 128 KiB, SRAM 8 KiB, SDRAM 512 MiB 16-bit @ 800 MT/s (CL-6 CWL-5).
- Ethernet init, `Local IP: 192.168.1.50`.
- LiteDRAM's software calibration, read leveling: m0 best bitslip 3, 24 ± 5 taps (bitslip 2 also passes at 8 ± 5); m1 best bitslip 2, 8 ± 6 taps (bitslip 3 also passes at 24 ± 5). mmRISC-2 had bitslip 2 on both lanes, 9 ± 7 and 8 ± 6 (section 18). This is the same PHY, so the windows are alike.
- **Memtest OK** (2 MiB at 0x8000_0000, written and read back through the D$ and the L2).
- The serial boot's wait, cancelled, then **`litex>`**. `help` answered with the full list.

**Gate S2 passed: the BIOS runs on the board with mmRISC-3. Step 2.6 done.** mmRISC-3 sits in the LiteX SoC of step 2.4
(LiteX at 100 MHz, the CPU at 50 MHz through crossings, DDR3-800 512 MiB), from the ROM through its I$.

**Memspeed**:

| | Write | Read |
| --- | --- | --- |
| at boot, 2 MiB | 52.9 MiB/s | 62.5 MiB/s |
| `mem_speed 0x80000000 0x1000000` (16 MiB) | **54.0 MiB/s** | **70.8 MiB/s** |
| mmRISC-2, 16 MiB (section 18) | 54.3 MiB/s | 36.3 MiB/s |

- Not a like-for-like comparison. mmRISC-2 fetched the ROM uncached, a word at a time through the crossing, so its Memspeed measured the BIOS's own fetch (section 22). mmRISC-3's I$ caches the ROM's lines, so the loop runs from the I$ and the figure is the memory's.
- The 16 MiB read, 70.8 MiB/s, is **about 43 CPU cycles a 64-byte line** (8 loads of 8 bytes each). The simulation's memory model gave 73.7 cycles a line for a stream from the DRAM and 42.7 from the L2 (`Plan/OOC.md` 29.108, `-mlat 16 -mspread 5`).
- So on the board a sequential read misses at about the speed the simulation gives an L2 hit. Either the model is pessimistic for sequential lines (DRAM row hits), or the BIOS's loop differs from `gen_chase.py`'s stream. 29.108's option A (the miss path) was judged on the simulation's figures, so the board's own miss cost should be measured first: `software/dramlat` on mmRISC-3 (an RV64 build).

**Not checked yet on mmRISC-3**:
- The SD card (`sdcardboot`). LiteSDCard's DMA now goes through `CPU_TOP`'s DMA port and the D$ (section 28; `SIM/TOP` checked it against the D$ only). The BIOS's buffers are in the SRAM (section 9), which the DMA reaches uncached through the peripheral bus.
- Ethernet: `netboot`, `ping`.
- The debug port on the board: OpenOCD through JA, `jtag_check.tcl`.

**Next** (the author's choice):
- The board's own checks above, with the DRAM measured by `dramlat`.
- Then 29.108's option A with its own Vivado run, or Linux on the board directly (step 3).

## 34. The board checks on mmRISC-3 before Linux: prepared (2026-11-29)

The author chose the board checks first (section 33's list). Built here for `build3` (the SoC of section 32's
bitstream; nothing to regenerate, no Vivado run):
- `scripts/build_dramlat.sh LitexSystem/build3` → `build3/dramlat/dramlat.bin` (4,672 bytes, RV64, at 0x8000_0000). `software/dramlat` needed no change: it is all 64-bit already (`ld`, `sd`, `rdcycle` into 64 bits). Also `build3/dramlat/dramlat.json` for TFTP.
- `scripts/build_demo.sh LitexSystem/build3 mm3` → `build3/demo/demo.bin` (5,784 bytes, at 0x8000_0000), `boot.json` for the card, `mm3.json` for `netboot mm3.json`. It is not mmRISC-2's `demo.bin` (another md5), so the card and the server need this one.

**The procedure** (the BIOS at `litex>` after CPU RESET; Q or ESC at the serial boot):

1. **DRAM latency and throughput** (from this VM, J13 connected, minicom closed):
   `python3 LitexSystem/scripts/run_dramlat.py LitexSystem/build3/dramlat/dramlat.bin 0x80000000 dramlat3.log`
   with LiteX's Python (`source ../mmRISC-2/LitexRocket/.venv/bin/activate`). It types `serialboot`, loads,
   prints, and ends at `DRAMLAT DONE` (the program resets the SoC), about a minute.
   - Or by TFTP from minicom: step 3's copy, then `eth_dhcp` and `netboot dramlat.json`.
   - Expected, a chase table:
     - the D$ (128 KB) and the L2 (512 KB) as plateaus;
     - the DRAM beyond 1 MB;
     - the linear 16 / 64 MB;
     - read and write MiB/s.
   - The figures to compare: section 27 (mmRISC-2 on the board) and `Plan/OOC.md` 29.108 (mmRISC-3's model: an L2 hit 42.7 cycles a line, the DRAM 73.7).
2. **The SD card** (written from the Mac, FAT): `build3/demo/demo.bin` and `boot.json` in its root, replacing step
   2.3's (mmRISC-2's demo). At `litex>`: `sdcard_init`, then **`sdcardboot`**.
   - Expected: `Copying demo.bin to 0x80000000 (5784 bytes)`, `Liftoff!`, the demo's prompt; `help`, `donut` there.
   - Then CPU RESET with nothing pressed: after the serial boot's timeout the BIOS boots from the card by itself.
   - The DMA path is new (`CPU_TOP`'s DMA port and the D$, into the SRAM's buffers, section 33).
3. **Ethernet**:
   - On this VM (sudo): `sudo mkdir -p /srv/tftp/mm3`, then
     `sudo cp LitexSystem/build3/demo/demo.bin LitexSystem/build3/dramlat/dramlat.bin /srv/tftp/mm3/`, then
     `sudo cp LitexSystem/build3/demo/mm3.json LitexSystem/build3/dramlat/dramlat.json /srv/tftp/`.
   - At `litex>`: **`eth_dhcp`** (expected `Local IP: 192.168.0.x`), `ping 192.168.0.42`, then **`netboot mm3.json`**.
   - Expected: `Copying mm3/demo.bin to 0x80000000... (5784 bytes)`, `Liftoff!`, the demo's prompt.
4. **The debug port** (the FT2232H on JA, JA8 open; from `LitexSystem/`; the BIOS at `litex>` or the demo running): section 25's four cases, now on mmRISC-3 (IDCODE 0x36D6D001, misa 0x800000000014112f):

| Case | Switches | Command | Expected |
| --- | --- | --- | --- |
| 1 | SW3 down, SW2 down | `openocd -f openocd/nexys_jtag.cfg -f scripts/jtag_check.tcl` | `JTAG CHECK RESULT : PASS` |
| 2 | SW3 down, SW2 up (before OpenOCD starts) | the same | PASS |
| 2a | SW3 down, SW2 up | `AUTH_KEY=0x12345678 openocd -f openocd/nexys_jtag.cfg` | `Debugger is not authenticated`, `examination failed` |
| 3 | SW3 up (LD3 on), SW2 down | `openocd -f openocd/nexys_cjtag.cfg -f scripts/jtag_check.tcl` | PASS |
| 4 | SW3 up, SW2 up | the same | PASS |

All four can be run from this VM by me with J12, J13 and the FT2232H connected to it; otherwise please paste the
consoles (minicom and OpenOCD) as they are.

## 35. Section 34's check 1: the DRAM's latency and throughput on mmRISC-3, the simulation's model confirmed (2026-11-29)

The author ran `run_dramlat.py` with section 34's `dramlat.bin` from this VM. The clock check: 10,000,093 CPU
cycles in 20,000,160 sys cycles (50 MHz against 100 MHz). Against the simulation's model, the same programs
(`SIM/CORE/lat/gen_chase.py`) on `OOO_CPU` at `-mlat 16 -mspread 5`, the model as used since step 2.5:

| Chase, cycles a load | Board, mmRISC-3 | Model | mmRISC-2 on the board (section 27) |
| --- | --- | --- | --- |
| 4-64 KB (D$ hits) | **1.99-2.00** | | 2.12 (4-16 KB) |
| 128 KB (the D$'s size) | 2.34 | | |
| 192 KB | 25.58 | 24.29 | |
| 256 KB | 33.49 | 32.50 | 11.00 (L2 hit) |
| 384 KB | 38.84 | 38.58 | |
| 512 KB (the L2's size) | **40.42** | 40.21 | |
| 1 MB | 59.62 | 60.69 | |
| 4-64 MB (the DRAM) | **60.31-60.51** | 61.15 (2 MB) | 31.90-32.17 |
| linear 16 / 64 MB | **55.80 / 55.84** | 61.15 (2 MB) | 27.92 |

| Throughput, 16 MB | Board, mmRISC-3 | Model (2 MB) | mmRISC-2 on the board |
| --- | --- | --- | --- |
| read, 8 loads a line | **44.22 / 44.10 MiB/s**, 69.0 cycles a line | 73.7 cycles a line (41.4 MiB/s) | 54.6 MiB/s, 55.9 cycles |
| write, 8 stores a line | **54.17 MiB/s**, 56.3 cycles a line | | 62.5 MiB/s, 48.9 cycles |

**What it says**:
- **The model holds**: the random chase within about 1 cycle of the board from the L2 to the DRAM. 29.108's breakdown of a miss (43 cycles from the L2, 61 from the DRAM, the replay's 13 in it) was found on this model, and 29.108's option A was estimated on it, so both stand.
- **The DRAM's row hits are what the model lacks**: the board's linear chase is 4.7 cycles under its random one, the model's the same as its random. The stream's 69.0 against 73.7 is about the same 4.7.
- **An L2 hit costs about 40 cycles** on mmRISC-3 against mmRISC-2's 11. A DRAM miss costs 60.5 against 32. The DRAM adds about 20 cycles in both CPUs (mmRISC-2 21.2), so the difference is in the CPU's miss path: the replay, port 1's way round, the whole line before the try (29.108).
- **A stream reads at 44 MiB/s** against mmRISC-2's 54.6. Each line's miss replays, so the lines do not overlap.
- **The write is as before**: 54.2 MiB/s, the same as the BIOS's Memspeed (54.0).

**Why the BIOS's Memspeed read is faster** (70.8 MiB/s, section 33):
- Its loop, as compiled for mmRISC-3, has 4 loads into the same register and 32 bytes an iteration (`ld a5, 0/8/16/24(s0)`, `addi s0, s0, 32`, `bgeu`).
- In the model (`gen_chase.py 2048 bios`, new) it takes **37.2 cycles a line**, against the stream's 73.7. That is with 2 replays a line (65,275 for 32,768 lines) against the stream's one.
- So in this loop shape the next line's miss is already asked for when the replay flushes, and the misses overlap. In the stream's they do not.
- On the board: 43.1 cycles a line against the model's 37.2. The model's memory takes overlapping requests without queuing, LiteDRAM through the crossing does not; a guess, not checked.
- Which load asks for the line, and on which port, decides this. Option A's first part (a port 1 miss asks for its line itself) would touch it. To be followed with `SIM/CORE/lat/probe.sv` when option A is taken up.

**Next**: section 34's checks 2-4 (the SD card, Ethernet, the debug port), from the author's results.

## 36. Section 34's checks 2-4: the SD card, Ethernet and the debug port on mmRISC-3 (2026-11-29)

**The author's run**: checks 2, 3 and 4 OK (the SD card's boot, TFTP with DHCP, the debug port's four cases).

**Checks 2 and 3 again from this VM** (the author asked for it), J13's UART driven by
**`scripts/board_check.py`** (new, from this run), minicom closed:

| Check | What | Result |
| --- | --- | --- |
| 2a | `litex>`: `sdcard_init`, `sdcardboot` | `Initialize SDCard: OK`; `Booting from boot.json...`, `Copying demo.bin to 0x80000000 (5784 bytes)`, `Liftoff!`, the demo's prompt, `help` answered: **PASS** |
| 2b | the demo's `reboot`, nothing pressed | the banner, Memtest OK, the serial boot's `Timeout`, `Booting from SDCard in SD-Mode...`, the same load, `Liftoff!`, the demo: **the BIOS boots from the card by itself, PASS** |
| 3 | `litex>`: `eth_dhcp`, `ping 192.168.0.42`, `netboot mm3.json` | `Local IP: 192.168.0.10`; `32 bytes from 192.168.0.42: icmp_seq=1`; `Remote IP: 192.168.0.42`, `Copying mm3/demo.bin to 0x80000000... (5784 bytes)`, `Liftoff!`, the demo, `help` answered: **PASS** |
| 3b | `netboot dramlat.json` | `Copying mm3/dramlat.bin to 0x80000000... (4672 bytes)`, dramlat to `DRAMLAT DONE`, every figure within 0.04 of section 35's (serial boot): **PASS** |

`BOARD CHECK RESULT : PASS`, run twice, and once more as committed.

**Notes**:
- **The first run of the script FAILed 6 of its 14 lines, from the script, not the board.** The BIOS's prompt is `litex` ESC`[0m` `>`, so a plain `litex>` never matched. The log of that run shows the same PASSes in substance (`Initialize SDCard: OK`, the ping's reply, `litex>` reached each time). The script now matches with the colour codes taken out.
- **The SD card's DMA works through the new path**: LiteSDCard's `block2mem` through `CPU_TOP`'s DMA port and the D$, into the BIOS's buffers in the SRAM (FatFs's sectors, `boot.json`), then `demo.bin` into the main RAM.
- **The BIOS's own Memspeed at boot** (2 MiB) read 58.7 to 72.7 MiB/s from boot to boot, the write 53.0 each time. The read loop overlaps its misses (section 35), and how much they overlap may depend on what the caches hold before it; not looked into.

**Section 34's checks done**: the DRAM measured (35), the SD card, Ethernet (DHCP, ping, TFTP) and the debug port
(the author's four cases) on mmRISC-3, the same as mmRISC-2 had at steps 2.3 and 2.4.

**Next** (the author's choice): 29.108's option A (the miss path, with its own Vivado run), or Linux on the board
(step 3).

## 37. Step 3.1: Linux for mmRISC-3 on the board, prepared (2026-11-29)

The author chose Linux before 29.108's option A. Step 3.1's gate: Linux boots to BusyBox from the SD card (J3). The
bitstream is section 32's, unchanged.

**What is reused from mmRISC-2** (its Linux runs on its board):
- **The kernel**: its `Image`, unchanged (md5 `1d886448…`). It is litex-hub/linux 4929f78c (7.2.0-rc2) with mmRISC-2's `linux.config`, which has LiteUART, LiteSDCard, LiteEth, the initramfs and ext4. The same kernel booted on `OOO_CPU` in simulation at step 1.8, with only the SBI console added there.
- **OpenSBI**: 3593a5f with mmRISC-2's `opensbi_patches`, built as mmRISC-2's `build_opensbi.sh` builds it (generic, fw_jump, the tree built in, copied to 0x8240_0000, the kernel at 0x8020_0000).
- **BusyBox**: `initrd_bb`, with mmRISC-2's `software/rootfs` on top (inittab: the mounts, DHCP on eth0, a shell on the console; the udhcpc script).

**New here**:
- **`software/boot/mmrisc3_nexys.dts`**: mmRISC-2's Arty tree with these changes:
  - the peripherals' addresses and interrupts are LiteX's, checked against `build3/csr.csv`; they are the same as the Arty's, the SD card's register offsets included;
  - 512 MiB of memory;
  - `sys_clk` 100 MHz (the SD card's divider and LiteX's timer count it);
  - the timebase 500 kHz (`CPU_TOP`'s `CLINT_TICK_DIV` 100);
  - `SIM/LINUX/bench.dts`'s CPU node with `OOO_CPU`'s caches (128 KB, 8 ways) and TLBs (64, 2 ways);
  - bench.dts's PMU node (2 counters).
- **`scripts/build_linux.sh`** → `build3/linux/`:
  - `fw_jump.bin`: the root on the card's second partition;
  - `fw_jump_initrd.bin`: the root in an initramfs at 0x8200_0000, `rdinit=/init`, no card needed;
  - `Image`, `initrd.cpio.gz` (832 KB);
  - `boot.json` for the card;
  - `mm3linux.json` (initramfs) and `mm3linux_sd.json` (the root on the card) for TFTP.
  - The BIOS jumps to a JSON's last file (fw_jump at 0x8000_0000).
- **`scripts/linux_check.py`**, run from this VM over J13:
  - `eth_dhcp` and `netboot <json>` (or `sdcardboot`), then OpenSBI's banner, Linux, BusyBox's shell;
  - on the shell: `uname`, `/proc/cpuinfo`, `free`, the interrupts, the kernel's messages about the LiteX devices, `ping` of the TFTP server, the SD card's devices, its first partition mounted read-only;
  - then `reboot` back to `litex>`.

**The order**:
1. **A, the initramfs by TFTP** (no card): CPU, MMU, timer, interrupts, UART, Ethernet and the SD card's driver under Linux.
2. **B, the kernel by TFTP, the root on the card**: `mm3linux_sd.json`. Needs a card with mmRISC-2's two partitions (`LITEXBOOT` FAT16, `rootfs` ext4, mmRISC-2's `software/boot/README.md` and `scripts/sd_rootfs.sh`).
3. **C, the gate: everything from the card**: `build3/linux/{Image,fw_jump.bin,boot.json}` on its first partition, written from the Mac. The BIOS boots it by itself.

**Next, the author's (sudo on this VM)**, for A and B:
```
sudo cp LitexSystem/build3/linux/{Image,fw_jump.bin,fw_jump_initrd.bin,initrd.cpio.gz} /srv/tftp/mm3/
sudo cp LitexSystem/build3/linux/{mm3linux.json,mm3linux_sd.json} /srv/tftp/
```
Then I run A from this VM: `python3 LitexSystem/scripts/linux_check.py linux_a.log`.

## 38. Step 3.1 A: Linux on mmRISC-3 on the board, to BusyBox's shell (2026-11-29)

The author copied section 37's files to the TFTP server (`/srv/tftp/mm3/`, md5s checked against `build3/linux/`)
and closed minicom. From this VM, `scripts/linux_check.py` (`netboot mm3linux.json`: the initramfs) drove the boot.
**Linux boots to BusyBox's shell at the first try, with no change to the hardware or to mmRISC-2's kernel.**

**The boot**:
- **The BIOS**: `eth_dhcp` (192.168.0.10), `netboot mm3linux.json`: `initrd.cpio.gz` (832,361 bytes), `Image` (15,464,960), `fw_jump_initrd.bin` (279,048), `Liftoff!`. The load takes about 2 minutes: the BIOS's TFTP is about 140 KB/s.
- **OpenSBI v1.9**:
  - `Platform Name: mmRISC-3 on Digilent Nexys Video`, timer `aclint-mtimer @ 500000Hz`, console `litex_uart`, reboot `litex-reset`;
  - `Base ISA rv64imafdcb`, extensions `sscofpmf,sstc,zicntr,zihpm,smcntrpmf,zicboz,sdtrig,f,d`;
  - PMP 8, `MHPM Info: 2 (0x00000018)`, 4 debug triggers.
- **Linux 7.2.0-rc2** (mmRISC-2's `Image`): `Machine model: mmRISC-3 on Digilent Nexys Video`, earlycon on LiteUART, 495,776K of 524,288K available, `riscv-timer` via Sstc, the PLIC with 5 interrupts mapped, the LiteX SoC controller, `ttyLXU0`, `liteeth ... eth0: irq 13 slots: tx 2 rx 2`, `riscv-pmu-sbi: 16 firmware and 4 hardware counters`, `litex-mmc ... initialized`. `Run /init` at 2.37 s.
- **BusyBox**: inittab's mounts, then udhcpc on eth0: `lease of 192.168.0.10 obtained from 192.168.0.1`, and the shell `# `.

**On the shell** (`LINUX CHECK RESULT : PASS`):

| Command | Result |
| --- | --- |
| `uname -a` | `Linux litex 7.2.0-rc2-g4929f78c004e-dirty #1 SMP PREEMPT ... riscv64 GNU/Linux` |
| `cat /proc/cpuinfo` | `isa: rv64imafdc_zicboz_zicntr_zicond_zicsr_zifencei_zihintntl_zihintpause_zihpm_zaamo_zalrsc_zca_zcd_zba_zbb_zbc_zbs_sscofpmf_sstc`, `mmu: sv39`, `uarch: mmrisc,mmrisc-3` |
| `free` | total 500,672 KB, used 13,320 |
| `cat /proc/interrupts` | riscv-timer, liteuart (PLIC 1), eth0 (PLIC 3), litex-mmc (PLIC 4), riscv-pmu |
| `ifconfig eth0`, `ping 192.168.0.42` | 192.168.0.10, RX / TX without errors; `192.168.0.42 is alive!` |
| `ls /dev/mmcblk*` | `mmc0: new SDHC card`, `mmcblk0: 28.8 GiB`, `p1 p2` |
| `mount -o ro /dev/mmcblk0p1 /mnt` | the card's FAT read: `boot.json`, `demo.bin` and VexRiscv's step 2.0 files |
| `reboot` | `reboot: Restarting system` through LiteX's SoC controller, the BIOS from its start, `litex>` |

**The script, fixed on the way**:
- The first run waited for each boot message in turn, and each wait read past the next message. So OpenSBI, Linux and the shell were reported FAIL although the log shows them all; it now checks the whole boot log at once.
- This BusyBox's `ping` has no `-c`; it now runs plain `ping`, which answers `is alive!`.
- Three runs; the third PASSes every line.

**The card's second partition** (looked at read-only, not used): ext4 with a full distribution's tree (`/bin/7z`, no `/etc/inittab`, so not mmRISC-2's BusyBox rootfs). Mounting it read-only, the kernel replayed its journal first ("recovery required on readonly filesystem", "recovery complete"): it had not been unmounted cleanly before. That replay is the only write made to the card.

**Next**: B and C need a BusyBox root on the card's second partition: mmRISC-2's `scripts/sd_rootfs.sh` (sudo, the card in a reader on this VM), and C also needs `build3/linux/{Image,fw_jump.bin,boot.json}` on the first partition, written from the Mac. That depends on what the author wants to keep on this card.

## 39. Step 3.1: the card from Linux on the board, suspended; the console went silent (2026-11-29)

The author chose to overwrite this card's second partition. To keep the card in the board (no reader, no sudo, no
Mac write-back), **`scripts/sd_linux.py`** (new) does it from Linux itself:
1. the initramfs by TFTP;
2. the second partition emptied but `lost+found`, and the running BusyBox root copied onto it (the tree mmRISC-2's `sd_rootfs.sh` writes);
3. the first partition's files moved into `old/`, then `Image`, `fw_jump.bin` and `boot.json` fetched by `tftp` and their md5s checked;
4. `reboot`.

`linux_check.py` now also checks, for B and C, that the root is the card's second partition, ext4, writable, and that a file can be written and read back there.

**What happened** (15:56 to 16:40):
- Linux from the initramfs to the shell; the second partition mounted read-write (4,762,816 1K blocks, 4,084,408 used: the other distribution's tree); the deletion started.
- After about 30 minutes the deletion had not ended. The author had to leave and power the board off, so the work was suspended.
- I stopped the script and sent Ctrl-C and Enter on the console: **nothing came back at all**, not even the echo of the characters typed. The last line Linux printed was `[  122.478422] random: crng init done`.

**Linux itself was still alive**:
- `ping 192.168.0.10` from this VM: 3 of 3 answered.
- Through the debug port (OpenOCD, JTAG, the FT2232H on JA; `jtag_check.tcl`'s configuration):
  - the hart halts and resumes;
  - 12 samples 50 ms apart are all in `default_idle_call` (the idle loop's `wfi`), with S-mode interrupts masked as `wfi` has them;
  - `mtime` advances (0x57a44cbb → 0x57ab0491, about 49 minutes since the reset at 500 kHz);
  - `stimecmp` follows `time`, and STIP comes and goes, so the timer ticks;
  - an earlier sample was in `__timekeeping_advance`, another in `_raw_spin_lock_irqsave`.
  - `mcycle` and `minstret` stand still because `mcountinhibit` is 0x1d (Linux's SBI PMU driver stops the counters it does not use). That is not a stopped clock.
- The PLIC: nothing pending; the S context enables sources 1 (UART), 3 (Ethernet), 4 (SD card).

**So**: the kernel runs, is idle, and answers on the network, but its console neither prints nor echoes. That points at the LiteUART path under Linux: a lost transmit or receive event, the PLIC's claim / complete, or the tty. Whether the deletion ended, and whether the commands typed afterwards (`sync`, `umount`) ran, cannot be told. **Open; to be looked into** when the board is on again: BusyBox has `telnetd`, so a network shell in the initramfs (`telnetd -l /bin/sh`) would let `/proc/interrupts` and the UART's registers be read while the console is silent.

**The card's state** when it was powered off:
- the first partition untouched (not mounted in this run);
- the second partition partly emptied, still mounted (ext4's journal covers it, and it is to be rewritten anyway).

**For the next session (the author's wish: write the card from the Mac)**: `build_linux.sh` now also makes the first partition's files in two layouts:
- **`build3/linux/sdcard_initrd/`**: `Image`, `fw_jump_initrd.bin`, `initrd.cpio.gz`, and a `boot.json` for those three. BusyBox from the card with the root in RAM. **The Mac alone can write it** (FAT only), and it meets the gate "Linux boots to BusyBox from J3" without the second partition.
- **`build3/linux/sdcard_ext4/`**: `Image`, `fw_jump.bin`, `boot.json`, with the root on the second partition. That partition needs Linux to write it (`sd_linux.py` on the board, or mmRISC-2's `sd_rootfs.sh` with sudo on this VM).

From the Mac (the card's first partition mounted as `/Volumes/<name>`; its present files kept in `old/`):
```
cd /Volumes/<name> && mkdir -p old && mv Image boot.json demo.bin opensbi.bin rootfs.cpio rv32.dtb old/ 2>/dev/null
cp ~/Documents/CQ/RISCV/mmRISC/mmRISC-3/LitexSystem/build3/linux/sdcard_initrd/* /Volumes/<name>/ && sync
md5 /Volumes/<name>/{Image,fw_jump_initrd.bin,initrd.cpio.gz,boot.json}
```
Expected md5s: `Image` 1d886448…, `fw_jump_initrd.bin` 00fe6528…, `initrd.cpio.gz` cc86ed6e…, `boot.json` 5f7377e8…. Then, with the card in J3, `linux_check.py linux_c.log sdcard` from this VM (minicom closed).

## 40. Step 3.1 C: Linux from the SD card, gate of step 3.1 passed (2026-11-29)

The author wrote section 39's `build3/linux/sdcard_initrd/` onto the card's first partition from the Mac and set the
board up again. After the power-off the FPGA ran Digilent's demo from its flash, so section 32's bitstream was loaded
again from this VM (`program_nexys_video.sh`, J12; md5 `fedd34f4…`). The J13 UART is now `/dev/ttyUSB2`; the scripts
find it by its name.

**The boot from the card by itself**: with nothing pressed after the bitstream was loaded, the BIOS's serial boot timed
out and it booted the card's `boot.json`. When `linux_check.py` started, Linux was already at BusyBox's shell. The
script rebooted it and then booted it again with `sdcardboot`:
- `Booting from boot.json...`, then `Copying initrd.cpio.gz to 0x82000000 (832361 bytes)`, `Image to 0x80200000 (15464960 bytes)`, `fw_jump_initrd.bin to 0x80000000 (279048 bytes)`, and `Liftoff!`;
- OpenSBI, Linux, `Run /init` at 2.34 s, and **BusyBox's shell 15 s after the command** (the card loads about 8 times as fast as the BIOS's TFTP).

| Check | Result |
| --- | --- |
| `uname`, `/proc/cpuinfo`, `free` | as section 38: riscv64, the ISA string, Sv39, `mmrisc,mmrisc-3`, 500,672 KB |
| The card | `mmcblk0: p1 p2`. On its first partition, `Image` 1d886448…, `fw_jump_initrd.bin` 00fe6528…, `initrd.cpio.gz` cc86ed6e…, `boot.json` 5f7377e8…: the Mac's copy, byte for byte |
| A file written and read back on the root | PASS |
| `reboot` | back to the BIOS, `litex>` |
| Ethernet | **no link**, so FAILed: udhcpc `no lease`, `LITEETH_READER_READY not ready`, eth0 RX 0. The BIOS too: `DHCP: no offer`, `ARP failed`. The PHY's MDIO status (address 0 and 1 alike): BMSR 0x7949 (link down, auto-negotiation not complete), link partner 0x0000, RTL8211E PHYSR 0x4000 (no real-time link). The cable or the switch port; the same Ethernet worked in section 38 |

**Step 3.1's gate is passed: Linux boots from the SD card in J3 to BusyBox's shell** (the root in an initramfs loaded
from the card). The root on the card's second partition (ext4, mmRISC-2's arrangement) is left for later. That
partition is still another distribution's tree, partly deleted (section 39), and it needs Linux to write it.

**The script**: the run reported the root not on the second partition as a FAIL, but that is this layout by design.
`linux_check.py` now takes where the root is from the kernel's command line (`root=/dev/mmcblk0p2` or not), not from
how the files were loaded. With the root in the initramfs it checks `rootfs / rootfs rw` and only looks at the second
partition.

**Not seen this time**: section 39's silent console. The session was short (one boot, the checks, a reboot); it stays
open.

**Next**: the Ethernet cable, then `linux_check.py ... sdcard` once more for a clean PASS. Then step 3.2 (Ethernet
under Linux), the root on the card's second partition, and the console's silence under a long run.

## 41. Step 3.1 C again with the cable: every check PASS (2026-11-29)

The author reconnected the Ethernet cable. `linux_check.py linux_c.log sdcard` once more, with section 40's fix
(the root's place from `/proc/cmdline`): **`LINUX CHECK RESULT : PASS`, all 14 lines.**
- `sdcardboot`: the three files from the card, `Liftoff!`, `Run /init` at 2.34 s, **BusyBox's shell 6 s after the command**.
  - Section 40's 15 s included udhcpc's three unanswered discovers with no link (about 9 s before the shell).
  - So the card loads the 16.5 MB in about 3 s, against about 2 minutes by the BIOS's TFTP (section 38). Section 40's "about 8 times as fast" was wrong; it is about 40 times.
- Ethernet: `lease of 192.168.0.10 obtained from 192.168.0.1`, eth0 RX 7 packets without errors, `192.168.0.42 is alive!`.
- The root: `rootfs / rootfs rw` (the initramfs, as the command line asks); a file written and read back; `reboot` back to `litex>`.
- The card's second partition, looked at read-only: the kernel replayed its journal again, since it was mounted when the board was powered off in section 39. Only `lost+found`, `usr` and `var` are left, so section 39's deletion had got that far.

**Step 3.1's gate stands with every check passed.** Left for later, as section 40 says: the root on the card's ext4,
and section 39's silent console under a long run.

## 42. CoreMark on the board under Linux: 8.189 CoreMark/MHz (2026-11-29)

The author chose CoreMark on the board next (the project's first goal; gate S3: `-O2` ≥ 7.8 on the board under
Linux, with the bitstream that runs Linux). The same bitstream (section 32), Linux from the card (section 41), and on
it EEMBC's CoreMark, its POSIX port as it is (`ITERATIONS=0`: it chose 6,000 iterations, 13.6 to 17.8 s, more than the
10 s a valid result needs).

**The builds**:
- **`software/bench/build_coremark.sh`** (new), with the compiler of the simulation's number: gcc 14.2 of Debian 13, in its root fs under qemu-user, `-fno-pie -no-pie -fno-stack-protector -static` as `Plan/icount` builds it.
  - `coremark_o2_zbsc`: `-O2 -march=rv64imafdc_zicsr_zifencei_zba_zbb_zbs_zicond`, the build of the simulation's 8.249.
  - `coremark_sflto_zbsc`: mmRISC-2's "most optimization" (`-O3 -funroll-all-loops ...`) with `-flto`, the same march.
  - Both validated under qemu first.
- `coremark_mm2_o2`: mmRISC-2's own binary from the TFTP server (gcc 13.2, `-march=rv64imafdc -O2 -static`), the build of mmRISC-2's 2.794 on its board.

**The run**: **`scripts/coremark_board.py`** (new) from this VM over J13:
- `sdcardboot`, then Linux to the shell with its DHCP lease;
- each binary fetched with BusyBox's `tftp` into `/tmp` and run in turn on a quiet system;
- `reboot`.
- The binaries go on the TFTP server (`/srv/tftp/mm3/`, copied by the author with sudo). A first try served them by HTTP from this VM, but its firewall (ufw) lets TFTP through and not other ports, so the board's `wget` timed out. The firewall was left as it is.

| Build | Iterations/s | **CoreMark/MHz** (50 MHz) | Ticks (ms) | Simulation | mmRISC-2 on its board |
| --- | --- | --- | --- | --- | --- |
| `coremark_o2_zbsc` (gcc 14, `-O2`, Zba/Zbb/Zbs/Zicond) | 409.445 | **8.189** | 14,654 | 8.249 (`OOO_CPU`, the board's memory, bare metal) | |
| `coremark_sflto_zbsc` (gcc 14, `-O3 ... -flto`) | 441.176 | **8.824** | 13,600 | | |
| `coremark_mm2_o2` (mmRISC-2's binary, gcc 13, rv64gc `-O2`) | 336.776 | **6.736** | 17,816 | | **2.794** |

All three print `Correct operation validated` (seedcrc 0xe9f5, crcfinal 0xa14c); `COREMARK BOARD RESULT : PASS`.

**What it says**:
- **Gate S3's CoreMark part is met: 8.189 against 7.8** on the board under Linux, with the bitstream that runs Linux. The working target in RTL was 8.0.
- Against the simulation: **−0.7 %** (8.189 against 8.249). That is a bare-metal run of the timed part against a Linux process with the kernel's timer ticks (HZ 100) and the POSIX port's clock. The simulation's model of the core, the caches and the memory holds on the board.
- Against mmRISC-2: the same binary runs **2.41 times** as fast per MHz (6.736 against 2.794). With the compiler and the extensions mmRISC-3 was tuned for, 2.93 times (8.189).
- The most optimized build: 8.824.

**Gate S3 still needs** its 120-minute stress test (memory, Ethernet and the SD card at once), which is also where section 39's silent console would show. Step 3.3's CoreMark built on the board needs Debian on the card.

## 43. The stress test, a 10-minute trial: no data error, but the board froze for 24 minutes (2026-11-29)

The author chose the stress test next (gate S3: 120 minutes, memory, Ethernet and the SD card at once).
**`scripts/stress_board.py`** (new) drives it from this VM over J13:
1. `sdcardboot`, then Linux to the shell with its lease;
2. `telnetd -l /bin/sh`, a network shell in case the console goes silent (section 39);
3. the card's second partition mounted at `/mnt/sd`;
4. mmRISC-2's `stress.sh` as it is (in the initramfs from mmRISC-2's rootfs; its `Image` md5 matches the TFTP server's), with `STRESS_SD=/mnt/sd/stress.d`. It runs three workers at once, each checking its data: net (Image by TFTP, md5), sd (2 MB written, synced, the page cache dropped, read back), mem (64 MB in /tmp);
5. after 15 minutes of a silent console, it logs in by telnet and keeps waiting;
6. at the end the counts, then `reboot`.

**The trial, 10 minutes** (21:13 to 21:41):
- Linux from the card, the partition mounted, `telnetd started`. `stress.sh` waited for `crng init done` (224 s), then began its 10 minutes at about 21:17.
- **From then on the console printed nothing, and the board stopped answering on the network**: ARP for 192.168.0.10 unanswered, ping 0 of 3, telnet "No route to host" at 21:32.
- By JTAG at about 21:40:
  - the hart running in S mode with S-mode interrupts masked in every one of 16 samples;
  - all of them in the kernel's timer tick: `tick_handle_periodic`, `update_process_times`, `hrtimer_run_queues`, `account_process_tick`, `rcu_sched_clock_irq`, `update_wall_time` / `timekeeping_valid_for_hres`, `sched_clock`, the scheduler's load averages;
  - `stimecmp` 0xffffffffffffffff (the timer disarmed, as the RISC-V timer's interrupt handler leaves it before calling the tick), STIP clear, `time` = `mtime` (0x3b4323ce, consistent with the 29 minutes since the boot), nothing pending at the PLIC.
- **At 21:41, about a minute after that JTAG look, the board came back by itself.** `stress.sh` printed its end, and the reboot worked.

| Worker | Rounds | OK | NG |
| --- | --- | --- | --- |
| mem | 12 | 12 | 0 |
| sd | 20 | 20 | 0 |
| net | 3 | 2 | 1 (`tftp: timeout`, at the end) |

No new kernel message that looks like trouble; `uptime` at the end 28 minutes, right; the board's clock did not jump.
Interrupts: timer 56,110, eth0 80,204, litex-mmc 12,779, liteuart 1,359.

**What it looks like**:
- The kernel spent the 24 minutes in its tick handler with interrupts masked. `tick_handle_periodic` loops (`tick_periodic`, then `clockevents_program_event` of the next period) until it programs a next event that is still in the future. With the timer left disarmed in the meantime, that is a loop catching up on ticks: it ends only when the ticks catch up with the clock.
- What made it fall behind, or made each turn slow, is not known.
- **mmRISC-2 ran the same `stress.sh` for 240 minutes with the same kernel** (mmRISC-2's `software/boot/README.md`). So mmRISC-3's side comes first: the `time` CSR and `stimecmp` (Sstc), STIP, the timer interrupt's delivery and return, the CLINT's `mtime` through the crossing.
- Section 39's silent console is probably the same family; that time ping still answered.
- Whether the JTAG halt and resume ended the freeze is not known.

**Gate S3's 120-minute run is held** until this is understood. The data the workers check was right in every round.

## 44. The freeze looked into: a load at the ROB's head that never completes (2026-11-29)

The author chose to look into section 43's freeze before the 120-minute run.

**The kernel's tick**: mmRISC-2's kernel is built `HZ_PERIODIC`, `HZ=100`, without high-resolution timers. So
`tick_handle_periodic` is the ordinary tick: it ends once the next tick it programs is still in the future, and
otherwise loops, catching up.

**New tools** (all from `LitexSystem/`):
- `scripts/tick_probe.tcl`: halts a few times and reads `time`, `stimecmp`, `jiffies_64`, `tick_next_period` and the per-CPU `riscv_clock_event`'s `next_event`. The debug module reads physical memory only, so the kernel's addresses are turned into physical ones by hand.
- `scripts/tick_watch.tcl`: reads `mtime` and `jiffies_64` every second through the system bus access, without halting.
- `scripts/hang_dpc.tcl` with `openocd/nexys_jtag_raw.cfg` (`-defer-examine`, `poll off`): raw DMI scans. It watches `jiffies` through the system bus without halting, and when `jiffies` has stood still for 5 s it takes the snapshot:
  - `dmstatus` first, before anything;
  - one halt request;
  - `dpc`, `dcsr`, CSRs and registers by abstract commands;
  - a resume.
- `scripts/board_shell.py`: commands on the board's Linux over J13.

**What came out, in order**:
1. **22:05, the second stress run**: `tick_probe.tcl` at the freeze found the tick 70 s behind (`next_event` 422.6 s against a clock of about 492 s), `stimecmp` disarmed, the hart inside the catch-up loop. **Within 3 s after that halt it had caught up all 73 s** (`jiffies` +7,300), at about 0.4 ms a turn, and ran normally from then on. Section 43's freeze had likewise ended a minute after the JTAG look, which is how long catching up 24 minutes takes.
2. **22:10, the halt-free watch**: `jiffies` stopped completely at 22:10:14 and stood still for 28 minutes. Throughout, the system bus reads (which go through the D$'s miss handler, as the SD card's DMA does) worked every second without an error, so the miss handler was not stuck. What ended it was OpenOCD's own examine, which halts the hart for a moment when it connects. So **any halt request ends a freeze**, and only that does.
3. **An artifact of my own on the way**: a boot hung right after the BIOS's `Liftoff!`, before OpenSBI's banner. The hart was halted in debug mode, `dcsr` cause 1 (`ebreak`) at OpenSBI's semihosting probe (`slli x0,x0,0x1f; ebreak; srai x0,x0,7`), with `dcsr.ebreakm/s/u` set.
   - OpenOCD sets those bits when it examines the hart and does not clear them on exit; a CPU reset does.
   - My test session had examined the hart, and the BIOS then booted without a reset in between.
   - **After an OpenOCD session, the board must be reset before Linux is booted.** Otherwise OpenSBI's probe hangs, and any `ebreak` in the kernel (`WARN`, `BUG`) would halt the hart silently.
   - The FPGA was loaded again, and from then on only the raw script was used during runs.
4. **23:41, the freeze caught at its moment** (`hang_dpc.tcl`, the 60-minute run, about 6 minutes into the stress, no halt before):

| | |
| --- | --- |
| `dmstatus` before the halt | allrunning 1: **the hart was running**, not halted |
| `dpc` | 0xffffffff80013e8a in `__fstate_restore` (called from `__schedule`): **`lw t0,256(a0)`**, the task's saved `fcsr` from its `task_struct` (0xffffffd6014cb068, ordinary cacheable memory), the first instruction after the address arithmetic, before `csrs sstatus` and the 32 `fld` |
| `dcsr` | cause 3 (the halt request), S mode |
| `mstatus` | SIE 0 (a context switch, interrupts masked) |
| `mip` / `mie` | STIP and SEIP pending (0x220); STIE and SEIE enabled |
| `stimecmp` / `time` | 0x0b5518af / 0x0b81cb59: the tick 5.9 s overdue |
| `scause` | 8 (the last trap a system call from user mode) |
| after the resume | `jiffies` caught up and ran at 100 a second again |

**So**:
- The freeze is **a load at the ROB's head that never completes**. With interrupts masked nothing else can flush it. `OOO_SYS` / `OOO_TRAP` take no interrupt while the head's non-speculative µop has issued, so an issued load blocks an interrupt even with them enabled.
- A debug halt request does flush it: the load runs again and completes, and the kernel catches up on its ticks.
- That is a fault in the core's D$ miss path, `OOO_LSU4` (its replays, port 1's way round through port 0) with `OOO_DMISS2`. Probably the event a waiting load is woken by is lost, under this mix of traffic: the SD card's DMA through the D$ (`OOO_DMISS2` serves it before the core's own misses), the network's uncached reads, and the memory worker's streams.
- The lock-step regression never ran DMA at the same time as the core's misses, which is where it would show.
- mmRISC-2's 240-minute run had a different core; the kernel and the rest are the same.

**Next, proposed**:
1. On the board, the stress workers one at a time (`stress.sh`'s sd, net, mem separately), with `hang_dpc.tcl` watching, to name the traffic that sets it off.
2. In simulation, a bench of `CPU_TOP` with the core's loads and stores over lines that DMA reads and writes at the same time, a hang counted as a load not completing within a bound. Then the fix found there, the whole regression, and a Vivado run.

Gate S3's 120-minute run stays held.

## 45. A stress bench in simulation; a bug found: a device load flushed with its access out (2026-11-30)

The board is off. The author asked for section 44's simulation bench and the regression.

**`SIM/STRESS`** (new; its README has the details): `CPU_TOP` with the core and DMA at once.
- **The memory**: random latency like the board's DDR3.
- **A self-checking program**, M mode and, with `PROG=vm`, S mode with Sv39:
  - region A streamed through (three times the D$), written in one order and checked in another, with `fld`s;
  - uncached reads, checked against known values;
  - atomics, `cbo.zero`, FP stores and loads;
  - in `PROG=vm`, 4 KB pages over more pages than the DTLB holds, and an alias whose virtual index differs;
  - every 16 words a context switch's FP save and restore between task structures a page apart (the `sw` / `lw` of `fcsr` at 256, as in section 44's frozen `__fstate_restore`);
  - the machine timer's interrupt every 20,000 cycles.
- **DMA** in blocks like the SD card's, with no gap between words:
  - reads of the core's lines;
  - writes to the bench's own region, checked;
  - writes into a region the core reads at the same time.
- **The detectors**: the program's own checks, and a hang (no progress for 2M cycles). Also **a stall: the ROB's head not moving for 3,000 cycles**, since a miss takes a few hundred at most and an interrupt would flush a stuck load.

**No stall nor hang** in about 1.5 billion cycles over 84 runs, in five stages:
- the stream alone;
- harsh DMA;
- S mode with page walks and synonyms;
- interrupts, the stall detector and DMA into lines the core reads;
- the context switch's pattern.

The ROB's head never stood more than about 1,120 cycles. **Section 44's stuck load is not reproduced yet.**

**What the bench found instead**: the trap handler's interrupt count, an uncached `ld` / `addi` / `sd` of a peripheral word, came out as another peripheral word's contents plus the count. On HEAD's RTL, 7 of 8 seeds. The bench's trace of the device loads showed the sequence (seed 43):
1. 6320935: an uncached load in LQ entry 9 asks the device for word 19 (0x1200_0098);
2. 6320959: an interrupt is taken while that access is out, and the pipeline is flushed;
3. 6320983: the answer comes for entry 9 (0x1313…13, word 19);
4. 6320989: the handler's load of word 4 (0x1200_0020), now in entry 9 (the LQ restarts after a flush), takes it.

**The cause**:
- `OOO_TRAP` takes no interrupt or halt while `ns_busy` is set.
- Its header says that covers "an MMIO load". But `ns_busy` is set only by µops decoded as non-speculative (CSR accesses, atomics, WFI), and a load is found to be a device load only when it runs.
- So an uncached load whose access had gone out could be flushed. It was then run again (**the device read twice**), and the late answer marked the next device load in the same LQ entry done (`lucd`), which took `uc_q` (**the wrong value**).

**On the board**: LiteUART's, LiteEth's and LiteSDCard's drivers read their registers this way, with interrupts arriving all the time under the stress test.
- A register whose read has an effect (a FIFO, an event's pending bit) read twice loses data.
- The next device read can return the previous register's value.
- This would explain section 39's console, which stayed silent while the network still worked.
- It does not by itself explain section 44's stuck cacheable load: a late answer marks only an entry flagged as a device load (`luc`), and a cacheable load never is.

**The fix** (`OOO_LSU4`, `OOO_CORE`; `OOO_TRAP` unchanged):
- `OOO_LSU4` gives `uc_hold`: from a device load's ask until it leaves the LQ (its commit), plus the ask's own cycle. That last part matters because `OOO_TRAP`'s `flush_all` comes a cycle after its decision (`OOO_CTRL`'s `flush_q`), so an interrupt decided in the ask's cycle would not drop the ask.
- `OOO_CORE` gives `OOO_TRAP` `ns_busy || uc_hold`, so interrupts and halt requests wait.
- The ask's cycle is covered by flip-flops only (a try of a device load in port 0's W, whether or not it asks). That keeps the decision's path short, since it feeds the front end and the last Vivado run met by 0.218 ns. Holding an interrupt off one cycle needlessly costs nothing.
- A first version without the ask's cycle still failed 2 of 8 seeds.
- `Doc/UARCH.md` A and the RTL headers say so.

**Checked**:
- With the same bench and seeds (`PROG=vm`, 41 to 48, 20M cycles, `dgap=0 bgap=50`), HEAD's RTL fails 7 of 8 and the fixed RTL passes 8 of 8.
- verilator -Wall: the same 31 warnings as HEAD's RTL, no new one.

**The regression on the fixed RTL** (all PASS):

| Bench | Result |
| --- | --- |
| `SIM/CORE/run_core.sh` | 14 sets, 3,277 runs in lock-step with Spike, the same runs as HEAD's results |
| every state at zero against HEAD's build (`+verilator+rand+reset+0`) | 6 of 7 sets identical, 1,127 runs; the debugger's set (115 runs, halts at random) all PASS with one run 26 cycles longer (`htif.elf`, the console through `tohost`: a halt request waited for a device load to commit, the intended change) |
| `run_coremark.sh` | PASS; the timed windows unchanged (1,212,298 / 1,275,571 cycles at the board's latency: 8.249) |
| `SIM/LINUX` | Linux's boot to `poweroff` in lock-step with Spike: 138,342,268 cycles, 135,201,998 instructions |
| `SIM/STRESS` | 8 seeds of `PROG=vm` and 8 of the M-mode program, 20M cycles each, harsh DMA: no failure, no stall |
| `SIM/TOP`, `SIM/OCD/run_ocd.sh top`, `SIM/L2` | PASS; OpenOCD's 50 + 50 checks; 6 of 6 |
| the BIOS in LiteX's simulation | `litex>` at cycle 3,391,542, the same as HEAD's (the build date fixed), `help` answered |

`results/core.txt` moved in its cycle counts only: the new flip-flop draws other random states at `+rand+reset+2`.

**Next**: the author's Vivado run (`build3` reads the RTL from the repository, so nothing is regenerated), then the board: the stress test again, with `hang_dpc.tcl` watching for section 44's stuck load.

## 46. The Vivado run with section 45's fix: the CPU's clock missed by 0.553 ns (2026-11-30)

The author ran `build3` (Vivado 2025.1, Explore / AltSpreadLogic_high / AggressiveExplore as in section 32) with the RTL of section 45. It **routed, but the CPU's clock missed timing**. The bitstream was written anyway (md5 `fc3d9026...`). It has not been loaded on the board.

| | Section 32's run (gate S2's bitstream) | This run |
| --- | --- | --- |
| CPU clock (50 MHz) WNS / TNS | +0.218 ns / 0 | **−0.553 ns / −33.430 ns (175 endpoints)** |
| sys 100 MHz WNS | +0.394 ns | +0.022 ns |
| WHS (all) | +0.014 ns | +0.005 ns |
| After placement | +0.339 ns | **−1.377 ns** |
| Router | 1 h 18 min, congestion (Route 35-447) | 2 h 49 min, congestion (Route 35-447), then phys_opt −1.236 → −0.553 in 23 min |
| LUTs after placement / slices | 113,157 / 94.5 % | 114,188 / 94.6 % |

**The failing paths are not the fix's.**
- All ten reported paths start at the fetch decoder's `c_v` (`OOO_FDEC2`). They run through the I$'s answer, the predecode's first-taken search, and the micro-BTB's target to `pc_q` / `pi_q` (`OOO_UBTB2`) and `OOO_FBUF3`'s `hj` reset.
- They have 18–21 logic levels, and about 82 % of the delay is routing.
- This is the same family as section 32's worst path (fetch's `hge` → the micro-BTB's `pc_q`, +0.218 ns). It is the front end's next-PC loop.
- `uc_hold` adds two flip-flops and a few LUTs in `OOO_LSU4`, and its path into `OOO_TRAP` is not among the failing paths.

**Why it moved by 0.77 ns.**
- The netlist changed by a few gates, but synthesis moved logic across the pipeline's stage boundaries: some stages gained up to 1,100 LUTs, others lost up to 500, for +420 LUTs in the core.
- Then placement landed differently.
- At 94.5 % of the slices, both runs hit the router's congestion. Section 32's +0.218 ns was a good draw out of a spread of about ±0.8 ns.
- The 3 other critical warnings are synthesis's `create_clock` on nets that exist only after it, as before.

**What it means for the board.**
- The miss is at the slow corner: the commercial part's worst temperature and the lowest voltage. On a board at room temperature such a bitstream usually works.
- Still, it is not a bitstream for a gate, and a fault seen with it cannot be cleanly told apart from timing.

**Ways on** (the author's choice):
- Load it on the board for a diagnostic stress run, as a check of section 45's fix and to watch for section 44's stuck load. Not counted for gate S3.
- Run Vivado again with another placement directive for a clean bitstream, about 3.5 hours.
- In the long run, shorten the front end's next-PC loop, so that the margin does not depend on the draw. This is a change in the front end's timing; CoreMark must be checked again.

Reports kept outside the repository (the scratchpad's `gw4`), as section 32's are in `gw3`.

## 47. Synthesis for routability: `build3` prepared for the fifth run (2026-11-30)

Up to section 46, the measures against congestion were all in implementation (section 30's directives: opt `Explore`, place `AltSpreadLogic_high`, route and both phys_opt `AggressiveExplore`) and the RTL (`CPU_L2`'s R channel from registers). Synthesis ran with `-directive default`. Section 46's run hit the same congestion as section 32's (16x16 regions north and east, peaks of 90–93 %, Route 35-447 in both).

**The change**:
- `LitexSystem/scripts/build_soc.sh` passes LiteX's `--vivado-synth-directive`, set by `SYNTH_DIR`.
- For `CPU=mmrisc3` the default is `AlternateRoutability`: synthesis uses fewer MUXF7/F8 and CARRY4 cells to ease routing. Section 46's placed design has 3,547 MUXF7, 1,029 MUXF8 and 2,700 CARRY4.
- mmRISC-2's build stays `default`.

**`build3` regenerated**, with `SOURCE_DATE_EPOCH` set to the BIOS's previous build time:
- The tcl differs from section 46's in one line only: `synth_design -directive AlternateRoutability`.
- The SoC's Verilog is the same code. Only its header changed (the date and the order of the hierarchy comment).
- The `.xdc`, `build_nexys_video.bat`, the BIOS (`bios.bin`, the ROM's and SRAM's init) are byte-identical.
- The identifier string's time changed (`mem.init`).
- The RTL is section 45's (`uc_hold`), read from the repository.

**One change at a time**: `keep_hierarchy` on the front end is not added. Section 46's worst path runs through logic synthesis had moved into `u_icache`'s hierarchy, so keeping hierarchy could make that path longer. It stays for a later run, if this one does not close.

Section 46's bitstream (−0.553 ns) is kept outside the repository (the scratchpad's `gw4`), for a diagnostic board run if wanted. `build3/gateware`'s copy is overwritten by the next run.

**Next**: the author's run, `LitexSystem\build3\gateware\build_nexys_video.bat` as before.

## 48. The fifth run: synthesis for routability closed timing (2026-11-30)

The author ran section 47's `build3` (synthesis `AlternateRoutability`; everything else as section 46). It **routed with every timing constraint met**, in 1 h 30 min (section 46's run 4 h 00 min, section 32's 2 h 01 min). Bitstream md5 `6e9db79e...`.

| | Section 32 (third run) | Section 46 (fourth) | **This run (fifth)** |
| --- | --- | --- | --- |
| Synthesis directive | default | default | **AlternateRoutability** |
| CPU clock (50 MHz) WNS / TNS | +0.218 / 0 | −0.553 / −33.430 | **+0.193 / 0** |
| sys 100 MHz WNS | +0.394 | +0.022 | +0.147 |
| WHS (all) | +0.014 | +0.005 | +0.012 |
| After placement | +0.339 | −1.377 | −0.160 |
| Router | 1 h 18 min | 2 h 49 min | **48 min** |
| LUTs / slices | 113,157 / 94.5 % | 114,188 / 94.6 % | 114,777 / 94.7 % |
| MUXF7 / MUXF8 / CARRY4 | — | 3,547 / 1,029 / 2,700 | **96 / 24 / 2,382** |

**What changed.**
- Synthesis builds wide multiplexers from LUTs instead of the slices' MUXF7/F8, and uses fewer carry chains. It costs about 590 more LUTs, and the slices are still at 94.7 %.
- The congestion did not go away: 16x16 regions north, east and west after placement, and the router's Route 35-447 still came. But the placement's timing was 1.2 ns better than section 46's, and the router finished in under a third of the time.
- This is one run against a spread of about ±0.8 ns (section 46), so its margin is not guaranteed for later changes. Still, the front end's loop that failed in section 46 is now at +0.380 ns.

**The worst paths now** (CPU clock):
- +0.193 ns: ALU 3's write-back `out_valid` → the PRF's write port (`OOO_PRF`'s bank 0 LUTRAM), 29 levels, 75 % route.
- +0.361 ns: `CPU_L2`'s state `st` → its data RAM's address, 96 % route.
- +0.380 ns: section 46's failing family, fetch's `hge` → the micro-BTB's `pc_q`, now 30 levels with 11 CARRY4.
- sys clock +0.147 ns: the CPU's AXI-to-Wishbone bridge → the SRAM's write enable.

DRC warnings only. The 3 critical warnings are synthesis's `create_clock` on nets that exist only after it, as before. Reports kept outside the repository (the scratchpad's `gw5`).

**Next**: this bitstream on the board.
- First the checks of section 34 (BIOS, Linux).
- Then the stress test again, with `hang_dpc.tcl` watching for section 44's stuck load and with section 45's fix in.
- If it holds, gate S3's 120-minute run.

## 49. Section 48's bitstream on the board: the stress test froze 34 times, all at cacheable loads (2026-11-30)

**Linux from the card**: `scripts/linux_check.py ... sdcard`, LINUX CHECK RESULT PASS on all 14 lines, BusyBox's shell 6 s after `sdcardboot`.

**The 120-minute stress test** (`scripts/stress_board.py 120`, from 19:37; `hang_dpc.tcl` watching from 19:37:39):
- The workers' counts: memory 184/184, SD 314/314, network 38/40. The two TFTP timeouts fell in the two long freezes below.
- No data error, and no new kernel message.
- The script's result is FAIL (the NG lines, and a silent console of more than 15 minutes).
- **The board froze 34 times from 19:42 to 21:42**, the first 5 minutes into the stress. Each time the watch's halt request ended it and the kernel caught up on its ticks, so this run does not count for gate S3.

Every freeze was section 44's:
- The hart was running, in S mode with interrupts masked (in an interrupt's handler, or the scheduler).
- A **cacheable** load stood at the ROB's head and never completed until the halt.
- The bitstream meets timing (section 48), so timing is not the cause.
- Section 45's `uc_hold` fix is a separate matter: no device load was involved.

| Place (dpc) | Count | The load | How its address came |
| --- | --- | --- | --- |
| `add_interrupt_randomness` (timer interrupt) | 11 | `ld ra,0(a4)`: `pt_regs.epc` on the interrupted task's kernel stack (vmalloc, 4 KB pages; 9 different stacks) | `ld a4,0(a5)` (`__irq_regs`) two instructions before, then `beqz a4` |
| `__fstate_restore` (`__schedule`) | 11 | `lw t0,256(a0)`: the next task's `fcsr` in its `task_struct` (4 addresses, one 6 times; the 11-29 freeze's address once) | `a0` the argument plus 0xaa8; right after the previous task's 32 `fsd` and `sw t0,256` |
| `update_se` (interrupts) | 5 | `lw a5,368(a3)` (one address 4 times) | `ld a3,1824(s4)` three instructions before, two stores between |
| `__schedule` | 3 | `ld a5,-32(s2)`: the next task's `pt_regs->status` at the top of its kernel stack | `ld s2,80(s1)` (`task->stack`) then `+ 0x4000` |
| `kick_pool` | 1 | `ld s1,88(a4)` | after `ld a0,744(a5)`, `lbu a3,72(a0)` and three stack stores |
| `kthread_is_per_cpu` (timer interrupt) | 1 | `ld a0,0(a5)` (the same page as `kick_pool`'s) | `ld a5,1480(a0)` then `beqz a5` |
| `crng_fast_key_erasure` | 1 | `ld a5,1272(tp)`: the stack canary | `tp`, not loaded; right after seven stack stores |

What the places share:
- In 5 of the 7 places, the load's address register was loaded a few instructions before.
- In most of them, stores come just before the load.
- The core wakes a load's dependents at its issue + 2 whether it hits or not, and replays them at its commit (`OOO_LSU4`'s header). So the stuck load has usually run once before with a wrong address, and older stores are often still in the SQ.

These are clues, not the cause.

**The watch, improved** (`scripts/hang_dpc.tcl`):
- The snapshot now reads every integer register and `satp`.
- `REARM=1` goes on watching after a snapshot.
- `ARMED=1` is armed from the start, so a freeze already on is caught.

**Two long freezes were missed on the way**:
- 19:45:50–20:12:35: the restarted watch armed only after seeing `jiffies` move, and the freeze had begun seconds before it started. A snapshot taken by hand at 20:12 found `__fstate_restore`.
- 20:14:20–20:21:48: a freeze that began within the 20 s after a snapshot was not counted. Re-arming now resets the count.

**The simulation** (`SIM/STRESS`, `SIM/STRESS/README.md`) was made more like these loads, one change at a time:
- A pointer chase over 1 MB (`ld; beqz; ld`, D$ and DTLB misses, wrong addresses of every kind in the same D$ sets).
- The timer's handler entering as Linux's: `pt_regs` frames a page apart, `irq_regs`, `epc` loaded through it, checked; `TICKS=40`, an interrupt every 4,000 cycles.
- About 280 KB of code, so the I$ misses.

Result: 640M cycles, about 134,000 interrupts, all PASS, no stall. The board freezes once in a few minutes, billions of cycles; the simulation runs about 100M cycles a minute on 8 cores, so it covers a small part of one interval.

**Next (proposed)**: catch the stuck load's state on the board itself.
- A debug halt flushes that state, but the system bus reads a device without halting, as the watch reads `mtime` every second.
- So: a small recorder in the core, which keeps the last events of `OOO_LSU4` (its W results, retries, the events, fills, walks, the SQ's drain) in a ring and freezes it when the ROB's head has not moved for a long time (for example 2^16 cycles).
- It is read through an MMIO window, without a halt.
- That needs RTL, the regression and a Vivado run. The slices are at 94.7 %, so it should be small and removable by a parameter.

## 50. The stall recorder, for the sixth Vivado run (2026-11-30)

**On the board first** (the author, with the fifth run's bitstream): `stress.sh` reproduced the freeze, and the debugger's halt and resume restarted it, as in section 49.

**Why a recorder.** The halt that ends a freeze also flushes the stuck load and its state, and the simulation does not reach the board's rate (section 49). So the core now keeps on the chip what its memory side did before the ROB's head stopped, and the debugger reads it with the hart running.

**Read through the Debug Module, not an MMIO window** (section 49 proposed one):
- The DM is in the core's clock domain, next to the core.
- OpenOCD already talks to it raw, without examining the target (`hang_dpc.tcl`).
- It needs no change on LiteX's side, and it works even if the core's buses or the miss handler are the ones stuck.
- The custom registers 0x70 to 0x7f (Debug Spec 1.0's custom0 .. custom15) go out of `DBG_TOP` to `OOO_CPU` (`rec_*`). They are active and authenticated as the DM's; `DBG_DM` itself is unchanged and answers them with 0, and `DBG_TOP` puts the recorder's word in its place.

**`OOO_REC`** (`RTL/CPU/OOO/OOO_REC`, in `OOO_CPU`; parameters `REC` = 1 and `REC_TH` = 16 through `CPU_TOP`, `REC = 0` leaves it out):
- **The ring**: 512 entries in block RAM, each `{the cycle's low 16 bits, a 56-bit event word}`. An entry is written in a cycle with an event on the memory side, and at most 256 of them after the ROB's head last moved, so a stall's own events (a load tried again and again) do not push its start out of the ring.
- **The event word**:
  - `OOO_LSU4`: port 0's W (live, load, try, ok, exception, miss, walk, device, waited for a store's data, its LQ / SQ entry) and port 1's (its LQ entry); a try launched and whose; the miss handler's or the walk's answer and to whom; `fill_done`, `tlb_done`; a store's miss, a store leaving the SQ, the drain sent back; a device's ask and answer; `restore`, `flush_all`, `tlb_flush`; a store's data, a store's address in M.
  - `OOO_CORE`: a commit, a trap or interrupt taken, a replay, a restore, the head a load or store, the head done, an interrupt pending, `uc_hold`.
- **The freeze**: the ROB's head still for 2^16 cycles (1.3 ms at 50 MHz) with a load or a store there and the hart not in debug mode, or the debugger's request. The ring stops, and 512 bits of state are latched with the cycle:
  - the LQ's flags (valid, wait, retry, device, device answered, waited for data, port 1's copy) and the SQ's (valid, translated, wait, retry, data, done, atomic, CBO.ZERO);
  - each load's history from its allocation (W on port 0, on port 1, a miss, a walk, another wait, an answer to it, the tries launched up to 3), a new 8 bits an LQ entry in `OOO_LSU4`;
  - the pointers, the tries' choice (`r_busy`, `r_q`, `p_v` ...), the atomic's phase, the device's state, the drain;
  - the ROB's head (its index, load / store, done, exception, replay), the interrupt pending, debug mode, `uc_hold`, `ns_busy`, the privilege, `tr_on`;
  - `OOO_PTW`'s state, asker and level; `OOO_DMISS2`'s state, the lines asked for, its pending accesses, the fill's beat and asker;
  - the D$'s, the I$'s, the L2's and the peripheral bus's valid / ready.
- **Its inputs go through flip-flops first** (the event word comes from W's and the recoveries' late signals, and the ring's block RAM wants its data early): an entry and its cycle are a cycle later, all alike.
- **The registers**:

| DMI | Name | |
| --- | --- | --- |
| 0x70 | STATUS | r: {0x5c, frozen, wrapped, TH, the write pointer}; w: bit 0 re-arm, bit 1 freeze now |
| 0x71 | INDEX | the word DATA reads: 4 a ring entry (bits 31:0, 63:32, the rest, 0), then the state's 16 words from 2,048 |
| 0x72 | DATA | the word at INDEX; INDEX goes on by one |
| 0x73 / 0x74 / 0x75 | CYCLE / FCYC / MCYC | the cycle counter; the freeze's cycle; the cycle the head last moved |
| 0x76 | CONF | 0x09381010: 2^9 entries, 56 event bits, 16 state words, 16 time bits |

- **Its size** (Yosys, `FPGA/OOO_OOC/yosys_size.sh OOO_REC`): 570 LUTs, 719 flip-flops, 27 CARRY4, the ring in one RAMB36; `OOO_LSU4`'s histories 128 flip-flops more. Against 114,777 LUTs and 94.7 % of the slices in the fifth run, about +0.5 %.

**Reading it**:
- `scripts/hang_dpc.tcl` reads STATUS every second as it watches. When the recorder has frozen, it dumps everything at once ("REC ..." lines: STATUS, the cycles, CONF, then 2,064 words through INDEX / DATA), the hart running. If `jiffies` then goes on for 10 seconds, the stall ended by itself and it re-arms the recorder; if `jiffies` stops, the snapshot (halt, registers, resume) follows as before. A snapshot without a freeze first freezes the recorder by request and dumps it, so even a freeze of another kind leaves the memory side's last events. The recorder is re-armed after each resume. A bitstream without it answers 0, and the dump says so.
- `scripts/rec_decode.py <log> [-n N]` decodes the last dump in a log: the stall's length, the LQ entry by entry with its history (the oldest load marked), the SQ's live entries, the tries, the ROB's head, the walker, `OOO_DMISS2`, the buses, and the ring oldest first with each entry's cycle relative to the freeze and to the head's last move.

**Checked in simulation**:
- `SIM/OCD/run_ocd.sh` and `run_ocd.sh top`: 14 recorder checks in `test_ocd.tcl` (read, frozen and re-armed by the debugger with the hart running, the last entry, the latched LQ state), **64 of 64 with and without authentication** on both tops.
- `SIM/STRESS` with `REC_TH=8` (256 cycles): the M-mode program's seed 1 froze it once in 3M cycles, naturally: a load missing at the head for 257 cycles. Dumped by the bench in hang_dpc.tcl's format and decoded:

```
LQ head 15 tail 3 (4);  SQ head 11 committed 11 tail 13;  drain dp 11 dk 0
  L15 1 1 0 0 0 0 1 | 1 1 1 0 1 0 3 <- the oldest load
DMISS2 AR, lines asked 3, write out 1, device 0 entry 0 debugger 1/0, beat 0, fill for L15
 164      -14      243 M   fill_done
 165      -11      246 M   try L15
 168       -8      249 M   W0[L15 ld try miss]
 169       -5      252 M   try L15
 170       -2      255 M   W0[L15 ld try miss]
```

- The regression, all PASS:
  - `verilator -Wall` of the whole design: the same 35 lines as HEAD (with `REC = 0` only the expected unused signals);
  - `run_core` 14 sets, 3,277 runs; every state at zero, **all 7 sets identical** to HEAD's (the debugger's set too);
  - `run_coremark`: the windows unchanged (1,212,298 / 1,275,571 cycles);
  - Linux's boot to `poweroff`: 138,267,117 cycles (section 45: 138,342,268; the instructions differ too, 135,232,524 against 135,201,998, the random reset's seed);
  - `SIM/STRESS` 8 + 8 seeds (S mode with Sv39, M mode; 20M cycles each), no freeze at `REC_TH` 16; `REC_TH=8` as above, PASS;
  - `SIM/TOP`, OpenOCD on both tops (64 + 64), `SIM/L2` 6 of 6, the BIOS at cycle 3,391,542 as HEAD's.

**`build3` regenerated** for the sixth run (`SOURCE_DATE_EPOCH` at the BIOS's build, as section 47): the Vivado script differs in `OOO_REC.sv`'s two lines only; the BIOS, the `.xdc` and the `.bat` are byte-identical; the SoC's Verilog differs in its header's dates and its hierarchy comment only.

**The procedure on the board** (after the author's Vivado run):
1. Program, boot Linux from the card, start the stress as before (`stress.sh`).
2. Watch from `LitexSystem/`: `ARMED=1 REARM=1 WATCH_S=7200 openocd -f openocd/nexys_jtag_raw.cfg -f scripts/hang_dpc.tcl 2>&1 | tee hang_rec.log`.
3. Decode: `python3 scripts/rec_decode.py hang_rec.log`.

## 51. The sixth run, with the stall recorder: timing met (2026-12-01)

The author ran section 50's `build3` (the recorder in; Vivado 2025.1, everything else as section 48). It **routed with every timing constraint met**, in 2 h 59 min (section 48's 1 h 30 min). Bitstream md5 `6b596648...`. Not on the board yet.

| | Section 48 (fifth run) | **This run (sixth)** |
| --- | --- | --- |
| CPU clock (50 MHz) WNS / TNS | +0.193 / 0 | **+0.314 / 0** |
| sys 100 MHz WNS | +0.147 | +0.492 |
| WHS (all) | +0.012 | +0.006 |
| After placement / after its `phys_opt_design` | −0.160 / — | −0.467 / +0.075 |
| Router | 48 min | **2 h 16 min** |
| LUTs / slices | 114,777 / 94.7 % | 115,666 / 95.5 % |
| MUXF7 / MUXF8 / CARRY4 | 96 / 24 / 2,382 | 96 / 24 / 2,391 |

**The recorder in the placed design**: `g_rec.u_rec` 289 LUTs, 711 flip-flops, one RAMB36 (Yosys's estimate 570 LUTs: Vivado packs the read multiplexer tighter). With `OOO_LSU4`'s histories and the wiring the whole design is 889 LUTs above the fifth run, and the slices went from 94.7 % to 95.5 %. None of the recorder's paths is among the worst setup paths; its input registers to the ring's data inputs are a hold path only (met).

**How it routed.** The router's first pass ended at −0.016 ns after 2 h 07 min with the congestion of the earlier runs (level 4 south, east and west, Route 35-447). `route_design -directive AggressiveExplore` then re-placed the critical cells by itself (an incremental placement, +0.453 ns) and routed again in 9 min to +0.314 ns. So it met timing, but by the router's second try; with the slices at 95.5 %, the next additions should stay small.

**The worst paths now** (CPU clock):
- +0.314 ns: section 46's family again, `OOO_FDEC2`'s `c_v` → `OOO_FBUF3`'s `hj` reset, 23 levels, 83 % route.
- +0.484 ns: an issue queue entry's valid → `OOO_CTRL`'s `ns_busy` (the non-speculative µop in flight), 14 levels, 88 % route.
- +0.497 ns: `c_v` → `OOO_UBTB2`'s `pc_q`, 21 levels.
- +0.504 ns: the debugger's state → the CSRs' PMP masks, 28 levels with 15 CARRY4.
- sys clock +0.492 ns: the CPU's AXI decoder → a LiteX FIFO's LUTRAM.

DRC warnings only. The 3 critical warnings are synthesis's `create_clock` on nets that exist only after it, as before. Reports in `LitexSystem/build3/gateware` (outside the repository).

**Next**: the board (section 50's procedure):
1. Program, check the BIOS and Linux from the card as section 34.
2. Start `stress.sh`, then from `LitexSystem/`: `ARMED=1 REARM=1 WATCH_S=7200 openocd -f openocd/nexys_jtag_raw.cfg -f scripts/hang_dpc.tcl 2>&1 | tee hang_rec.log`.
3. At the first freeze, `python3 scripts/rec_decode.py hang_rec.log`.

## 52. The recorder on the board: a walk's ask lost after a flush; the fix (2026-12-01)

**The run** (the author, section 51's bitstream): Linux from the card, `stress.sh` for 120 minutes, `hang_dpc.tcl` watching with `ARMED=1 REARM=1 WATCH_S=7200` from 20:45 to 22:45 (`hang_rec.log`, 8 MB).
- The recorder froze 87 times with fresh content, the first at 20:46:57, about one a minute, as in section 49. 38 of them ended by themselves (`jiffies` went on), 48 were ended by the snapshot's halt.
- **At 22:07:54 the 87th never ended.** From 22:08:01 every halt request failed (`dmstatus` never `allhalted`, the abstract commands `cmderr4`), every 26 s until the watch ended at 22:45. The kernel's `jiffies` stood still, so `stress.sh` was not running any more, whatever the console showed last.
- The snapshots' `dpc` (where the halts stopped the hart): `update_se` 20, `__fstate_restore` 14, `liteuart_interrupt` 7, four other places 1 to 3 each.

**What the recorder showed** (`rec_decode.py`, new `-s`: a line a dump; `-d K`: dump K):
- In every one of the 87, the oldest load at the ROB's head waits, its history says it asked for a walk (`walk` 1, `answered` 0), and both `OOO_PTW` and `OOO_DMISS2` are idle. Nothing is in flight that could wake it.
- In the 86 with a fresh ring (dump 45 froze at once after a re-arm, the stall going on, with nothing in its ring), the ring holds the same sequence each time:
  1. a `flush_all`, 3 cycles after a load that missed has completed (`answer Ln fill_done`, `W0[Ln ld try ok]`): that load's replay at its commit (the ring writes an entry for the memory side's events, so the commit itself is seldom in it);
  2. 18 cycles later on average, at most 46, the stuck load (fetched again) asks for a walk (`W0[Ln ld try walk]`), once or a few times;
  3. no walk's end (`tlb_done`) after that, ever, and the memory side goes quiet.
- Dump 87 (22:07:54) is the same, but the stuck load is non-speculative (`ns 1`, `ns_busy 1`). `OOO_TRAP` takes an interrupt or a halt only when no non-speculative µop is out, so the halt waited for the load and the load for an event: a deadlock that only a reset ends.

**The cause** (`OOO_PTW`, `OOO_LSU4`):
- One walk at a time: an ask while the walker is busy is dropped, and the asker waits for an event (the comment: "the walk's end is an event"). But only an answer, `tlb_done`, was one.
- A flush cancels a walk (`cancel`). If its entry's read is out, the walker waits in `S_DROP` for it and then goes back to idle **with no answer**, so with no event. On the board the read is a D$ miss to DDR3 behind the miss handler's other work, so `S_DROP` lasts tens of cycles.
- The flush has also sent the load back to be fetched again; it asks for the same walk within those cycles, is dropped, and waits. If nothing else happens on the memory side (S mode, interrupts masked, the head waiting for this very load), it waits until an interrupt or a halt flushes it. That is every freeze since section 43: an interrupt ended the short ones (`jiffies` went on), a halt the others, and when the load was non-speculative nothing could.

**The fix** (2 RTL lines of logic):
- `OOO_PTW`: a new output `ended`, a flip-flop: the walker went back to idle with no answer (cancelled in `S_REQ`, `S_WAIT` with its read in, or `S_DONE`; `S_DROP`'s read in).
- `OOO_CORE`: `OOO_LSU4`'s `tlb_done` input is `w_done || w_ended`. In `OOO_LSU4` that input is only an event (the DTLBs are written by `tlb_we`, the asker named by `done_v`), so every waiting µop is tried again a cycle after the walker is free.

**The recorder and its tools**:
- `OOO_REC`: MCYC now follows the head's moves while frozen too (`mlive`), so a freeze right after a re-arm gives the stall's true start (dump 45 said 12 s).
- `hang_dpc.tcl`: a halt that fails says so (`NOT halted ...: the hart cannot be stopped (a reset is needed)`) and reads no register.
- `rec_decode.py`: `-s` and `-d K` (above).

**In simulation** (`SIM/STRESS` had run about 2.4 billion cycles without a stall):
- `tb_STRESS` now checks the property itself: after an ask dropped, the walker back to idle with no answer must be an event for the LSU in that cycle or the next. **HEAD's RTL fails it in every seed tried, within 830k cycles** (`PROG=vm` seeds 41, 42, 71: 1 lost event each; `PROG=walk` below: 6 and 3 in 280k cycles). In the bench something else (another load's fill, a store's data) always came soon after and saved the load, so it never stalled; on the board nothing came.
- `PROG=walk` (new, `walk.c`, `walk.S`): S mode, the walk's last-level entry taken out of the D$ and the L2, a flush timed by a chain of multiplies across the walk. With the fix: 4,568 and 4,571 walks ended with no answer after a drop in 2M cycles, none without an event.
- `tb_ptw`: `ended` checked against the walker's state each cycle (1,036 ends, as many as the cancels, no mismatch).
- The regression: all PASS:
  - `verilator -Wall` of the whole design: the same 36 lines as HEAD;
  - `run_core` 14 sets, 3,277 runs; every state at zero, **all 7 sets identical** to HEAD's; the CoreMark windows unchanged (1,212,298 / 1,275,571 cycles);
  - Linux's boot to `poweroff`: 138,226,045 cycles;
  - `SIM/STRESS`: `PROG=vm` 8 seeds (20M cycles each: 56,403 walk ends with no answer after a drop, every one an event), the M-mode program 8 seeds, `PROG=walk` 4 seeds with DMA (5M cycles: 55,171, every one an event), `REC_TH=8` as section 50;
  - `tb_ptw`, `SIM/TOP`, OpenOCD on both tops (64 + 64), `SIM/L2` 6 of 6, the BIOS at cycle 3,391,542 as HEAD's.

**Next**: a Vivado run (the seventh) with this fix, then the board's 120-minute stress test again, `hang_dpc.tcl` watching. If no freeze comes, it is gate S3's run.

## 53. The seventh run, with the fix: timing met at the last step (2026-12-02)

The author ran `build3` with section 52's fix (Vivado 2025.1, everything else as section 51). It **routed with every timing constraint met**, but only after the post-route `phys_opt_design`. Bitstream md5 `669a9246...`. Not on the board yet.

| | Section 51 (sixth run) | **This run (seventh)** |
| --- | --- | --- |
| CPU clock (50 MHz) WNS / TNS | +0.314 / 0 | **+0.016 / 0** |
| sys 100 MHz WNS | +0.492 | +0.048 |
| WHS (all) | +0.006 | +0.016 |
| After placement / after its `phys_opt_design` | −0.467 / +0.075 | −0.793 / +0.084 |
| Router (`route_design`) | 2 h 16 min | **8 h 00 min** |
| After the router / after the post-route `phys_opt_design` | +0.314 / +0.314 | **−0.398 / +0.016** |
| Start to bitstream | 2 h 59 min | 11 h 51 min (the commands' own times 8 h 41 min) |
| LUTs / slices | 115,666 / 95.5 % | 115,670 / 94.9 % |
| Flip-flops | 36,143 | 36,253 |
| MUXF7 / MUXF8 | 96 / 24 | 96 / 24 |

**The fix in the placed design**: 4 LUTs more than the sixth run. `OOO_PTW` 572 LUTs and 124 flip-flops; `OOO_REC` 332 LUTs and 743 flip-flops (`mlive` +32).

**How it routed.**
1. The router's first pass took 5 h 39 min with the congestion of the earlier runs (level 4, Route 35-447) and ended at −0.553 ns.
2. `AggressiveExplore`'s incremental placement and a second pass (2 h 19 min, the congestion again) ended at −0.398 ns. The router reported a critical warning (Route 35-39: timing not met).
3. The post-route `phys_opt_design -directive AggressiveExplore` then closed it in 3 min, with 4 changes: it re-placed `OOO_FBUF3`'s `hj` register and rewired `OOO_FBUF3`'s `sn` / `rem` / `n1` and `OOO_BUSY`'s `busy[21]`. The result was +0.016 ns.

The timing analysis says the bitstream meets every constraint, so it is fine for the board. But the margin is the thinnest so far, and the run took four times as long for a 4-LUT change. At 95 % of the slices, the router's result now varies from run to run more than the RTL changes do. Every further RTL addition risks a run of many hours or a failing one.

**The worst paths now** (CPU clock):
- +0.016 ns: the I$'s response data → `OOO_FBUF3`'s `hj` reset, 20 levels, 85 % route. This is section 46's family, as in section 51.
- +0.024 ns: an issue queue entry's `rq` → `OOO_BUSY`'s busy bits.
- +0.053 ns: `OOO_LSU4`'s port 1 destination → an `OOO_FPRF` bank's LUTRAM write address.
- +0.056 ns: LiteX's AXI clock crossing (write address) → its FIFO's LUTRAM.
- sys clock +0.048 ns: LiteX's bus handler counter → a FIFO's LUTRAM data.

Besides the router's critical warning, which phys_opt cleared, there are synthesis's 3 `create_clock` critical warnings, as before. Reports in `LitexSystem/build3/gateware`, outside the repository. This run's bitstream and reports are copied to `run7/`, the sixth run's to `run6/`.

**Next**: the board, as in section 50, with this bitstream:
1. Program it. Check the BIOS and Linux from the card, as in section 34.
2. Start `stress.sh`. Then, from `LitexSystem/`: `ARMED=1 REARM=1 WATCH_S=7200 openocd -f openocd/nexys_jtag_raw.cfg -f scripts/hang_dpc.tcl 2>&1 | tee hang_rec.log`.
3. The fix works if:
   - the recorder never freezes (no `REC FROZEN` line; a load or store at the ROB's head 2^16 cycles is not expected in normal running);
   - `jiffies` moves every second;
   - `stress.sh` ends with `=== PASS ===`.
   That is gate S3's stress test. If it freezes, run `python3 scripts/rec_decode.py -s hang_rec.log` for the list and `-d K` for dump K.

## 54. Gate S3 passed: the 120-minute stress test with no freeze, step 3.4 done (2026-12-02)

**The run** (the author, section 53's bitstream, md5 `669a9246...`):
- Linux from the card, as in section 41.
- `STRESS_SD=/mnt/sd/stress.d sh /root/stress.sh 192.168.0.42 120`.
- `hang_dpc.tcl` watching with `ARMED=1 REARM=1 WATCH_S=7200` from 15:36:07 to 17:36:06 (`hang_rec.log`).

**`stress.sh`: `=== PASS ===`**:

| Worker | Section 49 (fifth run, 34 freezes) | **This run** |
| --- | --- | --- |
| mem (64 MB in `/tmp`, written and checked) | 184 / 184 | **268 / 268** |
| sd (2 MB written to the card and read back) | 314 / 314 | **479 / 479** |
| net (`Image` by TFTP, md5 checked) | 38 / 40 | **56 / 56** |
| New kernel messages that look like trouble | none | **none** |

- The random generator was ready at 245 s (`crng init done`), as before.
- The run took 2 h 04 min of uptime, and the 10-minute lines ran 65 to 70 iterations each.
- The iterations are 46 % (mem), 53 % (sd) and 47 % (net) more than section 49's, which lost much of its time in the freezes.

**The watch** (checked over the whole log):
- 7,076 samples, one about every second (1.009 to 1.098 s apart by `mtime`, no gap).
- **`jiffies` moved at every sample**, 101 to 110 each time. That is 719,902 over 7,199.0 s of `mtime`: 100.0 Hz, `HZ` exactly.
- **The recorder never froze**: no `REC` line, no snapshot, no halt. So no load or store stood at the ROB's head for 2^16 cycles in two hours. Section 52's run had 87 such stalls in 81 minutes.
- Section 52's fix is confirmed on the board.

**Gate S3 passed** (STRATEGY 3.4: `-O2` ≥ 7.8, stress test PASS):
- **CoreMark**: 8.189 CoreMark/MHz under Linux on the board (section 42), measured with section 32's bitstream. Since then the fixes of sections 45 and 52 have not changed the simulation's CoreMark windows (1,212,298 / 1,275,571 cycles), so the core runs CoreMark in the same cycles. It has not been measured again on this bitstream.
- **The stress test**: PASS above.
- With this, step 3.4 is done.
- Step 3.3 (Debian 13 on the second partition, gcc on the board) stays open: CoreMark was built under qemu-user with Debian's gcc instead (section 42).

**The bitstream that passed**: `669a9246...`, kept in `LitexSystem/build3/gateware/run7/` (outside the repository) with its reports.

## 55. CoreMark again on gate S3's bitstream: 8.187 CoreMark/MHz (2026-12-02)

Section 54 took gate S3's CoreMark from section 42, which was measured on section 32's bitstream. To have both of the gate's conditions on one bitstream, CoreMark was measured again on section 53's (`669a9246...`), right after section 54's stress test.

**The run**: section 42's `scripts/coremark_board.py`, unchanged, from this VM over J13 (`coremark_board_run7.log`):
- the board rebooted to `litex>`, then `sdcardboot`, Linux from the card;
- each binary fetched by TFTP into `/tmp` and run on a quiet system;
- then `reboot` to the BIOS.
The binaries are section 42's: the TFTP server's copies were checked against `build3/bench` by md5.

| Build | Iterations/s | **CoreMark/MHz** (50 MHz) | Ticks (ms) | Section 42 (section 32's bitstream) |
| --- | --- | --- | --- | --- |
| `coremark_o2_zbsc` (gcc 14, `-O2`, Zba/Zbb/Zbs/Zicond) | 409.333 | **8.187** | 14,658 | 8.189 (14,654) |
| `coremark_sflto_zbsc` (gcc 14, `-O3 ... -flto`) | 440.885 | **8.818** | 13,609 | 8.824 (13,600) |
| `coremark_mm2_o2` (mmRISC-2's binary, gcc 13, rv64gc `-O2`) | 336.003 | **6.720** | 17,857 | 6.736 (17,816) |

All three print `Correct operation validated` (seedcrc 0xe9f5, crcfinal 0xa14c), 6,000 iterations each. `COREMARK BOARD RESULT : PASS`.

**What it says**:
- **Gate S3 on one bitstream**: on `669a9246...` CoreMark is 8.187 against 7.8, and the stress test passed (section 54). The gate is closed on this bitstream.
- The three are 0.02 %, 0.07 % and 0.23 % below section 42.
  - The simulation runs CoreMark in the same cycles before and after sections 45 and 52's fixes, so the core is not slower.
  - The difference is the run itself: the kernel's timer ticks over the run, where its pages land in the caches, and the POSIX port's millisecond clock (4 to 41 ms in 13.6 to 17.9 s).
  - The spread between runs on one bitstream has not been measured.
- Against the simulation's 8.249: −0.75 %.

## 56. CoreMark and Dhrystone at -O2 and -O3, to be run by hand on the board: prepared (2026-12-02)

The author wants to run CoreMark and Dhrystone on the board and watch their output, at `-O2` and at `-O3`.

**The builds**: **`software/bench/build_bench.sh`** (new) makes four binaries into `build3/bench/`:
- `coremark_o2` and `coremark_o3`: EEMBC's CoreMark, the POSIX port as it is (`ITERATIONS=0`).
- `dhrystone_o2` and `dhrystone_o3`: Dhrystone 2.2 of riscv-tests, made as mmRISC-2's `software/bench/Makefile` makes it:
  - the timer is `CLOCK_MONOTONIC` in microseconds, with the printing from Linux (**`software/bench/dhry_shim.c`**, mmRISC-2's as it is). The banner's "Using rdcycle()" is the source's own text.
  - a run under 2 s is repeated with ten times the count;
  - the two files are compiled apart, with no `-flto`, as its rules ask.
- All four use the same compiler and march as section 42: gcc 14.2 of Debian 13 under qemu-user, static, `-march=rv64imafdc_zicsr_zifencei_zba_zbb_zbs_zicond`. `-O2` and `-O3` are plain, with no other optimization flags.
- `coremark_o2` comes out byte for byte the same as section 42's `coremark_o2_zbsc` (md5 `46b62c2f...`).
- The script runs each binary once under qemu-user: CoreMark must validate, and Dhrystone must print its result and its checked values. All four do.

**On the board**: **`software/bench/bench3.sh`** (new, BusyBox `ash`):
- It fetches the four from the TFTP server's `mm3/` into `/tmp/bench3`, in RAM.
- It runs them in turn with their whole output on the console, also kept in `/tmp/bench3.log`.
- At the end it prints CoreMark/MHz and DMIPS/MHz (1 DMIPS = 1,757 Dhrystones per second) at 50 MHz.
- About 2 minutes in all.

It has not run on the board yet. The files go to the TFTP server with sudo (the author):
```bash
sudo cp LitexSystem/build3/bench/{coremark_o2,coremark_o3,dhrystone_o2,dhrystone_o3} LitexSystem/software/bench/bench3.sh /srv/tftp/mm3/
sudo chmod 644 /srv/tftp/mm3/{coremark_o2,coremark_o3,dhrystone_o2,dhrystone_o3,bench3.sh}
```
Then, on the board, from Linux's shell:
```
cd /tmp && tftp -g -r mm3/bench3.sh 192.168.0.42 && sh bench3.sh 192.168.0.42
```
Or each by hand, for example `tftp -g -r mm3/dhrystone_o3 192.168.0.42 && chmod 755 dhrystone_o3 && ./dhrystone_o3`.

## 57. CoreMark and Dhrystone at -O2 / -O3 on the board; why -O3's CoreMark is lower: code placement (2026-12-02)

**The run** (the author, section 56's `bench3.sh`, gate S3's bitstream `669a9246...`):

| Build | CoreMark/MHz | Dhrystone (per second) | DMIPS/MHz |
| --- | --- | --- | --- |
| `-O2` | **8.188** (409.389 iterations/s, validated) | 328,934 | **3.744** |
| `-O3` | **7.781** (389.055 iterations/s, validated) | 413,333 | **4.705** |

- `-O2`'s CoreMark is the same on three runs: 8.189 (section 42), 8.187 (section 55), 8.188. So the board's run-to-run spread is about 0.02 %, and `-O3` being 5.0 % lower is real, not noise.
- Dhrystone gains 26 % at `-O3`, mostly from inlining its procedures within each file, which its rules allow.

**Why `-O3`'s CoreMark is lower.**

1. **`-O3` does not execute more instructions.**
   - On Spike (`Plan/icount`, the bare-metal port, the same compiler and march), `-O3` runs 296,881 instructions an iteration against `-O2`'s 311,890: 4.8 % fewer.
   - CoreMark's timed functions in the board's `-O3` binary have exactly the sizes of the bare-metal `-O3` build. Only their addresses differ.
   - So the loss is in instructions per cycle, not in the instruction count.
2. **The simulation shows the same direction, smaller.** `OOO_CPU` with the board's memory latency, at the bare-metal layout:
   - `-O2`: 1,212,298 cycles (8.249), 4,961 mispredictions in 10 iterations.
   - `-O3`: 1,233,101 cycles (8.110, 1.7 % slower), 6,007 mispredictions.
3. **Code placement moves CoreMark by 3.4 %** (**`Plan/icount/pad.sh`**, new): the same objects linked with all the code shifted by 0 to 30 bytes, plus 1,980 and 3,000 bytes; 18 placements of each build.

   | Build | Timed window (cycles) | CoreMark/MHz | Mispredictions (10 iterations) |
   | --- | --- | --- | --- |
   | `-O2` | 1,205,525 to 1,246,832 (mean 1,224,041) | 8.020 to 8.295 | 4,810 to 7,421 (mean 5,904) |
   | `-O3` | 1,212,768 to 1,254,583 (mean 1,234,520) | 7.971 to 8.246 | 4,933 to 7,659 (mean 6,321) |

   - The cycles follow the mispredictions.
   - The front end predicts per 32-byte block (`Doc/UARCH.md`): the uBTB gives a block's next block, and TAGE keeps counters for the 1st, 2nd and 3rd conditional branch of a block. Which branches share a block, and in which slot, depends on where the code lands.
   - Averaged over the placements, `-O3` is only 0.9 % slower than `-O2`. Its 4.8 % fewer instructions are lost to 7 % more mispredictions.
4. **The board's layout** (**`Plan/icount/place.sh`**, new): every function of CoreMark's files placed at its address in the board's binary, plus 0x8000_0000.
   - `-O3`, every function at its exact address: 1,261,753 cycles, **7.925** (the board 7.781), 7,277 mispredictions. That is below the whole range of the shifts: the board's `-O3` is placed badly.
   - `-O2` cannot be copied exactly: `core_bench_list` comes out 6 bytes longer here, so the functions after it sit 6 to 8 bytes later. That gave 8.003 (the board 8.188), so the copy is not close enough to say more.
   - The remaining 1.8 % at `-O3` is not reproduced. Candidates are the address bits above 0x8000_0000 (the Linux binary sits at 0x1_0000, the simulation at 0x8001_0000) and Linux's own activity. This is not checked.

**What it means**:
- On this core, CoreMark/MHz depends on where the code lands by about ±1.7 % for one build. The board's `-O2` build sits at a good place, and its `-O3` build at a bad one, which makes the gap 5 % instead of the average 0.9 %.
- The gate's figure (8.188) sits at a good place, but every placement measured stays above 7.8 (the lowest 7.971).
- To compare builds, for example compiler options, compare them over several placements, not one binary each.

## 58. The official CoreMark of this core: 8.188 (-O2) and 8.815 (-O3 + optimization) (2026-12-02)

The author ran section 42's `coremark_sflto_zbsc` by hand on gate S3's bitstream (`669a9246...`), under Linux from the card, and **set its result as this core's official `-O3` (+ optimization) CoreMark**:

```
CoreMark Size    : 666
Total ticks      : 13613
Total time (secs): 13.613000
Iterations/Sec   : 440.755161
Iterations       : 6000
Compiler version : GCC14.2.0
seedcrc          : 0xe9f5
[0]crclist       : 0xe714
[0]crcmatrix     : 0x1fd7
[0]crcstate      : 0x8e3a
[0]crcfinal      : 0xa14c
Correct operation validated. See README.md for run and reporting rules.
```

| Build (gcc 14.2, `-march=rv64imafdc_zicsr_zifencei_zba_zbb_zbs_zicond`, static) | **CoreMark/MHz** (50 MHz) | Runs on the board |
| --- | --- | --- |
| `-O2` | **8.188** | 8.189 (section 42), 8.187 (55), 8.188 (57) |
| **`-O3 -funroll-all-loops -finline-functions --param max-inline-insns-auto=20 -falign-functions=4 -falign-jumps=4 -falign-loops=4 -flto`** | **8.815** (440.755 iterations/s) | 8.824 (section 42), 8.818 (55), 8.815 (this run) |

- The `-O2` figure is section 57's run, the official `-O2` value on the same bitstream. The three `-O2` runs agree within 0.02 %, the three of this build within 0.10 %.
- This build runs 280,958 instructions per iteration on Spike, 9.9 % fewer than `-O2`'s 311,890 (`Plan/icount`), mostly from unrolling and inlining across files (`-flto`).
- CoreMark's rules ask for the flags to be reported with the result. The binary prints them itself, in the `CoreMark 1.0 : ...` line.
- As section 57 found, one build moves by about ±1.7 % with where its code lands, and this figure is one placement, the board binary's.

`README.md` now gives both figures (board, 2026-12-02).

## 59. Step 3.3: Debian 13 on the card's second partition, prepared (2026-12-02)

mmRISC-2 ran Debian 13 from its card's second partition with this same kernel (`Image`, 7.2.0-rc2) and OpenSBI (mmRISC-2's `LitexSystem/docs/DEBIAN.md`). mmRISC-3 takes that arrangement as it is.

**The tree**: **`scripts/build_debian.sh`** (new) is mmRISC-2's script with the host name `mmrisc3` and its own tarball.
- Debian 13 (trixie) riscv64 by `mmdebstrap`, without root, the packages' scripts run under qemu-user.
- sysvinit, `getty` on `ttyLXU0` (root with no password on the serial console), `eth0` by DHCP, chrony for the clock, a 512 MB swap file made at the first boot.
- gcc 14.2, make, gdb, git, strace, OpenSSH, busybox.
- Built here in 6 min: `~/mmlitex_build/debian-riscv64-mm3.tar`, 1,029,926,400 bytes, Debian 13.8. The tree compiles and runs a C program under qemu.
- Its gcc is the one this project's CoreMark numbers were built with: Debian's gcc-14 14.2.0-19.

**Writing it**: **`scripts/sd_debian.sh`** (new, mmRISC-2's with this tarball) erases partition 2 and unpacks the tree there with its owners. It needs sudo, with the card in a reader on this VM.
- Partition 2 now holds what is left of another distribution (`usr`, `var`: 3.7 GB of 4.7 GB, section 41). The author chose to overwrite it in section 39. It goes.
- Partition 1 keeps its BusyBox files (`Image`, `fw_jump_initrd.bin`, `initrd.cpio.gz`). Only `boot.json` changes, from **`build3/linux/sdcard_debian/`** (new in `build_linux.sh`), which holds three files:
  - `fw_jump.bin`: OpenSBI, with `root=/dev/mmcblk0p2` in its device tree;
  - `boot.json`: `Image` and `fw_jump.bin`;
  - `boot_initrd.json`: the BusyBox card's `boot.json`. Copying it over `boot.json` goes back.
- Partition 1 is written from the Mac (FAT written from this VM can be undone by macOS: mmRISC-2's `software/boot/README.md`). Partition 2 (ext4) is written from this VM.

**CoreMark built on the board** (the step's "done when"): **`software/bench/coremark_onboard.sh`** (new).
- It clones EEMBC's CoreMark and checks out `d5fad6b`, the commit the host builds.
- It builds the two official builds of section 58 with the host's exact flags, prints their md5, and runs each.
- Same compiler, source and flags give the same bytes. Run in the Debian root fs here, the script's build gives `46b62c2f...` (`-O2`) and `2e69b5cc...` (`-O3 ... -flto`), the binaries measured in sections 55 to 58. So an equal md5 on the board says the board's gcc built exactly the measured CoreMark.

**Steps** (the author):
1. Power the board off and take the card out.
2. On this VM: the card in a USB reader, connected to the VM.
   - Find partition 2's mount point: `lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT` (ext4, about 4.7 GB).
   - Write it: `sudo ./LitexSystem/scripts/sd_debian.sh <mount point>` and answer `y`. It takes several minutes.
   - Check: `ls -l <mount point>/sbin/init <mount point>/usr/bin/gcc`.
   - Then `sync`, `sudo umount` both partitions, and disconnect the reader from the VM.
3. On the Mac: the card's first partition, mounted as `/Volumes/<name>` (as in section 39):
   ```
   cp ~/Documents/CQ/RISCV/mmRISC/mmRISC-3/LitexSystem/build3/linux/sdcard_debian/* /Volumes/<name>/ && sync
   ```
   Then eject the card.
4. On this VM, for step 6: `sudo cp LitexSystem/software/bench/coremark_onboard.sh /srv/tftp/mm3/ && sudo chmod 644 /srv/tftp/mm3/coremark_onboard.sh`.
5. The card in the board, Ethernet connected, power on, `sdcardboot` at `litex>`.
   - The login comes about 3 minutes later (DHCP waits for `crng init done`).
   - Log in as `root`. Check with `cat /etc/debian_version`, `free -m`, `gcc --version` and `date` (chrony sets the clock).
6. CoreMark on the board:
   ```
   busybox tftp -g -r mm3/coremark_onboard.sh 192.168.0.42 && sh coremark_onboard.sh
   ```
   It needs the Internet for `git clone`.

Not done yet: nothing is written to the card.

## 60. Step 3.3 done: Debian 13 on the board, CoreMark built there; its lower scores (2026-12-02)

**Debian 13 runs on mmRISC-3** (the author, section 59's steps, gate S3's bitstream):
- `Debian GNU/Linux 13 mmrisc3 ttyLXU0`, login as `root`. `DEBIAN_VERSION_FULL=13.8`.
- `/proc/cpuinfo`: `uarch mmrisc,mmrisc-3`, `mmu sv39`.
- `free -m`: 488 MB of memory, 511 MB of swap. `gcc version 14.2.0 (Debian 14.2.0-19)`.
- chrony set the clock (`Wed Dec 2 11:32:16 UTC 2026`).

**CoreMark built on the board** (`coremark_onboard.sh`):
- `git clone` from GitHub over the board's Ethernet.
- `-O2` built in 202 s and `-O3 ... -flto` in 283 s, with the board's gcc at 50 MHz.
- Both validate (crcfinal 0xa14c).
- **Step 3.3's "done when" is met: step 3.3 done.** With it, every step of `Doc/STRATEGY.md` section 5 is done.

| Build | md5 | Iterations/s | CoreMark/MHz | The measured build (BusyBox root, section 58) |
| --- | --- | --- | --- | --- |
| `-O2` | `b7365cd4...` | 404.476 | 8.090 | 8.188 (`46b62c2f...`) |
| `-O3 ... -flto` | `198a2cae...` | 424.929 | 8.499 | 8.815 (`2e69b5cc...`) |

**Why the md5s differ.**
- The binaries are static, so the C library goes in with them.
- The board's tree has glibc 2.41-12+deb13u5. The older Debian root fs on this VM, which built the measured binaries, has +deb13u4. gcc (14.2.0-19) and binutils (2.44-3) are the same in both.
- Built here inside the board's tree (`~/mmlitex_build/debian-mm3-root`, unpacked from the tarball), the script gives `b7365cd4...` and `198a2cae...`, the board's bytes exactly. So the board's gcc did what this VM's does.
- `coremark_onboard.sh` now names these md5s.

**Why the scores are lower: not the code.**
- In the board-built and the measured binaries, every function of CoreMark has the same address and size. `.data`, `.bss` and `_end` (where the heap starts) are the same too.
- Only glibc's own code moved: `memset`, `malloc` and `clock_gettime` by about 30 bytes at `-O2`, and nothing at `-O3 ... -flto`.
- So section 57's code placement does not explain it. Yet the `-O3 ... -flto` build is 3.6 % slower.

**What differs is the system.**
- CoreMark's POSIX port times itself with `clock_gettime(CLOCK_REALTIME)` (`posix/core_portme.c`).
- Under Debian, chrony keeps that clock on NTP. After its first step at boot it slews any remaining offset by changing the clock's rate, by up to 8.3 % in chrony's default.
- The BusyBox root runs no NTP client.
- A clock running fast while chrony catches it up makes CoreMark's 14 s look longer: the ticks are 14,834 against 14,654 (+1.2 %) and 14,120 against 13,609 (+3.8 %).
- **This is a hypothesis, not checked yet.** The check, on the board:
  ```
  chronyc tracking                       # how far off the clock is, and how fast it is being corrected
  /etc/init.d/chrony stop
  cd ~/coremark && ./coremark_o2 && ./coremark_sflto
  busybox tftp -g -r mm3/coremark_o2_zbsc 192.168.0.42 && chmod 755 coremark_o2_zbsc && ./coremark_o2_zbsc
  /etc/init.d/chrony start
  ```
  With chrony stopped, the board-built and the measured binaries should give 8.19 and 8.81 again. If they do not, the next suspects are Debian's own processes and where the pages land in memory.

## 61. CoreMark under Debian with chrony stopped: -O2 stays 1.2 % low, the binary is not the cause (2026-12-02)

The author ran section 60's check: chrony stopped, then the two board-built binaries and the measured `-O2` binary (`coremark_o2_zbsc`, `46b62c2f...`, fetched by TFTP). All three validate (crcfinal 0xa14c).

| Binary, under Debian | chrony running (section 60) | **chrony stopped** | BusyBox root (official, section 58) |
| --- | --- | --- | --- |
| board-built `-O2` (`b7365cd4...`) | 8.090 | **8.088** | |
| measured `-O2` (`46b62c2f...`) | | **8.093** | 8.188 |
| board-built `-O3 ... -flto` (`198a2cae...`) | 8.499 | **8.786** | 8.815 (measured `2e69b5cc...`) |

**What it says**:
1. **The glibc difference costs nothing.** Under Debian the board-built `-O2` and the measured `-O2` give the same (8.088 and 8.093; ticks 14,836 and 14,828). The board's gcc makes a CoreMark as fast as the measured one.
2. **chrony accounts for the `-O3 ... -flto` drop, not for `-O2`'s.**
   - With chrony stopped, `-O3 ... -flto` went from 8.499 to 8.786, 0.33 % below the official 8.815.
   - `-O2` did not move (8.090, then 8.088).
   - The first run, about 10 minutes after boot, was likely timed while chrony was slewing the clock. Section 60's hypothesis holds for that run. `chronyc tracking`'s numbers were not taken, so this is consistent with the data, not proven.
3. **Under Debian, `-O2` is 1.2 % slower than under the BusyBox root, with the very same binary**, chrony stopped, and on three runs (8.090, 8.088, 8.093).
   - It is not the code (the same bytes) and not chrony.
   - The loss is not uniform: 1.2 % for `-O2`, 0.33 % for `-O3 ... -flto`. CPU time taken by other processes would cost every build about the same, so this looks address-dependent instead.
   - Candidates: where the stack and the heap start, which depend on the environment variables and on how the program is started (a login shell with Debian's environment against BusyBox's `sh` from a script); and where the pages land in physical memory (the binary run from the SD card's ext4 here, from `/tmp` in RAM there).
   - Not checked. A quick test on the board: `env -i ./coremark_o2_zbsc`, and the same after `cp coremark_o2_zbsc /tmp && cd /tmp`.

**The official figures stay those of section 58** (BusyBox root, a quiet minimal system). Under Debian: 8.09 (`-O2`) and 8.79 (`-O3 ... -flto`) with chrony stopped. Benchmarks under Debian are best run with chrony stopped, or long after boot.

## 62. The -O2 gap under Debian: not the environment, not where the binary runs from (2026-12-02)

The author ran section 61's check under Debian with chrony stopped. The binary each time is the measured `coremark_o2_zbsc`.
- `randomize_va_space` is 1: the stack, `mmap` and the vDSO are randomized, the heap's start (`brk`) is not.
- The login shell's environment is 217 bytes.

| Run from | Environment | Iterations/s | CoreMark/MHz |
| --- | --- | --- | --- |
| `~/coremark` (the card's ext4) | the login shell's | 404.913 | 8.098 |
| `~/coremark` | none (`env -i`) | 404.995 | 8.100 |
| `/tmp` (tmpfs, in RAM) | the login shell's | 405.159 | 8.103 |
| `/tmp` | none | 404.886 | 8.098 |

- All four agree within 0.07 %, and with section 61's 8.088 / 8.093. Neither the environment, and so the stack's start, nor the file system the binary runs from changes anything.
- The stack is randomized on each run, and so are the physical pages. That the runs still agree says CoreMark here does not depend on where its stack or its pages land.
- So the gap to the BusyBox root (8.188, −1.1 %) is the running system, not the binary or its addresses.

**What the BusyBox run looked like** (`coremark_board_run7.log`, `/proc/interrupts` after the three runs, uptime about 87 s):
- the timer 8,527 (about 100 a second, `HZ`), liteuart 6,134 (the console, which the script drives), eth0 7,288 (the TFTP downloads), the SD card 4;
- 54 tasks, no NTP client, no swap.

Debian runs a few more things: init's `getty`, `sshd`, `dhclient` and chronyd (stopped here), and a 511 MB swap file. Their share should be small, but it has not been measured.

**Remaining suspect: the kernel's clock rate.**
- chrony slews the clock through `adjtimex` (the kernel's `tick` and `freq`).
- If chronyd stopped while slewing, or set a large frequency, the kernel may still run `CLOCK_REALTIME` at that rate after chronyd exits. Every run after that would read uniformly slow or fast. `-O2` reads 1.1 % low in every run since chrony stopped.
- Debian's busybox has `adjtimex`, so the check on the board:
  ```
  busybox adjtimex                      # tick 10000 and freq 0 mean the clock is not adjusted
  busybox adjtimex -t 10000 -f 0        # if not: undo the adjustment
  cd /tmp && ./coremark_o2_zbsc | grep Iterations/Sec
  cat /proc/interrupts; ps -e | wc -l
  ```

## 63. The -O2 gap under Debian: not the clock either; perf next (2026-12-02)

The author ran section 62's check.
- **The kernel's clock is not adjusted.** `busybox adjtimex`: `tick` 10000 µs, `freq.adjust` 156,817, that is 156,817 / 65,536 = **2.4 ppm**, left by chrony. That is far too small for 1.1 %.
- With it set back to 0 (`adjtimex -t 10000 -f 0`), `coremark_o2_zbsc` in `/tmp` reads 404.667 iterations/s (8.093), the same as before.
- **The interrupt rate is not higher.** After about 47 minutes of uptime: the timer 282,107 (about 100 a second, as under BusyBox), liteuart 40,326, eth0 4,856, the SD card 31,151 (the root file system: the clone, the builds), 60 tasks (BusyBox: 54).

So far, under Debian with chrony stopped, `-O2` reads 8.088 to 8.103 in nine runs, against BusyBox's 8.187 to 8.189:
- not the binary (glibc), the environment, the stack's start, the file system it runs from, or the clock's rate;
- not the timer's rate.
What is left is either CPU time taken by something else, or the user code itself running slower under Debian (the kernel's work leaving the caches and the predictors colder, for example).

**Counting it with the core's PMU.** `perf` (mmRISC-2's static build, on the TFTP server as `perf`; the kernel has `CONFIG_RISCV_PMU_SBI`, `riscv-pmu` is in `/proc/interrupts`, and mmRISC-3 has Smcntrpmf, so user and kernel cycles can be told apart). The same command under Debian and under BusyBox:
```
cd /tmp && busybox tftp -g -r perf 192.168.0.42 && chmod 755 perf    # BusyBox: tftp -g -r perf 192.168.0.42
./perf stat -e cycles:u,instructions:u,cycles:k,instructions:k ./coremark_o2_zbsc
```
- BusyBox without touching the card: at `litex>`, `eth_dhcp` first (without it the BIOS uses its static 192.168.1.50 and `netboot` fails), then `netboot mm3linux.json` (the initramfs by TFTP, section 38), then fetch `mm3/coremark_o2_zbsc` and `perf` into `/tmp`.
- Reading:
  - if `cycles:u` is the same in both and Debian has more `cycles:k`, other work took the time;
  - if `cycles:u` itself is larger under Debian, with the same `instructions:u`, the user code runs slower there.

## 64. perf under Debian and under BusyBox: the same; the power cycle in between (2026-12-02)

The author ran section 63's `perf stat` under Debian, then under BusyBox booted by `eth_dhcp` + `netboot mm3linux.json` (the initramfs by TFTP, the card untouched). Both runs used the measured `coremark_o2_zbsc`, and both validate.

| | Debian | BusyBox (netboot) |
| --- | --- | --- |
| Iterations/s (CoreMark/MHz) | 397.825 (7.957) | 397.430 (7.949) |
| Total ticks | 15,082 | 15,097 |
| `cycles:u` + `cycles:k` | 440.6 M + 443.3 M = 883.9 M | 441.9 M + 443.1 M = 885.0 M |
| `instructions:u` + `instructions:k` | 1,113.2 M + 1,113.3 M = 2,226.5 M | 1,115.1 M + 1,118.6 M = 2,233.8 M |
| Instructions per cycle | 2.519 | 2.524 |
| Elapsed / user / sys | 17.920 / 17.879 / 0.030 s | 17.938 / 17.888 / 0.040 s |

**The mode filter does not work.**
- `cycles:u` and `cycles:k` are nearly equal, and together they make the run's cycles (17.9 s × 50 MHz = 896 M).
- `instructions:u` + `instructions:k` is the whole program: about 7,111 iterations, CoreMark's calibration runs included, × 311,890 = 2,218 M.
- So each event counted every mode for half of the time (the two `cycles` events share the cycle counter and were multiplexed), not user or kernel apart. The kernel's own share (`sys` 0.03 s) is far below half.
- Why the `:u` / `:k` filter is not applied (the SBI PMU path, Smcntrpmf) is not looked into here.
- The sums are still good counts of the whole run. The IPC of 2.52 matches the simulation's 2.50 for the whole program.

**With perf running, Debian and BusyBox run the same**: within 0.1 % in iterations, cycles and instructions per cycle. perf itself costs about 2.8 % in both (its multiplexing timer), against the runs without it.

**What this changes.** The gap of sections 60 to 63 (Debian 8.09 against BusyBox 8.19) does not show here, where both run in the same session after a power cycle. Between the BusyBox runs of sections 55 to 58 and the Debian runs, the board was powered off to move the card (section 59, step 1).
- `scripts/program_nexys_video.tcl` programs the FPGA over JTAG only, not the flash. After a power cycle the FPGA loads what the flash holds, unless the bitstream is programmed again.
- If the Debian and netboot runs were on a different bitstream from the earlier ones, that alone could be the gap (the core and its caches the same in simulation, but this is not known for every older bitstream).
- To be checked:
  - was the bitstream programmed again by JTAG after that power cycle?
  - BusyBox without perf in this session: `cat /proc/uptime; ./coremark_o2_zbsc | grep Iterations/Sec`. 8.19 here would put the gap in Debian, 8.09 in the board's state since the power cycle.

## 65. The cause of the lower CoreMark: the load wait table, never cleared, fills up with what ran before (2026-12-02)

Sections 60 to 64 looked for why CoreMark read 1.1 % lower under Debian. It was not Debian.

**The board, step by step** (the measured binaries, gate S3's bitstream `669a9246...` throughout; `coremark_board.py` gained `BOOT=net`, BusyBox by `eth_dhcp` + `netboot mm3linux.json` with the card untouched, and `LATE=<s>`, the runs again once the uptime passes `<s>`):
1. **BusyBox without perf, in the session after the power cycle** (the author, section 64's question): 404.858 iterations/s, **8.097**, the same as Debian. The bitstream was `669a9246...`, programmed by JTAG (the author).
2. **Not the uptime** (`coremark_board_late.log`): netboot BusyBox, the three builds at uptime 31 to 49 s, again at 664 to 699 s:
   - `-O2` 8.097, then 8.087;
   - `-O3 ... -flto` 8.789, then 8.785;
   - mmRISC-2's binary 6.672, then 6.714.
   - The BIOS's DRAM leveling (bitslip b02, delays 08 / 09) and memory speed (53.0 / 72.7 MiB/s) are the same as in section 55's run.
3. **Not the boot files**: the TFTP server's `Image`, `fw_jump_initrd.bin` and `initrd.cpio.gz` have the card's md5s.
4. **A fresh FPGA configuration restores it** (`coremark_board_fresh.log`): the same bitstream programmed again by JTAG from this VM, the BIOS stopped before its automatic boot, then netboot BusyBox as in step 2:

   | Build | Fresh configuration | The session after Debian (steps 1, 2) | Section 55 (fresh, after the stress test) |
   | --- | --- | --- | --- |
   | `-O2` | **8.197** | 8.087 to 8.103 | 8.187 |
   | `-O3 ... -flto` | **8.828** | 8.785 to 8.789 | 8.818 |
   | mmRISC-2's binary | **6.743** | 6.672 / 6.714 | 6.720 |

   So the slow state lived in the FPGA. It survived Linux's `reboot` (a reset of the SoC), and only reprogramming cleared it. It came after Debian, `git` and the two gcc builds had run.

**The cause.**
- `OOO_CORE`'s **load wait table** (step 1.5b G3, `Plan/OOC.md` 29.50) is 256 bits indexed by `pc[8:1]`, with no tag.
- A bit is set at the commit of any load that had to wait for an older store's data. A load whose bit is set then waits in `OOO_IQ3` for every older store's data.
- The comment says: "Never cleared (there are a few such loads in a program)." That holds for one program in simulation. On a board running Linux, every program and the kernel set bits, and nothing but a new configuration clears them: LUT RAM with an `initial` value and no reset.
- After Debian's boot, `git` and gcc (`cc1` is large), many bits are set. CoreMark's loads whose `pc[8:1]` alias them now wait for older stores without need.
- Each build loses by how many of its hot loads alias the set bits: 1.1 %, 0.3 % and 0.4 % here.
- The 2-hour stress test before section 55 ran only BusyBox's few programs and left CoreMark at full speed.

**The size of it, in simulation** (`OOO_CPU`, the board's memory latency; a copy of the RTL with the table's `initial` value 1 instead of 0):

| Build | Table empty | Table full | Cost |
| --- | --- | --- | --- |
| `-O2`, timed window | 1,212,298 cycles | 1,253,579 | **+3.41 %** |
| `-O2`, whole run | 1,259,267 | 1,301,213 | +3.33 % |
| `-O3 ... -flto`, whole run | 1,189,635 | 1,230,652 | +3.45 % |

A full table costs CoreMark about 3.4 %. A partly filled one, as on the board, costs part of that. Other programs can lose more: every load behind a store waits, not only CoreMark's.

**What it means**:
- Sections 60 to 64's "Debian is 1.1 % slower" was this table's state, not Debian. Debian, chrony, glibc, the environment and the clock are all cleared. With a fresh configuration, Debian should give the official figures until its own programs fill the table.
- The official figures (section 58: 8.188 and 8.815) were measured with a table that had seen only BusyBox's programs. A fresh configuration gives 8.197 and 8.828, within 0.15 % of them.
- **A fix in the RTL** would clear the table now and then, so that a bit lives only as long as it is useful.
  - For example, a slow sweep that writes 0 to one entry every 256 cycles when the table is not being written (a full sweep every 65,536 cycles, 1.3 ms at 50 MHz): a counter, and a multiplexer on the LUT RAM's write address and data.
  - A load that needs to wait is relearned after one replay.
  - That needs the regression, a measurement of CoreMark in simulation (the table cleared under it), and a Vivado run at 95 % of the slices.
  - Not done; the author's decision.

## 66. The wait table swept clean, the recorder off on the board (2026-12-03)

The author's proposal after section 65: remove the stall recorder added to find section 50's deadlock, and add logic that clears the load wait table.

**The recorder off** (`RTL/CPU/TOP/CPU_TOP.sv`):
- `CPU_TOP`'s parameter `REC` now defaults to 0. The code stays, so the recorder can come back with one parameter.
- `build3` gives `CPU_TOP` only `CLINT_TICK_DIV`, `L2_SIZE` and `RESET_VECTOR`, and reads the RTL by path, so the next Vivado run leaves the recorder out without regenerating anything.
- The seventh run's placement had `OOO_REC` at **332 LUTs, 743 flip-flops and 1 block RAM**. They come back to the board.
- Without the recorder, the DM's registers 0x70 to 0x76 read 0. `hang_dpc.tcl` reads that as "no recorder" (section 50).
- `OOO_CPU`'s own default stays 1, and the benches that check the recorder keep it on: `SIM/OCD` (`tb_OCD` takes `REC`, `REC=0 ./run_ocd.sh top` checks the seven registers read 0) and `SIM/STRESS` (`REC_TH`).

**The wait table swept** (`RTL/CPU/OOO/OOO_CORE/OOO_CORE.sv`, parameter `WT_SWEEP`, default 10):
- A counter of `WT_SWEEP` + 8 bits. Every 2^`WT_SWEEP` cycles it points at the next of the 256 entries, and that entry is written 0, in a cycle the table is not written (else it waits for the next round).
- At 10, one entry every 1,024 cycles, the whole table every **262,144 cycles (5.2 ms at 50 MHz)**. The LUT RAM's write port gets a multiplexer on its address and data (about 20 LUTs with the counter). `WT_SWEEP` 0 keeps the old table, never cleared.
- A load that really has to wait for a store sets its bit again at its next replay.

**How fast to sweep** (simulation, `OOO_CPU` with the board's memory latency, `-mlat 16 -mspread 5`, cycles):

| `WT_SWEEP` (full sweep) | `-O2`, timed window | `-O3 ... -flto`, whole run |
| --- | --- | --- |
| never (section 65's RTL) | 1,212,298 | 1,189,635 |
| 8 (1.3 ms) | 1,211,622 (−0.06 %) | 1,196,006 (**+0.54 %**) |
| **10 (5.2 ms)** | **1,210,515 (−0.15 %)** | **1,190,740 (+0.09 %)** |
| 12 (21 ms) | 1,212,729 (+0.04 %) | 1,189,975 (+0.03 %) |

- At 8 the `-O3 ... -flto` build relearns its waiting loads too often: each replay costs more than an empty entry saves. 10 and 12 cost nothing measurable.
- 10 was chosen: the table is clean after 5.2 ms of anything else, so a benchmark started from a shell no longer sees what ran before.
- **From a full table** (the `initial` value 1, as after Debian and gcc on the board): `-O2` timed 1,216,147 cycles (+0.32 % to an empty table with the sweep), `-O3 ... -flto` whole 1,197,442 (+0.56 %); without the sweep they were 1,253,579 and 1,230,652 (+3.4 %). What is left is the first sweep, 262,144 cycles of a 1.26 M-cycle run. On the board CoreMark runs about 700 M cycles (14 s), so the first 5.2 ms do not show.

**The regression** (all with the recorder on in `OOO_CPU`, and `CPU_TOP` with and without it):
- `run_core`: 14 sets, 3,277 runs, 0 failures. Linux boots in `tb_core`. `SIM/TOP` PASS, `SIM/L2` PASS, the BIOS reaches `litex>` and PASS.
- Every state at zero against section 65's RTL: sets 2 and 3 identical; sets 1, 4, 5, 6 and 7 differ only in cycle counts (every run PASS in both). For example `fp-16` 19,024 → 19,071, `rv64ui-p-ld_st` 7,641 → 7,661, CoreMark `-O2` timed 1,212,298 → 1,210,515.
- `SIM/STRESS`: vm seeds 41 to 48, m seeds 71 to 78, walk seeds 1 to 4 (5 M cycles) PASS. `REC_TH=8`: the recorder froze once and the run PASS, as before.
- `SIM/OCD`: `OOO_CPU` and `CPU_TOP` with the recorder, 64 of 64 with and without authentication; `CPU_TOP` with `REC=0`, **51 of 51**.
- Lint: `REC=0` gives the same 36 lines as section 65's RTL; `REC=1` the same as before.

**Next**: the eighth Vivado run (`build3` as it is). Then the board, freshly configured, should give the official CoreMark figures, and again after Debian and gcc have run.

## 67. The eighth run: the official CoreMark 8.409 (-O2) and 9.126 (-O3 + optimization), under Debian after gcc too (2026-12-04)

The author ran `build3` with section 66's RTL (the wait table swept every 5.2 ms, no recorder), nothing else changed. Bitstream md5 `67c3f703...`.

| | Section 53 (seventh run) | **This run (eighth)** |
| --- | --- | --- |
| CPU clock (50 MHz) WNS / TNS | +0.016 / 0 | **+0.624 / 0** |
| sys 100 MHz WNS | +0.048 | +0.080 |
| WHS (all) | +0.016 | +0.017 |
| After placement / after its `phys_opt_design` | −0.793 / +0.084 | −0.319 / +0.277 |
| Router (`route_design`) | 8 h 00 min | **2 h 28 min** |
| After the router / after the post-route `phys_opt_design` | −0.398 / +0.016 | +0.080 / +0.080 |
| Start to bitstream | 11 h 51 min | **3 h 12 min** |
| LUTs / slices | 115,670 / 94.9 % | 115,819 / 95.2 % |
| Flip-flops | 36,253 | 35,391 (−862) |
| Block RAM tiles | 314 | 313 |

- Timing met at the router itself, with no critical warning. The worst path is now in the 100 MHz LiteX domain; the CPU domain has 0.624 ns to spare.
- The flip-flops and the block RAM fell by the recorder's (743 and 1). The LUTs did not: 149 more, though the recorder had 332 and the sweep adds about 20. Synthesis and placement move by a few hundred LUTs from run to run; `OOO_CORE` has 98,715.

**The board, freshly configured** (`coremark_board_run8.log`): JTAG from this VM, the BIOS stopped before its automatic boot, BusyBox by `BOOT=net`:

| Build | Section 65, fresh (seventh run) | **This run, fresh** | |
| --- | --- | --- | --- |
| `-O2` (`46b62c2f...`) | 8.197 | **8.397** (419.874 iterations/s) | +2.4 % |
| `-O3 ... -flto` (`2e69b5cc...`) | 8.828 | **9.123** (456.170) | +3.3 % |
| mmRISC-2's binary | 6.743 | **6.842** (342.075) | +1.5 % |

CoreMark's ticks for its 6,000 iterations: 14,639 → 14,290, 13,593 → 13,153, 17,795 → 17,540.

**The clock is right** (`coremark_board_clock8.log`): the same binaries with the iteration count given (`0x0 0x0 0x66 6000`, no calibration), timed on this VM from the command to CoreMark's `Total ticks` line:
- `-O2`: this VM 14.366 s, CoreMark's own 14.289 s.
- `-O3 ... -flto`: 13.248 s against 13.170 s.
- The 0.077 s is the program's loading and the UART. So the timer's second is a second, and the gain is real.
- A third run of `-O2` after `-O3 ... -flto` read 415.599 (8.312, 14.437 s). The other `-O2` runs here read 419.07 to 419.90; so one run can be about 1 % off, likely where its pages land in the 512 KB L2 (not checked).

**Why higher than section 65's fresh figures**: a fresh configuration empties the table, but Linux's boot fills much of it before the shell runs CoreMark.
- In simulation (`OOO_CPU`, section 65's RTL without the sweep, `SIM/LINUX`'s boot, a copy counting the set bits): 144 of the 256 bits set after 30 M cycles of the kernel's boot (0.6 s), about 170 when it runs `/init` (100 M cycles, 2.0 s), and **211 (82 %)** when the simulation's short shell session (`uname`, `cat /proc/cpuinfo`, `ls`, `free`) ends at 138 M cycles. The board's boot does more (the network, `udhcpc`, `tftp`) before CoreMark starts.
- Section 65 found a full table costs CoreMark 3.4 % in simulation. A table mostly filled by the boot explains the 1.5 to 3.3 % found here.
- So every board figure before this run, the official ones too (section 58: 8.188 / 8.815), was measured with a table already filled by the boot. With the sweep, the table forgets the boot within 5.2 ms.

**Under Debian, after gcc** (`coremark_board_deb8.log`): the same session, from `litex>` `sdcardboot` (Debian 13.8 from the card), `coremark_onboard.sh` (gcc builds the two builds in 161 s and 276 s, the md5s of section 60), then the measured binaries:

| Build | Section 60 (seventh run, Debian) | **This run, Debian after gcc** |
| --- | --- | --- |
| measured `-O2` (`46b62c2f...`) | 8.090 (section 61, 8.088) | **8.382** |
| measured `-O3 ... -flto` (`2e69b5cc...`) | | **9.052** |
| board-built `-O2` (`b7365cd4...`) | 8.090 | **8.389** |
| board-built `-O3 ... -flto` (`198a2cae...`) | 8.499 | **8.923** |

- After Debian's boot and two gcc builds, `-O2` reads 8.382, within 0.2 % of the fresh 8.397. The table no longer keeps what ran before.
- `-O3 ... -flto` reads 0.8 % below BusyBox (9.052 against 9.123). The board-built binaries differ from the measured ones in glibc's code (section 60).

**What it means**:
- Sections 60 to 65's problem is fixed on the board: Debian, gcc and the order of runs no longer lower CoreMark.
- The fix also removes a loss every earlier board figure had. The official figures of section 58 (8.188 / 8.815) were measured with it.
- The board now reads above the simulation's timed window (8.261 at `-O2`, section 66). The simulation runs 10 iterations, the board 6,000; the predictors warm up longer on the board (not checked).

**The author's runs, five each** (2026-12-04, minicom, the same session after the runs above; CoreMark/MHz at 50 MHz):

| | Runs | Best | Median |
| --- | --- | --- | --- |
| BusyBox, measured `-O2` (`coremark_o2_zbsc`) | 8.404, 8.407, 8.354, **8.409**, 8.287 | **8.409** (420.462509) | 8.404 |
| BusyBox, measured `-O3 ... -flto` (`coremark_sflto_zbsc`) | 9.106, **9.126**, 9.112, 9.116, 9.124 | **9.126** (456.308465) | 9.116 |
| Debian, `coremark_o2` (board-built, `~/coremark`) | 8.256, 8.390, 8.405, 8.396, 8.375 | 8.405 (420.226923) | 8.390 |
| Debian, `coremark_sflto` (board-built) | 9.102, 8.940, 9.117, 9.010, 9.101 | 9.117 (455.857772) | 9.101 |

- `-O3 ... -flto` under BusyBox varies by 0.22 %. `-O2` under BusyBox and both under Debian vary by 1.5 to 1.9 %, always downwards from a ceiling: a run sometimes loses up to 2 %, never gains. Where a run's pages land in the physically indexed L2 is the likely cause (not checked).
- Under Debian the board-built binaries reach within 0.1 % of BusyBox's best.

**The official figures** (the author's decision: the best run of each build on the board):

| Build (gcc 14.2, `-march=rv64imafdc_zicsr_zifencei_zba_zbb_zbs_zicond`, static) | **CoreMark/MHz** (50 MHz) | Iterations/s |
| --- | --- | --- |
| `-O2` (`46b62c2f...`) | **8.409** | 420.462509 |
| `-O3 -funroll-all-loops -finline-functions --param max-inline-insns-auto=20 -falign-functions=4 -falign-jumps=4 -falign-loops=4 -flto` (`2e69b5cc...`) | **9.126** | 456.308465 |

They replace section 58's 8.188 and 8.815, on the eighth bitstream (`67c3f703...`), BusyBox by netboot. `README.md` gives them.

## 68. Dhrystone on the eighth bitstream: 3.953 (-O2) and 5.087 (-O3) DMIPS/MHz (2026-12-04)

Section 56's `dhrystone_o2` and `dhrystone_o3` (Dhrystone 2.2 of riscv-tests, gcc 14.2, `-march=rv64imafdc_zicsr_zifencei_zba_zbb_zbs_zicond`, static, the two files compiled apart with no `-flto`; md5 `8bc6c997...` and `46060c13...`), run five times each on the eighth bitstream, the same session as section 67 (`dhrystone_board_run8.log`).
- The board was driven from this VM: from `litex>`, BusyBox by `eth_dhcp` + `netboot mm3linux.json`, both binaries fetched by `tftp` into `/tmp`, then each run in turn.
- The console was shown live in a tab of the author's Terminal panel (`tail -f` of the log).
- 1 DMIPS = 1,757 Dhrystones per second, at 50 MHz.

| Build | Runs (Dhrystones per second) | **DMIPS/MHz** (best) | Median | Section 57 (seventh run) | |
| --- | --- | --- | --- | --- | --- |
| `-O2` | 347,243 / 347,226 / 347,222 / **347,264** / 347,201 | **3.953** | 3.952 | 328,934 (3.744) | +5.6 % |
| `-O3` | **446,892** / 446,256 / 446,378 / 446,329 / 446,405 | **5.087** | 5.081 | 413,333 (4.705) | +8.1 % |

- **Every run is correct**: each printed its result and its checked values. The 210 values with a fixed expectation all equal it. `Ptr_Comp` is an address and may differ. One line was split by the kernel's `random: crng init done` printed into it, not a wrong value.
- **The runs are steady**: `-O2` varies by 0.02 %, `-O3` by 0.14 %. Dhrystone's few kilobytes do not depend on where its pages land, as CoreMark's `-O2` seemed to (section 67).
- **The gain is larger than CoreMark's** (+2.4 % and +3.3 % fresh, section 67). Dhrystone stores record fields and reads them back soon after, so many of its loads come right after stores. With the boot-filled table, such loads, and every load aliasing a set bit, waited for every older store's data.
- `-O3` gains 28.7 % over `-O2`, mostly from inlining within each file, which Dhrystone's rules allow (section 57: 26 %).

**The official Dhrystone** (the author, 2026-12-04, as for CoreMark: the best board run of each build): **3.953 DMIPS/MHz** at `-O2` (347,264 per second) and **5.087 DMIPS/MHz** at `-O3` (446,892 per second). `README.md` gives them beside mmRISC-2's 1.501 / 1.545.

## 69. The eighth bitstream in the Quad-SPI flash: the board starts it at power-on (2026-12-04)

The author wants the board to run mmRISC-3 at power-on, from the Quad-SPI flash (Spansion S25FL256S, Vivado's part `s25fl256xxxxxx0`). Until now `program_nexys_video.sh` loaded the bitstream over JTAG into the FPGA only (volatile), and a power cycle brought back whatever the flash held (section 64).

**The script**: **`scripts/flash_nexys_video.sh [bitstream] [backup]`** (new).
- J12 is found as in `program_nexys_video.sh`. Then `openFPGALoader -b nexysVideo -f --verify` loads its SPI-over-JTAG bridge into the FPGA, erases and writes the flash from address 0, and reads it back.
- With a second argument it first dumps the flash's first 16 MiB into that file (`--dump-flash`).
- At the end openFPGALoader resets the FPGA, which loads the flash's bitstream when the mode jumper JP4 is on QSPI (Reference Manual 2.2).
- The bitstream needs nothing new: `build3` already sets `BITSTREAM.CONFIG.SPI_BUSWIDTH 4`, and the board ships with the flash's quad bit set. The configuration clock stays at its default, so the FPGA reads the 9.3 MiB in several seconds at power-on.

**The run** (from this VM, the console in a tab of the author's Terminal panel; `~/mmlitex_build/flash_write_20261204.log`):
1. A 4 KiB dump first: the flash answered, with a bitstream's sync word at 0x20.
2. **The backup**: the first 16 MiB into `~/mmlitex_build/flash_backup_20261204.bin` (outside the repository). The image in it is 11,187,648 bytes and matches none of the 15 bitstreams here. After the dump, openFPGALoader's reset loaded it and the UART printed "Nexys Video demo application": **Digilent's factory demo**. `flash_nexys_video.sh <that file>` puts it back if ever needed.
3. **The write**: the eighth bitstream (`67c3f703...`), S25FL256S detected (512 sectors, 256 Mb), erased, written, **verified**. About 29 minutes in all at 6 MHz JTAG: the dump 7 minutes, the erase, write and read-back 22 minutes.
4. **It starts from the flash**: openFPGALoader's reset made the FPGA load the flash; the BIOS came up and, not stopped, booted Debian from the card by itself (its autoboot). `reboot` from Debian brought the BIOS back.
5. **It is the eighth design** (`coremark_board_flash8.log`, `BOOT=net`): `-O2` **8.357** (417.856 iterations/s), `-O3 ... -flto` **9.131** (456.552). The seventh would give about 8.2 and 8.8. The BIOS banner cannot tell: both designs carry the BIOS built on Nov 29.

**At power-on now**: the FPGA loads mmRISC-3's eighth bitstream from the flash (DONE LED), the BIOS starts on J13's UART, and after its countdown boots the SD card (Debian 13 on the present card). Press Q at "Press Q or ESC" to stay at `litex>` (then `eth_dhcp` + `netboot mm3linux.json` for BusyBox). **Checked by the author with a power cycle** (2026-12-04): switched off and on, the board started mmRISC-3's BIOS from the flash, which booted Debian 13 from the card (`Debian GNU/Linux 13 mmrisc3 ttyLXU0`, root login, `/proc/cpuinfo`: `uarch mmrisc,mmrisc-3`, `mmu sv39`, `isa rv64imafdc_zicboz_zicntr_zicond_...`). `program_nexys_video.sh` still loads another bitstream over JTAG for a trial, leaving the flash as it is.

**CoreMark**: this run's `-O3 ... -flto` 9.131 (456.551514 iterations/s) is above section 67's 9.126. By the author's rule (the best board run) **it is the official `-O3` (+ optimization) figure from now on** (the author, 2026-12-04): **8.409** (`-O2`, section 67) and **9.131**. `README.md` gives them.
