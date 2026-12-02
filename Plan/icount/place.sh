#!/bin/bash
#---------------------------------------------------------------------------
# place.sh : the bare-metal CoreMark of icount.sh (g14, zbsc, 10 iterations)
#            with each function of CoreMark's own files at the address it
#            has in the board's Linux binary + 0x8000_0000, the rest
#            elsewhere (LitexSystem/docs/BRINGUP.md 57)
#
#   ./place.sh <O> <Linux binary> <out.elf>
#       e.g. ./place.sh 3 ../../LitexSystem/build3/bench/coremark_o3 o3.elf
#
# CoreMark's files are compiled as the board's build compiles them (one
# section a function, no -fno-tree-loop-distribute-patterns). At -O3 every
# function comes out the size it has in the Linux binary, so all sit at its
# addresses; at -O2 core_bench_list is 6 bytes longer here and the link
# fails on the overlap (BRINGUP 57 moved the following ones by hand).
#---------------------------------------------------------------------------
set -e
O=$1; LB=$(realpath $2); OUT=$(realpath -m $3)
S=$(dirname "$OUT")
cd "$(dirname "$0")"
CM=$HOME/RISCV/Rocket/vivado-risc-v/bare-metal/coremark/coremark
ROOTFS=$HOME/RISCV/toolchain/debian13-rootfs
NM=/opt/riscv/bin/riscv64-unknown-elf-nm
d=$ROOTFS/tmp/placecm; rm -rf $d; mkdir -p $d/cm $d/port $d/o
cp $CM/*.c $CM/*.h $d/cm/; cp port/* $d/port/; cp work/ee_printf.c $d/
march=-march=rv64imafdc_zicsr_zifencei_zba_zbb_zbs_zicond
C="-mabi=lp64d -mcmodel=medany -Iport -Icm -DITERATIONS=10 -DPERFORMANCE_RUN=1 -fno-pie -no-pie -fno-stack-protector -fno-asynchronous-unwind-tables -fno-unwind-tables -O$O"
# CoreMark's files as the board's build compiles them (no -fno-tree-loop-distribute-patterns), one
# section a function; the port's files as Plan/icount does
unshare -r chroot $ROOTFS /bin/sh -c "cd /tmp/placecm && \
  for s in cm/core_list_join.c cm/core_main.c cm/core_matrix.c cm/core_state.c cm/core_util.c; do \
    gcc-14 $march $C -ffunction-sections -DFLAGS_STR='\"x\"' -c \$s -o o/\$(basename \$s).o || exit 1; done; \
  for s in port/crt.S port/minilib.c ee_printf.c port/core_portme.c; do \
    gcc-14 $march $C -fno-tree-loop-distribute-patterns -DFLAGS_STR='\"x\"' -c \$s -o o/\$(basename \$s).o || exit 1; done"
# each function section of CoreMark's objects, at its Linux address if the Linux binary has it
{
echo 'OUTPUT_ARCH(riscv)'; echo 'ENTRY(_start)'; echo 'SECTIONS {'
echo '  . = 0x80000000; .text.init : { *(.text.init) }'
for f in $(for o in $d/o/core_list_join.c.o $d/o/core_main.c.o $d/o/core_matrix.c.o $d/o/core_state.c.o $d/o/core_util.c.o; do
             /opt/riscv/bin/riscv64-unknown-elf-objdump -h $o | awk '$2 ~ /^\.text\./{print substr($2,7)}'; done); do
    a=$($NM $LB | awk -v f=$f '$3==f && ($2=="T"||$2=="t"){print $1; exit}')
    [ -n "$a" ] && printf '  .text.%s 0x%x : { *(.text.%s) }\n' $f $((0x80000000 + 0x$a)) $f
done
echo '  . = 0x80020000; .text : { *(.text) *(.text.*) }'
echo '  .rodata : { *(.rodata) *(.rodata.*) *(.srodata) *(.srodata.*) }'
echo '  .data : { *(.data) *(.data.*) *(.sdata) *(.sdata.*) }'
echo '  . = ALIGN(64); .tohost : { *(.tohost) }'
echo '  . = ALIGN(64); .bss : { __bss_start = .; *(.sbss) *(.sbss.*) *(.bss) *(.bss.*) *(COMMON) . = ALIGN(8); __bss_end = .; }'
echo '}'
} > $d/link.ld
cp $d/link.ld ${OUT%.elf}.ld
unshare -r chroot $ROOTFS /bin/sh -c "cd /tmp/placecm && gcc-14 $march -mabi=lp64d -fno-pie -no-pie -nostdlib -T link.ld -Wl,--no-warn-rwx-segments -Wl,--no-check-sections o/*.o -lgcc -o out.elf"
cp $d/out.elf $OUT; rm -rf $d
