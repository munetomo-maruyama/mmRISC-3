#!/usr/bin/env python3
# figs.py : the white paper's figures, English and Japanese (figs/<name>_en.svg, figs/<name>.svg)
#   python3 figs.py      (make_pdf.sh runs it)
import os

NAVY, YEL, LNAVY, LYEL, GRAY, TEXT, RED, GREEN = "#283272", "#F2A900", "#E6E8F3", "#FFF3D6", "#6A6A6A", "#222222", "#C0392B", "#2E8B57"
FONT = "'Noto Sans','Noto Sans CJK JP',sans-serif"
HERE = os.path.dirname(os.path.abspath(__file__))


class S:
    def __init__(self, w, h):
        self.w, self.h, self.o = w, h, []

    def rect(self, x, y, w, h, fill=LNAVY, stroke=NAVY, r=4, sw=1.2, dash=None):
        d = f' stroke-dasharray="{dash}"' if dash else ""
        self.o.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"{d}/>')

    def text(self, x, y, s, fs=11, fill=TEXT, anchor="middle", bold=False, italic=False):
        b = ' font-weight="bold"' if bold else ""
        it = ' font-style="italic"' if italic else ""
        lines = s.split("\n")
        y0 = y - (len(lines) - 1) * fs * 0.6
        for i, l in enumerate(lines):
            l = l.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
            self.o.append(f'<text x="{x}" y="{y0 + i * fs * 1.2:.1f}" font-size="{fs}" fill="{fill}" text-anchor="{anchor}"{b}{it} dominant-baseline="middle">{l}</text>')

    def box(self, x, y, w, h, s, fill=LNAVY, stroke=NAVY, fs=10.5, bold=False, sub=None, subfs=8.5):
        self.rect(x, y, w, h, fill, stroke)
        if sub:
            self.text(x + w / 2, y + h / 2 - subfs * 0.75, s, fs, NAVY, bold=True)
            self.text(x + w / 2, y + h / 2 + fs * 0.75, sub, subfs, TEXT)
        else:
            self.text(x + w / 2, y + h / 2, s, fs, NAVY if bold else TEXT, bold=bold)

    def line(self, x1, y1, x2, y2, stroke=NAVY, sw=1.4, arrow=True, dash=None):
        a = ' marker-end="url(#ah)"' if arrow else ""
        d = f' stroke-dasharray="{dash}"' if dash else ""
        self.o.append(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{stroke}" stroke-width="{sw}"{a}{d}/>')

    def path(self, d, stroke=NAVY, sw=1.4, fill="none", arrow=True, dash=None):
        a = ' marker-end="url(#ah)"' if arrow else ""
        ds = f' stroke-dasharray="{dash}"' if dash else ""
        self.o.append(f'<path d="{d}" stroke="{stroke}" stroke-width="{sw}" fill="{fill}"{a}{ds}/>')

    def svg(self):
        head = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {self.w} {self.h}" width="{self.w}" height="{self.h}" font-family="{FONT}">'
                f'<defs><marker id="ah" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">'
                f'<path d="M0,0 L10,5 L0,10 z" fill="{NAVY}"/></marker></defs><rect width="100%" height="100%" fill="#fff"/>')
        return head + "".join(self.o) + "</svg>"


def save(name, lang, s):
    fn = os.path.join(HERE, "figs", name + ("_en" if lang == "en" else "") + ".svg")
    open(fn, "w").write(s.svg())


# ----------------------------------------------------------------------------- 1 environment
def fig_env(L):
    t = {"en": dict(mac="Apple Silicon Mac (macOS)", ub="Ubuntu 24.04 arm64 VM (Parallels)", cc="Claude Code (Claude Opus 5.5)",
                    tools="Verilator, Spike, riscv-arch-test,\nLiteX, gcc 14, OpenOCD, openFPGALoader",
                    win="Windows 11 Arm VM", viv="Vivado 2025.1\n(x86 emulation)", sh="shared\nfolder",
                    auth="The author", auth2="goals, choices,\nVivado runs, the board", gh="GitHub\n(dev branch)",
                    board="Digilent Nexys Video\n(XC7A200T-1)", j12="J12 USB-JTAG: program, flash",
                    j13="J13 USB-UART: console", ja="Pmod JA: debugger (FT2232H)", eth="Ethernet: TFTP server",
                    sd="microSD (J3): BusyBox / Debian 13", prompt="prompts in Japanese,\nresults from the board"),
         "ja": dict(mac="Apple Silicon の Mac(macOS)", ub="Ubuntu 24.04 arm64 の VM(Parallels)", cc="Claude Code(Claude Opus 5.5)",
                    tools="Verilator、Spike、riscv-arch-test、\nLiteX、gcc 14、OpenOCD、openFPGALoader",
                    win="Windows 11 Arm の VM", viv="Vivado 2025.1\n(x86 エミュレーション)", sh="共有\nフォルダ",
                    auth="作者", auth2="目標、選択、\nVivado の実行、ボード", gh="GitHub\n(dev ブランチ)",
                    board="Digilent Nexys Video\n(XC7A200T-1)", j12="J12 USB-JTAG: 書き込み、フラッシュ",
                    j13="J13 USB-UART: コンソール", ja="Pmod JA: デバッガ(FT2232H)", eth="Ethernet: TFTP サーバ",
                    sd="microSD(J3): BusyBox / Debian 13", prompt="日本語のプロンプト、\nボードの結果")}[L]
    s = S(800, 330)
    s.rect(10, 10, 500, 310, "#FAFAFC", GRAY, dash="5,3")
    s.text(260, 26, t["mac"], 11, GRAY, bold=True)
    s.rect(25, 42, 300, 200, LNAVY, NAVY)
    s.text(175, 58, t["ub"], 10.5, NAVY, bold=True)
    s.box(40, 72, 270, 52, t["cc"], LYEL, YEL, 12, bold=True)
    s.box(40, 136, 270, 52, t["tools"], "#fff", NAVY, 9.5)
    s.box(40, 200, 270, 32, t["gh"].replace("\n", " "), "#fff", NAVY, 9.5)
    s.rect(370, 42, 125, 200, LNAVY, NAVY)
    s.text(432, 58, t["win"], 9.5, NAVY, bold=True)
    s.box(382, 110, 101, 60, t["viv"], "#fff", NAVY, 9.5)
    s.line(312, 162, 380, 140)
    s.line(380, 150, 312, 172)
    s.text(346, 128, t["sh"], 8.5, GRAY)
    s.box(40, 262, 200, 46, t["auth"], LYEL, YEL, 11, bold=True, sub=t["auth2"].replace("\n", " "), subfs=8)
    s.text(370, 285, t["prompt"], 8.5, GRAY)
    s.line(240, 285, 300, 285, arrow=False)
    s.line(300, 285, 300, 246)
    s.box(580, 20, 205, 60, t["board"], LYEL, YEL, 11, bold=True)
    items = [t["j12"], t["j13"], t["ja"], t["eth"], t["sd"]]
    for i, it in enumerate(items):
        y = 100 + i * 42
        s.box(580, y, 205, 32, it, "#fff", NAVY, 9)
        if i < 4:
            s.line(510, 150 + i * 14, 578, y + 16)
    save("fig_env_wp", L, s)


# ----------------------------------------------------------------------------- 2 in order / out of order
def fig_ooo(L):
    t = {"en": dict(io="In order, one at a time (like mmRISC-2)", oo="Out of order, several at a time (mmRISC-3)",
                    i1="① load A (cache miss)", i2="② add (uses A)", i3="③ mul (independent)", i4="④ load B (independent)",
                    wait="waits", cyc="time (cycles) →", done="results committed in program order (the reorder buffer)",
                    note1="②③④ all wait behind ①", note2="③④ run while ① waits; ② starts as soon as A arrives"),
         "ja": dict(io="インオーダ、1 つずつ(mmRISC-2 のような)", oo="アウトオブオーダ、同時に複数(mmRISC-3)",
                    i1="① load A(キャッシュにない)", i2="② add(A を使う)", i3="③ mul(無関係)", i4="④ load B(無関係)",
                    wait="待ち", cyc="時間(サイクル)→", done="結果はプログラムの順に確定(リオーダバッファ)",
                    note1="②③④ はすべて ① の後ろで待つ", note2="① を待つ間に ③④ が進み、② は A が届けばすぐ始まる")}[L]
    s = S(800, 292)
    def panel(x0, title, rows, note):
        s.text(x0 + 190, 18, title, 11.5, NAVY, bold=True)
        s.line(x0 + 160, 132, x0 + 385, 132)
        s.text(x0 + 272, 146, t["cyc"], 8.5, GRAY)
        for i, (lab, segs) in enumerate(rows):
            y = 36 + i * 23
            s.text(x0 + 4, y + 8, lab, 8.6, TEXT, anchor="start")
            for (a, b, kind) in segs:
                fill = {"run": NAVY, "wait": "#D9DCEA", "mem": YEL}[kind]
                s.rect(x0 + 160 + a * 11, y, (b - a) * 11, 16, fill, fill, r=2, sw=0.5)
        s.text(x0 + 190, 166, note, 9, NAVY)
    rows_io = [(t["i1"], [(0, 1, "run"), (1, 12, "mem")]), (t["i2"], [(1, 12, "wait"), (12, 13, "run")]),
               (t["i3"], [(1, 13, "wait"), (13, 15, "run")]), (t["i4"], [(1, 15, "wait"), (15, 16, "run"), (16, 20, "mem")])]
    rows_oo = [(t["i1"], [(0, 1, "run"), (1, 12, "mem")]), (t["i2"], [(1, 12, "wait"), (12, 13, "run")]),
               (t["i3"], [(1, 3, "run")]), (t["i4"], [(1, 2, "run"), (2, 13, "mem")])]
    panel(0, t["io"], rows_io, t["note1"])
    panel(405, t["oo"], rows_oo, t["note2"])
    s.rect(120, 190, 560, 90, LYEL, YEL)
    lab = {"en": ["Superscalar: decode, rename and finish several instructions in each cycle (mmRISC-3: 4, with 6 able to start)",
                  "Out of order: an instruction starts when its inputs are ready, not when its turn comes",
                  "Branch prediction: guess where the program goes next, so the work ahead is never empty",
                  "Reorder buffer: whatever order the work was done in, results become final in program order"],
           "ja": ["スーパスカラ: 1 サイクルに複数の命令を解読し、名前を付け替え、終える(mmRISC-3: 4 つ、始められるのは 6 つ)",
                  "アウトオブオーダ: 命令は順番が来たときではなく、入力がそろったときに始まる",
                  "分岐予測: プログラムが次にどこへ行くかを予想し、先の仕事を絶やさない",
                  "リオーダバッファ: どの順で処理しても、結果はプログラムの順に確定する"]}[L]
    for i, l in enumerate(lab):
        s.text(135, 205 + i * 20, "• " + l, 9.2, TEXT, anchor="start")
    save("fig_ooo", L, s)


# ----------------------------------------------------------------------------- 3 the core
def fig_core(L):
    en = L == "en"
    bands = [
        ("Fetch & predict" if en else "フェッチと予測", [("uBTB", "next block, 1 cycle" if en else "次のブロック、1 サイクル"), ("I$ 128 KB", "8 ways, 32 B/cycle" if en else "8 ウェイ、32 B/サイクル"),
                                                     ("TAGE", "branch direction" if en else "分岐の向き"), ("BTB 256", "indirect jumps" if en else "間接ジャンプ"), ("RAS 16", "returns" if en else "リターン"), ("FTQ 32", "fetched blocks" if en else "フェッチしたブロック")]),
        ("Decode" if en else "デコード", [("Fetch buffer", "8 blocks" if en else "8 ブロック"), ("Predecode", "branch targets" if en else "分岐先"), ("Decoder ×4", "RVC expanded" if en else "RVC を展開")]),
        ("Rename & dispatch" if en else "リネームと発送", [("Rename ×4", "RAT, free list, 12 checkpoints" if en else "RAT、フリーリスト、チェックポイント 12"), ("Busy bits", "operand ready?" if en else "入力はそろったか"), ("FP rename", "64 FP registers" if en else "FP レジスタ 64")]),
        ("Wait & issue" if en else "待機と発行", [("Issue queue 24", "6 issues / cycle" if en else "毎サイクル 6 発行"), ("FP queue 12", "2 issues" if en else "2 発行"), ("ROB 48", "program order" if en else "プログラムの順"), ("LQ 16 / SQ 16", "loads, stores" if en else "ロード、ストア")]),
        ("Registers" if en else "レジスタ", [("PRF 80 × 64 bit", "10 reads, 6 writes" if en else "読み 10、書き 6"), ("FP PRF 64", "4 reads, 3 writes" if en else "読み 4、書き 3")]),
        ("Execute" if en else "実行", [("ALU0", "+branch, CSR, MUL, DIV" if en else "+分岐、CSR、乗除算"), ("ALU1", ""), ("ALU2", ""), ("ALU3", ""), ("FPU", "9 stages" if en else "9 段"), ("LSU port 0", "load / store" if en else "ロード / ストア"), ("LSU port 1", "load" if en else "ロード")]),
        ("Memory" if en else "メモリ", [("DTLB ×2, PMP", "address check" if en else "アドレスの変換と保護"), ("D$ 128 KB", "8 ways, write back" if en else "8 ウェイ、ライトバック"), ("Wait table", "load waits for store" if en else "ストアを待つロード"), ("PTW", "page table walker" if en else "ページテーブルを引く")]),
        ("Memory system" if en else "メモリ系", [("D$ miss handler", "fills, write-backs" if en else "フィル、書き戻し"), ("Memory arbiter", "I$ and D$" if en else "I$ と D$"), ("L2 512 KB", "4 ways" if en else "4 ウェイ"), ("CLINT / PLIC", "timer, interrupts" if en else "タイマ、割り込み")]),
        ("Commit & control" if en else "確定と制御", [("Commit ×4", "from the ROB head" if en else "ROB の先頭から"), ("TRAP", "exceptions, interrupts" if en else "例外、割り込み"), ("DBG", "debug, at the head" if en else "デバッグ、先頭で")]),
    ]
    s = S(800, 640)
    y = 12
    for bi, (name, blocks) in enumerate(bands):
        h = 50
        s.rect(8, y, 784, h + 8, "#FAFAFC" if bi % 2 else "#F3F4F9", "#D0D3E2", r=3, sw=0.8)
        s.text(70, y + h / 2 + 4, name, 10, NAVY, bold=True)
        x0, x1 = 132, 786
        n = len(blocks)
        gap = 6
        w = (x1 - x0 - gap * (n - 1)) / n
        for i, (b, sub) in enumerate(blocks):
            x = x0 + i * (w + gap)
            fill = LYEL if bi in (0, 3, 6) else LNAVY
            stroke = YEL if bi in (0, 3, 6) else NAVY
            if sub:
                s.box(x, y + 6, w, h - 4, b, fill, stroke, 10, sub=sub, subfs=7.8)
            else:
                s.box(x, y + 6, w, h - 4, b, fill, stroke, 10, bold=True)
        if bi < len(bands) - 1:
            s.line(70, y + h + 1, 70, y + h + 13)
        y += h + 14
    ext = [("AXI4 → DDR3 (LiteDRAM)" if en else "AXI4 → DDR3(LiteDRAM)"), ("AXI4-Lite → peripherals" if en else "AXI4-Lite → 周辺回路"),
           ("DBG_TOP: JTAG / cJTAG, Debug Module" if en else "DBG_TOP: JTAG / cJTAG、Debug Module"), ("DMA port (through the D$)" if en else "DMA ポート(D$ 経由)")]
    for i, e in enumerate(ext):
        s.box(20 + i * 194, y + 2, 182, 30, e, "#fff", GRAY, 8.6)
    save("fig_core", L, s)


# ----------------------------------------------------------------------------- 4 the Linux system
def fig_soc(L):
    en = L == "en"
    s = S(800, 300)
    s.rect(10, 10, 520, 280, "#FAFAFC", GRAY, dash="5,3")
    s.text(270, 26, "XC7A200T-1: the LiteX SoC" if en else "XC7A200T-1: LiteX の SoC", 11, GRAY, bold=True)
    s.rect(25, 42, 200, 230, LYEL, YEL)
    s.text(125, 58, "CPU_TOP (50 MHz)", 11, NAVY, bold=True)
    s.box(40, 72, 170, 66, "OOO_CPU", "#fff", NAVY, 11, sub=("core, I$, D$, L2,\nCLINT, PLIC" if en else "コア、I$、D$、L2、\nCLINT、PLIC"))
    s.box(40, 150, 170, 44, "DBG_TOP", "#fff", NAVY, 10.5, sub="JTAG / cJTAG, DM")
    s.box(40, 206, 170, 50, ("DMA port" if en else "DMA ポート"), "#fff", NAVY, 10.5, sub=("through the D$" if en else "D$ 経由"))
    s.rect(260, 42, 255, 230, LNAVY, NAVY)
    s.text(387, 58, "LiteX (100 MHz)", 11, NAVY, bold=True)
    blocks = [("LiteDRAM", "DDR3-800, 512 MiB"), ("LiteEth", "RGMII 1 Gb/s, RTL8211E"), ("LiteSDCard", "microSD J3"), ("UART, timer", "J13, 115200"), ("BIOS ROM", "128 KB")]
    for i, (b, sub) in enumerate(blocks):
        s.box(275, 70 + i * 40, 225, 34, b, "#fff", NAVY, 10, sub=sub, subfs=8)
    s.line(225, 105, 273, 87); s.line(273, 95, 225, 113)
    s.text(249, 76, ("crossing" if en else "乗せ換え"), 8, GRAY)
    s.line(225, 230, 273, 140, dash="3,2")
    s.box(560, 20, 225, 40, ("QSPI flash: the bitstream" if en else "QSPI フラッシュ: ビットストリーム"), LYEL, YEL, 9.5, sub=("loaded at power-on" if en else "電源投入で読む"), subfs=8)
    st = ["LiteX BIOS", "OpenSBI 1.9", "Linux 7.2", ("BusyBox (TFTP) / Debian 13 (SD)" if en else "BusyBox(TFTP)/ Debian 13(SD)")]
    s.text(672, 82, ("boot order" if en else "起動の順"), 9.5, NAVY, bold=True)
    for i, b in enumerate(st):
        s.box(560, 96 + i * 46, 225, 34, b, "#fff" if i < 3 else LYEL, NAVY if i < 3 else YEL, 10)
        if i < 3:
            s.line(672, 130 + i * 46, 672, 141 + i * 46)
    save("fig_soc", L, s)


# ----------------------------------------------------------------------------- 5 timeline
def fig_timeline(L):
    en = L == "en"
    import datetime as dt
    d0 = dt.date(2026, 10, 23)
    def X(m, d):
        return 60 + (dt.date(2026, m, d) - d0).days * 16.5
    s = S(800, 360)
    s.line(60, 70, X(12, 5), 70, arrow=False, sw=1)
    for (m, d) in [(10, 23), (11, 1), (11, 8), (11, 15), (11, 22), (11, 29), (12, 4)]:
        x = X(m, d)
        s.line(x, 66, x, 74, arrow=False, sw=1)
        s.text(x, 56, f"{m}-{d:02d}", 9, GRAY)
    phases = [((10, 23), (11, 5), ("studies, 2-wide RTL blocks" if en else "検討、2 命令幅の RTL ブロック"), LNAVY),
              ((11, 5), (11, 15), ("4-wide core" if en else "4 命令幅のコア"), LYEL),
              ((11, 15), (11, 24), ("step 1.8" if en else "手順 1.8"), LNAVY),
              ((11, 24), (11, 29), ("SoC, board" if en else "SoC、ボード"), LYEL),
              ((11, 29), (12, 4), ("Linux, Debian" if en else "Linux、Debian"), LNAVY)]
    for i, (a, b, lab, f) in enumerate(phases):
        x1, x2 = X(*a), X(*b)
        s.rect(x1, 82 + (i % 2) * 30, x2 - x1, 24, f, NAVY if f == LNAVY else YEL, r=3)
        s.text((x1 + x2) / 2, 94 + (i % 2) * 30, lab, 8.6, NAVY, bold=True)
    ms = [((10, 23), ("start: 2-wide, Arty,\n5-6 CoreMark/MHz" if en else "開始: 2 命令幅、Arty、\nCoreMark/MHz 5〜6")),
          ((11, 2), ("Nexys Video;\n4-issue at 100 MHz" if en else "Nexys Video へ、\n100 MHz で 4 発行")),
          ((11, 5), ("100 MHz given up:\n50 MHz, 4-wide, 6 issues" if en else "100 MHz を断念:\n50 MHz、4 命令幅、6 発行")),
          ((11, 15), ("OOO_CPU built,\n8.24 in simulation" if en else "OOO_CPU 完成、\nシミュレーションで 8.24")),
          ((11, 24), ("whole core verified\n(32 days)" if en else "コア全体の検証完了\n(32 日)")),
          ((11, 29), ("BusyBox on the board\n(37 days)" if en else "ボードで BusyBox\n(37 日)")),
          ((12, 2), ("Debian 13; gate S3\n(40 days)" if en else "Debian 13、関門 S3\n(40 日)")),
          ((12, 4), ("official 8.409 / 9.131;\nflash (42 days)" if en else "公式値 8.409 / 9.131、\nフラッシュ(42 日)"))]
    for i, ((m, d), lab) in enumerate(ms):
        x = X(m, d)
        y = [175, 233, 291, 175, 233, 291, 175, 233][i]
        big = d in (24, 29) and m == 11 or (m, d) == (12, 2)
        s.line(x, 140, x, y - 14, stroke=YEL if big else NAVY, sw=1.2, arrow=False, dash=None if big else "3,2")
        s.o.append(f'<circle cx="{x}" cy="70" r="{5 if big else 3.5}" fill="{YEL if big else NAVY}"/>')
        if (m, d) == (12, 4):
            s.text(x + 8, y, lab, 8.8, TEXT, anchor="end")
        elif (m, d) == (12, 2):
            s.text(x - 6, y, lab, 8.8, NAVY, bold=True, anchor="end")
        else:
            s.text(min(max(x, 70), 735), y, lab, 8.8, NAVY if big else TEXT, bold=big)
    save("fig_timeline_wp", L, s)


# ----------------------------------------------------------------------------- 6 performance
def fig_perf(L):
    en = L == "en"
    data = [(("10-24\nmodel, 2-wide" if en else "10-24\nモデル、2 命令幅"), 6.07, None, "m"),
            (("11-05\nRTL, 2-wide" if en else "11-05\nRTL、2 命令幅"), 5.50, None, "s"),
            (("11-15\nRTL, 4-wide" if en else "11-15\nRTL、4 命令幅"), 8.24, None, "s"),
            (("11-29\nboard" if en else "11-29\nボード"), 8.189, 8.824, "b"),
            (("12-02\nboard, gate S3" if en else "12-02\nボード、関門 S3"), 8.188, 8.815, "b"),
            (("12-04\nboard, swept" if en else "12-04\nボード、掃除あり"), 8.409, 9.131, "b"),
            (("mmRISC-2\nRev.02 board" if en else "mmRISC-2\nRev.02 ボード"), 2.794, 3.034, "b")]
    s = S(800, 300)
    x0, y0, hmax = 70, 240, 200
    s.line(x0, y0, 780, y0, arrow=False, sw=1)
    for v in range(0, 11, 2):
        y = y0 - v / 10 * hmax
        s.line(x0 - 4, y, 780, y, stroke="#E2E4EE", sw=0.8, arrow=False)
        s.text(x0 - 10, y, str(v), 9, GRAY, anchor="end")
    s.text(30, 30, "CoreMark/MHz", 9.5, NAVY, anchor="start", bold=True)
    bw = 34
    for i, (lab, v2, v3, k) in enumerate(data):
        cx = x0 + 50 + i * 100
        col = {"m": "#B8BCD0", "s": "#7F89B8", "b": NAVY}[k]
        h = v2 / 10 * hmax
        s.rect(cx - bw - 2, y0 - h, bw, h, col, col, r=1)
        s.text(cx - bw / 2 - 2, y0 - h - 8, f"{v2:.3f}" if k == "b" else f"{v2:.2f}", 8.5, NAVY, bold=True)
        if v3:
            h3 = v3 / 10 * hmax
            s.rect(cx + 2, y0 - h3, bw, h3, YEL, YEL, r=1)
            s.text(cx + bw / 2 + 2, y0 - h3 - 8, f"{v3:.3f}", 8.5, "#9A6A00", bold=True)
        s.text(cx, y0 + 22, lab, 8.5, TEXT)
    lg = [("#B8BCD0", "model" if en else "モデル"), ("#7F89B8", "RTL simulation (-O2)" if en else "RTL シミュレーション(-O2)"),
          (NAVY, "board, -O2" if en else "ボード、-O2"), (YEL, "board, -O3 + optimization" if en else "ボード、-O3 + 最適化")]
    for i, (c, t) in enumerate(lg):
        s.rect(190 + i * 150, 22, 12, 12, c, c, r=1)
        s.text(208 + i * 150, 28, t, 8.8, TEXT, anchor="start")
    save("fig_perf", L, s)


# ----------------------------------------------------------------------------- 7 the hang
def fig_hang(L):
    en = L == "en"
    s = S(800, 285)
    def lane(y, title, fix):
        s.text(20, y - 22, title, 11, NAVY if not fix else GREEN, anchor="start", bold=True)
        s.text(20, y + 8, ("load" if en else "ロード"), 9.5, NAVY, anchor="start", bold=True)
        s.text(20, y + 52, ("page walker\n(one at a time)" if en else "ページウォーカ\n(1 度に 1 つ)"), 9, NAVY, anchor="start", bold=True)
        s.line(120, y + 8, 780, y + 8, stroke="#C8CBDA", arrow=False, sw=1)
        s.line(120, y + 52, 780, y + 52, stroke="#C8CBDA", arrow=False, sw=1)
        s.rect(130, y + 42, 210, 20, LNAVY, NAVY, r=3)
        s.text(165, y + 52, ("a walk" if en else "ウォーク"), 8.3, NAVY)
        s.o.append(f'<line x1="200" y1="{y - 8}" x2="200" y2="{y + 70}" stroke="{RED}" stroke-width="1.6" stroke-dasharray="4,2"/>')
        s.text(200, y - 12, ("① flush: the guess was wrong" if en else "① フラッシュ: 予想が外れた"), 8.5, RED)
        s.rect(200, y + 42, 140, 20, "#F6D5D1", RED, r=3)
        s.text(270, y + 52, ("② cancelled; waits for the read" if en else "② 取り消し、読み出しを待つ"), 8, RED)
        s.rect(240, y - 2, 80, 20, LYEL, YEL, r=3)
        s.text(280, y + 8, ("③ ask: busy" if en else "③ 依頼: 使用中"), 8.3, TEXT)
        s.line(280, y + 18, 280, y + 40, stroke=GRAY, sw=1)
        s.text(352, y + 66, ("④ read back: idle again" if en else "④ 読み出しが戻り、空きに"), 8.3, TEXT, anchor="start")
        if not fix:
            s.rect(330, y - 2, 445, 20, "#F6D5D1", RED, r=3)
            s.text(552, y + 8, ("⑤ waits for a 'free' notice that never comes: frozen (until an interrupt or the debugger)" if en else "⑤ 来ない「空いた」の知らせを待ち続ける: 停止(割り込みかデバッガまで)"), 8.2, RED)
        else:
            s.line(345, y + 44, 360, y + 18, stroke=GREEN, sw=1.6)
            s.text(445, y + 30, ("⑤ 'ended' sent as a notice" if en else "⑤ 「終わった」を知らせる"), 8.5, GREEN)
            s.rect(365, y - 2, 120, 20, "#DDF1E4", GREEN, r=3)
            s.text(425, y + 8, ("⑥ asks again" if en else "⑥ もう一度依頼"), 8.3, GREEN)
            s.rect(490, y - 2, 285, 20, "#DDF1E4", GREEN, r=3)
            s.text(632, y + 8, ("⑦ walk, answer, the load completes: no freeze" if en else "⑦ ウォーク、応答、ロード完了: 止まらない"), 8.3, GREEN)
    lane(50, ("Before the fix (BRINGUP 43 to 52)" if en else "修正前(BRINGUP 43〜52)"), False)
    lane(195, ("After the fix: 2 lines of logic (BRINGUP 52, 53)" if en else "修正後: 論理 2 行(BRINGUP 52、53)"), True)
    save("fig_hang", L, s)


# ----------------------------------------------------------------------------- 8 the wait table
def fig_wait(L):
    en = L == "en"
    s = S(800, 310)
    s.text(150, 18, ("The load wait table: 256 marks by program address" if en else "ロード待ちテーブル: プログラムのアドレスで引く 256 個の印"), 10.5, NAVY, bold=True)
    import random
    random.seed(3)
    def grid(x0, y0, frac, title, col):
        s.text(x0 + 64, y0 - 10, title, 9, TEXT)
        for r in range(16):
            for c in range(16):
                on = random.random() < frac
                s.rect(x0 + c * 8, y0 + r * 8, 7, 7, col if on else "#EEF0F6", col if on else "#D8DBE6", r=1, sw=0.4)
    grid(15, 46, 0.02, ("CoreMark alone" if en else "CoreMark だけ"), NAVY)
    grid(165, 46, 0.82, ("after Linux's boot:\n211 of 256 (simulation)" if en else "Linux の起動後:\n256 中 211(シミュレーション)"), RED)
    s.text(150, 200, ("marks never erased: every program's loads pile up,\nand CoreMark's loads wait for stores without need" if en else "印は消えず、すべてのプログラムのロードが積もり、\nCoreMark のロードが要らない待ちをする"), 8.6, RED)
    s.text(150, 244, ("fix: erase one mark every 1,024 cycles\n(the whole table every 5.2 ms)" if en else "修正: 1,024 サイクルごとに印を 1 つ消す\n(表全体を 5.2 ms で一巡)"), 8.8, GREEN, bold=True)
    x0, y0, hmax = 380, 270, 200
    vals = [(("old bitstream,\nright after loading" if en else "旧ビットストリーム、\n書き込み直後"), 8.197, NAVY),
            (("old bitstream,\nafter Debian, gcc" if en else "旧ビットストリーム、\nDebian、gcc の後"), 8.090, RED),
            (("swept, right after\nloading" if en else "掃除あり、\n書き込み直後"), 8.397, GREEN),
            (("swept, after\nDebian, gcc" if en else "掃除あり、\nDebian、gcc の後"), 8.382, GREEN)]
    s.text(x0 + 200, 18, ("CoreMark/MHz (-O2) on the board" if en else "ボードの CoreMark/MHz(-O2)"), 10, NAVY, bold=True)
    lo, hi = 7.9, 8.5
    s.line(x0, y0, 790, y0, arrow=False, sw=1)
    for v in (8.0, 8.2, 8.4):
        y = y0 - (v - lo) / (hi - lo) * hmax
        s.line(x0, y, 790, y, stroke="#E2E4EE", sw=0.8, arrow=False)
        s.text(x0 - 6, y, f"{v:.1f}", 8.5, GRAY, anchor="end")
    for i, (lab, v, c) in enumerate(vals):
        cx = x0 + 55 + i * 100
        h = (v - lo) / (hi - lo) * hmax
        s.rect(cx - 22, y0 - h, 44, h, c, c, r=1)
        s.text(cx, y0 - h - 8, f"{v:.3f}", 9, c, bold=True)
        s.text(cx, y0 + 22, lab, 8, TEXT)
    s.text(785, 40, ("(the axis starts at 7.9)" if en else "(軸は 7.9 から)"), 8, GRAY, anchor="end")
    save("fig_wait", L, s)


# ----------------------------------------------------------------------------- 9 comparison
def fig_compare(L):
    en = L == "en"
    rows = [("mmRISC-3 (-O2 / -O3+)", 8.409, 9.131, "mine"), ("XuanTie C910 (claim)" if en else "XuanTie C910(主張)", 7.1, None, "c"),
            ("SonicBOOM", 6.15, None, "o"), ("SiFive U74 (claim)" if en else "SiFive U74(主張)", 4.9, 5.7, "c"),
            ("NaxRiscv (RV32)", 5.02, None, "o"), ("Arm Cortex-M7", 5.01, None, "c"),
            ("SiFive U54 (Microchip)", 3.128, None, "c"), ("CVA6", 2.83, None, "o"), ("mmRISC-2", 2.794, 3.034, "o"),
            ("VexRiscv", 2.30, 2.70, "o"), ("Nios V/m", 0.49, None, "c")]
    s = S(800, 360)
    x0, w = 200, 520
    s.text(x0, 14, ("CoreMark/MHz as published (sources: Doc/COMPARE.md); not measured the same way" if en else "公表された CoreMark/MHz(出典: Doc/COMPARE_J.md)。同じ方法で測ったものではない"), 9, GRAY, anchor="start")
    for v in range(0, 11, 2):
        x = x0 + v / 10 * w
        s.line(x, 26, x, 336, stroke="#E2E4EE", sw=0.8, arrow=False)
        s.text(x, 346, str(v), 8.5, GRAY)
    for i, (n, a, b, k) in enumerate(rows):
        y = 32 + i * 27.5
        col = {"mine": NAVY, "o": "#7F89B8", "c": "#B8BCD0"}[k]
        s.text(x0 - 8, y + 9, n, 9.2, NAVY if k == "mine" else TEXT, anchor="end", bold=k == "mine")
        if b:
            s.rect(x0, y, b / 10 * w, 18, LYEL, YEL, r=1, sw=0.8)
        s.rect(x0, y, a / 10 * w, 18, col, col, r=1)
        s.text(x0 + (b or a) / 10 * w + 6, y + 9, f"{a:g}" + (f" / {b:g}" if b else ""), 8.6, NAVY, anchor="start", bold=k == "mine")
    s.rect(600, 250, 12, 12, "#7F89B8", "#7F89B8", r=1); s.text(618, 256, ("open" if en else "オープン"), 8.5, TEXT, anchor="start")
    s.rect(600, 268, 12, 12, "#B8BCD0", "#B8BCD0", r=1); s.text(618, 274, ("commercial" if en else "商用"), 8.5, TEXT, anchor="start")
    s.rect(600, 286, 12, 12, LYEL, YEL, r=1); s.text(618, 292, ("other build / later figure" if en else "別のビルド / 後の値"), 8.5, TEXT, anchor="start")
    save("fig_compare", L, s)


# ----------------------------------------------------------------------------- 10 ASIC estimate
def fig_asic(L):
    en = L == "en"
    s = S(800, 150)
    bx = [(20, ("FPGA XC7A200T-1\n(TSMC 28 nm HPL)" if en else "FPGA XC7A200T-1\n(TSMC 28 nm HPL)"), "50 MHz", LNAVY, NAVY),
          (300, ("ASIC, 28 nm" if en else "ASIC、28 nm"), "150 - 230 MHz", LNAVY, NAVY),
          (580, ("ASIC, TSMC N2" if en else "ASIC、TSMC N2"), ("450 - 850 MHz\n(about 0.6 GHz)" if en else "450〜850 MHz\n(約 0.6 GHz)"), LYEL, YEL)]
    for x, a, b, f, st in bx:
        s.rect(x, 30, 200, 90, f, st)
        s.text(x + 100, 56, a, 10, NAVY, bold=True)
        s.text(x + 100, 96, b, 12, NAVY, bold=True)
    s.line(222, 75, 298, 75); s.text(260, 60, "× 3.0 - 4.6", 10, NAVY, bold=True); s.text(260, 92, ("FPGA → ASIC\n(Kuon, Rose)" if en else "FPGA → ASIC\n(Kuon、Rose)"), 8, GRAY)
    s.line(502, 75, 578, 75); s.text(540, 60, "× 2.98 - 3.67", 10, NAVY, bold=True); s.text(540, 92, ("TSMC's gains\n28 nm → N2" if en else "TSMC の向上\n28 nm → N2"), 8, GRAY)
    s.text(400, 140, ("the same RTL, no re-pipelining; the critical loop: issue-queue wakeup and select in one cycle" if en else "同じ RTL、パイプラインは切り直さない。クリティカルなループ: 発行キューのウェイクアップと選択を 1 サイクルで"), 8.5, GRAY)
    save("fig_asic", L, s)


if __name__ == "__main__":
    os.makedirs(os.path.join(HERE, "figs"), exist_ok=True)
    for L in ("en", "ja"):
        for f in (fig_env, fig_ooo, fig_core, fig_soc, fig_timeline, fig_perf, fig_hang, fig_wait, fig_compare, fig_asic):
            f(L)
    print("figures written")
