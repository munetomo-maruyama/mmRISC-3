#!/bin/bash
#---------------------------------------------------------------------------
# pad.sh : the bare-metal CoreMark of icount.sh (g14, zbsc, 10 iterations),
#          -O2 and -O3, with all its code after crt.S shifted by PAD bytes
#          (LitexSystem/docs/BRINGUP.md 57: how much code placement moves
#          CoreMark through the front end's 32-byte blocks)
#
#   ./pad.sh <out dir> PAD ...     -> <out dir>/o2_pPAD.elf, o3_pPAD.elf
#
# Each is compiled once and linked once per PAD (link.ld with ". = . + PAD"
# after .text.init). Run them on SIM/CORE's VOOO_CPU (-mlat 16 -mspread 5)
# and compare the timed windows.
#---------------------------------------------------------------------------
set -e
cd "$(dirname "$0")"
S=$(cd "$1" && pwd); shift
CM=$HOME/RISCV/Rocket/vivado-risc-v/bare-metal/coremark/coremark
ROOTFS=$HOME/RISCV/toolchain/debian13-rootfs
d=$ROOTFS/tmp/padcm; rm -rf $d; mkdir -p $d/cm $d/port
cp $CM/*.c $CM/*.h $d/cm/; cp port/* $d/port/; cp work/ee_printf.c $d/
march=-march=rv64imafdc_zicsr_zifencei_zba_zbb_zbs_zicond
COMMON="-mabi=lp64d -mcmodel=medany -Iport -Icm -DITERATIONS=10 -DPERFORMANCE_RUN=1 -fno-pie -no-pie -fno-stack-protector -fno-tree-loop-distribute-patterns"
for o in 2 3; do
  unshare -r chroot $ROOTFS /bin/sh -c "cd /tmp/padcm && mkdir -p o$o && for s in port/crt.S port/minilib.c ee_printf.c port/core_portme.c cm/core_list_join.c cm/core_main.c cm/core_matrix.c cm/core_state.c cm/core_util.c; do gcc-14 $march $COMMON -O$o -DFLAGS_STR='\"$march -O$o\"' -c \$s -o o$o/\$(basename \$s).o || exit 1; done"
  for p in "$@"; do
    sed "s/\*(.text.init)/*(.text.init) . = . + $p;/" port/link.ld > $d/link_$p.ld
    unshare -r chroot $ROOTFS /bin/sh -c "cd /tmp/padcm && gcc-14 $march -mabi=lp64d -fno-pie -no-pie -nostdlib -T link_$p.ld -Wl,--no-warn-rwx-segments o$o/*.o -lgcc -o o${o}_p$p.elf"
    cp $d/o${o}_p$p.elf $S/
  done
done
rm -rf $d
