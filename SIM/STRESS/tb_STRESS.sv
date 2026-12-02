//---------------------------------------------------------------------------
// tb_STRESS.sv : CPU_TOP with the core's memory traffic and DMA at once, a
//                hang counted (LitexSystem/docs/BRINGUP.md 44, Plan/OOC.md 29.123);
//                (for Verilator only, --timing)
//
//   CPU_TOP's memory bus     -> MEM_LAT at 0x8000_0000 (8 MB, random latency LAT_MIN
//                               to LAT_MAX, as the board's DDR3), stress_prog.hex in it
//   CPU_TOP's peripheral bus -> AXIL_RAM at 0x1200_0000 (SIM/OCD's): the program's
//                               progress (word 0), a failure (words 1, 2), its rounds (3)
//   CPU_TOP's DMA port       <- this bench: random DMA in blocks of 8 to 64 words (the
//                               SD card's DMA writes 512-byte blocks), a word every 0 to
//                               DGAP cycles, a block every 0 to BGAP cycles:
//       reads of region A, the lines the core streams through (coherent reads, nothing
//         checked: the core is writing them)
//       writes to region B (0x8040_0000, 512 KB, the bench's own: the same D$ sets as
//         A), every word kept in a shadow, some with partial strobes
//       reads of region B, checked against the shadow
//       writes to region C (0x8048_0000, 64 KB), which the core reads at the same time
//         (its values not checked)
// A run ends with PASS after CYCLES cycles, or FAIL: the program found a wrong word, a
// DMA read of B came back wrong, or the progress stood still for HANG cycles (the
// freeze: the ROB's head, its state and OOO_DMISS2's state are printed), or the ROB's
// head stood still for STALL cycles (a miss takes a few hundred at most; an interrupt
// would flush a load stuck at the head, so a stall is seen before it is a hang).
//   +seed=<n> +cycles=<n> +hang=<n> +stall=<n> +dma=0 (no DMA: the core alone)
//---------------------------------------------------------------------------
`timescale 1ns/1ps
module tb_STRESS
    #(parameter int REC_TH = 16);     // OOO_CPU's stall recorder: its freeze (run_stress.sh's REC_TH)
    localparam int PAW = 40;
    localparam logic [PAW-1:0] A_BASE = 40'h00_8020_0000, B_BASE = 40'h00_8040_0000, C_BASE = 40'h00_8048_0000;
    localparam int C_WORDS = 64 * 1024 / 8;
    localparam int A_WORDS = 384 * 1024 / 8, B_WORDS = 512 * 1024 / 8;
    logic clk = 1'b0;
    always #10 clk = ~clk;
    logic [7:0] por = '0;
    always_ff @(posedge clk) if (!(&por)) por <= por + 1'b1;
    wire rst_n = &por;

    int unsigned seed = 1, cycles = 20_000_000, hang = 2_000_000, stall = 3000, dma_on = 1, dgap = 16, bgap = 400, ticks = 200;
    initial begin
        void'($value$plusargs("seed=%d", seed));
        void'($value$plusargs("cycles=%d", cycles));
        void'($value$plusargs("hang=%d", hang));
        void'($value$plusargs("stall=%d", stall));
        void'($value$plusargs("dma=%d", dma_on));
        void'($value$plusargs("dgap=%d", dgap));
        void'($value$plusargs("bgap=%d", bgap));
        void'($value$plusargs("ticks=%d", ticks));   // the program's timer interval (run_stress.sh's TICKS)
        $display("[tb_STRESS] seed %0d, %0d cycles, hang after %0d, DMA %0s (word gap 0..%0d, block gap 0..%0d)",
                 seed, cycles, hang, dma_on ? "on" : "off", dgap, bgap);
    end

    logic [3:0]     awid, arid;
    logic [PAW-1:0] awaddr, araddr;
    logic [7:0]     awlen, arlen, wstrb;
    logic [2:0]     awsize, arsize;
    logic [1:0]     awburst, arburst, bresp, rresp;
    logic           awvalid, awready, wlast, wvalid, wready, bvalid, bready, arvalid, arready, rlast, rvalid, rready;
    logic [63:0]    wdata, rdata;
    logic [PAW-1:0] l_awaddr, l_araddr;
    logic           l_awvalid, l_awready, l_wvalid, l_wready, l_bvalid, l_bready, l_arvalid, l_arready, l_rvalid, l_rready;
    logic [63:0]    l_wdata, l_rdata;
    logic [7:0]     l_wstrb;
    logic [1:0]     l_bresp, l_rresp;
    logic [PAW-1:0] d_awaddr = '0, d_araddr = '0;
    logic           d_awvalid = 0, d_awready, d_wvalid = 0, d_wready, d_bvalid, d_bready = 0;
    logic           d_arvalid = 0, d_arready, d_rvalid, d_rready = 0;
    logic [63:0]    d_wdata = '0, d_rdata;
    logic [7:0]     d_wstrb = '0;
    logic [1:0]     d_bresp, d_rresp;

    /* verilator lint_off PINCONNECTEMPTY */
    CPU_TOP #(.RESET_VECTOR(64'h8000_0000), .CLINT_TICK_DIV(100), .REC(1'b1), .REC_TH(REC_TH)) u_top
        (.clk(clk), .rst_dbg_n(rst_n), .rst_n(rst_n), .ndmreset(), .irq_src('0),
         .jtag_tck(1'b0), .jtag_tms_i(1'b1), .jtag_tms_o(), .jtag_tms_oe(), .jtag_tdi(1'b0), .jtag_tdo(), .jtag_tdo_oe(),
         .jtag_trst_n(1'b1), .cjtag_en(1'b0), .cjtag_online(), .dbg_auth_en(1'b0), .dbg_auth_key(32'h0),
         .dbg_halted(), .dbg_running(), .dbg_dmactive(),
         .m_axi4_awid(awid), .m_axi4_awaddr(awaddr), .m_axi4_awlen(awlen), .m_axi4_awsize(awsize),
         .m_axi4_awburst(awburst), .m_axi4_awvalid(awvalid), .m_axi4_awready(awready), .m_axi4_wdata(wdata),
         .m_axi4_wstrb(wstrb), .m_axi4_wlast(wlast), .m_axi4_wvalid(wvalid), .m_axi4_wready(wready),
         .m_axi4_bresp(bresp), .m_axi4_bvalid(bvalid), .m_axi4_bready(bready), .m_axi4_arid(arid),
         .m_axi4_araddr(araddr), .m_axi4_arlen(arlen), .m_axi4_arsize(arsize), .m_axi4_arburst(arburst),
         .m_axi4_arvalid(arvalid), .m_axi4_arready(arready), .m_axi4_rdata(rdata), .m_axi4_rresp(rresp),
         .m_axi4_rlast(rlast), .m_axi4_rvalid(rvalid), .m_axi4_rready(rready),
         .m_axil_awaddr(l_awaddr), .m_axil_awvalid(l_awvalid), .m_axil_awready(l_awready), .m_axil_wdata(l_wdata),
         .m_axil_wstrb(l_wstrb), .m_axil_wvalid(l_wvalid), .m_axil_wready(l_wready), .m_axil_bresp(l_bresp),
         .m_axil_bvalid(l_bvalid), .m_axil_bready(l_bready), .m_axil_araddr(l_araddr), .m_axil_arvalid(l_arvalid),
         .m_axil_arready(l_arready), .m_axil_rdata(l_rdata), .m_axil_rresp(l_rresp), .m_axil_rvalid(l_rvalid),
         .m_axil_rready(l_rready),
         .s_dma_awaddr(d_awaddr), .s_dma_awvalid(d_awvalid), .s_dma_awready(d_awready), .s_dma_wdata(d_wdata),
         .s_dma_wstrb(d_wstrb), .s_dma_wvalid(d_wvalid), .s_dma_wready(d_wready), .s_dma_bresp(d_bresp),
         .s_dma_bvalid(d_bvalid), .s_dma_bready(d_bready), .s_dma_araddr(d_araddr), .s_dma_arvalid(d_arvalid),
         .s_dma_arready(d_arready), .s_dma_rdata(d_rdata), .s_dma_rresp(d_rresp), .s_dma_rvalid(d_rvalid),
         .s_dma_rready(d_rready));
    MEM_LAT #(.ID_WIDTH(4), .ADDR_WIDTH(PAW), .DEPTH(1 << 20), .BASE_ADDR(40'h00_8000_0000)) u_mem
        (.clk(clk), .rst_n(rst_n), .seed(seed),
         .awid(awid), .awaddr(awaddr), .awlen(awlen), .awsize(awsize), .awburst(awburst), .awvalid(awvalid),
         .awready(awready), .wdata(wdata), .wstrb(wstrb), .wlast(wlast), .wvalid(wvalid), .wready(wready),
         .bid(), .bresp(bresp), .bvalid(bvalid), .bready(bready),
         .arid(arid), .araddr(araddr), .arlen(arlen), .arsize(arsize), .arburst(arburst), .arvalid(arvalid),
         .arready(arready), .rid(), .rdata(rdata), .rresp(rresp), .rlast(rlast), .rvalid(rvalid), .rready(rready));
    /* verilator lint_on PINCONNECTEMPTY */
    AXIL_RAM #(.ADDR_WIDTH(PAW), .DEPTH(512), .BASE_ADDR(40'h00_1200_0000)) u_pram
        (.clk(clk), .rst_n(rst_n),
         .awaddr(l_awaddr), .awprot(3'd0), .awvalid(l_awvalid), .awready(l_awready),
         .wdata(l_wdata), .wstrb(l_wstrb), .wvalid(l_wvalid), .wready(l_wready),
         .bresp(l_bresp), .bvalid(l_bvalid), .bready(l_bready),
         .araddr(l_araddr), .arprot(3'd0), .arvalid(l_arvalid), .arready(l_arready),
         .rdata(l_rdata), .rresp(l_rresp), .rvalid(l_rvalid), .rready(l_rready));

    initial begin
        logic [63:0] img [0:65535];          // up to 512 KB (gen_code.py's footprint, about 280 KB)
        for (int i = 0; i < 65536; i++) img[i] = 64'h0;
        $readmemh("stress_prog.hex", img);   // (obj/, where it runs)
        #1;
        for (int i = 0; i < (1 << 20); i++) u_mem.mem[i] = 64'h0;      // (the program's .bss and counters start at 0)
        for (int i = 0; i < 65536; i++) u_mem.mem[i] = img[i];
        for (int i = 0; i < 16; i++) u_pram.mem[i] = 64'h0;                                 // (the program's report)
        for (int i = 16; i < 512; i++) u_pram.mem[i] = 64'(i) * 64'h0101_0101_0101_0101;
    end

    // ---- DMA
    int unsigned rng;
    function automatic int unsigned rnd(input int unsigned n);
        rng = rng * 32'd1103515245 + 32'd12345;
        return n == 0 ? 0 : (rng >> 7) % n;
    endfunction
    logic [63:0] shadow [0:B_WORDS-1];
    logic        known  [0:B_WORDS-1];
    int fails = 0, n_wr = 0, n_rd_a = 0, n_rd_b = 0, n_chk = 0;
    task automatic dma_write(input logic [PAW-1:0] a, input logic [63:0] d, input logic [7:0] s);
        @(negedge clk);
        d_awaddr = a; d_wdata = d; d_wstrb = s; d_awvalid = 1; d_wvalid = 1;
        do @(posedge clk); while (!d_awready);
        @(negedge clk); d_awvalid = 0; d_wvalid = 0; d_bready = 1;
        while (!d_bvalid) @(negedge clk);
        if (d_bresp != 2'b00) begin $display("[tb_STRESS] FAIL: DMA write 0x%010x answered %0d", a, d_bresp); fails++; end
        @(posedge clk); @(negedge clk); d_bready = 0;
    endtask
    task automatic dma_read(input logic [PAW-1:0] a, output logic [63:0] d);
        @(negedge clk);
        d_araddr = a; d_arvalid = 1;
        do @(posedge clk); while (!d_arready);
        @(negedge clk); d_arvalid = 0; d_rready = 1;
        while (!d_rvalid) @(negedge clk);
        d = d_rdata;
        if (d_rresp != 2'b00) begin $display("[tb_STRESS] FAIL: DMA read 0x%010x answered %0d", a, d_rresp); fails++; end
        @(posedge clk); @(negedge clk); d_rready = 0;
    endtask
    initial begin
        logic [63:0] d, m;
        int unsigned w, len;
        logic [7:0] s;
        for (int i = 0; i < B_WORDS; i++) known[i] = 1'b0;
        rng = seed * 32'd2654435761 + 32'd7;
        wait (rst_n === 1'b1);
        repeat (2000) @(posedge clk);
        while (dma_on) begin
            len = 8 << rnd(4);                          // 8, 16, 32, 64 words
            case (rnd(12))
                0, 1, 2, 3: begin                       // write a block of B
                    w = rnd(B_WORDS / len) * len;
                    for (int k = 0; k < len; k++) begin
                        d = {rng, 32'(w + k)} ^ 64'(seed);  void'(rnd(1));
                        s = rnd(8) == 0 ? 8'(rnd(256)) : 8'hff;
                        dma_write(B_BASE + 40'((w + k) * 8), d, s);
                        m = known[w + k] ? shadow[w + k] : 64'h0;
                        for (int b = 0; b < 8; b++) if (s[b]) m[8*b +: 8] = d[8*b +: 8];
                        if (known[w + k] || s == 8'hff) begin shadow[w + k] = m; known[w + k] = 1'b1; end
                        n_wr++;
                        repeat (rnd(dgap + 1)) @(posedge clk);
                    end
                end
                4, 5, 6, 7: begin                       // read a block of A, the core's lines
                    w = rnd(A_WORDS / len) * len;
                    for (int k = 0; k < len; k++) begin
                        dma_read(A_BASE + 40'((w + k) * 8), d); n_rd_a++;
                        repeat (rnd(dgap + 1)) @(posedge clk);
                    end
                end
                10, 11: begin                           // write a block of C, which the core reads
                    w = rnd(C_WORDS / len) * len;
                    for (int k = 0; k < len; k++) begin
                        dma_write(C_BASE + 40'((w + k) * 8), {rng, 32'(w + k)}, rnd(8) == 0 ? 8'(rnd(256)) : 8'hff);
                        void'(rnd(1)); n_wr++;
                        repeat (rnd(dgap + 1)) @(posedge clk);
                    end
                end
                default: begin                          // read a block of B, checked
                    w = rnd(B_WORDS / len) * len;
                    for (int k = 0; k < len; k++) begin
                        dma_read(B_BASE + 40'((w + k) * 8), d); n_rd_b++;
                        if (known[w + k]) begin
                            n_chk++;
                            if (d !== shadow[w + k]) begin
                                $display("[tb_STRESS] FAIL: DMA read of 0x%010x: 0x%016x, written 0x%016x",
                                         B_BASE + 40'((w + k) * 8), d, shadow[w + k]);
                                fails++;
                            end
                        end
                        repeat (rnd(dgap + 1)) @(posedge clk);
                    end
                end
            endcase
            repeat (rnd(bgap + 1)) @(posedge clk);
        end
    end

    // ---- +trace=<n>: the first n transactions of the memory bus (the bench's own check)
    int unsigned trace = 0, n_tr = 0;
    initial void'($value$plusargs("trace=%d", trace));
    always_ff @(posedge clk) if (n_tr < trace) begin
        if (arvalid && arready) begin $display("[tb_STRESS] %0d AR 0x%010x len %0d", cyc, araddr, arlen); n_tr <= n_tr + 1; end
        if (rvalid && rready)   $display("[tb_STRESS] %0d  R 0x%016x last %0d resp %0d", cyc, rdata, rlast, rresp);
        if (awvalid && awready) begin $display("[tb_STRESS] %0d AW 0x%010x len %0d", cyc, awaddr, awlen); n_tr <= n_tr + 1; end
        if (l_arvalid && l_arready) $display("[tb_STRESS] %0d peripheral AR 0x%010x", cyc, l_araddr);
        if (l_awvalid && l_awready) $display("[tb_STRESS] %0d peripheral AW 0x%010x", cyc, l_awaddr);
    end

    // ---- the device loads followed (LitexSystem/docs/BRINGUP.md 45): each access's LQ entry and address, each
    // answer, each try that takes uc_q (port 0's M with m_ucd: its LQ entry and, in W, its address), each flush
    // and interrupt; the last 48 printed when a try takes an answer that was not its own access's
    string ev_ring [48];
    int    ev_n = 0;
    logic [3:0]      ucd_lq;  logic [PAW-1:0] ucd_a;  logic ucd_w = 1'b0;   // a try taking uc_q, now in W
    logic [3:0]      acc_lq;  logic [PAW-1:0] acc_a;                          // the last access asked for
    int              mism = 0;
    task automatic ev(input string t);
        ev_ring[ev_n % 48] = $sformatf("%0d %s", cyc, t); ev_n++;
    endtask
    always_ff @(posedge clk) begin
        if (u_top.u_cpu.u_core.u_lsu.uc_ld_go) begin
            acc_lq <= u_top.u_cpu.u_core.u_lsu.uc_ld_lq; acc_a <= u_top.u_cpu.u_core.u_lsu.uc_ld_a;
            ev($sformatf("ask   lq %0d addr 0x%010x", u_top.u_cpu.u_core.u_lsu.uc_ld_lq, u_top.u_cpu.u_core.u_lsu.uc_ld_a));
        end
        if (u_top.u_cpu.u_core.u_lsu.uc_done && u_top.u_cpu.u_core.u_lsu.uc_is_ld)
            ev($sformatf("answer lq %0d data 0x%016x", u_top.u_cpu.u_core.u_lsu.uc_lq, u_top.u_cpu.u_core.u_lsu.uc_rdata));
        if (u_top.u_cpu.u_core.u_lsu.flush_all) ev("flush_all");
        if (u_top.u_cpu.u_core.csr_int) ev("interrupt taken");
        ucd_w <= u_top.u_cpu.u_core.u_lsu.g_port[0].m_ucd && u_top.u_cpu.u_core.u_lsu.g_port[0].m_live;
        if (ucd_w) begin
            ev($sformatf("take  lq %0d addr 0x%010x (w_v %0d)", u_top.u_cpu.u_core.u_lsu.g_port[0].w_lq,
                         u_top.u_cpu.u_core.u_lsu.g_port[0].w_a, u_top.u_cpu.u_core.u_lsu.g_port[0].w_v));
            if (u_top.u_cpu.u_core.u_lsu.g_port[0].w_a != acc_a && mism < 3) begin
                mism++;
                $display("[tb_STRESS] at cycle %0d a try took uc_q for 0x%010x (lq %0d), the access was 0x%010x (lq %0d); the events before:",
                         cyc, u_top.u_cpu.u_core.u_lsu.g_port[0].w_a, u_top.u_cpu.u_core.u_lsu.g_port[0].w_lq, acc_a, acc_lq);
                for (int i = (ev_n > 48 ? ev_n - 48 : 0); i < ev_n; i++) $display("[tb_STRESS]   %s", ev_ring[i % 48]);
            end
        end
    end

    // ---- the end: the program's failure, a hang, or the cycles run
    longint cyc = 0, last_change = 0, head_since = 0, worst = 0;
    logic [63:0] last_prog = '0;
    logic [4:0]  last_head = '0;
    logic        stalled = 1'b0;
    always_ff @(posedge clk) begin
        cyc <= cyc + 1;
        if (u_pram.mem[0] != last_prog) begin last_prog <= u_pram.mem[0]; last_change <= cyc; end
        if (!u_top.u_cpu.u_core.u_rob.head_valid || u_top.u_cpu.u_core.u_rob.head_rob != last_head) begin
            last_head <= u_top.u_cpu.u_core.u_rob.head_rob; head_since <= cyc;
        end else begin
            if (cyc - head_since > worst) worst <= cyc - head_since;
            if (!stalled && cyc - head_since == longint'(stall)) begin
                stalled <= 1'b1;
                $display("[tb_STRESS] FAIL at cycle %0d: STALL, the ROB's head (%0d, mem %0d, ns %0d) has stood since cycle %0d; OOO_DMISS2 state %0d",
                         cyc, u_top.u_cpu.u_core.u_rob.head_rob, u_top.u_cpu.u_core.u_rob.head_mem,
                         u_top.u_cpu.u_core.u_rob.head_ns, head_since, u_top.u_cpu.u_dmiss.st);
            end
        end
    end
    initial begin
        wait (rst_n === 1'b1);
        forever begin
            repeat (10000) @(posedge clk);
            if (u_pram.mem[1] != 64'h0) begin
                $display("[tb_STRESS] FAIL at cycle %0d: the program read 0x%016x at 0x%010x",
                         cyc, u_pram.mem[2], u_pram.mem[1]);
                fails++; finish();
            end
            if (stalled) fails++;
            // the trap handler's count (an uncached load and store of word 4): one in ticks x 100 cycles
            if (u_pram.mem[4] > 64'(cyc / (ticks * 50) + 10)) begin
                $display("[tb_STRESS] FAIL at cycle %0d: the interrupt count is %0d (an uncached load took another's answer)",
                         cyc, u_pram.mem[4]);
                fails++;
            end
            if (fails != 0) finish();
            if (cyc - last_change > longint'(hang)) begin
                $display("[tb_STRESS] FAIL at cycle %0d: HANG, the progress (%0d) has stood still since cycle %0d",
                         cyc, last_prog, last_change);
                $display("[tb_STRESS]   ROB head %0d valid %0d mem %0d ns %0d; OOO_DMISS2 state %0d",
                         u_top.u_cpu.u_core.u_rob.head_rob, u_top.u_cpu.u_core.u_rob.head_valid,
                         u_top.u_cpu.u_core.u_rob.head_mem, u_top.u_cpu.u_core.u_rob.head_ns,
                         u_top.u_cpu.u_dmiss.st);
                fails++; finish();
            end
            if (cyc >= longint'(cycles)) finish();
        end
    end
    // ---- a walk's ask dropped (OOO_PTW busy: the LSU's ask is one cycle) waits for an event, and the walk's end was
    // one only with an answer (tlb_done): a walk that ended with none (cancelled, S_DROP's read in) left the asker to
    // whatever came next, and on the board nothing did (LitexSystem/docs/BRINGUP.md 52). Checked: after an ask
    // dropped, the walker back to idle with no answer is an event for the LSU in that cycle or the next (OOO_PTW's
    // ended); counted, a failure when not (whether or not something else came later to save it)
    int n_wend = 0, n_wlost = 0;
    logic w_drp = 1'b0, w_busy_q = 1'b0, w_done_q = 1'b0, w_ev_q = 1'b0;
    always_ff @(posedge clk) begin
        w_busy_q <= u_top.u_cpu.u_core.w_busy;
        w_done_q <= u_top.u_cpu.u_core.w_done;
        w_ev_q   <= u_top.u_cpu.u_core.u_lsu.ev;
        if (u_top.u_cpu.u_core.w_req && u_top.u_cpu.u_core.w_busy) w_drp <= 1'b1;
        if (w_busy_q && !u_top.u_cpu.u_core.w_busy && cyc > 100) begin        // the first idle cycle
            if (w_drp && !w_done_q) begin
                n_wend <= n_wend + 1;
                if (!w_ev_q && !u_top.u_cpu.u_core.u_lsu.ev) begin
                    n_wlost <= n_wlost + 1;
                    if (n_wlost < 4) $display("[tb_STRESS] cycle %0d: a walk ended with no answer after an ask was dropped, and no event", cyc);
                    fails++;
                end
            end
            w_drp <= 1'b0;
        end
    end

    // ---- the stall recorder (OOO_REC, LitexSystem/docs/BRINGUP.md 50): its freezes counted; the first one dumped as
    // the debugger reads it (hang_dpc.tcl's lines, for LitexSystem/scripts/rec_decode.py), from its registers
    int n_frz = 0;
    logic frz_q = 1'b0;
    always_ff @(posedge clk) begin
        frz_q <= u_top.u_cpu.g_rec.u_rec.frozen;
        if (u_top.u_cpu.g_rec.u_rec.frozen && !frz_q && cyc > 100) begin      // (not the random start before the reset)
            n_frz <= n_frz + 1;
            $display("[tb_STRESS] the recorder froze at cycle %0d (the ROB's head still since its cycle %0d)", cyc,
                     u_top.u_cpu.g_rec.u_rec.mcyc);
            if (n_frz == 0) rec_dump();
        end
    end
    task automatic rec_dump();
        $display("REC STATUS 0x%08x", {8'h5c, u_top.u_cpu.g_rec.u_rec.frozen, u_top.u_cpu.g_rec.u_rec.wrapped, 6'(REC_TH),
                                       16'(u_top.u_cpu.g_rec.u_rec.wp)});
        $display("REC CYCLE 0x%08x", u_top.u_cpu.g_rec.u_rec.cyc);
        $display("REC FCYC 0x%08x", u_top.u_cpu.g_rec.u_rec.fcyc);
        $display("REC MCYC 0x%08x", u_top.u_cpu.g_rec.u_rec.mcyc);
        $display("REC CONF 0x%08x", 32'h0938_1010);
        for (int i = 0; i < 512; i++) begin
            logic [95:0] e;
            e = 96'(u_top.u_cpu.g_rec.u_rec.ring[i]);
            $display("REC W %0d 0x%08x", 4 * i, e[31:0]);
            $display("REC W %0d 0x%08x", 4 * i + 1, e[63:32]);
            $display("REC W %0d 0x%08x", 4 * i + 2, e[95:64]);
        end
        for (int i = 0; i < 16; i++)
            $display("REC W %0d 0x%08x", 2048 + i, u_top.u_cpu.g_rec.u_rec.st_q[32 * i +: 32]);
    endtask
    task automatic finish();
        $display("[tb_STRESS] %0d cycles: rounds %0d, progress %0d, interrupts %0d, the head's longest stand %0d; DMA: %0d writes, %0d reads of A, %0d reads of B (%0d checked)",
                 cyc, u_pram.mem[3], last_prog, u_pram.mem[4], worst, n_wr, n_rd_a, n_rd_b, n_chk);
        $display("[tb_STRESS] the recorder froze %0d times (REC_TH %0d)", n_frz, REC_TH);
        $display("[tb_STRESS] walks ended with no answer after an ask was dropped: %0d, with no event for the LSU: %0d", n_wend, n_wlost);
        $display("[tb_STRESS] %s (%0d failures)", fails == 0 ? "PASS" : "FAIL", fails);
        $finish;
    endtask
endmodule
