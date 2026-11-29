#---------------------------------------------------------------------------
# tick_probe.tcl : Linux's tick looked at through the debug port while the
#                  board is frozen (LitexSystem/docs/BRINGUP.md 44)
#
#   openocd -f openocd/nexys_jtag.cfg -f scripts/tick_probe.tcl   (from LitexSystem/)
#
# Halts the hart a few times, a few seconds apart, and prints what decides
# whether tick_handle_periodic's loop ends (kernel/time/tick-common.c: it
# programs dev->next_event + one tick until that is in the future of
# ktime_get()): the time CSR and stimecmp (Sstc), jiffies_64,
# tick_next_period, and the per-CPU riscv_clock_event's next_event and
# retries; with pc, ra, mstatus, mip, scause. The debug module reads
# physical memory only, so the kernel's addresses are turned into physical
# ones by hand: the image (0xffffffff80000000) is at 0x8020_0000, the
# linear map (Sv39's PAGE_OFFSET 0xffffffd600000000) starts at 0x8000_0000.
# The addresses are mmRISC-2's kernel's (software/boot/Image, linux_pmu's
# System.map); another kernel needs them again. It resumes the hart even
# after an error, so the board is never left halted.
#---------------------------------------------------------------------------
set JIFFIES      0xffffffff80e08980
set TICK_NEXT    0xffffffff80ec0730
set PCPU_OFFSET  0xffffffff80ef50f0
set CLOCK_EVENT  0xffffffff8081d380
set N_SAMPLES    [expr {[info exists ::env(N_SAMPLES)] ? $::env(N_SAMPLES) : 8}]
set GAP_MS       [expr {[info exists ::env(GAP_MS)] ? $::env(GAP_MS) : 2000}]

proc rv {r} { if {[catch {set v [lindex [reg $r] 2]} e]} { return "err" } else { return $v } }
proc phys {a} {
    set a [expr {$a & 0xffffffffffffffff}]
    if {$a >= 0xffffffff80000000} { return [expr {$a - 0xffffffff80000000 + 0x80200000}] }
    return [expr {$a - 0xffffffd600000000 + 0x80000000}]
}
proc rd64 {a} { if {[catch {set v [read_memory [phys $a] 64 1 phys]} e]} { return "err" } else { return [format 0x%016x [lindex $v 0]] } }

proc probe {} {
    global JIFFIES TICK_NEXT PCPU_OFFSET CLOCK_EVENT N_SAMPLES GAP_MS
    set off [rd64 $PCPU_OFFSET]
    if {$off eq "err"} { echo "cannot read __per_cpu_offset"; return }
    set ev [expr {($CLOCK_EVENT + $off) & 0xffffffffffffffff}]
    echo [format "per-cpu offset %s  riscv_clock_event (cpu 0) at 0x%x (phys 0x%x)" $off $ev [phys $ev]]
    for {set i 0} {$i < $N_SAMPLES} {incr i} {
        if {$i > 0} { resume; sleep $GAP_MS }
        halt 2000
        echo [format "%2d  time %s  stimecmp %s  jiffies %s  tick_next_period %s  ev.next_event %s  ev.retries %s  pc %s ra %s  mstatus %s mip %s" \
            $i [rv time] [rv stimecmp] [rd64 $JIFFIES] [rd64 $TICK_NEXT] [rd64 [expr {$ev + 32}]] [rd64 [expr {$ev + 80}]] [rv pc] [rv ra] [rv mstatus] [rv mip]]
    }
}
if {[catch probe e]} { echo "probe error: $e" }
catch resume
shutdown
