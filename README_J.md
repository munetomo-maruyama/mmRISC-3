# mmRISC-3

[English](README.md)

> **Claude Code による設計。** [mmRISC-2](https://github.com/munetomo-maruyama/mmRISC-2) と同様に、仕様書、RTL、検証、
> スクリプト、日英の文書は Anthropic の AI コーディングエージェント [Claude Code](https://claude.com/claude-code) が書く。
> 作者は目標を決め、Claude Code が出した案から選び、Vivado と実機を動かす。

mmRISC-2 の後継。**4 発行のアウトオブオーダ 64bit RISC-V CPU(RV64GC)** を SystemVerilog で自作し、**Digilent Nexys Video
(XC7A200T-1SBG484C、50 MHz)** で、microSD スロット J3 から Linux(BusyBox、Debian 13)を起動する。Ethernet(RTL8211E)と
Pmod JA の JTAG / cJTAG も使う。周辺回路は LiteX から持ってきて、mmRISC-2 の資産(キャッシュ、MMU、CSR、デバッグ、FPU、
検証環境)を流用する。

## 目標

最優先は **CoreMark の性能**:

| ビルド | 目標 | mmRISC-3(実機、2026-12-04) | mmRISC-2 Rev.02(実機) |
|---|---|---|---|
| `-O2` | **できる限り高い CoreMark/MHz、クロックにはこだわらない**。CPU は 50 MHz(作業上の目標は RTL で 8.0、実機で 7.8) | 50 MHz で **8.409**(gcc 14、Zba/Zbb/Zbs/Zicond。ボードで走らせた最高値、5回で 8.287〜8.409、2026-12-04。mmRISC-2 自身のバイナリは 6.842) | 50 MHz で 2.794 |
| `-O3` + 最適化 | 最も速いビルド | 50 MHz で **9.131**(gcc 14、Zba/Zbb/Zbs/Zicond、`-O3 -funroll-all-loops -finline-functions --param max-inline-insns-auto=20 -falign-functions=4 -falign-jumps=4 -falign-loops=4 -flto`。ボードで走らせた最高値、456.551514 回/秒、フラッシュから読んだ 8 回目のビットストリーム、2026-12-04。作者の 5 回は 9.106〜9.126) | |

実機の Linux 上(BusyBox、netboot)で、8 回目のビットストリーム(関門 S3 の設計に、ロード待ちテーブルの掃除を加え、止まりの記録器を外したもの)で、EEMBC の CoreMark(POSIX 版、6,000 回、`Correct operation validated`)により測る(`LitexSystem/docs/BRINGUP_J.md` 67)。公式値はボードで走らせた最高値(作者、2026-12-04)。このコアでは、1 つのビルドでもコードの置き場所で約 ±1.7 % 動く(BRINGUP 57)。

**Dhrystone** の公式値。同じビットストリームで同じように測った(ボードで 5 回走らせた最高値、2026-12-04):

| ビルド | mmRISC-3(実機、2026-12-04) | mmRISC-2 Rev.02(実機) |
|---|---|---|
| `-O2` | **3.953 DMIPS/MHz**(50 MHz で 347,264 Dhrystones/秒。5 回で 3.952〜3.953) | 1.501 DMIPS/MHz |
| `-O3` | **5.087 DMIPS/MHz**(446,892 回/秒。5 回で 5.080〜5.087) | 1.545(最も速くするオプション) |

riscv-tests の Dhrystone 2.2、gcc 14.2、`-march=rv64imafdc_zicsr_zifencei_zba_zbb_zbs_zicond`、static。規則どおり 2 つのファイルを別々にコンパイルし `-flto` なし。確かめる値はすべて正しい。1 DMIPS = 1,757 Dhrystones/秒(BRINGUP 68)。

## 現状(2026-12-04)

**mmRISC-3 はボードで、電源投入から Linux を動かす。** 作業順序([`Doc/STRATEGY_J.md`](Doc/STRATEGY_J.md) 5 章)の手順はすべて完了し、関門 S1〜S3 を通過した。ボードは電源投入で Quad-SPI フラッシュから 8 回目のビットストリームを読み、BIOS が BusyBox(TFTP)または Debian 13(J3 の SD カード)を起動する。上の CoreMark と Dhrystone の公式値はこれで測った。`OOO_CPU`(`RTL/CPU/OOO`)がキャッシュ込みのコアで、仕様は [`Doc/UARCH_J.md`](Doc/UARCH_J.md) の A 章:

| 項目 | 作ったもの |
|---|---|
| コア | アウトオブオーダ、フェッチ 32 バイト、デコード / リネーム / ディスパッチ / コミット 4、**6 発行**(ALU 4 + ロード / ストアポート 2)、ROB 48、発行キュー 24(統合)、LQ / SQ 16、物理レジスタ 80、チェックポイント 12、ロードユース 2、ストア分割(pc で引くロード待ちテーブル。5.2 ms ごとに掃除) |
| 予測 | uBTB 96、32 バイトのブロックごとの TAGE-M、BTB 256、RAS 16、FTQ 32 |
| キャッシュ | I$ 128 KB と D$ 128 KB(どちらも 8 ウェイ。D$ はライトバック、ロードポート 2)、L2 512 KB |
| ISA | RV64GC(IMAFDC)+ Zba / Zbb / Zbc / Zbs / Zicond / Zicboz / Zicsr / Zifencei / Zicntr / Zihpm / Sscofpmf / Sstc / Smcntrpmf、M / S / U モード、Sv39、PMP、デバッグ(JTAG / cJTAG) |
| CoreMark/MHz | ボードで **8.409**(`-O2`)と **9.131**(`-O3` + 最適化)(公式値)。シミュレーションで 8.261(`-O2`、10 回の反復の計測区間、ボードのメモリのレイテンシ) |
| チップ | XC7A200T 上の LiteX の SoC: LUT 115,819(86.6 %。`CPU_TOP` は 109,266)、スライス 95.2 %、ブロック RAM タイル 313(86 %)、DSP 42。CPU クロック 50 MHz で余裕 +0.624 ns、LiteX は 100 MHz(8 回目の Vivado 実行、`LitexSystem/docs/BRINGUP_J.md` 67) |

**ここまでの道のり**(手順は [`Plan/OOC_J.md`](Plan/OOC_J.md) 29、ボードは [`LitexSystem/docs/BRINGUP_J.md`](LitexSystem/docs/BRINGUP_J.md)):
- 2026-11-24、手順 1.8 完了(関門 S1-C): 割り込み、Sv39、FPU、デバッグ、PMU。シミュレーションで Spike とのロックステップのまま Linux がプロンプトまで。
- 2026-11-29、手順 2.6 と関門 S2: LiteX の SoC の mmRISC-3 がタイミングを満たし、BIOS(DDR3-800 512 MiB)、SD カード、Ethernet、デバッグポートが動く。Linux が TFTP と SD カードから BusyBox のシェルまで起動。
- 2026-12-02、関門 S3: 120 分のストレステスト(メモリ、Ethernet、SD を同時に)が止まりなく通過。その前に、チップ上の止まりの記録器でページウォークの起こし忘れを見つけて直した(BRINGUP 50〜54)。ボードで Debian 13 が動き、自身の gcc で CoreMark をビルド(手順 3.3)。
- 2026-12-04: 決してクリアされないロード待ちテーブルが、起動も含めすべてのプログラムのロードで埋まっていた。今は掃除するようにし、記録器はボードのビルドから外した(BRINGUP 65、66)。8 回目のビットストリームで公式値を測り、フラッシュに書いた(BRINGUP 67〜69)。

途中の経緯: 対象を Arty A7-100T から Nexys Video に変え(2026-11-02)、100 MHz をやめて 50 MHz で幅を広げた(2026-11-05)。

## 文書

| ファイル | 内容 |
|---|---|
| [`Doc/20261204_WhitePaper_mmRISC-3_J.pdf`](Doc/20261204_WhitePaper_mmRISC-3_J.pdf) / [英語版](Doc/20261204_WhitePaper_mmRISC-3.pdf) | **ホワイトペーパー**(A4、17 / 18 ページ): 目標とその変遷、ブロックごとのコアの説明、開発の経緯、ボードでの止まる問題と待ちテーブル、比較、2 nm の見積もり、AI による設計の評価。ソース: `Doc/src/`(`make_pdf.sh`) |
| [`Doc/STRATEGY_J.md`](Doc/STRATEGY_J.md) / [英語版](Doc/STRATEGY.md) | **ここから読む**: 目標、資源、選んだマイクロアーキテクチャと作ったもの、作業の順序、リスク |
| [`Doc/BOARD_J.md`](Doc/BOARD_J.md) / [英語版](Doc/BOARD.md) | Nexys Video: DDR3、microSD、Ethernet、JTAG、フラッシュ、スイッチと LED。ボードの前の計画と、ボードで分かったこと |
| [`Doc/UARCH_J.md`](Doc/UARCH_J.md) / [英語版](Doc/UARCH.md) | マイクロアーキテクチャ仕様書: **A 章が作った `OOO_CPU`**。0〜9 章は 2 命令幅のコアの G0 の仕様で履歴 |
| [`Doc/COMPARE_J.md`](Doc/COMPARE_J.md) / [英語版](Doc/COMPARE.md) | mmRISC-3 と他のコア(RISC-V のオープンと商用、Arm、FPGA のソフトコア)の比較: 仕様、CoreMark/MHz、DMIPS/MHz とその出典、mmRISC-3 の位置付け |
| [`Doc/ASIC_N2_J.md`](Doc/ASIC_N2_J.md) / [英語版](Doc/ASIC_N2.md) | mmRISC-3 の論理をそのまま TSMC N2 に移したときのクロックの見積もり: FPGA と ASIC の差と TSMC が公表した世代ごとの向上から約 0.45〜0.85 GHz。それを決めるクリティカルパスも |
| [`Doc/PROMPT_J.md`](Doc/PROMPT_J.md) / [英語版](Doc/PROMPT.md) | 作者が Claude Code に入力したプロンプトと、Claude Code の回答の全記録(日時つき。日本語の原文とその翻訳) |
| [`LitexSystem/`](LitexSystem/README_J.md) | Nexys Video 上の LiteX の SoC: ビルド、ボードへの書き込み・Linux の起動・測定のスクリプト、立ち上げの記録 [`LitexSystem/docs/BRINGUP_J.md`](LitexSystem/docs/BRINGUP_J.md) |
| [`RTL/CPU/`](RTL/CPU/OOO/README_J.md)、`SIM/` | RTL(`OOO`、`TOP`、`DBG`、`CORE`、`CACHE`、`FPU`、`MMIO`)とベンチ(Spike とロックステップの `CORE`、`LINUX`、`OCD`、`STRESS`、`TOP` など)。それぞれに README |
| [`Plan/`](Plan/README_J.md) | 検討と作業ファイル: 性能モデル、コアの立ち上げ([`Plan/CORE_J.md`](Plan/CORE_J.md))、Vivado の実行([`Plan/OOC_J.md`](Plan/OOC_J.md))、履歴としての Arty 向け戦略([`Plan/STRATEGY_A100T_J.md`](Plan/STRATEGY_A100T_J.md)) |

`Ref/`(他社のボードとデバイスの資料)は手元に置き、リポジトリには入れない。

## ブランチ

- `main`: リリース版のみ
- `dev`: 開発

## ライセンス

Apache License 2.0([`LICENSE`](LICENSE) と [`NOTICE`](NOTICE) を参照)。
