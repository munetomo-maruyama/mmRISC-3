#---------------------------------------------------------------------------
# tick_watch.tcl : Linux's tick watched through the debug port's system bus
#                  access, without halting the hart (BRINGUP.md 44)
#
#   openocd -f openocd/nexys_jtag.cfg -f scripts/tick_watch.tcl   (from LitexSystem/)
#   WATCH_S=<seconds> GAP_MS=<ms>: how long and how often (default 1500 s, 2000 ms)
#
# Every GAP_MS it reads the CLINT's mtime (0x0200_bff8, 500 kHz) and the
# kernel's jiffies_64 (physical 0x8100_8980: mmRISC-2's kernel's System.map)
# and prints them with the ticks per second since the last line: 100 when
# the tick keeps up (HZ 100), less when tick_handle_periodic's loop falls
# behind, far more while it catches up. A halt changes what the hart does
# (BRINGUP.md 44), so this never halts it.
#---------------------------------------------------------------------------
set WATCH_S [expr {[info exists ::env(WATCH_S)] ? $::env(WATCH_S) : 1500}]
set GAP_MS  [expr {[info exists ::env(GAP_MS)] ? $::env(GAP_MS) : 2000}]
proc rd64 {a} { return [lindex [read_memory $a 64 1 phys] 0] }
set t0 [rd64 0x0200bff8]; set j0 [rd64 0x81008980]
set end [expr {[clock seconds] + $WATCH_S}]
while {[clock seconds] < $end} {
    sleep $GAP_MS
    if {[catch {set t [rd64 0x0200bff8]; set j [rd64 0x81008980]} e]} { echo "read error: $e"; continue }
    set dt [expr {($t - $t0) / 500000.0}]
    set rate [expr {$dt > 0 ? ($j - $j0) / $dt : 0}]
    echo [format "%s  mtime %.3f s  jiffies 0x%x  %7.1f ticks/s" [clock format [clock seconds] -format %H:%M:%S] [expr {$t / 500000.0}] $j $rate]
    set t0 $t; set j0 $j
}
shutdown
