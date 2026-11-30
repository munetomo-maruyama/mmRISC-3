#---------------------------------------------------------------------------
# synth_ooo.tcl : one block of mmRISC-3's out-of-order core alone in Vivado,
#                 out of context (Artix-7 xc7a200tsbg484-1, the part of the
#                 Nexys Video; until 2026-11-02 xc7a100tcsg324-1, the Arty A7-100T,
#                 which the results in output/ before that date are on)
#
#   cd FPGA/OOO_OOC
#   vivado -mode batch -source synth_ooo.tcl -tclargs [top [period [impl [generics]]]]
#
#     top       OOC_ALU2 / OOC_IQ2 / OOC_EXU2 / OOC_LSU3 / OOC_FE3 / OOC_REN3 / OOC_EXU / OOC_UBTB2 / OOC_LSU2 / OOC_RENAME2 / OOC_FBUF2 / OOC_FE2 / OOC_FUSE / OOC_PRF / OOC_RENAME / OOO_IQ / OOC_SCHED / OOO_UBTB / OOC_LSU / OOC_ROB
#               / OOC_FBUF / OOC_FTQ / OOC_FRONT / OOC_DEC / OOC_IQPL / OOC_LSUDC / OOC_CTRL / OOC_DSREG / OOC_FERS / OOC_TRAP / OOC_SYS / OOC_CSRU / OOC_MDUP / OOC_PMUL
#               / OOC_FE (the whole front end, OOO_FRONT; not in synth_ooo.bat's loop)
#               / OOO_CPU (B7: the whole core with its D$, below; not in the loop)
#               / DBG_TOP (step 1.8 J1: the debug logic, RTL/CPU/DBG: the DM, the DTM, the CDC, cJTAG; not in the loop)
#               / MM2_CPU_CORE (the calibration: mmRISC-2's whole CPU_CORE, below)
#                                                          OOC_ALU2
#     period    clock period in ns                         20.0 (50 MHz)
#     impl      1 = also place and route                   1
#     generics  for OOC_PRF, e.g. "NW=3 NR=8"; OOC_ALU2 "FULL=0" is ALU1; OOC_CSRU "HPM=4" (the defaults)
#
# Outputs in ./output/<top>[_<generics>]/ : utilization_synth.rpt /
# utilization.rpt, timing_summary.rpt, timing_reg2reg.rpt, summary.txt
# (OOC_FE also timing_d1.rpt; OOO_CPU timing_paths.rpt and timing_blocks.rpt)
# (the numbers in one place; for a harness of several blocks, the rows of
# their instances too). Plan/OOC.md says what each run is for.
#
# MM2_CPU_CORE (Plan/OOC.md 25): mmRISC-2 Rev.02's CPU_CORE as it was in its
# chip (CORE_IFU / EXU / LSU / RF / FRF / DEC / DECOMP / CSR / MDU, FPU_PIPE,
# CORE_MMU; the parameters of its chip build are CPU_CORE's defaults), from
# ../../../mmRISC-2/RTL beside this repository, read alone (mmRISC-3's
# copies of CORE_CSR / CORE_DEC have the same names). Its LUTs out of
# context against 32,929 in mmRISC-2's chip (Plan/ISSUES.md 2) give the
# ratio of chip to out of context for a whole core. The ports are the
# core's own, with the 30 % I/O delay: only the LUT count is the point.
#
# OOO_CPU (B7, Plan/CORE.md 5.17): mmRISC-3's core as it will be in the
# chip, OOO_CORE (its D$ in OOO_LSU4) with OOO_DMISS (step 1.3 E2; OOO_DMISS2, the D$
# written back, since step 1.7b W2, Plan/OOC.md 29.62), and since step 1.7
# H3 (Plan/OOC.md 29.58) OOO_ICACHE, OOO_MARB and CPU_L2, since step 1.8 I1
# (Plan/OOC.md 29.78) CPU_MMIO with CPU_CLINT and CPU_PLIC (RTL/CPU/MMIO); its own ports (the L2's AXI4
# and the D$'s AXI4-Lite) with the 30 % I/O delay, as
# MM2_CPU_CORE: a whole core out of context counts as in the chip (Plan/
# OOC.md 25.3), and its LUTs are what the budget's estimate from the
# blocks is checked against. The port paths are the buses' (the chip
# registers them); the paths between the blocks are
# register to register: summary.txt lists the 20 worst of them by
# endpoint, timing_paths.rpt the 100 worst in full.
#
# The OOC_* tops are register-to-register harnesses (rtl/OOC_WRAP.sv): the
# path that counts is between flip-flops, as in the core. OOO_IQ and
# OOO_UBTB have their loops inside; their ports get 30 % of the period as
# input and output delay, as mmRISC-2's FPU_OOC did.
#---------------------------------------------------------------------------

set part   xc7a200tsbg484-1
set rtl    ../../RTL/CPU/OOO
set core   ../../RTL/CPU/CORE
set cache  ../../RTL/CPU/CACHE
set mmio   ../../RTL/CPU/MMIO
set fpu    ../../RTL/CPU/FPU
set dbg    ../../RTL/CPU/DBG

set top    [expr {[llength $argv] > 0 ? [lindex $argv 0] : "OOC_ALU2"}]
set period [expr {[llength $argv] > 1 ? [lindex $argv 1] : 20.0}]
set impl   [expr {[llength $argv] > 2 ? [lindex $argv 2] : 1}]
set gens   [expr {[llength $argv] > 3 ? [lindex $argv 3] : ""}]
# cmd.exe splits an unquoted NAME=value at the "=" (synth_ooo.bat OOC_ALU2
# 20.0 1 FULL=0 arrives as FULL 0): put such pairs back together
if {[llength $argv] > 4} {
    set rest [lrange $argv 3 end]
    set gens {}
    for {set k 0} {$k < [llength $rest]} {incr k} {
        set g [lindex $rest $k]
        if {[string first "=" $g] < 0 && $k + 1 < [llength $rest]} { incr k; set g "$g=[lindex $rest $k]" }
        lappend gens $g
    }
}

set tag $top
if {$period != 20.0} { append tag "_T[format %g $period]" }
foreach g $gens { append tag "_[string map {= {}} $g]" }
set outdir ./output/$tag
file mkdir $outdir
puts "INFO: $top $gens, clock period $period ns, place and route: $impl"

set_part $part
set synth_top $top
if {$top eq "MM2_CPU_CORE"} {
    set mm2 ../../../mmRISC-2/RTL/CPU
    read_verilog -sv [list \
        $mm2/CPU_MMU/MMU_PMP/MMU_PMP.sv $mm2/CPU_MMU/MMU_TLB/MMU_TLB.sv $mm2/CPU_MMU/MMU_PTW/MMU_PTW.sv \
        $mm2/CPU_MMU/CORE_MMU/CORE_MMU.sv $mm2/CPU_CORE/CORE_DEC/CORE_DEC.sv $mm2/CPU_CORE/CORE_DECOMP/CORE_DECOMP.sv \
        $mm2/CPU_CORE/CORE_CSR/CORE_CSR.sv $mm2/CPU_CORE/CORE_MDU/CORE_MDU.sv $mm2/CPU_CORE/CORE_FRF/CORE_FRF.sv \
        $mm2/CPU_FPU/FPU_ROUND/FPU_ROUND.sv $mm2/CPU_FPU/FPU_PIPE/FPU_PIPE.sv $mm2/CPU_CORE/CORE_RF/CORE_RF.sv \
        $mm2/CPU_CORE/CORE_BTB/CORE_BTB.sv $mm2/CPU_CORE/CORE_IFU/CORE_IFU.sv $mm2/CPU_CORE/CORE_EXU/CORE_EXU.sv \
        $mm2/CPU_CORE/CORE_LSU/CORE_LSU.sv $mm2/CPU_CORE/CPU_CORE/CPU_CORE.sv]
    set synth_top CPU_CORE
} else {
read_verilog -sv [list \
    $rtl/OOO_ALU/OOO_ALU.sv $rtl/OOO_ALU2/OOO_ALU2.sv $rtl/OOO_FUSE/OOO_FUSE.sv \
    $rtl/OOO_PRF/OOO_PRF.sv $rtl/OOO_RENAME/OOO_RENAME.sv $rtl/OOO_IQ/OOO_IQ.sv $rtl/OOO_IQ2/OOO_IQ2.sv $rtl/OOO_IQ3/OOO_IQ3.sv $rtl/OOO_BUSY/OOO_BUSY.sv $rtl/OOO_EXU2/OOO_EXU2.sv $rtl/OOO_LSU3/OOO_LSU3.sv $rtl/OOO_LSU4/OOO_LSU4.sv $rtl/OOO_FDEC2/OOO_FDEC2.sv $rtl/OOO_FBUF3/OOO_FBUF3.sv $rtl/OOO_DCH2/OOO_DCH2.sv $rtl/OOO_SDISP/OOO_SDISP.sv $rtl/OOO_SCHED/OOO_SCHED.sv \
    $rtl/OOO_UBTB/OOO_UBTB.sv $rtl/OOO_UBTB2/OOO_UBTB2.sv $rtl/OOO_LSU/OOO_LSU.sv $rtl/OOO_DCH/OOO_DCH.sv $rtl/OOO_DTLB2/OOO_DTLB2.sv $rtl/OOO_DTLB3/OOO_DTLB3.sv $rtl/OOO_PMP/OOO_PMP.sv $rtl/OOO_PTW/OOO_PTW.sv $rtl/OOO_LSU2/OOO_LSU2.sv $rtl/OOO_RENAME2/OOO_RENAME2.sv $rtl/OOO_FBUF2/OOO_FBUF2.sv $rtl/OOO_FDEC/OOO_FDEC.sv $rtl/OOO_ROB/OOO_ROB.sv \
    $rtl/OOO_FBUF/OOO_FBUF.sv $rtl/OOO_FTQ/OOO_FTQ.sv \
    $rtl/OOO_PREDEC/OOO_PREDEC.sv $rtl/OOO_TAGE/OOO_TAGE.sv $rtl/OOO_BTB/OOO_BTB.sv $rtl/OOO_RAS/OOO_RAS.sv \
    $rtl/OOO_FETCH/OOO_FETCH.sv $rtl/OOO_TAGE2/OOO_TAGE2.sv $rtl/OOO_FETCH2/OOO_FETCH2.sv $rtl/OOO_FRONT/OOO_FRONT.sv $core/CORE_DECOMP/CORE_DECOMP.sv $core/CORE_DEC/CORE_DEC.sv \
    $rtl/OOO_RARE/OOO_RARE.sv $rtl/OOO_DEC/OOO_DEC.sv $rtl/OOO_IQPL/OOO_IQPL.sv $rtl/OOO_IQPL2/OOO_IQPL2.sv $rtl/OOO_DCAD/OOO_DCAD.sv $rtl/OOO_CTRL/OOO_CTRL.sv \
    $rtl/OOO_DSREG/OOO_DSREG.sv $rtl/OOO_FERS/OOO_FERS.sv $rtl/OOO_TRAP/OOO_TRAP.sv $rtl/OOO_DBG/OOO_DBG.sv $rtl/OOO_SYS/OOO_SYS.sv \
    $rtl/OOO_ALUF/OOO_ALUF.sv $rtl/OOO_ALUR/OOO_ALUR.sv $rtl/OOO_EXU/OOO_EXU.sv $rtl/OOO_PRF2/OOO_PRF2.sv \
    $rtl/OOO_STAGE/OOO_STAGE.sv $rtl/OOO_CORE/OOO_CORE.sv $rtl/OOO_DMISS2/OOO_DMISS2.sv $rtl/OOO_ICACHE/OOO_ICACHE.sv $rtl/OOO_MARB/OOO_MARB.sv $rtl/OOO_REC/OOO_REC.sv $rtl/OOO_CPU/OOO_CPU.sv \
    $core/CORE_CSR/CORE_CSR.sv $rtl/OOO_CSRU/OOO_CSRU.sv $core/CORE_MDU/CORE_MDU.sv $rtl/OOO_MDUP/OOO_MDUP.sv $rtl/OOO_PMUL/OOO_PMUL.sv \
    $cache/CACHE_TAG_ARRAY/CACHE_TAG_ARRAY.sv $cache/CACHE_DATA_ARRAY/CACHE_DATA_ARRAY.sv \
    $cache/DCACHE/DCACHE.sv $cache/CPU_L2/L2_TAG_ARRAY.sv $cache/CPU_L2/CPU_L2.sv \
    $mmio/CPU_CLINT/CPU_CLINT.sv $mmio/CPU_PLIC/CPU_PLIC.sv $mmio/CPU_MMIO/CPU_MMIO.sv \
    $fpu/FPU_ROUND/FPU_ROUND.sv $fpu/FPU_PIPE/FPU_PIPE.sv $rtl/OOO_FREN/OOO_FREN.sv $rtl/OOO_FIQ/OOO_FIQ.sv $rtl/OOO_FPUW/OOO_FPUW.sv \
    $dbg/DBG_CDC/DBG_CDC.sv $dbg/DBG_CJTAG/DBG_CJTAG.sv $dbg/DBG_DTM/DBG_DTM.sv $dbg/DBG_DM/DBG_DM.sv $dbg/DBG_TOP/DBG_TOP.sv \
    ./rtl/OOC_WRAP.sv]
}

set gargs {}
foreach g $gens { lappend gargs -generic $g }
synth_design -top $synth_top -part $part -mode out_of_context {*}$gargs

create_clock -name clk -period $period [get_ports clk]
set io_dly [expr {0.3 * $period}]
# DBG_TOP (step 1.8 J1): JTAG's TCK is a clock of its own (10 MHz here), asynchronous to clk (the DTM's CDC)
if {$top eq "DBG_TOP"} {
    create_clock -name tck -period 100.0 [get_ports jtag_tck]
    set_clock_groups -asynchronous -group clk -group tck
}
set ins [get_ports -quiet -filter {DIRECTION == IN && NAME != clk && NAME != rst_n && NAME != jtag_tck}]
set outs [get_ports -quiet -filter {DIRECTION == OUT}]
if {[llength $ins]}  { set_input_delay  -clock clk $io_dly $ins }
if {[llength $outs]} { set_output_delay -clock clk $io_dly $outs }
# OOO_IQ's ns_ok comes from a flip-flop of OOO_CTRL (Plan/OOC.md 19.4): early in the cycle
# OOO_CPU: F2 starts from registers (Plan/OOC.md 29.9): the I$ of step 1.7 gives its answer from flip-flops (data and way
# settled in F1), so the port's delay is a register's and a route's, not the 6 ns of the rest (Plan/OOC.md 29.41);
# since step 1.7 H3 the I$ is inside OOO_CPU and there is no such port (the line does nothing)
if {$top eq "OOO_CPU" && [llength [get_ports -quiet ic_resp_*]]} { set_input_delay -clock clk 1.5 [get_ports ic_resp_*] }
if {$top eq "OOO_IQ" && [llength [get_ports -quiet ns_ok]]} { set_input_delay -clock clk 1.0 [get_ports ns_ok] }
# ... and mdu_ok / p0_hold from flip-flops of OOO_MDUP (Plan/OOC.md 23)
if {$top eq "OOO_IQ" && [llength [get_ports -quiet mdu_ok]]} { set_input_delay -clock clk 1.0 [get_ports {mdu_ok p0_hold}] }
# OOC_RENAME's and OOC_DSREG's wakeup tags come straight from OOO_IQ's select (Plan/OOC.md 20):
# its worst path reaches the port at about 13.2 ns of 20 (19.4), so they arrive at 65 % of the period, unregistered
if {($top eq "OOC_RENAME" || $top eq "OOC_DSREG") && [llength [get_ports -quiet wk_*]]} {
    set_input_delay -clock clk [expr {0.65 * $period}] [get_ports wk_*]
}
# OOC_RENAME2's disp_go: OOO_SDISP's S1, measured at about 4.9 ns (OOC_SCHED's class go; Plan/OOC.md 28.18)
if {$top eq "OOC_RENAME2" && [llength [get_ports -quiet disp_go*]]} { set_input_delay -clock clk [expr {0.55 * $period}] [get_ports disp_go*] }
# OOC_FE's g_take: D2's count taken, from fusion and renaming's go late in the cycle (Plan/CORE.md 5.2)
if {$top eq "OOC_FE" && [llength [get_ports -quiet g_take*]]} { set_input_delay -clock clk [expr {0.6 * $period}] [get_ports g_take*] }
if {[llength [get_ports -quiet rst_n]]} { set_false_path -from [get_ports rst_n] }

write_checkpoint -force $outdir/post_synth.dcp
report_utilization -hierarchical -file $outdir/utilization_synth.rpt

proc count {filter} { return [llength [get_cells -quiet -hier -filter $filter]] }
# the slice LUTs of the top (physical LUTs: logic + LUT RAM, two LUT cells
# packed in one LUT6_2 counted once), the "Total LUTs" of the hierarchical
# report, the number mmRISC-2's budget is in (Plan/ISSUES.md 2). The count of
# LUT cells alone leaves out LUT RAM (Plan/OOC.md 7.1)
proc slice_luts {} {
    foreach line [split [report_utilization -hierarchical -return_string] "\n"] {
        if {[regexp {^\|\s*\S+\s*\|\s*\(top\)\s*\|\s*(\d+)\s*\|\s*(\d+)\s*\|\s*(\d+)\s*\|} $line -> t l m]} {
            return [list $t $l $m]
        }
    }
    return {-1 -1 -1}
}
# the rows of the instances (u_*) of the hierarchical report: Total LUTs,
# logic LUTs, LUT RAM, flip-flops (columns 3 to 5 and 7)
proc inst_rows {} {
    set rows {}
    foreach line [split [report_utilization -hierarchical -return_string] "\n"] {
        set f [split $line "|"]
        if {[llength $f] < 9} continue
        set inst [string trim [lindex $f 1]]
        if {![string match "u_*" $inst]} continue
        lappend rows [format "  %-24s %-20s %6s LUTs (%s logic + %s LUT RAM), %s FF" \
                          [string range [lindex $f 1] 1 end] [string trim [lindex $f 2]] \
                          [string trim [lindex $f 3]] [string trim [lindex $f 4]] \
                          [string trim [lindex $f 5]] [string trim [lindex $f 7]]]
    }
    return $rows
}
set n_lut  [count {PRIMITIVE_GROUP == LUT}]
set n_ff   [count {PRIMITIVE_GROUP == FLOP_LATCH}]
set n_dsp  [count {REF_NAME =~ DSP48*}]
set n_lram [count {REF_NAME =~ RAM32* || REF_NAME =~ RAM64* || REF_NAME =~ RAM128* || REF_NAME =~ RAM256*}]
# block RAM in tiles (a RAMB36 is one, a RAMB18 half)
set n_bram [expr {[count {REF_NAME =~ RAMB36*}] + 0.5 * [count {REF_NAME =~ RAMB18*}]}]
lassign [slice_luts] s_tot s_log s_ram
set synth_msg [format "after synthesis: %d LUTs (%d logic + %d LUT RAM; %d LUT cells), %d FF, %d DSP, %d LUT RAM cells, %.1f BRAM tiles" \
                   $s_tot $s_log $s_ram $n_lut $n_ff $n_dsp $n_lram $n_bram]
puts "INFO: $synth_msg"

set fh [open $outdir/summary.txt w]
puts $fh "$top $gens  (period $period ns, I/O delay $io_dly ns each side on the ports)"
puts $fh $synth_msg

if {$impl} {
    opt_design
    place_design
    phys_opt_design
    route_design
    write_checkpoint -force $outdir/post_route.dcp
    report_utilization -hierarchical -file $outdir/utilization.rpt
    report_timing_summary -file $outdir/timing_summary.rpt
    report_timing -max_paths 10 -nworst 1 -path_type full -from [all_registers] -to [all_registers] \
        -file $outdir/timing_reg2reg.rpt
    set wns [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]]
    set r2r [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup \
                                     -from [all_registers] -to [all_registers]]]
    set p   [get_timing_paths -max_paths 1 -nworst 1 -setup -from [all_registers] -to [all_registers]]
    set lv  [get_property LOGIC_LEVELS $p]
    set n_lut [count {PRIMITIVE_GROUP == LUT}]
    lassign [slice_luts] s_tot s_log s_ram
    set impl_msg [format "after place and route: %d LUTs (%d logic + %d LUT RAM; %d LUT cells), WNS %.3f ns, register to register %.3f ns (%d logic levels)" \
                      $s_tot $s_log $s_ram $n_lut $wns $r2r $lv]
    puts "INFO: $impl_msg"
    puts $fh $impl_msg
    # OOC_FE: the worst path into each stage of D1 (Plan/OOC.md 26.8), also
    # those that are not among the ten worst: the fetch buffer's loop (into
    # its head pointer and head parcel), D1a (into R and the skid), D1b
    # (into the group register's decoded fields); full paths in timing_d1.rpt
    if {$top eq "OOC_FE"} {
        set d1 [list loop {*u_fbuf/hb_reg* *u_fbuf/hoff_reg*} \
                     D1a  {*u_front/r_*_reg* *u_front/s_*_reg*} \
                     D1b  {*u_front/g_d_reg*}]
        file delete -force $outdir/timing_d1.rpt
        foreach {name pats} $d1 {
            set cells {}
            foreach pt $pats { lappend cells {*}[get_cells -quiet -hierarchical -filter "IS_SEQUENTIAL && NAME =~ $pt"] }
            if {[llength $cells] == 0} { puts $fh "  $name: no cells"; continue }
            set p [get_timing_paths -max_paths 1 -nworst 1 -setup -from [all_registers] -to $cells]
            puts $fh [format "  %-4s worst %.3f ns (%d logic levels), from %s to %s" $name \
                          [get_property SLACK $p] [get_property LOGIC_LEVELS $p] \
                          [get_property STARTPOINT_PIN $p] [get_property ENDPOINT_PIN $p]]
            report_timing -max_paths 3 -nworst 1 -path_type full -from [all_registers] -to $cells \
                -name $name -append -file $outdir/timing_d1.rpt
        }
    }
    # OOC_SCHED: the worst path of each class (report_sched.tcl)
    if {$top eq "OOC_SCHED"} {
        source report_sched.tcl
        sched_classes $fh $outdir
    }
    # OOC_EXU: the worst path of each class (report_exu.tcl)
    if {$top eq "OOC_EXU"} {
        source report_exu.tcl
        exu_classes $fh $outdir
    }
    # OOC_UBTB2: the worst path of each class (report_ubtb.tcl)
    if {$top eq "OOC_FE2"} {
        source report_fe2.tcl
        fe2_classes $fh $outdir
    }
    if {$top eq "OOC_REN3"} {
        source report_ren3.tcl
        ren3_classes $fh $outdir
    }
    if {$top eq "OOC_FE3"} {
        source report_fe3.tcl
        fe3_classes $fh $outdir
    }
    if {$top eq "OOC_LSU3"} {
        source report_lsu3.tcl
        lsu3_classes $fh $outdir
    }
    if {$top eq "OOC_EXU2"} {
        source report_exu2.tcl
        exu2_classes $fh $outdir
    }
    if {$top eq "OOC_IQ2"} {
        source report_iq2.tcl
        iq2_classes $fh $outdir
    }
    if {$top eq "OOC_FBUF2"} {
        source report_fbuf2.tcl
        fbuf2_classes $fh $outdir
    }
    if {$top eq "OOC_RENAME2"} {
        source report_rename2.tcl
        rename2_classes $fh $outdir
    }
    if {$top eq "OOC_LSU2"} {
        source report_lsu2.tcl
        lsu2_classes $fh $outdir
    }
    if {$top eq "OOC_UBTB2"} {
        source report_ubtb.tcl
        ubtb_classes $fh $outdir
    }
    # OOO_CPU: the worst paths between flip-flops, one per endpoint (B7:
    # which blocks they join)
    if {$top eq "OOO_CPU"} {
        report_timing -max_paths 100 -nworst 1 -unique_pins -path_type full -from [all_registers] -to [all_registers] \
            -file $outdir/timing_paths.rpt
        puts $fh "the worst paths between flip-flops (one per endpoint):"
        foreach p [get_timing_paths -max_paths 20 -nworst 1 -unique_pins -setup -from [all_registers] -to [all_registers]] {
            puts $fh [format "  %7.3f ns %2d levels  %s -> %s" [get_property SLACK $p] [get_property LOGIC_LEVELS $p] \
                          [get_property STARTPOINT_PIN $p] [get_property ENDPOINT_PIN $p]]
        }
        # by block (Plan/OOC.md 27.3: the 100 worst all began at one register): the worst path into and out of
        # the flip-flops of each instance, so that the classes behind the worst one show
        puts $fh "the worst path into / out of each block's flip-flops:"
        # (the failing ones in full in timing_blocks.rpt: Plan/OOC.md 29.41, the 100 worst all in two classes)
        file delete -force $outdir/timing_blocks.rpt
        set insts [concat [get_cells -quiet u_core/u_*] [get_cells -quiet u_core/g_alu*] [get_cells -quiet u_core/u_front/u_*] \
                          [get_cells -quiet u_dc] [get_cells -quiet u_dcad]]
        foreach inst $insts {
            set ff [get_cells -quiet -hierarchical -filter "IS_SEQUENTIAL && NAME =~ $inst/*"]
            if {[llength $ff] == 0} continue
            set pi [get_timing_paths -quiet -max_paths 1 -nworst 1 -setup -from [all_registers] -to $ff]
            set po [get_timing_paths -quiet -max_paths 1 -nworst 1 -setup -from $ff -to [all_registers]]
            if {[llength $pi] == 0 || [llength $po] == 0} continue
            puts $fh [format "  %-24s in %7.3f ns (%2d levels, from %s)  out %7.3f ns (%2d levels, to %s)" $inst \
                          [get_property SLACK $pi] [get_property LOGIC_LEVELS $pi] [get_property STARTPOINT_PIN $pi] \
                          [get_property SLACK $po] [get_property LOGIC_LEVELS $po] [get_property ENDPOINT_PIN $po]]
            foreach q [list $pi $po] {
                if {[get_property SLACK $q] < 0} {
                    report_timing -of_objects $q -path_type full -file $outdir/timing_blocks.rpt -append
                }
            }
        }
    }
}
set rows [inst_rows]
if {[llength $rows] > 1} {
    if {$impl} { set when "after place and route" } else { set when "after synthesis" }
    puts $fh "instances ($when):"
    foreach r $rows { puts $fh $r }
}
close $fh
