//---------------------------------------------------------------------------
// OOO_REC.sv
//
// The stall recorder (LitexSystem/docs/BRINGUP.md 50): what the memory side did
// before the ROB's head stopped, kept on the chip and read through the Debug
// Module without halting the hart. On the board a cacheable load stood at the
// ROB's head until a halt request (BRINGUP 44, 49), and the halt washes away the
// state that kept it there; the simulation does not reach the board's rate.
//
//   the ring    DEPTH entries of {the cycle's low TB bits, the event word ev},
//               one written in each cycle with a bit of ev[LW-1:0] set (the
//               memory side's events; the bits above go along), in block RAM.
//               From the head's last move on, at most DEPTH / 2 entries are
//               written: a stall's events (a load tried again and again) leave
//               the half before it, and its start, in the ring.
//   the freeze  the head still for 2^TH cycles while stall says it may stall
//               (the ROB not empty, a load or a store at its head, not in debug
//               mode), or the debugger's request: the ring stops, the state st
//               is latched with the cycle (fcyc) and the cycle of the head's
//               last move (mcyc). Until the debugger re-arms it.
//
// The Debug Module's custom registers 0x70 .. 0x7f (DBG_TOP: req a pulse, an
// address's low 4 bits; rdata read in the request's cycle, from registers):
//
//   0x70 STATUS  r: {8'h5c, frozen, wrapped, TH (6 bits), wp (16 bits)}
//                w: bit 0 re-arm (frozen, wp, wrapped cleared), bit 1 freeze now
//   0x71 INDEX   rw: the word DATA reads; DEPTH x 4 the ring's words (an entry's
//                bits 31:0, 63:32, the rest, 0), then SW / 32 the state's
//   0x72 DATA    r: the word at INDEX; INDEX goes on by one
//   0x73 CYCLE   r: the cycle counter, 32 bits
//   0x74 FCYC    r: the cycle of the freeze
//   0x75 MCYC    r: the cycle of the head's last move before the freeze (followed while frozen too, so
//                that a freeze right after a re-arm, the stall going on, has its true start)
//   0x76 CONF    r: {log2 DEPTH, EW, SW / 32, TB} (8 bits each)
//
// The ring's word comes from a register read a cycle after INDEX changes; the
// debugger's next access is hundreds of cycles later.
//---------------------------------------------------------------------------

`timescale 1ns/1ps

module OOO_REC
    #(
        parameter int EW    = 56,       // the event word
        parameter int LW    = 48,       // ... its low bits that write an entry (the rest go along)
        parameter int TB    = 16,       // the cycle's low bits in an entry (EW + TB <= 96)
        parameter int SW    = 512,      // the state latched at the freeze, a multiple of 32
        parameter int DEPTH = 512,
        parameter int TH    = 16        // the freeze after 2^TH cycles of the head still
    )
    (
        input  logic          clk,
        input  logic          rst_n,
        input  logic [EW-1:0] ev,
        input  logic [LW-1:0] ev_wr,     // the bits of ev that write an entry (valid flags, not fields)
        input  logic          move,      // the ROB's head moves now (a commit, a flush)
        input  logic          stall,     // the head may stall now
        input  logic [SW-1:0] st,
        input  logic          req,       // the DM's access to 0x70 .. 0x7f (a pulse)
        input  logic          wr,
        input  logic [3:0]    addr,
        /* verilator lint_off UNUSEDSIGNAL */     // (INDEX's 16 bits, STATUS's 2)
        input  logic [31:0]   wdata,
        /* verilator lint_on UNUSEDSIGNAL */
        output logic [31:0]   rdata
    );

    localparam int AW = $clog2(DEPTH);
    localparam int NS = SW / 32;
    localparam int RW = EW + TB;

    logic [31:0]   cyc, fcyc, mcyc, mlive;
    logic [TH:0]   scnt;
    logic [AW:0]   nsince;            // entries since the head's last move
    logic [AW-1:0] wp;
    logic          wrapped, frozen;
    logic [SW-1:0] st_q;
    logic [AW-1:0] ridx;              // the ring's entry INDEX names
    logic [15:0]   idx;
    logic          wen, frz;
    // the inputs through flip-flops first: the event word comes from W's and the recoveries' late signals, and the
    // ring's block RAM wants its data early (its entries and cycles are all a cycle later, alike)
    logic [EW-1:0] ev_q;
    logic          any_q, move_q, stall_q;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            any_q <= 1'b0; move_q <= 1'b0; stall_q <= 1'b0;
        end else begin
            any_q <= ev_wr != '0; move_q <= move; stall_q <= stall;
        end
    end
    always_ff @(posedge clk) ev_q <= ev;
    assign wen = any_q && !frozen && !nsince[AW-1];
    assign frz = !frozen && ((stall_q && !move_q && scnt[TH]) || (req && wr && addr == 4'h0 && wdata[1]));

    (* ram_style = "block" *) logic [RW-1:0] ring [DEPTH];
    logic [RW-1:0] rq;
    always_ff @(posedge clk) begin
        if (wen) ring[wp] <= {cyc[TB-1:0], ev_q};
        rq <= ring[ridx];
    end
    assign ridx = idx[AW+1:2];

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cyc <= '0; fcyc <= '0; mcyc <= '0; mlive <= '0; scnt <= '0; nsince <= '0;
            wp <= '0; wrapped <= 1'b0; frozen <= 1'b0; idx <= '0;
        end else begin
            cyc <= cyc + 32'd1;
            if (move_q || !stall_q) scnt <= '0;
            else if (!scnt[TH])     scnt <= scnt + 1'b1;
            if (move_q)             nsince <= '0;
            else if (wen)           nsince <= nsince + 1'b1;
            if (move_q)             mlive <= cyc;
            if (frz)                mcyc <= move_q ? cyc : mlive;
            else if (move_q && !frozen) mcyc <= cyc;
            if (wen) begin
                wp <= wp + 1'b1;
                if (&wp) wrapped <= 1'b1;
            end
            if (frz) begin
                frozen <= 1'b1;
                fcyc   <= cyc;
            end
            if (req && wr && addr == 4'h0 && wdata[0]) begin
                frozen <= 1'b0; wp <= '0; wrapped <= 1'b0;
            end
            if (req && wr && addr == 4'h1)       idx <= wdata[15:0];
            else if (req && !wr && addr == 4'h2) idx <= idx + 16'd1;
        end
    end
    always_ff @(posedge clk) if (frz) st_q <= st;

    // ---- the read
    localparam int NB = $clog2(NS);
    logic [31:0] dw, sw;
    logic [15:0] sidx;
    assign sidx = idx - 16'(DEPTH * 4);
    always @(*) begin
        logic [95:0] e;
        e = 96'(rq);
        case (idx[1:0])
            2'd0:    dw = e[31:0];
            2'd1:    dw = e[63:32];
            2'd2:    dw = e[95:64];
            default: dw = 32'd0;
        endcase
        sw = (sidx < 16'(NS)) ? st_q[32 * sidx[NB-1:0] +: 32] : 32'd0;
    end
    always @(*) begin
        case (addr)
            4'h0:    rdata = {8'h5c, frozen, wrapped, 6'(TH), 16'(wp)};
            4'h1:    rdata = {16'd0, idx};
            4'h2:    rdata = (idx < 16'(DEPTH * 4)) ? dw : sw;
            4'h3:    rdata = cyc;
            4'h4:    rdata = fcyc;
            4'h5:    rdata = mcyc;
            4'h6:    rdata = {8'(AW), 8'(EW), 8'(NS), 8'(TB)};
            default: rdata = 32'd0;
        endcase
    end

endmodule : OOO_REC
