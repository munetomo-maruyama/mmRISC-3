# mmRISC-3 の論理を TSMC N2 で: 動作周波数の見積もり

[English](ASIC_N2.md)

- 日付: 2026-12-04。一般論としての見積もりで、設計の検討ではない: どの ASIC のプロセスでも合成はしていない。
- 問い(作者): 速度グレード -1 の FPGA で 50 MHz で動く mmRISC-3 を、**論理をそのまま** TSMC の 2 nm プロセス(N2、性能重視の
  プロセス)に移したら、どのくらいのクロックになるか。TSMC は世代ごとの速度の相対比較を公表しているので、それから見積もれ
  ないか。
- このリポジトリで測っていない値には、すべて出典を付けた(7 章)。

---

## 1. 要点

| | クロック | `-O2` の CoreMark/秒(8.409 / MHz) |
|---|---|---|
| 今: XC7A200T-1(TSMC 28 nm HPL) | 50 MHz(測定、余裕 +0.624 ns) | 420(測定) |
| 28 nm の ASIC として(FPGA から ASIC へ × 3.0〜4.6) | **150〜230 MHz** | 1,260〜1,930 |
| **TSMC N2 の ASIC として**(28 nm から N2 へ、さらに × 3.0〜3.7) | **約 450〜850 MHz、中ほどで約 0.6 GHz** | **約 3,800〜7,100** |

つまり同じ RTL は、**N2 では FPGA のおよそ 9〜17 倍の速さ**で動く: 1 GHz にはとても届かない。クロックが低いのはプロセスのせい
ではなく、mmRISC-3 が 1 サイクルにする仕事の量のせいである(4 章)。ASIC 向けに設計されたコアは、7 nm や 12 nm で 2.4〜2.5 GHz
に届く(5 章)。

---

## 2. 方法: 2 段階

1. **同じプロセスで FPGA から ASIC へ。** Kuon と Rose は、同じ設計を 90 nm の FPGA(Altera Stratix II)と 90 nm のスタンダード
   セルの ASIC で測った: FPGA のクリティカルパスは**およそ 3〜4 倍長い**(論文 [1])。学位論文では**平均 3.4〜4.6 倍**で、
   ハードのメモリと乗算器はこれをあまり変えない [1b]。Artix-7 は **TSMC の 28 nm HPL** プロセスで作られている [2]。この段階は、
   同じ比が 28 nm でも成り立つと仮定する。
2. **TSMC の公表値で 28 nm から N2 へ。** TSMC は各世代の速度の向上を、前の世代に対して**同じ電力で**示している。28 nm から
   N2 までを掛け合わせたものが 2 つ目の係数(3 章)。

測った 50 MHz にこの積を掛けたものが見積もり。どちらの係数も他の設計で測った比(1 はベンチマーク回路、TSMC の値は代表的な
回路)なので、結果は 1 つの数ではなく範囲になる。

---

## 3. 28 nm から N2 までの TSMC の向上

同じ電力での速度。TSMC の発表を、引用した報道から取った(TSMC 自身の技術のページは、ここで使った道具には本文を渡さなかった):

| 段階 | 同じ電力での速度 | 出典 |
|---|---|---|
| 28HPM → 16FF+ | **65 % 超**(または電力 70 % 減。密度約 2 倍) | [3] |
| (20SoC → 16FF+) | (40 %。参考に示すが使わない: 28 → 20 の値がここにない) | [3b] |
| 16FF+ → N7 | **約 30 %**(別の報道では N16 から N7 で 35〜40 %) | [4]、[4b] |
| N7 → N5 | **15 %**(または電力 30 % 減) | [5]、[5b] |
| N5 → N3 | **10〜15 %**。N3E は N5 より約 18〜20 % | [6]、[6b] |
| N3E → N2 | **10〜15 %**(または電力 25〜30 % 減) | [7]、[7b] |

| | 低 | 中 | 高 |
|---|---|---|---|
| 28 nm → N2 の積 | 1.65 × 1.30 × 1.15 × 1.10 × 1.10 = **2.98** | 1.65 × 1.30 × 1.15 × 1.18 × 1.125 = **3.27** | 1.65 × 1.40 × 1.15 × 1.20 × 1.15 = **3.67** |

- 掛け合わせは、TSMC の 28 nm の性能向けプロセス 28HPM から始めた。Artix-7 の 28HPL は電力のために選ばれたリーク電流の少ない
  派生品で [2]、HPM より速くはない。だから HPL から始めれば実際の向上は少なくともこれだけある。ここでは見積もりは控えめの側。
- 向上は同じ電力でのもの。同じクロックなら N2 の電力ははるかに少なく、電圧を上げればもっと速くできる。どちらも見積もりには
  入れていない。

---

## 4. mmRISC-3 のクロックを決めるもの: クリティカルパス

8 回目の実行の、CPU クロック(20 ns)の最悪のセットアップパス(`LitexSystem/build3/gateware`、タイミングレポート):

| パス | 余裕 | データパス | 論理 | 配線 | 論理段数 |
|---|---|---|---|---|---|
| `OOO_IQPL`(発行キューのペイロード)→ `OOO_BUSY` | +0.624 ns | 19.30 ns | 2.78 ns(14 %) | 16.52 ns(86 %) | 15(LUT 14、LUT RAM 1) |
| `OOO_IQ` のエントリ → `OOO_BUSY` | +0.637 ns | 19.34 ns | 2.32 ns(12 %) | 17.02 ns(88 %) | 13 |
| `OOO_IQ` のエントリ → `OOO_IQ` のエントリ(ウェイクアップ) | +0.678 ns | 19.15 ns | 2.33 ns(12 %) | 16.82 ns(88 %) | 13 |
| uBTB の pc → `OOO_PTW` | +0.779 ns | 18.69 ns | 4.45 ns(24 %) | 14.24 ns(76 %) | 25(キャリーチェーン 4) |

- **最も長いループは、発行キューのウェイクアップと選択から busy ビットへ**のもの。24 エントリ、6 発行を 1 サイクルで行い、依存
  する µop が続けて発行できるようにしている。これが `Doc/COMPARE_J.md` の「1 サイクルあたりの仕事」の核で、設計として
  1 サイクルに保っている。
- **遅延の 86〜88 % は配線。** 設計はスライスの 95 % を埋め、パスはチップを横切る。ASIC では同じ論理がはるかに小さくまとまる
  ので、この種のパスの向上は Kuon と Rose の平均以上になる: これらのパスには、段階 1 の**範囲の上の方**がありそう。
- **1 サイクルに 6 入力 LUT が 13〜25 段**は、どのプロセスでも長いサイクル。LUT 1 段はゲート数個にあたる。GHz 向けの ASIC の
  パイプラインは、1 段にこの論理のごく一部しか入れない。

---

## 5. なぜ GHz にならないか、何をすれば届くか

- **RTL は 20 ns のサイクル向けに作った。** 50 MHz で mmRISC-3 は毎サイクル 4 リネーム、6 発行し、ロードユース 2、1 サイクルの
  ALU、1 サイクルのウェイクアップと選択(`Doc/STRATEGY_J.md` 4)。そのまま移せば、こうしたループはどれも 1 サイクルのままで、
  クロックはその最も長いもので決まる。
- **ASIC 向けに設計されたコアは、古いプロセスでも GHz に届く**: XuanTie C910 は 12 nm で最大 2.5 GHz(12 段、3 発行のアウト
  オブオーダ)、SiFive P550 は 7 nm で約 2.4 GHz(13 段、3 命令幅)(`Doc/COMPARE_J.md` [7]、[8])。それらのパイプラインは、
  mmRISC-3 が 1 段でしていることを数段に分ける。
- **そうしたクロックに近づくには**パイプラインを切り直す必要がある: ウェイクアップと選択を分けるか投機にし、フロントエンドと
  リネームの段を増やし、128 KB の L1 キャッシュを複数サイクルで読む(か小さくする)、レジスタファイルと発行キューを LUT RAM
  でなく ASIC のレジスタファイルにする。これは作り直しになる。パイプラインが長くなれば CoreMark/MHz は下がる(分岐予測ミスの
  サイクルが増え、ロードユースが長くなる)ので、得はクロックの比だけではない。
- **メモリも変わる。** ブロック RAM と LUT RAM は、それぞれのアクセス時間を持つ SRAM マクロとレジスタファイルになる。CoreMark
  は L1 キャッシュに収まるが、同じナノ秒だけ先にある DRAM は、0.6 GHz では 50 MHz の約 12 倍のサイクル先になり、ミスする
  プログラムは FPGA より 1 サイクルあたりで多くを失う。

---

## 6. 見積もりに入っていないもの

- FPGA と ASIC の比は 2007 年の、90 nm の FPGA のもの [1]。28 nm の Artix-7 でも成り立つと仮定した。
- TSMC の向上は、同じ電力での TSMC の代表的な回路のもので、この設計のものではない。各段階の値は宣伝された値。
- ASIC の合成、配置、タイミングは行っていない。コーナー(電圧、温度)、スタンダードセルのライブラリ、物理設計、SRAM の
  タイミングのどれもが結果を動かす。
- 電力、面積、費用は見積もっていない。

---

## 7. 出典

2026-12-04 に参照。

- [1] I. Kuon, J. Rose, "Measuring the Gap Between FPGAs and ASICs", IEEE Transactions on Computer-Aided Design of Integrated Circuits and Systems, vol. 26, no. 2, 2007年2月(クリティカルパスの遅延の比はおよそ 3〜4)。https://www.eecg.utoronto.ca/~jayar/pubs/kuon/kuontcad06.pdf
- [1b] I. Kuon「Measuring and Navigating the Gap Between FPGAs and ASICs」、トロント大学の学位論文(90 nm で平均 3.4〜4.6 倍遅い)。https://utoronto.scholaris.ca/items/2f7aea0d-494b-49a1-a331-1fac7caa6577/full
- [2] Xilinx「7 Series FPGAs Data Sheet: Overview」(DS180: 28 nm の high-k メタルゲート HPL プロセス)、Xilinx が TSMC の 28 nm HPL を選んだことについての EE Journal。https://eng.auburn.edu/~nelson/courses/elec4200/FPGA/ds180_7Series_Overview.pdf 、https://www.eejournal.com/article/2010062501-xilinx/
- [3] STATNANO の TSMC 16FF+ の項(28HPM より速度 65 % 超、密度約 2 倍、または電力 70 % 減)。https://product.statnano.com/product/6775/16ff-(finfet-plus)
- [3b] TechPowerUp「TSMC 16FinFET Plus Process Achieves Risk Production Milestone」(2014: 20SoC より 40 % 速い、または電力 50 % 減)。https://www.techpowerup.com/207127/tsmc-16finfet-plus-process-achieves-risk-production-milestone
- [4] TSMC、HPC プラットフォーム / 先端技術のページ(N7: 16FF+ より同じ電力で約 30 % の速度。検索結果の引用による)。https://www.tsmc.com/english/dedicatedFoundry/technology/platform_HPC_tech_advancedTech
- [4b] WikiChip Fuse「TSMC Talks 7nm, 5nm, Yield, And Next-Gen 5G And HPC Packaging」(N16 から N7 で 35〜40 %)。https://fuse.wikichip.org/?p=2567
- [5] Tom's Hardware「TSMC Dishes on 5nm and 3nm Process Nodes, Introduces 3DFabric Tech」(N5: 同じ電力で最大 15 % の性能、または電力 30 % 減)。https://www.tomshardware.com/news/tsmc-5nm-4nm-3nm-process-node-introduces-3dfabric-technology
- [5b] IEEE Spectrum「TSMC 5-nanometer process」(性能 15 % か電力 30 % で、両方同時ではない)。https://spectrum.ieee.org/tsmc-5-nanometer-process
- [6] AnandTech「TSMC Details 3nm Process Technology: Full Node Scaling for 2H22 Volume Production」(N3: N5 より同じ電力で 10〜15 %)。https://www.anandtech.com/show/16024
- [6b] N3E についての TSMC ののちの資料(N5 より約 20 % の速度)、[4] と同じ。N3 の HPC ライブラリについての Cadence Breakfast Bytes(N5 より 15 %)。https://community.cadence.com/cadence_blogs_8/b/breakfast-bytes/posts/tsmc-report
- [7] Tom's Hardware「TSMC Reveals 2nm Node: 30% More Performance by 2025」(N2: N3E より同じ電力で 10〜15 %、または電力 25〜30 % 減。2022 年の Technology Symposium)。https://www.tomshardware.com/news/tsmc-reveals-2nm-fabrication-process
- [7b] Tom's Hardware「TSMC begins quietly volume production of 2nm-class chips ...」(同じ電力で最大 15 %)。https://tomshardware.com/tech-industry/semiconductors/tsmc-begins-quietly-volume-production-of-2nm-class-chips-first-gaa-transistor-for-tsmc-claims-up-to-15-percent-improvement-at-iso-power
- mmRISC-3 の値: `LitexSystem/docs/BRINGUP_J.md` 67(8 回目の実行)とそのタイミングレポート。他のコアは `Doc/COMPARE_J.md`。
