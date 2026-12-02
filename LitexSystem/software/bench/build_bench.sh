#!/bin/bash
#---------------------------------------------------------------------------
# build_bench.sh : CoreMark and Dhrystone for Linux on mmRISC-3, at -O2 and
#                  -O3, to be run by hand on the board (BRINGUP.md 56)
#
#   ./LitexSystem/software/bench/build_bench.sh     -> LitexSystem/build3/bench/
#
# The compiler of build_coremark.sh (gcc 14.2 of Debian 13 in its root fs
# under qemu-user, static, -fno-pie -no-pie -fno-stack-protector) and its
# march (rv64imafdc_zba_zbb_zbs_zicond; the C library is Debian's rv64gc):
#   coremark_o2   coremark_o3     EEMBC's CoreMark, its posix port as it is
#                                 (ITERATIONS=0: a count for 10 s or more)
#   dhrystone_o2  dhrystone_o3    Dhrystone 2.2 of riscv-tests, as mmRISC-2's
#                                 software/bench/Makefile makes it: its timer
#                                 and printing from Linux (dhry_shim.c), a run
#                                 shorter than 2 s repeated with 10 times the
#                                 count, its two files compiled apart (no
#                                 -flto, as its rules ask)
# coremark_o2 is the same build as build_coremark.sh's coremark_o2_zbsc.
# Each is run under qemu-user here once, and must validate (CoreMark) or
# print its checked values (Dhrystone). bench3.sh runs them on the board.
#
#   COREMARK  a checkout of https://github.com/eembc/coremark
#   RVTESTS   a checkout of https://github.com/riscv-software-src/riscv-tests
#   ROOTFS    Debian 13's riscv64 root fs with gcc-14
#---------------------------------------------------------------------------
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
LITEX_SYSTEM=$(dirname "$(dirname "$HERE")")
CM=${COREMARK:-$HOME/RISCV/Rocket/vivado-risc-v/bare-metal/coremark/coremark}
DHRY=${RVTESTS:-$HOME/RISCV/riscv-tests}/benchmarks/dhrystone
ROOTFS=${ROOTFS:-$HOME/RISCV/toolchain/debian13-rootfs}
OUT=$LITEX_SYSTEM/build3/bench
[ -x $ROOTFS/usr/bin/gcc-14 ] || { echo "no Debian root fs at $ROOTFS"; exit 1; }
[ -f $CM/core_main.c ] || { echo "no CoreMark at $CM"; exit 1; }
[ -f $DHRY/dhrystone_main.c ] || { echo "no Dhrystone at $DHRY"; exit 1; }
mkdir -p $OUT
D=$ROOTFS/tmp/bench3; rm -rf $D; mkdir -p $D/posix $D/dhry
cp $CM/*.c $CM/*.h $D/; cp $CM/posix/core_portme.[ch] $CM/posix/core_portme_posix_overrides.h $D/posix/
# Dhrystone's copy (mmRISC-2's Makefile): the timer bench_usec() in microseconds (HZ 1000000
# there already), 2 s at the least, HZ * runs as a long, and its empty debug_printf renamed so
# that dhry_shim.c's prints the values it checks
sed -e 's/read_csr(mcycle)/bench_usec()/' -e 's/^#define Too_Small_Time 1$/#define Too_Small_Time (2*HZ)/' \
    $DHRY/dhrystone.h > $D/dhry/dhrystone.h
printf 'void setStats(int);\nlong bench_usec(void);\n' > $D/dhry/util.h
sed -e 's/Dhrystones_Per_Second = (HZ \* Number_Of_Runs)/Dhrystones_Per_Second = ((long)HZ * Number_Of_Runs)/' \
    $DHRY/dhrystone_main.c > $D/dhry/dhrystone_main.c
sed -e 's/^void debug_printf(const char\* str, \.\.\.)$/static void debug_printf_unused(const char* str, ...)/' \
    $DHRY/dhrystone.c > $D/dhry/dhrystone.c
cp $HERE/dhry_shim.c $D/dhry/
grep -q 'bench_usec()' $D/dhry/dhrystone.h; grep -q 'Too_Small_Time (2\*HZ)' $D/dhry/dhrystone.h
grep -q '(long)HZ' $D/dhry/dhrystone_main.c; grep -q 'debug_printf_unused' $D/dhry/dhrystone.c
MARCH="-march=rv64imafdc_zicsr_zifencei_zba_zbb_zbs_zicond -mabi=lp64d"
X="-fno-pie -no-pie -fno-stack-protector"
gcc() { unshare -r chroot $ROOTFS /bin/sh -c "$1"; }
for o in 2 3; do
    gcc "cd /tmp/bench3 && gcc-14 $MARCH -O$o $X -static -Iposix -I. \
        -DFLAGS_STR='\"$MARCH -O$o $X -static\"' -DITERATIONS=0 -DPERFORMANCE_RUN=1 \
        core_list_join.c core_main.c core_matrix.c core_state.c core_util.c posix/core_portme.c -lrt -o coremark_o$o"
    gcc "cd /tmp/bench3/dhry && gcc-14 $MARCH -O$o $X -static -std=gnu89 -fno-common -fno-builtin-printf -w -I. \
        dhrystone.c dhrystone_main.c dhry_shim.c -o dhrystone_o$o"
    cp $D/coremark_o$o $D/dhry/dhrystone_o$o $OUT/
done
rm -rf $D
# once under qemu-user: CoreMark must validate, Dhrystone print its result
QEMU=$(command -v qemu-riscv64-static || command -v qemu-riscv64)
for o in 2 3; do
    $QEMU -cpu max $OUT/coremark_o$o > $OUT/coremark_o$o.qemu 2>&1
    grep -q "Correct operation validated" $OUT/coremark_o$o.qemu || { echo "coremark_o$o: not validated"; exit 1; }
    $QEMU -cpu max $OUT/dhrystone_o$o > $OUT/dhrystone_o$o.qemu 2>&1
    grep -q "Dhrystones per Second" $OUT/dhrystone_o$o.qemu || { echo "dhrystone_o$o: no result"; exit 1; }
done
( cd $OUT && ls -l coremark_o? dhrystone_o? && md5sum coremark_o? dhrystone_o? )
echo "qemu: CoreMark validated, Dhrystone ran (its speed there means nothing)"
