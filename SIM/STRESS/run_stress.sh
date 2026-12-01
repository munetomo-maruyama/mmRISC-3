#!/bin/bash
#---------------------------------------------------------------------------
# run_stress.sh : tb_STRESS, CPU_TOP with the core's memory traffic and DMA at
#                 once, a hang counted (LitexSystem/docs/BRINGUP.md 44)
#
#   ./run_stress.sh [plusargs ...]        build if the sources changed, run once
#       e.g. +seed=3 +cycles=50000000 +dma=0
#   SEEDS="1 2 3 ..." ./run_stress.sh     one run a seed, in parallel (JOBS, default 4),
#                                         a line each, logs in obj/seed<n>.log
#   TICKS=40 ./run_stress.sh ...          the timer's interrupt every 40 CLINT ticks (4,000 cycles;
#                                         default 200: 20,000)
#   PROG=vm ./run_stress.sh ...           the program in S mode with Sv39 (vm.c): page
#                                         walks, 4 KB pages, region A read through an alias
#   PROG=walk ./run_stress.sh ...         vm.c's S mode with walk.c instead: a walk cancelled
#                                         by a flush, the load fetched again asking for it in
#                                         S_DROP (LitexSystem/docs/BRINGUP.md 52)
# PASS or FAIL at the end. The build is hashed (the shared folder's file times
# are of one second, so make's are not trusted).
#---------------------------------------------------------------------------
cd "$(dirname "$0")"
CC=${CC:-/opt/riscv/bin/riscv64-unknown-elf-gcc}
OBJCOPY=${OBJCOPY:-/opt/riscv/bin/riscv64-unknown-elf-objcopy}
T=$(cd ../../RTL/CPU && pwd)
mkdir -p obj
SRC=""
for f in OOO/OOO_UBTB2/OOO_UBTB2 OOO/OOO_FDEC2/OOO_FDEC2 OOO/OOO_TAGE2/OOO_TAGE2 OOO/OOO_BTB/OOO_BTB OOO/OOO_RAS/OOO_RAS \
         OOO/OOO_FETCH2/OOO_FETCH2 OOO/OOO_FTQ/OOO_FTQ OOO/OOO_FERS/OOO_FERS OOO/OOO_FBUF3/OOO_FBUF3 \
         CORE/CORE_DECOMP/CORE_DECOMP CORE/CORE_DEC/CORE_DEC OOO/OOO_RARE/OOO_RARE OOO/OOO_DEC/OOO_DEC OOO/OOO_FRONT/OOO_FRONT \
         OOO/OOO_RENAME2/OOO_RENAME2 OOO/OOO_BUSY/OOO_BUSY OOO/OOO_CTRL/OOO_CTRL OOO/OOO_DSREG/OOO_DSREG OOO/OOO_ROB/OOO_ROB \
         OOO/OOO_IQ3/OOO_IQ3 OOO/OOO_IQPL2/OOO_IQPL2 OOO/OOO_STAGE/OOO_STAGE OOO/OOO_ALU/OOO_ALU OOO/OOO_ALU2/OOO_ALU2 \
         OOO/OOO_PRF/OOO_PRF OOO/OOO_DTLB3/OOO_DTLB3 OOO/OOO_PMP/OOO_PMP OOO/OOO_PTW/OOO_PTW OOO/OOO_DCH2/OOO_DCH2 \
         OOO/OOO_LSU4/OOO_LSU4 CORE/CORE_CSR/CORE_CSR OOO/OOO_CSRU/OOO_CSRU OOO/OOO_TRAP/OOO_TRAP OOO/OOO_DBG/OOO_DBG \
         OOO/OOO_SYS/OOO_SYS OOO/OOO_PMUL/OOO_PMUL CORE/CORE_MDU/CORE_MDU OOO/OOO_MDUP/OOO_MDUP \
         FPU/FPU_ROUND/FPU_ROUND FPU/FPU_PIPE/FPU_PIPE OOO/OOO_FREN/OOO_FREN OOO/OOO_FIQ/OOO_FIQ OOO/OOO_FPUW/OOO_FPUW \
         OOO/OOO_CORE/OOO_CORE OOO/OOO_DMISS2/OOO_DMISS2 OOO/OOO_ICACHE/OOO_ICACHE OOO/OOO_MARB/OOO_MARB \
         CACHE/CACHE_DATA_ARRAY/CACHE_DATA_ARRAY CACHE/CPU_L2/L2_TAG_ARRAY CACHE/CPU_L2/CPU_L2 \
         MMIO/CPU_CLINT/CPU_CLINT MMIO/CPU_PLIC/CPU_PLIC MMIO/CPU_MMIO/CPU_MMIO OOO/OOO_REC/OOO_REC OOO/OOO_CPU/OOO_CPU \
         DBG/DBG_CDC/DBG_CDC DBG/DBG_CJTAG/DBG_CJTAG DBG/DBG_DTM/DBG_DTM DBG/DBG_DM/DBG_DM DBG/DBG_TOP/DBG_TOP TOP/CPU_TOP; do
    SRC="$SRC $T/$f.sv"
done
TB="MEM_LAT.sv ../OCD/AXIL_RAM.sv tb_STRESS.sv"
PROG=${PROG:-m}
if [ "$PROG" = vm ]; then PSRC="crt_vm.S trap.S vm.c stress_prog.c"; PDEF=-DVM
elif [ "$PROG" = walk ]; then PSRC="crt_vm.S trap.S vm.c walk.c walk.S"; PDEF=-DVM
else PSRC="crt.S trap.S stress_prog.c"; PDEF=; fi
PSRC="$PSRC obj/code.c"; python3 gen_code.py obj/code.c || exit 1   # the code footprint
TICKS=${TICKS:-200}
REC_TH=${REC_TH:-16}      # OOO_CPU's stall recorder: its freeze after 2^REC_TH cycles of the ROB's head still
H=$(cat $SRC $TB $PSRC gen_code.py link.ld "$0" | md5sum | cut -d' ' -f1)$PROG$TICKS$REC_TH
if [ "$(cat obj/hash 2>/dev/null)" != "$H" ] || [ ! -x obj/Vtb_STRESS ]; then
    $CC -O2 -march=rv64gc_zicboz -mabi=lp64d -mcmodel=medany -fno-tree-loop-distribute-patterns -nostdlib -nostartfiles -T link.ld \
        $PDEF -DTICKS=$TICKS $PSRC -o obj/stress_prog.elf || exit 1
    $OBJCOPY -O binary obj/stress_prog.elf obj/stress_prog.bin || exit 1
    python3 -c "
b = open('obj/stress_prog.bin', 'rb').read(); b += bytes(-len(b) % 8)
open('obj/stress_prog.hex', 'w').write(''.join('%016x\n' % int.from_bytes(b[i:i+8], 'little') for i in range(0, len(b), 8)))"
    verilator --binary --timing -j 0 -O2 --top-module tb_STRESS --Mdir obj -Wno-fatal -Wno-WIDTH -Wno-UNOPTFLAT -GREC_TH=$REC_TH \
        $SRC $TB > obj/build.log 2>&1 || { echo "run_stress: build failed (see obj/build.log)"; exit 1; }
    echo "$H" > obj/hash
fi
if [ -n "$SEEDS" ]; then
    fail=0
    for s in $SEEDS; do
        while [ "$(jobs -rp | wc -l)" -ge "${JOBS:-4}" ]; do wait -n; done
        ( cd obj && ./Vtb_STRESS +verilator+rand+reset+2 +seed=$s +ticks=$TICKS "$@" > seed$s.log 2>&1 ) &
    done
    wait
    for s in $SEEDS; do
        echo "seed $s: $(grep -E 'cycles: rounds|FAIL' obj/seed$s.log | head -2 | tr '\n' ' ') $(tail -1 obj/seed$s.log)"
        grep -q "\] PASS" obj/seed$s.log || fail=1
    done
    [ $fail = 0 ] && echo "run_stress: PASS" || echo "run_stress: FAIL"
else
    (cd obj && ./Vtb_STRESS +verilator+rand+reset+2 +ticks=$TICKS "$@") | tee obj/sim.log
    grep -q "\] PASS" obj/sim.log
fi
