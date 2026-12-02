#!/bin/sh
#---------------------------------------------------------------------------
# bench3.sh : CoreMark and Dhrystone at -O2 and -O3 on the board (BusyBox
#             ash), each run's own output on the console (BRINGUP.md 56)
#
#   cd /tmp && tftp -g -r mm3/bench3.sh 192.168.0.42 && sh bench3.sh 192.168.0.42 [MHz]
#
# Fetches build_bench.sh's coremark_o2, coremark_o3, dhrystone_o2 and
# dhrystone_o3 from the TFTP server's mm3/ into /tmp/bench3 (RAM, nothing on
# the SD card), runs them one after the other with their whole output shown
# (and kept in /tmp/bench3.log), then a summary per MHz (default 50):
# CoreMark/MHz, and DMIPS/MHz (1 DMIPS = 1757 Dhrystones per second).
# CoreMark runs 10 s or more (it chooses its count); Dhrystone repeats with
# ten times the count until a run lasts 2 s. About 2 minutes in all.
# Run it on a quiet system: whatever else runs is counted in the time.
#---------------------------------------------------------------------------
SERVER=${1:?usage: sh bench3.sh <tftp server> [MHz]}
MHZ=${2:-50}
DIR=/tmp/bench3
LOG=/tmp/bench3.log
mkdir -p $DIR && cd $DIR || exit 1
for f in coremark_o2 coremark_o3 dhrystone_o2 dhrystone_o3; do
    tftp -g -r mm3/$f -l $f $SERVER || { echo "bench3: cannot fetch mm3/$f from $SERVER"; exit 1; }
    chmod 755 $f
done
echo "bench3: $(uname -r), $MHZ MHz, $(date)" | tee $LOG
: > $DIR/summary
for o in o2 o3; do
    echo "=== coremark_$o (10 s or more)" | tee -a $LOG
    ./coremark_$o 2>&1 | tee coremark_$o.out | tee -a $LOG
    cm=$(grep "^Iterations/Sec" coremark_$o.out | awk '{ print $3 }')
    grep -q "Correct operation validated" coremark_$o.out && ok=validated || ok="NOT validated"
    echo "=== dhrystone_$o" | tee -a $LOG
    ./dhrystone_$o 2>&1 | tee dhrystone_$o.out | tee -a $LOG
    dps=$(grep "^Dhrystones per Second" dhrystone_$o.out | awk '{ print $4 }')
    awk -v o=$o -v cm="$cm" -v ok="$ok" -v dps="$dps" -v mhz=$MHZ 'BEGIN {
        printf "-%s  CoreMark   %10.3f iterations/s  %6.3f CoreMark/MHz  (%s)\n", substr(o, 2), cm, cm / mhz, ok
        printf "-%s  Dhrystone  %10d per second     %6.3f DMIPS/MHz\n", substr(o, 2), dps, dps / 1757 / mhz
    }' >> $DIR/summary
done
echo "=== summary (gcc 14, rv64imafdc_zba_zbb_zbs_zicond, $MHZ MHz)" | tee -a $LOG
tee -a $LOG < $DIR/summary
