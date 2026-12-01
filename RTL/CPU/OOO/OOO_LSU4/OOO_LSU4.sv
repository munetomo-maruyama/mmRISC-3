//---------------------------------------------------------------------------
// OOO_LSU4.sv
//
// The memory ports of the 4-wide core at 50 MHz (Doc/STRATEGY.md 4.2, 4.5 loop 3,
// Plan/OOC.md 29.7): load-use 2 with 2 ports, a D$ in block RAM, a DTLB and an SQ of 16.
// OOO_LSU3 with stores split (step 1.5b G1, Plan/OOC.md 29.50): a store's data comes apart
// from its address; see "Stores split" below.
// Port 0 (the queue's port 4) takes loads and stores, and what is tried again; port 1
// (port 5) loads only. OOO_LSU2 with M1 and M2 in one stage, and with what 100 MHz asked
// for gone:
//
//   RR  a µop from the queue, or one tried again on port 0 (rt_*)
//   E   the address (OOO_EXU2's ag); the arrays read its low bits at the end of the
//       stage; the SQ's entries compared with its offset and bytes (step 1.8 V3b)
//   M   the arrays' data, aligned in each way; the tags compared; the DTLB; the SQ
//       searched; the result chosen; a store written into the SQ
//   W   what came of it: complete, or wait, a miss, a walk
//
// As in OOO_LSU2:
//   - The alignment in each way, before the way is known, with the SQ's word as a fifth way.
//   - The search compares the page's offset only. The rest is checked for the one store
//     chosen; a store with another page behind that offset makes the load wait for it
//     to leave.
//   - Nothing waits for the hit: ld_nv and ld_nt come with any load in M, and the register
//     is written whatever its value. The queue has no cancel: the dependents of a load are
//     woken at its issue + 2, and what they did is undone by replaying at the load's
//     commit (cmp_ld_rp).
//   - A µop that cannot finish goes to wait, and is tried again at an event that may have
//     changed things, one at a time, in turn; but first the µop whose miss or walk has
//     just ended. A try has no branch mask: any recovery drops it, and the event tries it
//     again.
//   - The stores that drain have their own pipeline and copy of the tags.
//
// Stores split: a store's µop on port 0 carries its address alone. Its data comes on its
// own port (sd_*, from ALU 3's register in the core), at any time, before the address or
// after; it is written into the SQ at the end of that cycle, with the entry's data valid bit
// (sdv), replicated by its size, so it needs no address. The bit goes when the entry is given
// out, so the data of a store that a recovery kills, in that cycle, leaves nothing (in the next,
// the core has dropped it, and nothing is given out in a recovery's cycle). The queue lets a load go only after every older
// store's address issue, a cycle before at least, so the store has written its entry when the
// load is in M. A load that finds the store to forward from without its data goes to wait,
// and the data's write is an event: tried again, it is replayed at its commit, and cmp_ld_sd
// says why (the core's wait table, Plan/OOC.md 29.50). A store completes when it has both;
// one whose data comes after its address waits in sdone and completes through cmp_st in a
// cycle when port 0's W has no store that does (no second completion port).
// An FP store's data comes on a second port (sd2_*, step 1.8 U2, Plan/OOC.md 29.82: OOO_FIQ's
// port B), in the same way; the data is then in a second RAM (sd_f1), and a bit per entry (sd_lv)
// says which RAM holds it: the two ports never write one entry (a store is of one kind).
//
// With 2 ports: each has its copy of the arrays (OOO_DCH2), its DTLB (written alike) and
// its search. Only port 0 asks for a line or a walk: a load of port 1 that needs one goes
// to wait and is tried again at once, on port 0 (its failure is an event). A miss costs some
// cycles more that way, and the mux is not on M's latest signals. What stays of a µop for a
// try is kept in a RAM per port, and a bit per LQ entry says which.
//
// What is not cacheable (step 1.3 E1b, Plan/OOC.md 29.33): an address outside [CBASE, CTOP), or in
// the line uc_line names (the bench's tohost). A load that finds one in W waits, whatever the D$ or
// the SQ has (a device's register is read, not forwarded); when it is the ROB's head (head_rob) and
// the SQ is drained, a try of it goes, and that try's W asks the device (uc_*); the answer's word
// goes into a register, and a last try takes it in M as its result. Once asked, the load must commit:
// uc_hold, from the ask until the load leaves the LQ, keeps OOO_TRAP from taking an interrupt or a halt
// (a load flushed with its access out ran again and read the device twice, and the late answer went to
// the next load for a device in its LQ entry: LitexSystem/docs/BRINGUP.md 45). A store that finds one as it
// drains goes to the device, not to the D$. One access to a device at a time. The miss handler is
// outside, by miss_*, st_miss_*, tw_*, rf_*, fill_done.
//
// The atomics (step 1.4 E1c, Plan/OOC.md 29.74), non-speculative: port 0 only, at the ROB head, one at a
// time (rr_at, CORE_DEC's command; kept for a try with the rest). LR is a load that sets the reservation
// (resv_*, the physical address) as it completes. SC is a store (its data split as any store's); its W
// decides: it succeeds if the reservation is set and is its address (Spike's rule: only SC clears it,
// a trap does not), else its SQ entry's mask goes to 0 and it stores nothing; the reservation goes.
// An AMO is a load and a store: an LQ entry and an SQ entry. Its load part runs as a load (a miss, a
// try, a forward from the older stores, committed then); its first M writes its SQ entry's address as a
// store's would; its data (rs2) comes into the entry as a store's. When its load part has its word and
// its rs2 is there, the new value is written over rs2 in the entry (the sd_f write port, in a cycle the
// data's port leaves it), and the entry drains after its commit as any store. While an AMO or SC is not
// decided (sat), a younger load that finds its entry waits. The result (an AMO's old value, an SC's 0 / 1)
// is written into the register file through port 0's M in a cycle with no load there, with the issue
// queue's external wakeup (at_wk_*); then the µop completes through the store's completion port, the
// last in turn. An atomic outside the cacheable memory is an access fault (cmp_*_cause; tv_* its tval);
// misaligned, as a store's (an LR as a load's). A failed SC's entry drains as a store of no byte.
//
// The D$ at 64 KB (step 1.7c C2, Plan/OOC.md 29.68): 256 sets of 4 ways, the set the virtual
// address's 13:6, read at the end of E as before; the tags are physical (the address's 39:12).
// So the 2 bits above the page's offset (vx, the virtual 13:12) go with what needs a set: a
// store's SQ entry (svx) for its drain, and the misses (miss_vx, st_miss_vx), as the line is
// physical. A physical line in another set of its index (a synonym) is the miss handler's to
// take out (OOO_DMISS2); here it is a miss. Since step 1.7c C5 (Plan/OOC.md 29.72) DWAYS ways, 8 (128 KB):
// the hit's word chosen among 8 and the SQ's, the drain's hit among 8; nothing else changes.
//
// Translation (step 1.8 V1, Plan/OOC.md 29.87): OOO_DTLB3 in place of OOO_DTLB2. The walk (OOO_PTW, outside)
// writes the leaf's U, R, W (with D), X and AF into both ports' DTLBs; the permissions are checked at the
// lookup against the privilege the core gives (allow_u, allow_s, mxr: registers of the effective privilege,
// MPRV with MPP, SUM, MXR), so a change of them needs no flush; a flush (tlb_flush) takes a cycle. An
// exception says why (cmp_ld_cause, cmp_st_cause: 0 misaligned, 1 an access fault, 2 a page fault; the core
// makes the cause of a load or of a store of it) and gives its tval, the virtual address, from W (tv_*, a
// port each: every exception, misaligned too). A page fault: an address not canonical with translation on,
// or no permission in an entry without AF; an access fault: an entry with AF, or an atomic outside the
// cacheable memory. A data trigger (Sdtrig, step 1.8 J1, Plan/OOC.md 29.101): the access's virtual address equal to
// that of a trigger enabled for its kind (trig_*: a load, a store, an AMO both) is the exception (cause 3, before the
// others of the access; its tval the address); the core's OOO_TRAP tells a breakpoint from a debug halt.
//
// CBO.ZERO (Zicboz, step 1.8 L1, Plan/OOC.md 29.99): a store of the core's class with an SQ entry, at the ROB
// head (rr_at 1); translated and checked as a store of its byte (PMP: that byte), an access fault outside the
// cacheable memory, as an atomic. Its entry (szl) is its line's: a younger load in that line finds it (the
// line's offset, whatever its bytes) and waits for it to leave, not forwarded; it drains as 8 words of zeros
// (dk), each a store's write (a miss fills the line first), and leaves after the last.
//
// PMP (step 1.8 P1, Plan/OOC.md 29.89): an OOO_PMP a port, in M, on the physical address ({t_ptag, the
// offset}) with the access's size and kind (an AMO reads and writes) and the effective privilege
// (pmp_priv: MPRV with MPP); a denial is an access fault, after the translation's own faults.
//---------------------------------------------------------------------------

`timescale 1ns/1ps

module OOO_LSU4
    #(
        parameter int NLQ  = 16,
        parameter int NSQ  = 16,
        parameter int PAW  = 40,
        parameter int VA   = 39,
        parameter int TAGW = 7,
        parameter int ROBW = 6,
        parameter int NCK  = 12,
        parameter int DWAYS = 8,         // the D$'s ways (256 sets: 8 since step 1.7c C5, 4 before)
        parameter logic [PAW-1:0] CBASE = 40'h00_8000_0000,  // the cacheable memory: [CBASE, CTOP)
        parameter logic [PAW-1:0] CTOP  = 40'h01_0000_0000
    )
    (
        input  logic                     clk,
        input  logic                     rst_n,
        input  logic                     tr_on,
        input  logic                     allow_u,    // the effective privilege (step 1.8 V1): U pages may be accessed
        input  logic                     allow_s,    // ... S pages
        input  logic                     mxr,        // ... X pages read
        input  logic [1:0]               pmp_priv,   // PMP (step 1.8 P1): the effective privilege
        input  logic [63:0]              pmp_cfg,    // CORE_CSR's 8 entries
        input  logic [511:0]             pmp_addr,
        input  logic [511:0]             pmp_mask,

        // ---- dispatch: how many; renaming numbers them from the tails
        input  logic [2:0]               lq_alloc,
        input  logic [2:0]               sq_alloc,
        output logic [$clog2(NLQ):0]     lq_tail,
        output logic [$clog2(NSQ):0]     sq_tail,
        output logic [$clog2(NLQ):0]     lq_free,
        output logic [$clog2(NSQ):0]     sq_free,

        // ---- RR
        input  logic [1:0]               rr_valid,
        input  logic                     rr_ld,      // port 0: else a store (port 1: a load)
        input  logic [1:0][$clog2(NLQ)-1:0] rr_lq,
        input  logic [$clog2(NSQ)-1:0]   rr_sq,
        input  logic [1:0][$clog2(NSQ):0] rr_st,     // sq_tail at the load's dispatch: the stores older than it
        input  logic [1:0][1:0]          rr_size,
        input  logic [1:0]               rr_uns,
        input  logic [1:0][TAGW-1:0]     rr_dst,
        input  logic [1:0][ROBW-1:0]     rr_rob,
        input  logic [1:0][NCK-1:0]      rr_bm,
        input  logic [3:0]               rr_at,      // port 0's: 0, or an atomic (2 LR, 3 SC, 4..12 an AMO; CORE_DEC's command),
                                                     //  or 1 CBO.ZERO
        output logic                     rt_v,       // a try goes in port 0's RR: the operand takes rt_base, offset 0
        output logic [PAW-1:0]           rt_base,

        // ---- E: from OOO_EXU2, late in the stage
        input  logic [1:0][63:0]         e_addr,

        // ---- a store's data, from a register: into the SQ at the end of this cycle
        input  logic                     sd_v,
        input  logic [$clog2(NSQ)-1:0]   sd_sq,
        input  logic [1:0]               sd_size,
        input  logic [63:0]              sd_data,
        input  logic                     sd2_v,      // an FP store's data (step 1.8 U2)
        input  logic [$clog2(NSQ)-1:0]   sd2_sq,
        input  logic [1:0]               sd2_size,
        input  logic [63:0]              sd2_data,

        // ---- the result, in M: into OOO_EXU2's result registers and the register file
        output logic [1:0]               ld_nv,
        output logic [1:0][TAGW-1:0]     ld_nt,
        output logic [1:0][63:0]         ld_d,

        // ---- W
        output logic [1:0]               cmp_ld_valid,
        output logic [1:0][ROBW-1:0]     cmp_ld_rob,
        output logic [1:0]               cmp_ld_exc,
        output logic [1:0]               cmp_ld_rp,  // it ran more than once: fetch again what follows it
        output logic [1:0]               cmp_ld_sd,  // ... and it waited for a store's data
        output logic                     cmp_st_valid,  // a store: translated, with its data
        output logic [ROBW-1:0]          cmp_st_rob,
        output logic                     cmp_st_exc,
        output logic [1:0][1:0]          cmp_ld_cause,  // with an exception: 0 misaligned, 1 an access fault, 2 a page fault, 3 a trigger
        output logic [1:0]               cmp_st_cause,  // (a store's, an AMO's, an SC's)
        output logic [1:0]               tv_v,       // an exception in W: its tval, the virtual address (a port each)
        output logic [1:0][ROBW-1:0]     tv_rob,
        output logic [1:0][63:0]         tv_va,

        // ---- an AMO's or SC's result, written now through port 0's M: the issue queue's external wakeup, and
        // what the commit trace takes (its value; it stores; an AMO's new data)
        output logic                     at_wk_v,
        output logic [TAGW-1:0]          at_wk_t,
        output logic [ROBW-1:0]          at_wk_rob,
        output logic [63:0]              at_wk_d,
        output logic                     at_st,
        output logic                     at_amo,
        output logic [63:0]              at_nd,

        // ---- commit and recovery
        input  logic [2:0]               lq_commit,
        input  logic [2:0]               sq_commit,
        input  logic                     restore,
        input  logic [NCK-1:0]           kill,
        input  logic [$clog2(NLQ):0]     restore_lq_tail,
        input  logic [$clog2(NSQ):0]     restore_sq_tail,
        input  logic                     flush_all,
        output logic                     sq_drained,

        // ---- the miss handler (outside), from and to registers
        output logic                     miss_valid,
        output logic [PAW-1:6]           miss_line,
        output logic [1:0]               miss_vx,    // the virtual 13:12: the set's top bits
        output logic [$clog2(NLQ+NSQ)-1:0] miss_id,  // who asks, for done_id
        output logic                     st_miss_valid,
        output logic [PAW-1:6]           st_miss_line,
        output logic [1:0]               st_miss_vx,
        input  logic                     fill_done,
        input  logic                     done_v,     // with fill_done or tlb_done: it is for this µop
        input  logic [$clog2(NLQ+NSQ)-1:0] done_id,
        input  logic                     tw_en,
        input  logic [$clog2(DWAYS)-1:0] tw_way,
        input  logic [7:0]               tw_set,
        input  logic [PAW-12:0]          tw_tag,     // {valid, tag}
        input  logic                     rf_en,      // a word of a fill; a store waits for it
        input  logic [$clog2(DWAYS)-1:0] rf_way,
        input  logic [10:0]              rf_addr,
        input  logic [63:0]              rf_data,
        input  logic [7:0]               rf_strb,    // its bytes (a fill's 8; the debugger's write through it, step 1.8 J1)
        // the data triggers (Sdtrig, step 1.8 J1): each enabled for loads / stores now (OOO_CORE's registers), its address
        input  logic [3:0]               trig_ld,
        input  logic [3:0]               trig_st,
        input  logic [3:0][63:0]         trig_a,
        output logic                     dirty_set,
        output logic [$clog2(DWAYS)-1:0] dirty_way,
        output logic [7:0]               dirty_idx,
        input  logic [10:0]              vr_addr,    // the D$'s victim's copy (written back, step 1.7b W2): {set, word}
        input  logic [$clog2(DWAYS)-1:0] vr_way,
        output logic [63:0]              vr_data,    // a cycle after vr_addr

        // ---- the walk (outside)
        output logic                     tlb_miss,
        output logic [VA-1:12]           tlb_miss_vpn,
        output logic [$clog2(NLQ+NSQ)-1:0] walk_id,
        input  logic                     tlb_done,   // a walk's end: an answer (written, or nothing: a fault, an entry
                                                     // without permission), or none (cancelled; an event only)
        input  logic                     tlb_we,
        input  logic [VA-1:12]           tlb_vpn,
        input  logic [PAW-1:12]          tlb_ptag,
        input  logic                     tlb_u,      // the leaf's U, R, W (with D), X; an access fault (OOO_DTLB3)
        input  logic                     tlb_r,
        input  logic                     tlb_w,
        input  logic                     tlb_x,
        input  logic                     tlb_af,
        input  logic                     tlb_flush,

        // ---- what is not cacheable (step 1.3 E1b)
        input  logic                     uc_line_v,  // a line not cached (simulation: tohost)
        input  logic [PAW-1:6]           uc_line,
        input  logic [ROBW-1:0]          head_rob,   // the ROB's head
        output logic                     uc_req,     // an access to a device, one at a time
        output logic                     uc_we,
        output logic [PAW-1:0]           uc_addr,    // the byte's address
        output logic [1:0]               uc_size,
        output logic [63:0]              uc_wdata,   // a store's: its bytes in their places in the 8-byte word
        output logic [7:0]               uc_wmask,
        input  logic                     uc_done,    // the answer (a load's: uc_rdata, the 8-byte word)
        input  logic [63:0]              uc_rdata,
        output logic                     uc_hold,    // the head's load has gone to a device and not committed: OOO_TRAP takes
                                                     // no interrupt nor halt (it must not be done again, LitexSystem/docs/BRINGUP.md 45)

        // ---- a store written into the D$, told (the D$ written back since step 1.7b W2, Plan/OOC.md 29.62: nothing
        // waits for it; tb_core's model of OOO_CORE keeps its memory with it, OOO_CPU leaves it open)
        output logic                     wt_valid,
        output logic [PAW-1:0]           wt_addr,    // the 8-byte word's address
        output logic [63:0]              wt_data,    // its bytes in their places
        output logic [7:0]               wt_mask,

        // ---- the stall recorder's (OOO_REC, LitexSystem/docs/BRINGUP.md 50): what happens now, the state
        output logic [47:0]              dbg_ev,
        output logic [47:0]              dbg_wr,     // dbg_ev's bits that make an entry (flags, not fields)
        output logic [431:0]             dbg_st
    );

    localparam int LW = $clog2(NLQ);
    localparam int SW = $clog2(NSQ);
    localparam int TW = PAW - 12;
    localparam int DB = $clog2(DWAYS);
    localparam int IW = $clog2(NLQ + NSQ);

    typedef logic [SW:0] sptr_t;
    typedef logic [LW:0] lptr_t;

    // the first byte a store's mask writes (its address's low 3 bits, for a device)
    function automatic logic [2:0] low_byte(input logic [7:0] m);
        for (int k = 0; k < 8; k++) if (m[k]) return 3'(k);
        return 3'd0;
    endfunction

    function automatic logic uncached(input logic [PAW-1:0] pa);
        return pa < CBASE || pa >= CTOP || (uc_line_v && pa[PAW-1:6] == uc_line);
    endfunction
    function automatic logic misal(input logic [1:0] size, input logic [2:0] a);
        case (size)
            2'd1:    return a[0];
            2'd2:    return a[1:0] != 2'd0;
            2'd3:    return a != 3'd0;
            default: return 1'b0;
        endcase
    endfunction
    function automatic logic [7:0] bmask(input logic [1:0] size, input logic [2:0] off);
        case (size)
            2'd0:    return 8'h01 << off;
            2'd1:    return 8'h03 << off;
            2'd2:    return 8'h0f << off;
            default: return 8'hff;
        endcase
    endfunction
    // entries from a up to b of a ring, b not behind a
    function automatic logic [NSQ-1:0] sring(input sptr_t a, input sptr_t b);
        logic [NSQ-1:0] ta, tb;
        for (int i = 0; i < NSQ; i++) begin
            ta[i] = SW'(i) < a[SW-1:0];
            tb[i] = SW'(i) < b[SW-1:0];
        end
        return (a[SW] == b[SW]) ? (~ta & tb) : (~ta | tb);
    endfunction
    function automatic logic [NLQ-1:0] lring(input lptr_t a, input lptr_t b);
        logic [NLQ-1:0] ta, tb;
        for (int i = 0; i < NLQ; i++) begin
            ta[i] = LW'(i) < a[LW-1:0];
            tb[i] = LW'(i) < b[LW-1:0];
        end
        return (a[LW] == b[LW]) ? (~ta & tb) : (~ta | tb);
    endfunction

    // a naturally aligned access: a bit of the result comes from few places.
    // spos: the byte with the sign; misaligned is an exception, its result unused
    function automatic logic [63:0] align(input logic [63:0] w, input logic [2:0] off, input logic [2:0] spos,
                                          input logic s0, input logic s01, input logic s3, input logic sen);
        logic        sg;
        logic [63:0] r;
        case (spos)
            3'd0:    sg = w[7];
            3'd1:    sg = w[15];
            3'd2:    sg = w[23];
            3'd3:    sg = w[31];
            3'd4:    sg = w[39];
            3'd5:    sg = w[47];
            3'd6:    sg = w[55];
            default: sg = w[63];
        endcase
        sg = sg && sen;
        case (off)
            3'd0:    r[7:0] = w[7:0];
            3'd1:    r[7:0] = w[15:8];
            3'd2:    r[7:0] = w[23:16];
            3'd3:    r[7:0] = w[31:24];
            3'd4:    r[7:0] = w[39:32];
            3'd5:    r[7:0] = w[47:40];
            3'd6:    r[7:0] = w[55:48];
            default: r[7:0] = w[63:56];
        endcase
        case ({s0, off[2:1]})
            3'b000:  r[15:8] = w[15:8];
            3'b001:  r[15:8] = w[31:24];
            3'b010:  r[15:8] = w[47:40];
            3'b011:  r[15:8] = w[63:56];
            default: r[15:8] = {8{sg}};
        endcase
        r[31:16] = s01 ? {16{sg}} : off[2] ? w[63:48] : w[31:16];
        r[63:32] = s3  ? w[63:32] : {32{sg}};
        return r;
    endfunction

    // an AMO's new value (CORE_DEC's command): a the old value (a word sign extended), b rs2 (a word in its low half)
    function automatic logic [63:0] amo_calc(input logic [3:0] cmd, input logic w, input logic [63:0] a, input logic [63:0] b);
        logic [63:0] x, y;
        logic        lt, ltu;
        x   = w ? {{32{a[31]}}, a[31:0]} : a;
        y   = w ? {{32{b[31]}}, b[31:0]} : b;
        lt  = $signed(x) < $signed(y);
        ltu = w ? a[31:0] < b[31:0] : a < b;
        case (cmd)
            4'd4:    return y;                  // AMOSWAP
            4'd5:    return x + y;              // AMOADD
            4'd6:    return x ^ y;              // AMOXOR
            4'd7:    return x & y;              // AMOAND
            4'd8:    return x | y;              // AMOOR
            4'd9:    return lt  ? x : y;        // AMOMIN
            4'd10:   return lt  ? y : x;        // AMOMAX
            4'd11:   return ltu ? x : y;        // AMOMINU
            default: return ltu ? y : x;        // AMOMAXU
        endcase
    endfunction

    // ---- pointers
    lptr_t lq_head, lq_tail_q, lq_head_n, lq_tail_n;
    sptr_t sq_head, sq_cmt, sq_tail_q, sq_head_n, sq_cmt_n, sq_tail_n;
    logic  d3_v;
    assign lq_tail = lq_tail_q;
    assign sq_tail = sq_tail_q;
    always @(*) begin
        lq_head_n = lq_head + lptr_t'(lq_commit);
        sq_head_n = sq_head + sptr_t'(d3_v);
        sq_cmt_n  = sq_cmt + sptr_t'(sq_commit);
        lq_tail_n = flush_all ? lq_head_n : restore ? restore_lq_tail : lq_tail_q + lptr_t'(lq_alloc);
        sq_tail_n = flush_all ? sq_cmt_n  : restore ? restore_sq_tail : sq_tail_q + sptr_t'(sq_alloc);
        lq_free   = (LW + 1)'(NLQ) - (lq_tail_q - lq_head);
        sq_free   = (SW + 1)'(NSQ) - (sq_tail_q - sq_head);
        sq_drained = sq_head == sq_cmt;
    end
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            lq_head <= '0; lq_tail_q <= '0;
            sq_head <= '0; sq_cmt <= '0; sq_tail_q <= '0;
        end else begin
            lq_head <= lq_head_n; lq_tail_q <= lq_tail_n;
            sq_head <= sq_head_n; sq_cmt <= sq_cmt_n; sq_tail_q <= sq_tail_n;
        end
    end

    // ---- the queues' state
    logic [NLQ-1:0] lv_n;
    logic [NSQ-1:0] sv_n;
    assign lv_n = lring(lq_head_n, lq_tail_n);
    assign sv_n = sring(sq_head_n, sq_tail_n);
    logic [NLQ-1:0] lv, lwait, lretry, lkp1;
    logic [NLQ-1:0] luc, lucd;               // a load for a device; its word is in uc_q
    logic [ROBW-1:0] lrob [NLQ];             // (a load for a device: its ROB entry)
    logic           uc_busy;                 // an access to a device is out
    logic [63:0]    uc_q;
    logic [NLQ-1:0] ugo;                     // a load for a device that may go now
    always @(*)
        for (int e = 0; e < NLQ; e++) ugo[e] = luc[e] && !lucd[e] && lrob[e] == head_rob && sq_drained && !uc_busy;
    logic [NSQ-1:0] sv, sp, swait, sretry;
    logic [NSQ-1:0] sdv;                     // the store's data is in sd_f
    logic [NSQ-1:0] sdone;                   // translated, its completion waiting for the data
    logic [ROBW-1:0] srob [NSQ];             // (its ROB entry)
    logic [NLQ-1:0] lsd;                     // the load waited for a store's data
    logic [NSQ-1:0] sat;                     // an AMO's or SC's entry, not decided yet: a load that finds it waits
    logic [8:0]     swa   [NSQ];         // the word's address in the page
    logic [1:0]     svx   [NSQ];         // the virtual 13:12: its set's top bits in the D$
    logic [7:0]     smask [NSQ];
    logic [NSQ-1:0] szl;                     // CBO.ZERO's entry: its line, zeroed as it drains (step 1.8 L1)

    // what stays of the µop for a try: at its first M
    localparam int KW = PAW + 2 + 1 + TAGW + ROBW + (SW + 1) + 4;
    (* ram_style = "distributed" *) logic [KW-1:0] kp0 [NLQ + NSQ];
    (* ram_style = "distributed" *) logic [KW-1:0] kp1 [NLQ];

    // ---- what can be tried, a cycle ahead; then read; then at the first free RR
    logic [NLQ+NSQ-1:0] cand;
    logic [IW-1:0]      r_next, r_q, r_id;
    logic               r_any, r_qv, r_dv, r_busy, p_v;
    logic [IW-1:0]      p_id;
    logic [KW-1:0]      r_d;
    always @(*) begin
        cand   = {sv & swait & sretry, lv & lwait & lretry & (~luc | lucd | ugo)};
        r_any  = cand != '0;
        // in turn: the first after the last one tried; but first who has just been answered
        r_next = '0;
        for (int i = NLQ + NSQ - 1; i >= 0; i--) if (cand[i]) r_next = IW'(i);
        for (int i = NLQ + NSQ - 1; i >= 0; i--)
            if (cand[i] && IW'(i) > r_q) r_next = IW'(i);
        if (p_v && cand[p_id]) r_next = p_id;
    end

    logic          rec;       // a recovery: all tries go
    logic          w_done_try;
    assign rec  = restore || flush_all;
    assign rt_v = r_dv && !rr_valid[0] && !rec;
    logic [KW-1:0] rd_k;
    assign rd_k = (!r_q[LW] && lkp1[r_q[LW-1:0]]) ? kp1[r_q[LW-1:0]] : kp0[r_q];
    logic [PAW-1:0] r_va;
    logic [1:0]     r_size;
    logic           r_uns;
    logic [TAGW-1:0] r_dst;
    logic [ROBW-1:0] r_rob;
    logic [SW:0]    r_st;
    logic [3:0]     r_at;
    assign {r_va, r_size, r_uns, r_dst, r_rob, r_st, r_at} = r_d;
    assign rt_base = r_va;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            r_qv <= 1'b0; r_dv <= 1'b0; r_busy <= 1'b0;
        end else if (rec) begin
            r_qv <= 1'b0; r_dv <= 1'b0; r_busy <= 1'b0;
        end else begin
            if (!r_busy && r_any) begin
                r_qv   <= 1'b1;
                r_busy <= 1'b1;
            end else begin
                r_qv <= 1'b0;
                if (w_done_try) r_busy <= 1'b0;
            end
            if (r_qv)      r_dv <= 1'b1;
            else if (rt_v) r_dv <= 1'b0;
        end
    end
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)                  p_v <= 1'b0;
        else if (done_v)             p_v <= 1'b1;
        else if (!r_busy || rec)     p_v <= 1'b0;
    end
    always_ff @(posedge clk) begin
        if (done_v) p_id <= done_id;
        if (!r_busy) r_q <= r_next;
        if (r_qv) begin
            r_d  <= rd_k;
            r_id <= r_q;
        end
    end

    function automatic logic drop(input logic tr, input logic [NCK-1:0] bm);
        return flush_all || (tr ? restore : (bm & kill) != '0);
    endfunction

    // ---- the atomic of the ROB head (an AMO or SC; one at a time): from its first M to its completion
    localparam logic [2:0] A_IDLE = 3'd0, A_RUN = 3'd1, A_DATA = 3'd2, A_INJ = 3'd3, A_CMP = 3'd4;
    logic [2:0]      at_ph;
    logic            at_sc, at_w, at_exc, at_res;           // an SC (else an AMO); a word; its completion's exception
    logic [1:0]      at_cause;                              // ... its cause
    logic [3:0]      at_cmd;
    logic [SW-1:0]   at_sq;
    logic [TAGW-1:0] at_dst;
    logic [ROBW-1:0] at_rob;
    logic [63:0]     at_old, at_new;                        // an AMO's old value (its result), its new one
    logic            at_sdw;                                // the new value written over rs2 now
    logic            resv_v;                                // the reservation (LR / SC)
    logic [PAW-1:0]  resv_a;
    logic            m_atw;                                 // port 0's M writes the atomic's result now
    logic            at_go;                                 // ... it completes now
    logic [63:0]     at_rs2, at_ndq;                        // an AMO's rs2 (its entry's data); its new value, kept
    logic            at_mset;                               // port 0's M: an AMO's or SC's entry, not decided
    logic [SW-1:0]   at_msq;
    logic            sc_dec, sc_fail;                       // port 0's W: an SC decides now; it fails
    logic [SW-1:0]   sc_sq;

    // ---- the arrays
    logic [1:0][10:0]      a_rd;
    logic [1:0][DWAYS-1:0][63:0] a_d;
    logic [1:0][DWAYS-1:0][TW:0] a_t;
    logic [DWAYS-1:0][TW:0]      s_t;
    logic [7:0]            d0_set;
    logic                  dw_en;
    logic [DB-1:0]         dw_way;
    logic [10:0]           dw_addr;
    logic [63:0]           dw_data;
    logic [7:0]            dw_strb;
    OOO_DCH2 #(.SETS(256), .WAYS(DWAYS), .WORDS(8), .TW(TW), .VR(1'b1)) u_dch
        (.clk(clk), .rd_addr(a_rd), .rd_data(a_d), .rd_tag(a_t),
         .sb_set(d0_set), .sb_tag(s_t),
         .tw_en(tw_en), .tw_way(tw_way), .tw_set(tw_set), .tw_tag(tw_tag),
         .dw_en(dw_en), .dw_way(dw_way), .dw_addr(dw_addr), .dw_data(dw_data), .dw_strb(dw_strb),
         .vr_addr(vr_addr), .vr_way(vr_way), .vr_data(vr_data));

    // the SQ's RAMs, written by a store in M (sd_f by the data's port); read by the forwards and the drain
    (* ram_style = "distributed" *) logic [63:0]   sd_f [NSQ];
    (* ram_style = "distributed" *) logic [63:0]   sd_f1 [NSQ];     // (an FP store's: sd2_*)
    logic [NSQ-1:0]                                sd_lv;           // the entry's data is in sd_f1
    function automatic logic [63:0] sdr(input logic [SW-1:0] e);
        return sd_lv[e] ? sd_f1[e] : sd_f[e];
    endfunction
    (* ram_style = "distributed" *) logic [TW-1:0] st_r [NSQ];
    (* ram_style = "distributed" *) logic [7:0]    sm_f [NSQ];

    // an AMO's new value, from its old one and its rs2, written over rs2 in its entry when the data's port leaves the
    // write port free
    assign at_rs2 = sd_f[at_sq];                       // (an AMO's: an integer store's RAM)
    assign at_sdw = at_ph == A_DATA && sdv[at_sq] && !sd_v;
    always @(*) begin
        at_new = amo_calc(at_cmd, at_w, at_old, at_rs2);
        if (at_w) at_new = {2{at_new[31:0]}};              // (the entry's data is replicated by size)
    end
    always_ff @(posedge clk) if (at_sdw) at_ndq <= at_new;
    assign at_wk_v   = m_atw;
    assign at_wk_t   = at_dst;
    assign at_wk_rob = at_rob;
    assign at_wk_d   = at_sc ? {63'd0, at_res} : at_old;
    assign at_st     = !at_sc || !at_res;
    assign at_amo    = !at_sc;
    assign at_nd     = at_ndq;

    // ---- what the ports have in M and W, for the state below
    logic [1:0]           w_lives, w_oks, w_excs, w_sds;
    logic                 w_ask1;     // port 1 needs a line or a walk
    logic                 w_try0, m_st0;
    logic                 sw0_v;      // port 0's M writes an SQ entry's offset and bytes (m_sw), for E's compare
    logic                 sw0_z;      // ... CBO.ZERO's: its line
    logic [SW-1:0]        sw0_sq;
    logic [8:0]           sw0_wa;
    logic [7:0]           sw0_mask;
    logic [1:0][LW-1:0]   w_lqs;
    logic [1:0]           w_ucs;      // a load for a device, waiting for its turn
    logic [1:0][ROBW-1:0] w_robs;
    logic                 uc_ld_go;   // port 0's W asks a device for a load
    logic                 uc_ld_pre;  // port 0's W has a try of a load for a device (a superset of the ask, for uc_hold)
    logic [LW-1:0]        uc_ld_lq;
    logic [PAW-1:0]       uc_ld_a;
    logic [1:0]           uc_ld_size;
    logic [1:0][IW-1:0]   m_ids;
    logic [1:0][8:0]      w_dbg;      // the recorder's: {sd, uc, walk, miss, exc, ok, try, ld, live} of W
    logic [IW-1:0]        w_id0;      // ... port 0's W's id
    logic [1:0][KW-1:0]   m_kp;
    logic [1:0]           m_kpw;

    for (genvar p = 0; p < 2; p++) begin : g_port
        // ---- E
        logic            e_v, e_ld, e_try, e_uns, e_live;
        logic [LW-1:0]   e_lq;
        logic [SW-1:0]   e_sq;
        logic [SW:0]     e_st;
        logic [1:0]      e_size;
        logic [TAGW-1:0] e_dst;
        logic [ROBW-1:0] e_rob;
        logic [NCK-1:0]  e_bm;
        logic [IW-1:0]   e_id;
        logic [3:0]      e_at;
        logic [63:0]     e_a;
        assign e_a     = e_addr[p];
        assign a_rd[p] = e_a[13:3];
        assign e_live  = e_v && !drop(e_try, e_bm);
        // the search's offset and bytes, compared at E (step 1.8 V3b, Plan/OOC.md 29.91): each
        // entry as M would see it, the store that writes its entry in this cycle (port 0's M)
        // and an SC that fails in it taken in, so that M's search is the same to the cycle
        logic [NSQ-1:0] e_om;
        always @(*) begin
            logic [7:0] lm;
            logic       swm;
            lm  = bmask(e_size, e_a[2:0]);
            swm = sw0_z ? sw0_wa[8:3] == e_a[11:6] : sw0_wa == e_a[11:3] && (sw0_mask & lm) != 8'd0;
            for (int i = 0; i < NSQ; i++) begin
                // (CBO.ZERO's entry: any byte of its line)
                e_om[i] = (sw0_v && sw0_sq == SW'(i)) ? swm :
                          szl[i] ? swa[i][8:3] == e_a[11:6] : swa[i] == e_a[11:3] && (smask[i] & lm) != 8'd0;
                if (sc_dec && sc_fail && sc_sq == SW'(i)) e_om[i] = 1'b0;
            end
        end
        if (p == 0) begin : g_e0
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) e_v <= 1'b0;
                else        e_v <= (rr_valid[0] && !drop(1'b0, rr_bm[0])) || rt_v;
            end
            always_ff @(posedge clk) begin
                e_try  <= !rr_valid[0];
                e_ld   <= rr_valid[0] ? rr_ld : !r_id[LW];
                e_id   <= rr_valid[0] ? (rr_ld ? {1'b0, rr_lq[0]} : {1'b1, rr_sq}) : r_id;
                e_lq   <= rr_valid[0] ? rr_lq[0] : r_id[LW-1:0];
                e_sq   <= rr_valid[0] ? rr_sq : r_at[3:2] != 2'd0 ? at_sq : r_id[SW-1:0];   // (an AMO's try: its entry)
                e_at   <= rr_valid[0] ? rr_at : r_at;
                e_st   <= rr_valid[0] ? rr_st[0] : r_st;
                e_size <= rr_valid[0] ? rr_size[0] : r_size;
                e_uns  <= rr_valid[0] ? rr_uns[0] : r_uns;
                e_dst  <= rr_valid[0] ? rr_dst[0] : r_dst;
                e_rob  <= rr_valid[0] ? rr_rob[0] : r_rob;
                e_bm   <= rr_valid[0] ? rr_bm[0] : '0;
            end
        end else begin : g_e1
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) e_v <= 1'b0;
                else        e_v <= rr_valid[1] && !drop(1'b0, rr_bm[1]);
            end
            assign e_try = 1'b0;
            assign e_ld  = 1'b1;
            assign e_sq  = '0;
            assign e_at  = '0;
            always_ff @(posedge clk) begin
                e_id   <= {1'b0, rr_lq[1]};
                e_lq   <= rr_lq[1];
                e_st   <= rr_st[1];
                e_size <= rr_size[1];
                e_uns  <= rr_uns[1];
                e_dst  <= rr_dst[1];
                e_rob  <= rr_rob[1];
                e_bm   <= rr_bm[1];
            end
        end

        // ---- M: from E's registers
        logic            m_v, m_ld, m_try, m_uns, m_live;
        logic [LW-1:0]   m_lq;
        /* verilator lint_off UNUSEDSIGNAL */      // (a store's, port 0 only)
        logic [SW-1:0]   m_sq;
        /* verilator lint_on UNUSEDSIGNAL */
        logic [SW:0]     m_st;
        logic [TAGW-1:0] m_dst;
        logic [ROBW-1:0] m_rob;
        logic [NCK-1:0]  m_bm;
        logic [1:0]      m_size;
        logic [IW-1:0]   m_id;
        logic [3:0]      m_at;
        logic            m_amo, m_sc;
        /* verilator lint_off UNUSEDSIGNAL */      // (port 0's)
        logic            m_cbo;
        /* verilator lint_on UNUSEDSIGNAL */
        /* verilator lint_off UNUSEDSIGNAL */      // (port 0's)
        logic            m_sw;
        /* verilator lint_on UNUSEDSIGNAL */
        logic [PAW-1:0]  m_a;                  // the address as far as it is used
        logic [63:VA-1]  m_hi;                 // Sv39: all the same
        logic            m_mis;
        /* verilator lint_off UNUSEDSIGNAL */      // (port 0's: a store's entry; the search's compare is E's)
        logic [8:0]      m_wa;
        /* verilator lint_on UNUSEDSIGNAL */
        logic [7:0]      m_lmask;
        logic [2:0]      m_off, m_spos;
        logic            m_s0, m_s01, m_s3, m_sen;
        logic [NSQ-1:0]  m_older, m_below, m_om;
        always_ff @(posedge clk or negedge rst_n) begin
            if (!rst_n) m_v <= 1'b0;
            else        m_v <= e_live;
        end
        always_ff @(posedge clk) begin
            m_ld    <= e_ld;
            m_try   <= e_try;
            m_uns   <= e_uns;
            m_lq    <= e_lq;
            m_sq    <= e_sq;
            m_st    <= e_st;
            m_dst   <= e_dst;
            m_rob   <= e_rob;
            m_bm    <= e_bm;
            m_size  <= e_size;
            m_id    <= e_id;
            m_at    <= e_at;
            m_a     <= e_a[PAW-1:0];
            m_hi    <= e_a[63:VA-1];
            m_mis   <= misal(e_size, e_a[2:0]);
            m_wa    <= e_a[11:3];
            m_lmask <= bmask(e_size, e_a[2:0]);
            m_off   <= e_a[2:0];
            case (e_size)
                2'd0:    m_spos <= e_a[2:0];
                2'd1:    m_spos <= e_a[2:0] | 3'd1;
                default: m_spos <= e_a[2:0] | 3'd3;
            endcase
            m_s0    <= e_size == 2'd0;
            m_s01   <= !e_size[1];
            m_s3    <= e_size == 2'd3;
            m_sen   <= !e_uns && e_size != 2'd3;
            m_older <= sring(sq_head, e_st);
            for (int i = 0; i < NSQ; i++) m_below[i] <= SW'(i) < e_st[SW-1:0];
            m_om    <= e_om;
        end
        assign m_live = m_v && !drop(m_try, m_bm);
        assign m_ids[p] = m_id;
        assign m_amo  = m_v && m_at[3:2] != 2'd0;
        assign m_sc   = m_v && m_at == 4'd3;
        assign m_cbo  = m_v && m_at == 4'd1;       // CBO.ZERO (the core's xop 1): a store of its line's zeros
        assign m_sw   = m_v && (!m_ld || m_amo);   // a store's (an AMO's) SQ entry written
        // the first M keeps what a try needs
        assign m_kpw[p] = m_v && !m_try;
        assign m_kp[p]  = {m_a, m_size, m_uns, m_dst, m_rob, m_st, m_at};

        // the DTLB
        logic            t_hit, t_r, t_w, t_af;
        logic [PAW-1:12] t_ptag;
        OOO_DTLB3 #(.SETS(32), .VA(VA), .PAW(PAW)) u_tlb
            (.clk(clk), .rst_n(rst_n), .tr_on(tr_on), .allow_u(allow_u), .allow_s(allow_s), .mxr(mxr), .va(m_a[PAW-1:12]),
             .hit(t_hit), .ptag(t_ptag), .r_ok(t_r), .w_ok(t_w), .af(t_af),
             .tlb_we(tlb_we), .tlb_vpn(tlb_vpn), .tlb_ptag(tlb_ptag),
             .tlb_u(tlb_u), .tlb_r(tlb_r), .tlb_w(tlb_w), .tlb_x(tlb_x), .tlb_af(tlb_af), .tlb_flush(tlb_flush));

        // the search: the youngest older store with this offset, that has bytes of the
        // load (m_om: compared at E): the first one going back from the load's place in the ring
        logic [NSQ-1:0] sm, smb;
        logic           f_any;
        logic [SW-1:0]  f_idx;
        always @(*) begin
            for (int i = 0; i < NSQ; i++)
                sm[i] = m_older[i] && m_om[i];
            smb   = sm & m_below;
            f_any = sm != '0;
            f_idx = '0;
            if (smb != '0) begin
                for (int i = 0; i < NSQ; i++) if (smb[i]) f_idx = SW'(i);
            end else begin
                for (int i = 0; i < NSQ; i++) if (sm[i]) f_idx = SW'(i);
            end
        end

        // the result
        logic [DWAYS-1:0] hit, sel;
        logic [63:0] m_f, m_w [DWAYS];
        logic [63:0] m_dw;                  // the hit way's word
        logic        f_cv, f_ok, m_hit;
        logic        m_tg;                     // a data trigger matches (step 1.8 J1)
        logic        m_bad, m_perm, m_permt, m_pmpf;    // (m_permt: the translation's alone; m_pmpf: PMP denies)
        // PMP on the physical address (step 1.8 P1)
        /* verilator lint_off PINCONNECTEMPTY */   // (each word alone: the fetch's)
        OOO_PMP #(.ENTRIES(8), .PAW(PAW), .LB(1)) u_pmp
            (.cfg(pmp_cfg), .addr(pmp_addr), .mask(pmp_mask), .priv(pmp_priv),
             .paddr({t_ptag, m_a[11:0]}), .size({1'b0, m_size}),
             .is_read(m_ld), .is_write(!m_ld || m_amo), .is_exec(1'b0), .fail(m_pmpf), .fail_w());
        /* verilator lint_on PINCONNECTEMPTY */
        logic        m_uc, m_ucd;           // for a device; the last try of one, with its word in uc_q
        logic [63:0] m_u;
        always @(*) begin
            m_dw = '0;
            for (int w = 0; w < DWAYS; w++) begin
                m_w[w] = align(a_d[p][w], m_off, m_spos, m_s0, m_s01, m_s3, m_sen);
                hit[w] = a_t[p][w][TW] && a_t[p][w][TW-1:0] == t_ptag;
                sel[w] = hit[w] && !f_any;
                m_dw   = m_dw | ({64{sel[w]}} & m_w[w]);
            end
            m_f    = align(sdr(f_idx), m_off, m_spos, m_s0, m_s01, m_s3, m_sen);
            m_hit  = hit != '0;
            f_cv   = (sm_f[f_idx] & m_lmask) == m_lmask && sp[f_idx] && !sat[f_idx] && !szl[f_idx] &&   // it can forward
                     st_r[f_idx] == t_ptag;                                       // (not CBO.ZERO's: the load waits)
            f_ok   = f_cv && sdv[f_idx];                                                          // ... with its data
            m_bad  = m_mis || (tr_on && !(&m_hi || !(|m_hi)));
            // a data trigger (step 1.8 J1): the access's virtual address equal to an enabled trigger's, a load's (LR and
            // an AMO are loads here) or a store's (an SC's, an AMO's, CBO.ZERO's); before every other exception of the access
            m_tg   = 1'b0;
            for (int i = 0; i < 4; i++)
                if (((m_ld && trig_ld[i]) || ((!m_ld || m_amo) && trig_st[i])) && {m_hi, m_a[VA-2:0]} == trig_a[i])
                    m_tg = 1'b1;
            m_permt = m_ld ? t_r && (!m_amo || t_w) : t_w;
            m_perm = m_permt && !m_pmpf;
            m_uc   = uncached({t_ptag, m_a[11:0]});
            m_ucd  = p == 0 && m_ld && m_try && !m_id[LW] && lucd[m_id[LW-1:0]];
            m_u    = align(uc_q, m_off, m_spos, m_s0, m_s01, m_s3, m_sen);
        end
        if (p == 0) begin : g_ld0
            // an atomic's result in a cycle with no load in M (m_atw), on the device's word's mux (both are early)
            assign ld_nv[p] = (m_v && m_ld) || m_atw;
            assign ld_nt[p] = m_atw ? at_dst : m_dst;
            assign ld_d[p]  = (m_ucd || m_atw) ? (m_atw ? (at_sc ? {63'd0, at_res} : at_old) : m_u) :
                              m_dw | ({64{f_any}} & m_f);
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) m_atw <= 1'b0;
                else        m_atw <= at_ph == A_INJ && !m_atw && !(e_v && e_ld) && !flush_all;
            end
            always_ff @(posedge clk) if (m_amo) at_old <= ld_d[p];     // (the load part's word of its last M)
        end else begin : g_ld1
            assign ld_nv[p] = m_v && m_ld;
            assign ld_nt[p] = m_dst;
            assign ld_d[p]  = m_ucd ? m_u : m_dw | ({64{f_any}} & m_f);
        end

        // a store, port 0 alone
        if (p == 0) begin : g_st
            always_ff @(posedge clk) begin
                if (m_sw) begin
                    sm_f[m_sq] <= m_lmask;
                    st_r[m_sq] <= t_ptag;
                end
                for (int i = 0; i < NSQ; i++) begin
                    if (m_sw && m_sq == SW'(i)) begin
                        swa[i]   <= m_wa;
                        svx[i]   <= m_a[13:12];
                        smask[i] <= m_lmask;
                    end
                    if (sc_dec && sc_fail && sc_sq == SW'(i)) smask[i] <= 8'd0;    // an SC that fails stores no byte
                end
            end
            assign sw0_v    = m_sw;
            assign sw0_sq   = m_sq;
            assign sw0_wa   = m_wa;
            assign sw0_mask = m_lmask;
            assign sw0_z    = m_cbo;
            assign at_mset = m_v && (m_amo || m_sc);
            assign at_msq  = m_sq;
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) sp <= '0;
                else begin
                    for (int i = 0; i < NSQ; i++) begin
                        if (!sv[i]) sp[i] <= 1'b0;
                        else if (m_sw && m_sq == SW'(i)) sp[i] <= t_hit && t_w;
                    end
                end
            end
        end

        // ---- W
        logic            w_v, w_ld, w_try, w_ok, w_exc, w_miss, w_walk, w_live, w_uc, w_sd;
        logic            w_amo;
        logic            at_uc;
        logic [1:0]      w_cause;              // with w_exc: 0 misaligned, 1 an access fault, 2 a page fault, 3 a data trigger
        logic [63:0]     w_va;
        /* verilator lint_off UNUSEDSIGNAL */      // (port 0's: which atomic)
        logic            w_sc, w_lr;
        /* verilator lint_on UNUSEDSIGNAL */
        /* verilator lint_off UNUSEDSIGNAL */      // (port 0's: the device's address and size)
        logic [PAW-1:0]  w_a;
        logic [1:0]      w_size;
        /* verilator lint_on UNUSEDSIGNAL */
        logic [ROBW-1:0] w_rob;
        logic [NCK-1:0]  w_bm;
        logic [LW-1:0]   w_lq;
        always_ff @(posedge clk or negedge rst_n) begin
            if (!rst_n) w_v <= 1'b0;
            else        w_v <= m_live;
        end
        always_ff @(posedge clk) begin
            w_ld   <= m_ld;
            w_try  <= m_try;
            w_rob  <= m_rob;
            w_bm   <= m_bm;
            w_lq   <= m_lq;
            w_exc  <= m_tg || m_bad || (t_hit && !m_perm) || (t_hit && at_uc);
            w_cause <= m_tg ? 2'd3 : m_mis ? 2'd0 : m_bad ? 2'd2 : (t_hit && !m_perm) ? ((t_af || m_permt) ? 2'd1 : 2'd2) : 2'd1;
            w_amo  <= m_amo;
            w_sc   <= m_sc;
            w_lr   <= m_at == 4'd2;
            w_va   <= {m_hi, m_a[VA-2:0]};
            w_walk <= !m_bad && !m_tg && !t_hit;
            // a store is done with its translation; a load for a device waits for its turn, then takes uc_q
            w_ok   <= m_ucd || (t_hit && m_perm && !m_bad && !at_uc && (!m_ld || (!m_uc && (f_any ? f_ok : m_hit))));
            w_miss <= m_ld && t_hit && m_perm && !m_bad && !f_any && !m_hit && !m_uc;
            w_uc   <= m_ld && t_hit && m_perm && !m_bad && m_uc && !m_ucd && m_at == 4'd0;
            w_sd   <= m_ld && t_hit && m_perm && !m_bad && !m_uc && f_any && f_cv;     // (it waits only if no data)
            w_a    <= {t_ptag, m_a[11:0]};
            w_size <= m_size;
        end
        assign at_uc  = m_at != 4'd0 && m_uc;    // an atomic outside the cacheable memory
        assign w_live = w_v && !drop(w_try, w_bm);
        assign w_lives[p] = w_live && w_ld;
        assign w_oks[p]   = w_ok;
        assign w_excs[p]  = w_exc;
        assign w_sds[p]   = w_sd;
        assign w_lqs[p]   = w_lq;
        assign w_ucs[p]   = w_live && w_ld && w_uc;
        assign w_robs[p]  = w_rob;
        assign w_dbg[p]   = {w_sd, w_uc, w_walk, w_miss, w_exc, w_ok, w_try, w_ld, w_live};
        assign cmp_ld_valid[p] = w_live && w_ld && (w_ok || w_exc) && !w_amo;   // (an AMO completes as a store)
        assign cmp_ld_rob[p]   = w_rob;
        assign cmp_ld_exc[p]   = w_exc;
        assign cmp_ld_rp[p]    = w_try;
        assign cmp_ld_sd[p]    = w_try && lsd[w_lq];
        assign cmp_ld_cause[p] = w_cause;
        assign tv_v[p]         = w_live && w_exc;
        assign tv_rob[p]       = w_rob;
        assign tv_va[p]        = w_va;
        if (p == 0) begin : g_w0
            logic [SW-1:0] w_sq;
            logic [IW-1:0] w_id;
            // a store completes now with its data, or with an exception; else later, from sdone
            logic          st_now, st_late, p_any;
            logic [SW-1:0] p_idx;
            // (an SC completes through the atomic's state, below)
            always @(*) begin
                st_now  = w_live && !w_ld && !w_sc && (w_exc || (w_ok && sdv[w_sq]));
                st_late = w_live && !w_ld && !w_sc && !w_exc && w_ok && !sdv[w_sq];
                p_any   = 1'b0;
                p_idx   = '0;
                for (int i = NSQ - 1; i >= 0; i--) if (sdone[i] && sdv[i]) begin p_any = 1'b1; p_idx = SW'(i); end
            end
            assign sc_dec  = at_ph == A_RUN && w_live && w_sc && w_ok;
            assign sc_fail = !(resv_v && resv_a == w_a);
            assign sc_sq   = w_sq;
            // an atomic's completion, the last in turn
            assign at_go        = at_ph == A_CMP && (!at_sc || at_exc || sdv[at_sq]) && !st_now && !p_any && !rec;
            assign cmp_st_valid = st_now || (p_any && !rec) || at_go;
            assign cmp_st_rob   = st_now ? w_rob : p_any ? srob[p_idx] : at_rob;
            assign cmp_st_exc   = (st_now && w_exc) || (!st_now && !p_any && at_exc);
            assign cmp_st_cause = st_now ? w_cause : at_cause;
            // the atomic's state
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    at_ph  <= A_IDLE;
                    resv_v <= 1'b0;
                end else begin
                    if (flush_all) at_ph <= A_IDLE;
                    else case (at_ph)
                        A_IDLE:  if (m_v && !m_try && (m_amo || m_sc)) at_ph <= A_RUN;
                        A_RUN:   if (w_live && (w_amo || w_sc) && (w_ok || w_exc))
                                     at_ph <= w_exc ? A_CMP : w_amo ? A_DATA : A_INJ;
                        A_DATA:  if (at_sdw) at_ph <= A_INJ;
                        A_INJ:   if (m_atw) at_ph <= A_CMP;
                        default: if (at_go) at_ph <= A_IDLE;
                    endcase
                    // LR sets the reservation as it completes; SC clears it as it decides (not on an exception)
                    if (w_live && w_lr && w_ok) resv_v <= 1'b1;
                    else if (sc_dec) resv_v <= 1'b0;
                end
            end
            always_ff @(posedge clk) begin
                if (m_v && !m_try && (m_amo || m_sc)) begin
                    at_sc  <= m_sc;
                    at_w   <= m_size == 2'd2;
                    at_cmd <= m_at;
                    at_sq  <= m_sq;
                    at_dst <= m_dst;
                    at_rob <= m_rob;
                end
                if (w_live && w_lr && w_ok) resv_a <= w_a;
                if (at_ph == A_RUN && w_live && (w_amo || w_sc) && (w_ok || w_exc)) begin
                    at_exc <= w_exc;
                    at_cause <= w_cause;
                    at_res <= sc_fail;                             // an SC's result: 0 it stores, 1 it fails
                end
            end
            always_ff @(posedge clk) if (st_late) srob[w_sq] <= w_rob;
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) sdone <= '0;
                else begin
                    for (int i = 0; i < NSQ; i++) begin
                        if (!sv_n[i])                                         sdone[i] <= 1'b0;
                        else if (st_late && w_sq == SW'(i))                   sdone[i] <= 1'b1;
                        else if (!st_now && p_any && !rec && p_idx == SW'(i)) sdone[i] <= 1'b0;
                    end
                end
            end
            assign w_try0       = w_v && w_try;
            assign m_st0        = m_v && !m_ld;
            always_ff @(posedge clk) begin
                w_sq         <= m_sq;
                w_id         <= m_id;
                miss_line    <= {t_ptag, m_a[11:6]};
                miss_vx      <= m_a[13:12];
                tlb_miss_vpn <= m_a[VA-1:12];
            end
            assign miss_valid = w_live && w_miss;
            // a try of a load for a device whose turn it is: ask the device
            assign uc_ld_go   = w_live && w_ld && w_uc && w_try && ugo[w_lq];
            assign uc_ld_pre  = w_v && w_ld && w_uc && w_try;     // (flip-flops only: no ugo, no drop)
            assign uc_ld_lq   = w_lq;
            assign uc_ld_a    = w_a;
            assign uc_ld_size = w_size;
            assign miss_id    = w_id;
            assign w_id0      = w_id;
            assign tlb_miss   = w_live && w_walk;
            assign walk_id    = w_id;
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) swait <= '0;
                else begin
                    for (int i = 0; i < NSQ; i++) begin
                        if (!sv[i]) swait[i] <= 1'b0;
                        else if (w_live && !w_ld && w_sq == SW'(i)) swait[i] <= !(w_ok || w_exc);
                    end
                end
            end
        end else begin : g_w1
            assign w_ask1 = w_live && (w_miss || w_walk);
        end
    end

    assign w_done_try = w_try0;

    // the first M keeps what a try needs
    always_ff @(posedge clk) begin
        if (m_kpw[0]) kp0[m_ids[0]] <= m_kp[0];
        if (m_kpw[1]) kp1[m_ids[1][LW-1:0]] <= m_kp[1];
        for (int e = 0; e < NLQ; e++) begin
            if (m_kpw[1] && m_ids[1][LW-1:0] == LW'(e)) lkp1[e] <= 1'b1;
            else if (m_kpw[0] && m_ids[0] == IW'(e))    lkp1[e] <= 1'b0;
        end
    end

    // ---- a store's data: written with its valid bit
    logic        sd_w;
    logic [63:0] sd_rep;
    assign sd_w = sd_v;
    always @(*) begin
        case (sd_size)
            2'd0:    sd_rep = {8{sd_data[7:0]}};
            2'd1:    sd_rep = {4{sd_data[15:0]}};
            2'd2:    sd_rep = {2{sd_data[31:0]}};
            default: sd_rep = sd_data;
        endcase
    end
    always_ff @(posedge clk) if (sd_w || at_sdw) sd_f[sd_w ? sd_sq : at_sq] <= sd_w ? sd_rep : at_new;
    logic [63:0] sd2_rep;
    assign sd2_rep = sd2_size == 2'd2 ? {2{sd2_data[31:0]}} : sd2_data;     // (fsw, fsd)
    always_ff @(posedge clk) if (sd2_v) sd_f1[sd2_sq] <= sd2_rep;
    always_ff @(posedge clk) begin
        if (sd_w)  sd_lv[sd_sq]  <= 1'b0;
        if (sd2_v) sd_lv[sd2_sq] <= 1'b1;
    end
    // the bit goes when the entry is given out, not when its store leaves: a load that searches
    // as the store drains may still find it, and its data is right (nothing is given out in a
    // recovery's cycle)
    logic [NSQ-1:0] salloc;
    assign salloc = sring(sq_tail_q, sq_tail_q + sptr_t'(sq_alloc));
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) sdv <= '0;
        else begin
            for (int i = 0; i < NSQ; i++) begin
                if (salloc[i])                    sdv[i] <= 1'b0;
                else if ((sd_w && sd_sq == SW'(i)) || (sd2_v && sd2_sq == SW'(i))) sdv[i] <= 1'b1;
            end
        end
    end

    // CBO.ZERO's entry: from its first M (port 0's, sw0_*); none when the entry is given out
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) szl <= '0;
        else begin
            for (int i = 0; i < NSQ; i++) begin
                if (salloc[i])                     szl[i] <= 1'b0;
                else if (sw0_v && sw0_sq == SW'(i)) szl[i] <= sw0_z;
            end
        end
    end

    // an AMO's or SC's entry from its first M until it is decided (an SC's W, an AMO's new value): a load waits
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) sat <= '0;
        else begin
            for (int i = 0; i < NSQ; i++) begin
                if (!sv[i])                                                       sat[i] <= 1'b0;
                else if (at_mset && at_msq == SW'(i))                             sat[i] <= 1'b1;
                else if ((sc_dec && sc_sq == SW'(i)) || (at_sdw && at_sq == SW'(i))) sat[i] <= 1'b0;
            end
        end
    end

    // ---- what may let a waiting µop go. A try that a recovery dropped goes again
    logic ev;
    assign ev = m_st0 || w_ask1 || d3_v || fill_done || tlb_done || rec || uc_done || sd_w || sd2_v || sc_dec || at_sdw;
    logic launch_l, launch_s;
    assign launch_l = rt_v && !r_id[LW];
    assign launch_s = rt_v &&  r_id[LW];

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            lv <= '0; lwait <= '0; lretry <= '0; luc <= '0; lucd <= '0; lsd <= '0;
            sv <= '0; sretry <= '0;
        end else begin
            lv <= lv_n;
            sv <= sv_n;
            for (int e = 0; e < NLQ; e++) begin
                if (!lv[e]) begin
                    lwait[e]  <= 1'b0;
                    lretry[e] <= 1'b0;
                    luc[e]    <= 1'b0;
                    lucd[e]   <= 1'b0;
                    lsd[e]    <= 1'b0;
                end else begin
                    for (int p = 0; p < 2; p++)
                        if (w_lives[p] && w_lqs[p] == LW'(e) && w_sds[p]) lsd[e] <= 1'b1;
                    for (int p = 0; p < 2; p++)
                        if (w_ucs[p] && w_lqs[p] == LW'(e)) luc[e] <= 1'b1;
                    if (uc_done && uc_is_ld && uc_lq == LW'(e) && luc[e]) lucd[e] <= 1'b1;
                    for (int p = 0; p < 2; p++)
                        if (w_lives[p] && w_lqs[p] == LW'(e)) lwait[e] <= !(w_oks[p] || w_excs[p]);
                    // a load that waits for a device is to be tried as it is: cand holds it back until ugo (the head,
                    // the SQ drained), which no event may announce (the head with nothing else in flight: step 1.8 I1)
                    if (ev || (w_ucs[0] && w_lqs[0] == LW'(e)) || (w_ucs[1] && w_lqs[1] == LW'(e))) lretry[e] <= 1'b1;
                    else if (launch_l && r_id[LW-1:0] == LW'(e)) lretry[e] <= 1'b0;
                end
            end
            for (int i = 0; i < NSQ; i++) begin
                if (!sv[i]) sretry[i] <= 1'b0;
                else if (ev) sretry[i] <= 1'b1;
                else if (launch_s && r_id[SW-1:0] == SW'(i)) sretry[i] <= 1'b0;
            end
        end
    end

    // ---- what is not cacheable: the access to a device, one at a time (a load's from port 0's W, a store's
    // from the drain; never both, as a load goes only with the SQ drained)
    logic           uc_is_ld, st_uc_go;
    logic [LW-1:0]  uc_lq;
    logic [PAW-1:0] st_uc_a;
    logic [63:0]    st_uc_d;
    logic [7:0]     st_uc_m;
    always_ff @(posedge clk) begin
        for (int p = 0; p < 2; p++)
            if (w_ucs[p]) lrob[w_lqs[p]] <= w_robs[p];
        if (uc_ld_go) uc_lq <= uc_ld_lq;
        if (uc_req) uc_is_ld <= !uc_we;
        if (uc_done) uc_q <= uc_rdata;
    end
    // a load's device access, once asked for, is done: its load must commit, not be flushed by an interrupt or a
    // halt and run again (a device's register read twice; and the late answer would be taken by the next load
    // for a device in its LQ entry, LitexSystem/docs/BRINGUP.md 45). From the ask's cycle (in its W) until the load
    // leaves the LQ (its commit): the load is at the head then, so nothing else flushes it. In the ask's own cycle
    // uc_ld_pre, a try of a load for a device in W whether it asks or not (flip-flops only: OOO_TRAP's decision feeds
    // the front end, and the last Vivado run met by 0.218 ns): OOO_TRAP's flush_all comes a cycle after its decision
    // (OOO_CTRL's flush_q), so an interrupt decided in that cycle would not drop the ask, and the ask's drop itself
    // depends on the decision; holding an interrupt off a cycle more costs nothing
    logic uc_own;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)              uc_own <= 1'b0;
        else if (uc_ld_go)       uc_own <= 1'b1;
        else if (!lv[uc_lq])     uc_own <= 1'b0;
    end
    assign uc_hold = uc_own || uc_ld_pre;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)       uc_busy <= 1'b0;
        else if (uc_req)  uc_busy <= 1'b1;
        else if (uc_done) uc_busy <= 1'b0;
    end
    always @(*) begin
        uc_req   = st_uc_go || uc_ld_go;
        uc_we    = st_uc_go;
        uc_addr  = st_uc_go ? st_uc_a : uc_ld_a;
        uc_size  = st_uc_go ? (st_uc_m == 8'hff ? 2'd3 : (st_uc_m & 8'h0f) == 8'h0f || (st_uc_m & 8'hf0) == 8'hf0 ? 2'd2 :
                              (st_uc_m & 8'h55) == 8'd0 || (st_uc_m & 8'haa) == 8'd0 ? 2'd0 : 2'd1) : uc_ld_size;
        uc_wdata = st_uc_d;
        uc_wmask = st_uc_m;
    end

    // ---- the drain
    sptr_t         dp;                         // the next store to start
    logic [2:0]    dk;                         // ... its word, if CBO.ZERO's (8 words of zeros, then it leaves)
    logic          d0_z, d1_z, d2_z;
    logic [2:0]    d1_k, d2_k;
    logic          d_wait;                     // after a miss, for a fill
    logic          d0_v, d1_v, d2_v, d_back;
    logic          d1_st, d2_st;               // a tag was written since its lookup began
    sptr_t         d1_p, d2_p;
    logic [8:0]    d1_a, d2_a;
    logic [1:0]    d1_x, d2_x;                 // svx: the set's top bits
    logic [7:0]    d1_m, d2_m;
    logic [DWAYS-1:0] d_hit;
    logic [DB-1:0] d2_way, d1_way;
    logic          d2_hit, d2_uc;              // (a store for a device: to it, not to the D$)
    logic [63:0]   d2_d;
    logic [TW-1:0] d1_tag;
    logic [PAW-1:6] d2_line;
    assign d0_v   = dp != sq_cmt && !d_wait && !d_back;
    assign d0_set = {svx[dp[SW-1:0]], swa[dp[SW-1:0]][8:3]};
    assign d0_z   = szl[dp[SW-1:0]];
    always @(*) begin
        d1_tag = st_r[d1_p[SW-1:0]];
        d1_way = '0;
        for (int w = 0; w < DWAYS; w++) begin
            d_hit[w] = s_t[w][TW] && s_t[w][TW-1:0] == d1_tag;
            if (d_hit[w]) d1_way = DB'(w);
        end
        // a fill's word first; a tag written since the lookup began sends the store back; a store for a
        // device goes to it when no access to a device is out, else it goes back
        st_uc_go = d2_v && d2_uc && !uc_busy;
        d_back  = d2_v && (d2_uc ? uc_busy : (!d2_hit || rf_en || tw_en || d2_st));
        dw_en   = rf_en || (d2_v && !d2_uc && d2_hit && !tw_en && !d2_st);
        dw_way  = rf_en ? rf_way : d2_way;
        dw_addr = rf_en ? rf_addr : {d2_x, d2_a};
        dw_data = rf_en ? rf_data : d2_d;
        dw_strb = rf_en ? rf_strb : d2_m;
        st_miss_valid = d2_v && !d2_uc && !d2_hit && !tw_en && !d2_st;
        st_miss_line  = d2_line;
        st_miss_vx    = d2_x;
        dirty_set = d2_v && !d2_uc && d2_hit && !rf_en && !tw_en && !d2_st;
        wt_valid  = dirty_set;
        wt_addr   = {d2_line, d2_a[2:0], 3'b000};
        wt_data   = d2_d;
        wt_mask   = d2_m;
        st_uc_a   = {d2_line, d2_a[2:0], low_byte(d2_m)};     // its first byte (a device chooses a register by it, step 1.8 I1)
        st_uc_d   = d2_d;
        st_uc_m   = d2_m;
        dirty_way = d2_way;
        dirty_idx = {d2_x, d2_a[8:3]};
    end
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            dp <= '0; dk <= '0; d_wait <= 1'b0; d1_v <= 1'b0; d2_v <= 1'b0; d3_v <= 1'b0;
        end else begin
            d3_v <= (dirty_set || st_uc_go) && (!d2_z || d2_k == 3'd7);     // (CBO.ZERO's entry: after its last word)
            if (d_back) begin
                dp   <= d2_p;
                dk   <= d2_k;
                d1_v <= 1'b0;
                d2_v <= 1'b0;
                if (st_miss_valid) d_wait <= 1'b1;
            end else begin
                if (d0_v) begin
                    if (d0_z && dk != 3'd7) dk <= dk + 3'd1;
                    else begin dp <= dp + 1'b1; dk <= 3'd0; end
                end
                d1_v <= d0_v;
                d2_v <= d1_v;
            end
            if (fill_done) d_wait <= 1'b0;
        end
    end
    always_ff @(posedge clk) begin
        d1_st   <= tw_en;
        d2_st   <= d1_st || tw_en;
        d1_p    <= dp;
        d1_a    <= d0_z ? {swa[dp[SW-1:0]][8:3], dk} : swa[dp[SW-1:0]];
        d1_x    <= svx[dp[SW-1:0]];
        d1_m    <= d0_z ? 8'hff : smask[dp[SW-1:0]];
        d1_z    <= d0_z;
        d1_k    <= d0_z ? dk : 3'd0;
        d2_z    <= d1_z;
        d2_k    <= d1_k;
        d2_p    <= d1_p;
        d2_a    <= d1_a;
        d2_x    <= d1_x;
        d2_m    <= d1_m;
        d2_hit  <= d_hit != '0;
        d2_way  <= d1_way;
        d2_d    <= d1_z ? 64'd0 : sdr(d1_p[SW-1:0]);
        d2_line <= {d1_tag, d1_a[8:3]};
        d2_uc   <= uncached({d1_tag, d1_a, 3'b000});
    end

    // ---- the stall recorder's (OOO_REC, LitexSystem/docs/BRINGUP.md 50). A load's history in its LQ entry, from its
    // allocation: W on port 0, on port 1, a miss, a walk, a wait for anything else, an answer of the miss handler or the
    // walk to it, the tries launched (2 bits, to 3)
    logic [NLQ-1:0][7:0] lh;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) lh <= '0;
        else begin
            for (int e = 0; e < NLQ; e++) begin
                if (!lv[e]) lh[e] <= '0;
                else begin
                    for (int p = 0; p < 2; p++)
                        if (w_lives[p] && w_lqs[p] == LW'(e)) begin
                            lh[e][p] <= 1'b1;
                            if (w_dbg[p][5])                                            lh[e][2] <= 1'b1;
                            if (w_dbg[p][6])                                            lh[e][3] <= 1'b1;
                            if (!w_dbg[p][3] && !w_dbg[p][4] && !w_dbg[p][5] && !w_dbg[p][6]) lh[e][4] <= 1'b1;
                        end
                    if (done_v && done_id == IW'(e)) lh[e][5] <= 1'b1;
                    if (launch_l && r_id[LW-1:0] == LW'(e) && lh[e][7:6] != 2'd3) lh[e][7:6] <= lh[e][7:6] + 2'd1;
                end
            end
        end
    end
    // what happens now: W of port 0 (with its id) and port 1 (with its LQ entry), a try launched, an answer, the drain,
    // a device, a recovery, a store's data, a store's address in M
    assign dbg_ev = {m_st0, sd_w || sd2_v, tlb_flush, flush_all, restore, uc_done, uc_req, d_back, d3_v, st_miss_valid,
                     tlb_done, fill_done, done_id, done_v, r_id, rt_v,
                     w_lqs[1], w_dbg[1][8], w_dbg[1][6:3], w_dbg[1][0],                 // (port 1: loads only, no try)
                     w_id0, w_dbg[0]};
    assign dbg_wr = {dbg_ev[47:36], 5'd0, dbg_ev[30], 5'd0, dbg_ev[24], 9'd0, dbg_ev[14], 13'd0, dbg_ev[0]};
    // the state: the LQ's and SQ's flags, the pointers, the tries' choice, the atomic, a device, the drain, the histories
    assign dbg_st = {3'd0, lh,
                     resv_v, d2_v, d1_v, d_wait, uc_own, uc_busy, at_ph, r_id, r_q, p_id, p_v, r_dv, r_qv, r_busy,
                     dk, dp, sq_tail_q, sq_cmt, sq_head, lq_tail_q, lq_head,
                     szl, sat, sdone, sdv, sretry, swait, sp, sv,
                     lkp1, lsd, lucd, luc, lretry, lwait, lv};

endmodule : OOO_LSU4
