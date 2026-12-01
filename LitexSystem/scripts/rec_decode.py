#!/usr/bin/env python3
#---------------------------------------------------------------------------
# rec_decode.py : the stall recorder's dump, readable (OOO_REC, BRINGUP.md 50)
#
#   python3 scripts/rec_decode.py <log> [-n N] [-d K] [-s]
#
# <log>: what hang_dpc.tcl (or SIM/STRESS's bench) printed: lines "REC <name>
# <value>" for STATUS, CYCLE, FCYC, MCYC, CONF and "REC W <index> <value>" for
# the words read through INDEX / DATA. The last dump is taken, or -d K the K-th
# (from 1). -n: the last N entries of the ring only (default all). -s: a line
# for each dump instead (the time of hang_dpc.tcl's line before it, the ring's
# entries, the stall, the oldest load and its history, the ROB's head, the
# walker and the miss handler).
#
# The layout is OOO_CPU's (RTL/CPU/OOO/OOO_CPU, OOO_CORE, OOO_LSU4): an entry is
# {the cycle's low 16 bits, 56 event bits}; the state 512 bits, latched at the
# freeze. Change it here when they change.
#---------------------------------------------------------------------------
import re
import sys

EV = [  # (bit, width, name): the event word
    (0, 1, 'W0'), (1, 1, 'ld'), (2, 1, 'try'), (3, 1, 'ok'), (4, 1, 'exc'), (5, 1, 'miss'), (6, 1, 'walk'),
    (7, 1, 'uc'), (8, 1, 'sd'), (9, 5, 'id'),
    (14, 1, 'W1'), (15, 1, 'ok'), (16, 1, 'exc'), (17, 1, 'miss'), (18, 1, 'walk'), (19, 1, 'sd'), (20, 4, 'lq'),
    (24, 1, 'rt_v'), (25, 5, 'r_id'), (30, 1, 'done_v'), (31, 5, 'done_id'), (36, 1, 'fill_done'), (37, 1, 'tlb_done'),
    (38, 1, 'st_miss'), (39, 1, 'd3_v'), (40, 1, 'd_back'), (41, 1, 'uc_req'), (42, 1, 'uc_done'), (43, 1, 'restore'),
    (44, 1, 'flush_all'), (45, 1, 'tlb_flush'), (46, 1, 'sd_w'), (47, 1, 'm_st0'),
    (48, 1, 'commit'), (49, 1, 'trap'), (50, 1, 'replay'), (51, 1, 'rob_restore'), (52, 1, 'head_mem'),
    (53, 1, 'head_done'), (54, 1, 'irq_pend'), (55, 1, 'uc_hold')]
DM_ST = ['IDLE', 'LOOK', 'SINV', 'SYW', 'INV', 'AR', 'R', 'TAG', 'DONE', 'UAW', 'UW', 'UB', 'UAR', 'UR', 'FL', 'FLW',
         'PRD', 'PANS', 'DWR']
PTW_ST = ['IDLE', 'REQ', 'WAIT', 'DONE', 'DROP']
AT_PH = ['IDLE', 'RUN', 'DATA', 'INJ', 'CMP']
AXI = ['d_bready', 'd_bvalid', 'd_wready', 'd_wvalid', 'd_awready', 'd_awvalid', 'd_rready', 'd_rvalid', 'd_arready',
       'd_arvalid', 'l_rready', 'l_rvalid', 'l_arready', 'l_arvalid', 'p_bvalid', 'p_wvalid', 'p_awvalid', 'p_rvalid',
       'p_arready', 'p_arvalid', 'm_rvalid', 'm_arready', 'm_arvalid', 'i_rvalid', 'i_arvalid']


def f(v, b, w=1):
    return (v >> b) & ((1 << w) - 1)


def ident(i):
    return ('L%d' % i) if i < 16 else ('S%d' % (i - 16))


def ev_text(e):
    out = []
    if f(e, 0):
        k = [n for b, w, n in EV[1:9] if f(e, b)]
        out.append('W0[%s %s]' % (ident(f(e, 9, 5)), ' '.join(k) or 'wait'))
    if f(e, 14):
        k = [n for b, w, n in EV[11:16] if f(e, b)]
        out.append('W1[L%d %s]' % (f(e, 20, 4), ' '.join(k) or 'wait'))
    if f(e, 24):
        out.append('try %s' % ident(f(e, 25, 5)))
    if f(e, 30):
        out.append('answer %s' % ident(f(e, 31, 5)))
    for b, w, n in EV[21:]:
        if w == 1 and f(e, b) and n not in ('head_mem', 'head_done', 'irq_pend'):
            out.append(n)
    flags = ''.join(c for c, b in (('M', 52), ('D', 53), ('I', 54)) if f(e, b))
    return ' '.join(out), flags


def read_dumps(path):
    dumps, when = [], '?'
    for line in open(path, errors='replace'):
        m = re.match(r'(\d\d:\d\d:\d\d) ', line)
        if m:
            when = m.group(1)
        m = re.search(r'REC (STATUS|CYCLE|FCYC|MCYC|CONF) (0x[0-9a-fA-F]+)', line)
        if m:
            if m.group(1) == 'STATUS':
                dumps.append(({}, {}, when))                # a new dump
            if dumps:
                dumps[-1][0][m.group(1)] = int(m.group(2), 16)
            continue
        m = re.search(r'REC W (\d+) (0x[0-9a-fA-F]+)', line)
        if m and dumps:
            dumps[-1][1][int(m.group(1))] = int(m.group(2), 16)
    return dumps


def state_of(regs, words):
    conf = regs.get('CONF', 0x09381010)
    depth, ns = 1 << f(conf, 24, 8), f(conf, 8, 8)
    s = 0
    for i in range(ns):
        s |= words.get(depth * 4 + i, 0) << (32 * i)
    return s


def summary(dumps):
    print('  #  time     ring  stall      oldest load: v wait retry uc | W0 W1 miss walk other answered tries   '
          'ROB head          PTW   DMISS2')
    for k, (regs, words, when) in enumerate(dumps, 1):
        st = regs.get('STATUS', 0)
        s = state_of(regs, words)
        lqh = f(s, 240, 5) & 15
        h = f(s, 301 + 8 * lqh, 8)
        ol = ('L%-2d %d %d %d %d | %d %d %d %d %d %d %d' % (lqh, f(s, lqh), f(s, 16 + lqh), f(s, 32 + lqh), f(s, 48 + lqh),
              f(h, 0), f(h, 1), f(h, 2), f(h, 3), f(h, 4), f(h, 5), f(h, 6, 2))) if f(s, lqh) else 'none'
        hd = f(s, 438, 5)
        head = '%s%s ns %d nsb %d p%d' % ('ld' if f(hd, 4) else 'st' if f(hd, 3) else '--', ' done' if f(hd, 2) else '',
                                          f(s, 444), f(s, 448), f(s, 449, 2))
        pst, dst = f(s, 451, 3), f(s, 464, 5)
        n = 512 if f(st, 22) else f(st, 0, 16)
        print('%3d  %s %4d %10d  %-46s %-17s %-5s %s' % (
            k, when, n, (regs.get('FCYC', 0) - regs.get('MCYC', 0)) & 0xffffffff, ol, head,
            PTW_ST[pst] if pst < 5 else pst, DM_ST[dst] if dst < len(DM_ST) else dst))


def main():
    args = sys.argv[1:]
    last_n, pick, summ = None, None, False
    if '-n' in args:
        i = args.index('-n'); last_n = int(args[i + 1]); del args[i:i + 2]
    if '-d' in args:
        i = args.index('-d'); pick = int(args[i + 1]); del args[i:i + 2]
    if '-s' in args:
        args.remove('-s'); summ = True
    if len(args) != 1:
        print('usage: rec_decode.py <log> [-n N] [-d K] [-s]'); sys.exit(1)
    dumps = read_dumps(args[0])
    if not dumps:
        print('no recorder dump in', args[0]); sys.exit(1)
    if summ:
        summary(dumps); return
    k = len(dumps) if pick is None else pick
    regs, words, when = dumps[k - 1]
    st, conf = regs['STATUS'], regs.get('CONF', 0x09381010)
    depth, ns = 1 << f(conf, 24, 8), f(conf, 8, 8)
    frozen, wrapped, wp = f(st, 23), f(st, 22), f(st, 0, 16)
    fcyc, mcyc = regs.get('FCYC', 0), regs.get('MCYC', 0)
    print('dumps in the log: %d; this is #%d (after %s)' % (len(dumps), k, when))
    print('STATUS 0x%08x: frozen %d, wrapped %d, TH %d, wp %d;  CYCLE %d, FCYC %d, MCYC %d: the head still %d cycles '
          'at the freeze' % (st, frozen, wrapped, f(st, 16, 6), wp, regs.get('CYCLE', 0), fcyc, mcyc, (fcyc - mcyc) & 0xffffffff))

    # ---- the state
    s = 0
    for i in range(ns):
        s |= words.get(depth * 4 + i, 0) << (32 * i)
    print('\n== the state at the freeze')
    lqh, lqt = f(s, 240, 5), f(s, 245, 5)
    sqh, sqc, sqt = f(s, 250, 5), f(s, 255, 5), f(s, 260, 5)
    print('LQ head %d tail %d (%d);  SQ head %d committed %d tail %d;  drain dp %d dk %d' %
          (lqh & 15, lqt & 15, (lqt - lqh) & 31, sqh & 15, sqc & 15, sqt & 15, f(s, 265, 5) & 15, f(s, 270, 3)))
    print('tries: r_busy %d r_qv %d r_dv %d p_v %d p_id %s r_q %s r_id %s;  atomic %s;  uc_busy %d uc_own %d;  '
          'd_wait %d d1_v %d d2_v %d;  resv_v %d' %
          (f(s, 273), f(s, 274), f(s, 275), f(s, 276), ident(f(s, 277, 5)), ident(f(s, 282, 5)), ident(f(s, 287, 5)),
           AT_PH[f(s, 292, 3)] if f(s, 292, 3) < 5 else f(s, 292, 3), f(s, 295), f(s, 296), f(s, 297), f(s, 298),
           f(s, 299), f(s, 300)))
    print('LQ entry: v wait retry uc ucd sd kp1 | history W0 W1 miss walk other answered tries')
    for e in range(16):
        h = f(s, 301 + 8 * e, 8)
        mark = ' <- the oldest load' if e == lqh & 15 and f(s, e) else ''
        print('  L%-2d %d %d %d %d %d %d %d | %d %d %d %d %d %d %d%s' %
              (e, f(s, e), f(s, 16 + e), f(s, 32 + e), f(s, 48 + e), f(s, 64 + e), f(s, 80 + e), f(s, 96 + e),
               f(h, 0), f(h, 1), f(h, 2), f(h, 3), f(h, 4), f(h, 5), f(h, 6, 2), mark))
    print('SQ entry: v translated wait retry data done atomic zero')
    for e in range(16):
        if f(s, 112 + e) or f(s, 192 + e):
            print('  S%-2d %d %d %d %d %d %d %d %d' % (e, f(s, 112 + e), f(s, 128 + e), f(s, 144 + e), f(s, 160 + e),
                                                    f(s, 176 + e), f(s, 192 + e), f(s, 208 + e), f(s, 224 + e)))
    hd = f(s, 438, 5)
    print('ROB head %d: valid %d, ld %d st %d done %d exc %d replay %d, ns %d;  irq_pend %d, dbg_mode %d, uc_hold %d, '
          'ns_busy %d, priv %d, tr_on %d' %
          (f(s, 432, 6), f(s, 443), f(hd, 4), f(hd, 3), f(hd, 2), f(hd, 1), f(hd, 0), f(s, 444), f(s, 445), f(s, 446),
           f(s, 447), f(s, 448), f(s, 449, 2), f(s, 462)))
    pst = f(s, 451, 3)
    print('PTW %s, asker %d (%s), level %d' % (PTW_ST[pst] if pst < 5 else pst, f(s, 454, 6),
                                             'the fetch' if f(s, 459) else ident(f(s, 454, 5)), f(s, 460, 2)))
    dst = f(s, 464, 5)
    fid = f(s, 480, 6)
    print('DMISS2 %s, lines asked %d, write out %d, device %d entry %d debugger %d/%d, beat %d, fill for %s' %
          (DM_ST[dst] if dst < len(DM_ST) else dst, f(s, 469, 3), f(s, 472), f(s, 473), f(s, 474), f(s, 475), f(s, 476),
           f(s, 477, 3), ident(fid & 31) if fid & 32 else 'a store / nobody'))
    print('buses: ' + ' '.join(n for i, n in enumerate(AXI) if f(s, 486 + i)))

    # ---- the ring, oldest first
    n = depth if wrapped else wp
    order = [(wp + k) % depth for k in range(n)] if wrapped else list(range(wp))
    ents = []
    for i in order:
        w = words.get(4 * i, 0) | (words.get(4 * i + 1, 0) << 32) | (words.get(4 * i + 2, 0) << 64)
        ents.append((i, w & ((1 << 56) - 1), (w >> 56) & 0xffff))
    # each entry's cycle, back from the freeze: an older entry's 16 bits taken as the closest before the next one's
    cyc, nxt = [0] * len(ents), fcyc
    for k in range(len(ents) - 1, -1, -1):
        t = ents[k][2]
        nxt = nxt - ((nxt - t) & 0xffff)
        cyc[k] = nxt
    print('\n== the ring (%d entries, oldest first; cycle relative to the freeze, then to the head\'s last move; '
          'M head a load/store, D head done, I interrupt pending)' % len(ents))
    first = 0 if last_n is None else max(0, len(ents) - last_n)
    for k in range(first, len(ents)):
        i, e, t = ents[k]
        txt, flags = ev_text(e)
        print('%4d %8d %8d %-3s %s' % (i, cyc[k] - fcyc, cyc[k] - mcyc, flags, txt))


if __name__ == '__main__':
    main()
