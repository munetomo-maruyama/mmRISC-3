# mmRISC-3 と他のコアの比較、その位置付け

[English](COMPARE.md)

- 日付: 2026-12-04(8回目のビットストリーム、`LitexSystem/docs/BRINGUP_J.md` 67〜69)
- mmRISC-3 の値はこのリポジトリの測定。**他のコアの値にはすべて出典を付けた**(角かっこの番号、6章)。出典どうしが
  食い違うときは、範囲と両方の出典を示す。

---

## 1. 数字の読み方

CoreMark/MHz と DMIPS/MHz はスコアをクロックで割ったもので、比べているのは**1サイクルあたりの仕事**であって速さではない。
コア以外の多くのものに左右され、下の値は同じ方法で測ったものではない:

| 違うところ | なぜ効くか |
|---|---|
| コンパイラとフラグ | `-O2` と、ループ展開やインライン展開をした `-O3` とでは、同じコアで CoreMark が 10〜20 % 動く(mmRISC-3: 8.409 と 9.131)。公表値の中には、CoreMark の規則が公式スコアに認めないフラグを使ったものもある([2]: 「-O3 and so many more random flags」、[6]: SiFive の U54 の 2.87 は「規則が厳密に認める以上の最適化」) |
| ISA の拡張 | mmRISC-3 のビルドは Zba / Zbb / Zbs / Zicond を使う。RV32IM、RV64GC、Arm のコードは、同じ仕事に違う命令数を走らせる |
| 誰がどう測ったか | ベンダーの主張、シミュレーション(SonicBOOM は FireSim [1])、ベアメタルか Linux か、シリコンか。独立した測定はベンダーの値より低いことが多い(U74: 主張 4.9 [5]、利用者がボードで測って 2.63 [5b]) |
| クロック | 50 MHz のコアからはメモリは数十サイクル先、2 GHz なら数百サイクル先。CoreMark と Dhrystone は L1 キャッシュに収まるので、実際のプログラムほどには効かない |
| Dhrystone | コンパイラのインライン展開と文字列処理で値が上がる。Arm は Cortex-A53 の公式の DMIPS/MHz を示していない [11b] |

だから表が示すのは**桁と位置**で、小数点以下2桁の順位ではない。

---

## 2. mmRISC-3 の概要

| 項目 | mmRISC-3(このリポジトリ) |
|---|---|
| ISA | RV64GC + Zba / Zbb / Zbc / Zbs / Zicond / Zicboz ほか、M / S / U、Sv39。Linux(BusyBox、Debian 13)が動く |
| コア | **アウトオブオーダ**、フェッチ 32 バイト、デコード / リネーム / コミット**毎サイクル 4、6 発行**(ALU 4、ロード / ストアポート 2)、ROB 48、発行キュー 24、LQ / SQ 16、物理レジスタ 80、ロードユース 2。FPU もリネーム(mmRISC-2 のパイプライン FPU) |
| 予測 | uBTB、32 バイトのブロックごとの TAGE、BTB 256、RAS 16 |
| キャッシュ | **L1 I$ 128 KB、D$ 128 KB**(8 ウェイ)、L2 512 KB |
| 実装 | AMD Artix-7 **XC7A200T-1**(速度グレード -1)上のソフトコア、**50 MHz**、LiteX の SoC は 100 MHz。`OOO_CPU` は LUT 108,316、ブロック RAM タイル 284.5(SoC 全体で LUT の 86.6 %、スライスの 95.2 %) |
| CoreMark/MHz | **8.409**(`-O2`)、**9.131**(`-O3` + ループ展開、インライン展開、`-flto`)。gcc 14.2。ボードの Linux で、走らせた中の最高値。RTL のシミュレーションで 8.261 |
| DMIPS/MHz | **3.953**(`-O2`)、**5.087**(`-O3`)。Dhrystone 2.2、ファイルは別々にコンパイルし `-flto` なし |
| CoreMark/秒 | 50 MHz で 420.5(`-O2`)、456.6(`-O3` ...) |

---

## 3. 1サイクルあたりの仕事

各グループの中は公表された CoreMark/MHz の順。「OoO」はアウトオブオーダ、「—」は公表なしか見つからなかったもの。

| コア | 種類 | ISA | パイプライン | 実装 | CoreMark/MHz | DMIPS/MHz | 出典 |
|---|---|---|---|---|---|---|---|
| **mmRISC-3** | オープン(このリポジトリ)、ソフトコア | RV64GC + B、Zicond | **OoO、リネーム 4 命令幅、6 発行** | Artix-7 -1、50 MHz | **8.409** / 9.131 | **3.953** / 5.087 | このリポジトリ(ボード) |
| mmRISC-2 Rev.02 | オープン(前身)、ソフトコア | RV64GC(+ Zba / Zbb) | インオーダ、1 発行、8 段 | Artix-7(Arty A7-100T)、50 MHz | 2.794(最速のフラグで 3.034) | 1.501(1.545) | [14] |
| SonicBOOM(BOOMv3) | オープン、大学 | RV64GC | OoO、最大 4 命令幅フェッチ、8 命令幅発行の構成 | 1 GHz で合成(FinFET)、FireSim で測定 | 6.15(SFB 最適化なしで 4.9) | 3.93 | [1] |
| NaxRiscv | オープン、ソフトコア | RV32IMA / RV64 | OoO、デコード 2、ALU 2(高性能構成) | Artix-7 -3: RV32 は 155 MHz、RV64 は 137 MHz | 5.02(RV32)、4.94(RV64)。「-O3 and so many more random flags」 | — | [2] |
| CVA6(Ariane) | オープン | RV64GC | インオーダ、1 発行、6 段 | ASIC と FPGA | 2.83(シミュレーション [4])。シリコン(Headsail)で 1.98 [4b] | — | [4]、[4b] |
| VexRiscv | オープン、ソフトコア | RV32IM | インオーダ、5 段 | FPGA | 2.30(full)〜2.70(「max dmips/mhz」) | 1.21〜1.44 | [3] |
| XuanTie C910(XT-910) | 商用 | RV64GC(+ 拡張) | OoO、3 発行、12 段 | 12 nm、最大 2.5 GHz | 7.1(ベンダーの主張。同じ論文に「最大 5.1」ともある) | — | [7] |
| SiFive U74 | 商用 | RV64GC | インオーダ、2 発行、8 段 | シリコン(JH7100 / JH7110 など)、1〜1.5 GHz | 発表時 4.9、のちに 5.7(ベンダー)。利用者がボードで測って 2.63〜3.3 | 2.5(発表時)、3.2(のち) | [5]、[5b] |
| SiFive U54 | 商用 | RV64GC | インオーダ、1 発行、5 段 | シリコン(PolarFire SoC など) | 2.75(ベンダー)。ベアメタルで 3.128、Linux で 3.125(Microchip) | 1.7(ベンダー)、1.714(Microchip) | [6]、[6b] |
| SiFive P550 | 商用 | RV64GC | OoO、3 命令幅、13 段 | 7 nm、約 2.4 GHz | —(SPECint2006 8.65 / GHz、ベンダー) | — | [8] |
| XiangShan 崑明湖(Kunminghu) | オープン、大学 | RV64(アプリケーションクラス) | OoO | 3 GHz で RTL シミュレーション | —(3 GHz で SPECint2006 44.0、約 14.7 / GHz) | — | [9] |
| Arm Cortex-A76 | 商用 | Armv8.2-A | OoO、デコード 4 命令幅 | シリコン(GHz) | — | 6.4 | [11] |
| Arm Cortex-A72 | 商用 | Armv8-A | OoO、デコード 3 命令幅 | シリコン(GHz。Raspberry Pi 4 など) | — | 4.7〜6.3 | [11] |
| Arm Cortex-A55 | 商用 | Armv8.2-A | インオーダ、2 命令幅 | シリコン | —(SiFive と T-Head が自社の 4.9〜5.1 をこれと比べている [5]、[7]) | 2.65(推定) | [11] |
| Arm Cortex-A53 | 商用 | Armv8-A | インオーダ、2 命令幅 | シリコン | — | 2.24(Arm の公式値はない [11b]) | [11]、[11b] |
| Arm Cortex-M7 | 商用、マイコン | Armv7E-M(32 ビット) | インオーダ、2 発行、6 段 | シリコン(STM32F7 など) | 5.01 | 2.14(コンパイラの設定で 2.55、3.23) | [10]、[10b] |
| AMD MicroBlaze | 商用、ソフトコア | MicroBlaze(32 ビット) | インオーダ | Artix-7 -3、181〜203 MHz | — | 1.38(Real-Time / Applications)、1.09(Microcontroller) | [12] |
| Intel / Altera Nios V/m | 商用、ソフトコア | RV32IA | インオーダ、パイプライン | Cyclone 10 | 0.49 | 0.63 | [13] |

---

## 4. FPGA のソフトコアを絶対値で

1サイクルあたりの値はクロックを隠す。FPGA 向けに作られたコアの、1秒あたりのスコアと、それに使った論理:

| コア | デバイス | クロック | LUT | CoreMark/MHz | CoreMark/秒(スコア × クロック) | 出典 |
|---|---|---|---|---|---|---|
| **mmRISC-3**(RV64GC、OoO、キャッシュ 128 + 128 + 512 KB) | XC7A200T **-1** | **50 MHz** | 108,316(`OOO_CPU`) | 8.409 | **420**(測定) | このリポジトリ |
| NaxRiscv RV64(OoO) | Artix-7 **-3** | 137 MHz | — | 4.94 | 約 677(この文書の計算) | [2] |
| NaxRiscv RV32(OoO) | Artix-7 **-3** | 155 MHz | 13,300 | 5.02 | 約 778(この文書の計算) | [2] |
| mmRISC-2(RV64GC、インオーダ) | XC7A100T -1 | 50 MHz | 50,301(SoC 全体) | 2.794 | 140 | [14] |
| VexRiscv(RV32IM、インオーダ) | FPGA | — | — | 2.30〜2.70 | — | [3] |
| MicroBlaze(32 ビット、インオーダ) | Artix-7 -3 | 181 MHz | — | — | —(1.38 DMIPS/MHz、約 250 DMIPS) | [12] |

速度グレードが効く: -3 品は Nexys Video の -1 品より速い。mmRISC-3 はボードの Linux で測った値、NaxRiscv の値は
その文書の、独自のフラグによるもの。

---

## 5. mmRISC-3 の位置付け

**1サイクルあたりの仕事: 高い。** `-O2` で 8.4 CoreMark/MHz の mmRISC-3 は、3章で CoreMark/MHz を公表しているどのコアより、
1サイクルあたりに多くの仕事をする。オープンのアウトオブオーダのコア(SonicBOOM 6.15、NaxRiscv 約 5)も、商用の RISC-V
のコア(C910 の主張 7.1、U74 の 4.9〜5.7)も含めて。mmRISC-2 の 2.794 の約 3 倍で、ベンダーが幅の広いアウトオブオーダの
アプリケーションコアに使う範囲にある。`-O2` の Dhrystone(3.95)は SonicBOOM(3.93)と同じ水準で、Cortex-A72 の 4.7〜6.3
(コンパイラの設定は示されていない)より低い。

**1サイクルあたりの値が高い理由と、それが示さないこと。**
- **低いクロックは1サイクルに多くを買える。** 50 MHz なら、ロードは 2 サイクル後にデータを使え、ALU の結果は次のサイクルに
  そろい、しかも毎サイクル 4 リネーム、6 発行。2〜3 GHz のコアは同じ幅に深いパイプラインを要る。1回の反復の時間では
  mmRISC-3 ははるかに遅い: CoreMark の 1 反復に約 2.4 ms、GHz のコアは数十〜数百マイクロ秒(たとえば U74 が 1.5 GHz で
  測られた 2.63 [5b] なら約 0.25 ms)。
- **クロックの割にキャッシュが大きい。** 128 KB の L1 は CoreMark と Dhrystone をまるごと抱え、50 MHz では DRAM は約 32 サイクル
  先。GHz のクロックでは、メモリはその 10 倍のサイクルがかかる。
- **CoreMark が目標だった。** マイクロアーキテクチャは CoreMark でのモデルとシミュレーションで選んだ: 32 バイトのブロックごとの
  TAGE、待ちテーブル、発行キュー。このコアでは 1 つのビルドでもコードの置き場所で約 ±1.7 % 動く(BRINGUP 57)。SPEC CPU など
  の幅広い負荷は測っていないので、P550 の SPECint2006 8.65 / GHz や XiangShan の約 14.7 / GHz [8]、[9] と比べる値がない。
- **フラグは mmRISC-3 自身の最良のもの。** `-O2` のビルドは Zba / Zbb / Zbs / Zicond を使う。公式値は数回の実行の最高値で、
  実行は最大 2 % 下にばらつく。

**FPGA のソフトコアの中で: 1サイクルあたりでは先、1秒あたりでは最速のものに及ばず、論理ははるかに多い。**
- 50 MHz の mmRISC-3 の 420 CoreMark/秒は、mmRISC-2 の約 3 倍で、速い -3 品で 137〜155 MHz の NaxRiscv の値から出る約 680〜780
  より低い。NaxRiscv は「a (relatively) low area usage and high fmax (not the best IPC)」を狙って作られた [2]。mmRISC-3 は
  反対の端、50 MHz に固定して IPC を優先した。
- `OOO_CPU` は約 108k LUT、NaxRiscv RV32 は 13.3k。その多くは 64 ビットのデータパス、FPU、MMU、デバッグ、PMU、大きな
  キャッシュのタグと制御だが、最大の部分はアウトオブオーダの幅。mmRISC-3 には大きな FPGA(XC7A200T、スライスの 95 %)が
  要り、Artix-7 100T には入らない。
- mmRISC-3 はアウトオブオーダの 64 ビットコアで完全な Linux のディストリビューション(Debian 13、ボード上の gcc で
  ビルドする)を動かし、ボードで測定し、命令ごとに Spike とロックステップで検証し、120 分のストレスを掛けた。同じことを
  する他のソフトコアは、この文書では調べていない。

**まとめ。** mmRISC-3 は、クロックと引き換えに1サイクルあたりの仕事を取った、幅の広いアウトオブオーダの RV64GC のコアである。
CoreMark/MHz と DMIPS/MHz はアプリケーションクラスのコアと並ぶかそれ以上だが、それは大きなキャッシュを持ち CoreMark に
合わせた 50 MHz の FPGA のコアの値で、絶対的な速さはソフトコアのものである。中規模の FPGA でアウトオブオーダの
マイクロアーキテクチャが1サイクルに何をできるかを示すものとして、またオープンで検証され Linux が動く設計として強い。
速いプロセッサとしてはそうではなく、幅広い性能(SPEC のような負荷)は測っていない。

---

## 6. 出典

2026-12-04 に参照。注記のないベンダーの値はベンダーの主張。

- [1] J. Zhao, B. Korpan, A. Gonzalez, K. Asanović, "SonicBOOM: The 3rd Generation Berkeley Out-of-Order Machine", CARRV 2020: 表1(DMIPS/MHz 3.93)、4章と7章(SFB ありで 6.15 CoreMark/MHz、なしで 4.9。1 GHz。FireSim)。https://people.eecs.berkeley.edu/~krste/papers/SonicBOOM-CARRV2020.pdf
- [2] NaxRiscv の文書「Performance and Area」。https://spinalhdl.github.io/NaxRiscv-Rtd/main/NaxRiscv/performance/index.html 、NaxRiscv の紹介(設計の狙い)。https://spinalhdl.github.io/NaxRiscv-Rtd/main/NaxRiscv/introduction/index.html
- [3] SpinalHDL、VexRiscv の README(構成ごとの性能)。https://github.com/SpinalHDL/VexRiscv
- [4] arXiv 2505.03762(2025)、スーパースカラの CVA6S / CVA6S+ について: CVA6 は 2.83 CoreMark/MHz。https://arxiv.org/html/2505.03762v2 、CVA6 のリポジトリ(6 段、1 発行、インオーダ)。https://github.com/openhwgroup/cva6
- [4b] Tampere 大学の論文「Performance Comparison of Academic and Commercial RISC-V Systems-on-Chip」(Headsail の CVA6: 1.98 CoreMark/MHz)。https://trepo.tuni.fi/handle/10024/231182
- [5] CNX Software「SiFive 7 Series RISC-V cores: E76, S76, U74」(2018-11-02): 2.5 DMIPS/MHz、4.9 CoreMark/MHz。https://www.cnx-software.com/2018/11/02/sifive-7-series-risc-v-cores-e76-s76-u74/ 、のちの Essential U74 についての LinuxGizmos(5.7 CoreMark/MHz、3.2 DMIPS/MHz)。https://linuxgizmos.com/sifive-adds-mid-range-essential-6-series-risc-v-cores-including-two-linux-ready-models/
- [5b] SiFive のフォーラム「Coremark benchmark degradation on HiFive Unmatched」(利用者の測定、1.5 GHz で 2.63)。https://forums.sifive.com/t/coremark-benchmark-degradation-on-hifive-unmatched/5193
- [6] CNX Software「SiFive U54-MC Coreplex ...」(2017-10-06): 1.7 DMIPS/MHz、2.75 CoreMark/MHz。https://www.cnx-software.com/2017/10/06/sifive-u54-mc-coreplex-is-the-first-linux-ready-risc-v-based-64-bit-quad-core-application-processor/ 、SiFive のフォーラム「DMIPS/MHz for FU540」(より強い最適化で 2.87)。https://forums.sifive.com/t/dmips-mhz-for-fu540/4464
- [6b] Microchip「PolarFire SoC Benchmarking」の結果のまとめ(U54: 1.714 DMIPS/MHz、3.128 / 3.125 CoreMark/MHz)。https://onlinedocs.microchip.com/oxy/GUID-8CA810D1-5A91-4A25-B308-E300BB856CF7-en-US-3/GUID-2349E843-0F6A-4F45-B491-E4E38CD6F94F.html
- [7] Alibaba T-Head の XuanTie-910(XT-910)の論文、ISCA 2020(12 段、3 発行のアウトオブオーダ、12 nm、最大 2.5 GHz。7.1 と「最大 5.1」CoreMark/MHz)。https://ftp.libre-soc.org/466100a052.pdf 、LinuxGizmos「RISC-V gains new performance leader with Alibaba's 16-core XT-910」(主張 7.1 CoreMark/MHz)。https://linuxgizmos.com/risc-v-gains-new-performance-leader-with-alibabas-16-core-xt-910/
- [8] SiFive のプレスリリース「SiFive Performance P550 Core Sets New Standard as Highest Performance RISC-V Processor IP」(SPECint2006 8.65 / GHz、SiFive 社内の測定)。https://www.sifive.com/press/sifive-performance-p550-core-sets-new-standard-as-highest 、Chips and Cheese「Inside SiFive's P550 Microarchitecture」(3 命令幅の OoO、13 段)。https://chipsandcheese.com/p/inside-sifives-p550-microarchitecture
- [9] XiangShan、Hot Chips 2024 のスライド(崑明湖: 3 GHz で SPECint2006 44.00、RTL シミュレーション。GHz あたりの値はこの文書の計算)。https://www.hc2024.hotchips.org/assets/program/conference/day2/29_HC2024.ChineseAcademy.XiangShan.Kaifan.final.pdf
- [10] Arm、Cortex-M7 Processor Datasheet(5.01 CoreMark/MHz)。https://www.arm.com/-/media/Arm%20Developer%20Community/PDF/Processor%20Datasheets/Arm-Cortex-M7-Processor-Datasheet.pdf
- [10b] Arm のニュース「ARM Supercharges MCU Market with High Performance Cortex-M7 Processor」(2014: 2.14 / 2.55 / 3.23 DMIPS/MHz)。https://arm.com/company/news/2014/09/arm-supercharges-mcu-market-with-high-performance-cortex-m7-processor
- [11] Wikipedia「Comparison of ARM processors」(Cortex-A の DMIPS/MHz とパイプライン。それ自身の参考文献つき。二次資料)。https://en.wikipedia.org/wiki/Comparison_of_ARM_processors
- [11b] Arm Community「Inquire about the official DMIPS/MHz value for Cortex-A53」(Arm のサイトに公式値はない)。https://community.arm.com/support-forums/f/architectures-and-processors-forum/55797/inquire-about-the-official-dmips-mhz-value-for-cortex-a53
- [12] AMD、MicroBlaze のページ(性能の指標、Vivado 2023.2: 1.09 / 1.38 DMIPS/MHz、デバイスごとの Fmax)。https://www.amd.com/en/products/software/adaptive-socs-and-fpgas/microblaze.html
- [13] Intel、Nios V Processor Reference Manual 24.3「Processor Performance Benchmarks」(Nios V/m: 0.63 DMIPS/MHz、0.49 CoreMark/MHz)。https://www.intel.com/content/www/us/en/docs/programmable/683632/24-3/processor-performance-benchmarks-30578.html
- [14] mmRISC-2 の README(2.794 CoreMark/MHz、1.501 DMIPS/MHz、LUT 50,301)。https://github.com/munetomo-maruyama/mmRISC-2
- EEMBC、CoreMark(ベンチマークと実行の規則)。https://www.eembc.org/coremark/
