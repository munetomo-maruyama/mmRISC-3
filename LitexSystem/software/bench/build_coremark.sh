#!/bin/bash
#---------------------------------------------------------------------------
# build_coremark.sh : CoreMark for Linux on mmRISC-3 (step 3.4's measurement
#                     on the board, LitexSystem/docs/BRINGUP.md 42)
#
#   ./LitexSystem/software/bench/build_coremark.sh     -> LitexSystem/build3/bench/
#
# EEMBC's CoreMark, its posix port as it is (ITERATIONS=0: it chooses a count
# that runs for at least 10 s, as a valid result needs), static, built by the
# compiler of the simulation's number (Plan/icount, Plan/trace: gcc 14.2 of
# Debian 13 in its root fs under qemu-user, -fno-pie -no-pie
# -fno-stack-protector as there):
#   coremark_o2_zbsc     -O2, rv64imafdc_zba_zbb_zbs_zicond: the build of
#                        8.249 CoreMark/MHz in simulation (g14-o2-zbsc)
#   coremark_sflto_zbsc  mmRISC-2's "most optimization" with -flto, the same
#                        march (g14-sflto-zbsc)
# The C library is Debian's (rv64gc); only CoreMark's own code takes the
# march. mmRISC-2's rv64gc -O2 build (gcc 13.2, its software/bench) is on the
# TFTP server as coremark, for the comparison with mmRISC-2's 2.794.
#
#   COREMARK  a checkout of https://github.com/eembc/coremark
#   ROOTFS    Debian 13's riscv64 root fs with gcc-14
#---------------------------------------------------------------------------
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
LITEX_SYSTEM=$(dirname "$(dirname "$HERE")")
CM=${COREMARK:-$HOME/RISCV/Rocket/vivado-risc-v/bare-metal/coremark/coremark}
ROOTFS=${ROOTFS:-$HOME/RISCV/toolchain/debian13-rootfs}
OUT=$LITEX_SYSTEM/build3/bench
[ -x $ROOTFS/usr/bin/gcc-14 ] || { echo "no Debian root fs at $ROOTFS"; exit 1; }
[ -f $CM/core_main.c ] || { echo "no CoreMark at $CM"; exit 1; }
mkdir -p $OUT
D=$ROOTFS/tmp/cm3; rm -rf $D; mkdir -p $D/posix
cp $CM/*.c $CM/*.h $D/; cp $CM/posix/core_portme.[ch] $CM/posix/core_portme_posix_overrides.h $D/posix/
MARCH="-march=rv64imafdc_zicsr_zifencei_zba_zbb_zbs_zicond -mabi=lp64d"
SF="-O3 -funroll-all-loops -finline-functions --param max-inline-insns-auto=20 -falign-functions=4 -falign-jumps=4 -falign-loops=4"
X="-fno-pie -no-pie -fno-stack-protector"
build() {   # build <name> <options>
    unshare -r chroot $ROOTFS /bin/sh -c "cd /tmp/cm3 && gcc-14 $MARCH $2 $X -static -Iposix -I. \
        -DFLAGS_STR='\"$MARCH $2 $X -static\"' -DITERATIONS=0 -DPERFORMANCE_RUN=1 \
        core_list_join.c core_main.c core_matrix.c core_state.c core_util.c posix/core_portme.c -lrt -o $1"
    cp $D/$1 $OUT/$1
}
build coremark_o2_zbsc "-O2"
build coremark_sflto_zbsc "$SF -flto"
rm -rf $D
( cd $OUT && ls -l coremark_* && md5sum coremark_* )
