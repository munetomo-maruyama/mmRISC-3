# Plan

[English](README.md)

mmRISC-3の検討と作業ファイル。**多くはArty A7-100T向け**(履歴の[`STRATEGY_A100T_J.md`](STRATEGY_A100T_J.md)のPhase 0)で、計画は今はXC7A200T向けの[`Doc/STRATEGY_J.md`](../Doc/STRATEGY_J.md)。知見と測定は生きており、予算と削減は履歴。これらが導いた作業は完了した(2026-12-04): 4命令幅のコアがボードでLinuxを動かし、CoreMarkは8.409 / 9.131(`README_J.md`)。各手順は`OOC_J.md` 29に記録。XC7A200T向けに足したもの: `model/g200t.sh`、`model/g100.sh`。

| 文書 | 内容 |
|---|---|
| [`STRATEGY_A100T_J.md`](STRATEGY_A100T_J.md) / [英語版](STRATEGY_A100T.md) | Arty A7-100T向けの戦略(履歴): 2命令幅、融合、ほかの文書が指すフェーズと関門G0〜G4 |
| [`MODEL_J.md`](MODEL_J.md) / [英語版](MODEL.md) | Phase 0-3: トレース駆動のC++サイクルモデル。(1) 枠組みとmmRISC-2による校正(5点で±0.3%以内)、(2) OoO 2幅: 融合なしで6.07 / 6.57、融合込みで7.06 / 7.59 CoreMark/MHz |
| [`OOC_J.md`](OOC_J.md) / [英語版](OOC.md) | Phase 0-4: 融合構成のRTLブロック(RTL/CPU/OOO)、単体テストとバグ注入、Yosysの見積り、レジスタファイルのポートと性能、VivadoのOOC合成。**29章: Phase 1の4命令幅のコアの手順、それぞれのテストとVivadoの実行、作った`OOO_CPU`(`Doc/UARCH_J.md` A)、そのあとSoCとボード、公式値とフラッシュまで(29.147)** |
| [`PRESTUDY_MMRISC2_J.md`](PRESTUDY_MMRISC2_J.md) / [英語版](PRESTUDY_MMRISC2.md) | mmRISC-2開発時の事前検討メモ(2026-10-13): Arty A7-100TでのOoO RV64GC。資源、NaxRiscv、Linuxと非投機化、妥協案 |
| [`ICOUNT_J.md`](ICOUNT_J.md) / [英語版](ICOUNT.md) | Phase 0-1: CoreMark 1回あたりの命令数(コンパイラ・オプション・拡張命令別)と、目標に必要なIPC |
| [`CORE_J.md`](CORE_J.md) / [英語版](CORE.md) | Phase 1のステップ4: G1までの整数コアの組み立て: トップ、ブロックのあいだの形式、まだ書くつなぎ、途中で決めること、立ち上げの順、G1で測るもの |
| [`ISSUES_J.md`](ISSUES_J.md) / [英語版](ISSUES.md) | G0までの残りの検討項目(課題と対策)、mmRISC-2 Rev.02の資源の実測と予算の見直し、作者が決めること |
| [`REDUCE_J.md`](REDUCE_J.md) / [英語版](REDUCE.md) | 論理規模の削減案(トリガ、PMP、D$バッファ / TLB / CSRのLUTRAM化、PMU、Zbc、FPU、LiteX)。mmRISC-2のRTLをYosysで合成して削減量を実測 |
| [`TRACE_J.md`](TRACE_J.md) / [英語版](TRACE.md) | Phase 0-2: CoreMarkのトレース解析。命令ミックス、分岐予測器(mmRISC-2のgshare、TAGE)、SFBと融合の候補、校正前の限界モデル |

| ディレクトリ | 内容 |
|---|---|
| `icount/` | `icount.sh`(CoreMarkをビルドしてSpikeで数える)、`port/`(ベアメタルのポート)、`results/icount.csv`。`pad.sh`と`place.sh`(同じオブジェクトをずらしたアドレスやボードのアドレスに置いて`OOO_CPU`で走らせる: コードの置き場所、`LitexSystem/docs/BRINGUP_J.md` 57)。`work/`は出力で、リポジトリには入れない |
| `trace/` | `trace.sh`(ビルド、Spikeでのトレース、解析)、`capture.py`(Spikeのログから計測区間を切り出す)、`analyze.py`(すべての解析と限界モデル)、`results/`(`<build>.json`、`<build>.limit.txt`)。`work/`は入れない |
| `model/` | `mktrace.py`(トレース → 32バイトのレコード)、`model.h`、`pred_mm2.h`、`inorder.h`、`tage.h`、`ooo.h`、`model.cpp`、`calib.sh`、`sweep.sh`、`results/`(`calib.txt`、`sweep.txt`)。`work/`(実行ファイル、トレース)は入れない |
| `reduce/` | `synth.sh`(mmRISC-2のモジュールをパラメータを変えて、sv2v + YosysでArtix-7向けに合成)、`deps.py`、`sweep.sh`、`results/sweep.txt`。`work/`は入れない |
| `wpol/` | D$の書き込み方式(`OOC_J.md` 29.60): `wpol.sh`(RTLとベンチのコピーで: 書き込みキュー8〜64、部分書き込みに3サイクルで応答するL2、待たないストア)、`tb_core_wp.patch`、`cpu_l2_b3.patch`、`tb_cpu_wp.vlt`、`stset.S` / `stcpy.S`(D$内のmemset、memcpy)、`results/`。`work/`は入れない |
| `csize/` | Linuxでのキャッシュのサイズ(`OOC_J.md` 29.64、29.65): `csize.sh`(Spikeのキャッシュモデルの上でLinuxとbusyboxのinitramfs。OpenSBIの`fw_jump`はmmRISC-2のコピーからビルド)、`init_work` / `init_boot` / `init_big`(29.65: 大きなワーキングセット)、`initrd.txt`、`parse.py`(ワークロード = work − boot)、`results/`(`table.txt`)。`work/`は入れない |
| `fpu/` | リネームするFPUの設計(`OOC_J.md` 29.80、手順1.8 U0): `gen.py`(アセンブラのDSPカーネル: dot、FIR、行列積、バイクワッド、単精度と倍精度、それぞれ自己チェック)、`fpsched.py`(SpikeのログでFP側を含むコアのスケジューリングのモデル)、`fpu.sh`(ビルド、Spike、モデルとそのスイープ)、`yest.sh`(FPファイルとマップのYosysの見積もり)、`results/`(`kernels.txt`、`sweep.txt`、`yest.txt`)。`work/`は残さない |

## リポジトリ外のツール

| ツール | 場所 | 作り方 |
|---|---|---|
| Spike 1.1.1-dev | `~/RISCV/toolchain/spike-install/bin/spike` | `~/RISCV/toolchain/riscv-gnu-toolchain/spike`を`configure --without-boost --without-boost-asio --without-boost-regex`し、`~/RISCV/toolchain/spike-build2`でビルド |
| GCC 14.2(Debian 13) | `~/RISCV/toolchain/debian13-rootfs` | `~/mmlitex_build/debian-riscv64.tar`(mmRISC-2のDebianルートfs)を展開。`unshare -r chroot`とqemu-userで実行 |
