#---------------------------------------------------------------------------
# hang_dpc.tcl : where the hart is at the moment of a freeze, by the debug
#                module's registers over raw DMI scans (BRINGUP.md 44)
#
#   openocd -f openocd/nexys_jtag_raw.cfg -f scripts/hang_dpc.tcl   (from LitexSystem/)
#   WATCH_S=<s>: watch first (default 0: the snapshot at once)
#
# OpenOCD's examine halts the hart, and any halt request ends the freeze, so
# the target is not examined (nexys_jtag_raw.cfg) and this talks to the DM
# directly. With WATCH_S it first reads the CLINT's mtime and the kernel's
# jiffies_64 (physical 0x8100_8980, mmRISC-2's kernel) every second through
# the DM's system bus access, which does not halt the hart, and takes the
# snapshot when jiffies has stood still for 5 seconds (the freeze), then
# watches 20 seconds more. The snapshot: dmstatus before anything (running
# or halted), one halt request, then dpc, dcsr and a few CSRs and registers
# by abstract commands, and a resume. dpc is the instruction the hart stood
# at.
#---------------------------------------------------------------------------
set TAP riscv.cpu
# no polling: OpenOCD would examine the deferred target, and examining halts the hart
poll off
irscan $TAP 0x10
set dtmcs [expr {"0x[drscan $TAP 32 0]"}]
set abits [expr {($dtmcs >> 4) & 0x3f}]
proc dmi {op addr data} {
    global TAP abits
    irscan $TAP 0x11
    set r [drscan $TAP 2 $op 32 $data $abits $addr]
    return $r
}
proc dmi_rd {addr} {
    dmi 1 $addr 0
    set r [dmi 0 0 0]
    return [expr {"0x[lindex $r 1]"}]
}
proc dmi_wr {addr data} { dmi 2 $addr $data; dmi 0 0 0 }
proc absreg {regno} {
    # access register, 64 bits, transfer
    dmi_wr 0x17 [expr {(3 << 20) | (1 << 17) | $regno}]
    for {set i 0} {$i < 50} {incr i} { if {([dmi_rd 0x16] & 0x1000) == 0} break }
    set cs [dmi_rd 0x16]
    if {($cs >> 8) & 7} { dmi_wr 0x16 0x700; return "cmderr[expr {($cs >> 8) & 7}]" }
    return [format 0x%08x%08x [dmi_rd 0x05] [dmi_rd 0x04]]
}
proc sb_rd64 {addr} {
    dmi_wr 0x38 [expr {(1 << 20) | (3 << 17) | (7 << 12) | (1 << 22)}]
    dmi_wr 0x3a [expr {($addr >> 32) & 0xffffffff}]
    dmi_wr 0x39 [expr {$addr & 0xffffffff}]
    for {set i 0} {$i < 50} {incr i} { if {([dmi_rd 0x38] & (1 << 21)) == 0} break }
    set cs [dmi_rd 0x38]
    if {($cs >> 12) & 7} { return -1 }
    return [expr {([dmi_rd 0x3d] << 32) | [dmi_rd 0x3c]}]
}
proc snapshot {} {
    set st [dmi_rd 0x11]
    echo [format "dmstatus before 0x%08x  allrunning %d allhalted %d authenticated %d" $st [expr {($st >> 11) & 1}] [expr {($st >> 9) & 1}] [expr {($st >> 7) & 1}]]
    set t0 [clock milliseconds]
    dmi_wr 0x10 0x80000001
    for {set i 0} {$i < 100} {incr i} { set st [dmi_rd 0x11]; if {($st >> 9) & 1} break }
    dmi_wr 0x10 0x00000001
    echo [format "halted after %d polls (%d ms): dmstatus 0x%08x" $i [expr {[clock milliseconds] - $t0}] $st]
    foreach {name regno} {dpc 0x7b1 dcsr 0x7b0 mstatus 0x300 mip 0x344 mie 0x304 sepc 0x141 scause 0x142 stval 0x143 stimecmp 0x14d time 0xc01 ra 0x1001 sp 0x1002 tp 0x1004 a0 0x100a a1 0x100b a5 0x100f s0 0x1008 s1 0x1009} {
        echo "  $name [absreg $regno]"
    }
    dmi_wr 0x10 0x40000001
    for {set i 0} {$i < 100} {incr i} { set st [dmi_rd 0x11]; if {($st >> 17) & 1} break }
    dmi_wr 0x10 0x00000001
    echo [format "resumed: dmstatus 0x%08x" $st]
}
echo [format "dtmcs 0x%08x  abits %d" $dtmcs $abits]
if {([dmi_rd 0x10] & 1) == 0} { dmi_wr 0x10 1; echo "dmactive set" }
echo [format "sbcs 0x%08x" [dmi_rd 0x38]]
set WATCH_S [expr {[info exists ::env(WATCH_S)] ? $::env(WATCH_S) : 0}]
if {$WATCH_S == 0} { snapshot; shutdown }
set end [expr {[clock seconds] + $WATCH_S}]
set jl -1; set still 0; set after -1; set armed 0   ;# armed once jiffies has moved (Linux running)
while {[clock seconds] < $end} {
    set t [sb_rd64 0x0200bff8]; set j [sb_rd64 0x81008980]
    echo [format "%s  mtime %.3f s  jiffies 0x%x" [clock format [clock seconds] -format %H:%M:%S] [expr {$t / 500000.0}] $j]
    if {$j == $jl} { incr still } else { if {$jl >= 0} { set armed 1 }; set still 0 }
    set jl $j
    if {$armed && $still == 5 && $after < 0} {
        echo "FROZEN: jiffies still for 5 s"
        snapshot
        set after [expr {[clock seconds] + 20}]
    }
    if {$after > 0 && [clock seconds] > $after} break
    sleep 1000
}
shutdown
