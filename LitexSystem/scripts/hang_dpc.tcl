#---------------------------------------------------------------------------
# hang_dpc.tcl : where the hart is at the moment of a freeze, by the debug
#                module's registers over raw DMI scans (BRINGUP.md 44)
#
#   openocd -f openocd/nexys_jtag_raw.cfg -f scripts/hang_dpc.tcl   (from LitexSystem/)
#   WATCH_S=<s>: watch first (default 0: the snapshot at once)
#   REARM=1: after a snapshot keep watching for the next freeze (default: stop 20 s after it)
#   ARMED=1: armed from the start (Linux known to be running: a freeze already on is caught)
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
#
# The stall recorder (OOO_REC, BRINGUP.md 50; a bitstream without it answers 0):
# the watch reads its STATUS every second too. When it has frozen (the ROB's head
# still for 2^16 cycles with a load or a store there), its whole content is
# dumped at once ("REC ..." lines, for scripts/rec_decode.py), the hart running;
# if jiffies then goes on for 10 seconds, the stall ended by itself and the
# recorder is re-armed. The snapshot dumps it first too (frozen by the debugger
# if it was not: what the memory side did until then), before the halt, and
# re-arms it after the resume. A halt that fails is said so (a non-speculative load stuck at the ROB's head
# holds it off: BRINGUP.md 52), and no register is read.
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
# the recorder: STATUS, the cycles, CONF, then INDEX from 0 and DATA 2,064 times (the ring's 512 x 4 words, the
# state's 16)
proc rec_dump {} {
    set st [dmi_rd 0x70]
    echo [format "REC STATUS 0x%08x" $st]
    foreach {n a} {CYCLE 0x73 FCYC 0x74 MCYC 0x75 CONF 0x76} { echo [format "REC %s 0x%08x" $n [dmi_rd $a]] }
    if {(($st >> 24) & 0xff) != 0x5c} { echo "REC none (no recorder in this bitstream)"; return }
    set t0 [clock milliseconds]
    dmi_wr 0x71 0
    for {set i 0} {$i < 2064} {incr i} { echo [format "REC W %d 0x%08x" $i [dmi_rd 0x72]] }
    echo [format "REC dumped in %d ms" [expr {[clock milliseconds] - $t0}]]
}
proc rec_frozen {} { expr {([dmi_rd 0x70] >> 23) & 1} }
proc snapshot {{dumped 0}} {
    if {!$dumped} {
        set rs [dmi_rd 0x70]
        if {(($rs >> 24) & 0xff) == 0x5c && !(($rs >> 23) & 1)} { dmi_wr 0x70 2; echo "REC frozen by the debugger" }
        rec_dump
    }
    set st [dmi_rd 0x11]
    echo [format "dmstatus before 0x%08x  allrunning %d allhalted %d authenticated %d" $st [expr {($st >> 11) & 1}] [expr {($st >> 9) & 1}] [expr {($st >> 7) & 1}]]
    set t0 [clock milliseconds]
    dmi_wr 0x10 0x80000001
    for {set i 0} {$i < 100} {incr i} { set st [dmi_rd 0x11]; if {($st >> 9) & 1} break }
    dmi_wr 0x10 0x00000001
    if {!(($st >> 9) & 1)} {
        # the halt is taken as an interrupt is, and waits for a non-speculative µop out at the ROB's head
        # (ns_busy): a load of that kind stuck there holds it off for ever (BRINGUP.md 52); only a reset helps
        echo [format "NOT halted after %d polls (%d ms): dmstatus 0x%08x; the hart cannot be stopped (a reset is needed)" \
            $i [expr {[clock milliseconds] - $t0}] $st]
        dmi_wr 0x70 1
        echo "REC re-armed"
        return
    }
    echo [format "halted after %d polls (%d ms): dmstatus 0x%08x" $i [expr {[clock milliseconds] - $t0}] $st]
    foreach {name regno} {dpc 0x7b1 dcsr 0x7b0 mstatus 0x300 mip 0x344 mie 0x304 sepc 0x141 scause 0x142 stval 0x143 stimecmp 0x14d time 0xc01 satp 0x180} {
        echo "  $name [absreg $regno]"
    }
    # every integer register (the stuck load's address register among them)
    foreach {name regno} {ra 1 sp 2 gp 3 tp 4 t0 5 t1 6 t2 7 s0 8 s1 9 a0 10 a1 11 a2 12 a3 13 a4 14 a5 15 a6 16 a7 17 s2 18 s3 19 s4 20 s5 21 s6 22 s7 23 s8 24 s9 25 s10 26 s11 27 t3 28 t4 29 t5 30 t6 31} {
        echo "  $name [absreg [expr {0x1000 + $regno}]]"
    }
    dmi_wr 0x10 0x40000001
    for {set i 0} {$i < 100} {incr i} { set st [dmi_rd 0x11]; if {($st >> 17) & 1} break }
    dmi_wr 0x10 0x00000001
    echo [format "resumed: dmstatus 0x%08x" $st]
    dmi_wr 0x70 1
    echo "REC re-armed"
}
echo [format "dtmcs 0x%08x  abits %d" $dtmcs $abits]
if {([dmi_rd 0x10] & 1) == 0} { dmi_wr 0x10 1; echo "dmactive set" }
echo [format "sbcs 0x%08x" [dmi_rd 0x38]]
set WATCH_S [expr {[info exists ::env(WATCH_S)] ? $::env(WATCH_S) : 0}]
if {$WATCH_S == 0} { snapshot; shutdown }
set REARM [expr {[info exists ::env(REARM)] ? $::env(REARM) : 0}]
set end [expr {[clock seconds] + $WATCH_S}]
set jl -1; set still 0; set after -1; set armed [expr {[info exists ::env(ARMED)] ? $::env(ARMED) : 0}]   ;# armed once jiffies has moved (Linux running)
set rdump 0; set rmove 0          ;# the recorder dumped (its freeze not re-armed yet); jiffies' moves since
while {[clock seconds] < $end} {
    set t [sb_rd64 0x0200bff8]; set j [sb_rd64 0x81008980]
    set rf [rec_frozen]
    echo [format "%s  mtime %.3f s  jiffies 0x%x  recorder %s" [clock format [clock seconds] -format %H:%M:%S] [expr {$t / 500000.0}] $j [expr {$rf ? "FROZEN" : "-"}]]
    if {$j == $jl} { incr still } else { if {$jl >= 0} { set armed 1 }; set still 0; if {$rdump} { incr rmove } }
    set jl $j
    if {$rf && !$rdump} {
        echo "REC FROZEN: the ROB's head still for 2^16 cycles; the dump, the hart running"
        rec_dump
        set rdump 1; set rmove 0
    }
    if {$rdump && $rmove >= 10} {
        echo "REC the stall ended by itself (jiffies moved 10 times since): re-armed"
        dmi_wr 0x70 1; set rdump 0
    }
    if {$armed && $still == 5 && $after < 0} {
        echo "FROZEN: jiffies still for 5 s"
        snapshot $rdump
        set rdump 0
        set after [expr {[clock seconds] + 20}]
    }
    if {$after > 0 && [clock seconds] > $after} {
        if {!$REARM} break
        echo "re-armed"; set after -1; set still 0   ;# a freeze already on is caught 5 s later
    }
    sleep 1000
}
shutdown
