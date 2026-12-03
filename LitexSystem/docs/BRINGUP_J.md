# Nexys Videoの立ち上げ

フェーズ2(`Doc/STRATEGY_J.md` 2.0〜2.6)の記録。手順ごとに1節、新しいものを最後に。英語: `BRINGUP.md`。ボードの事実と各部の計画は`Doc/BOARD_J.md`。

## 1. 手順2.0: LiteXのターゲットそのまま(2026-11-24)

**何を**: mmRISC-2やmmRISC-3より先に、最も実績のあるCPUで: litex-boardsの`digilent_nexys_video.py`に、Rocket(variant `linux`、1コア: `LitexConfig_linux_1_1`、RV64IMAFDC、Sv39、L1キャッシュ16 KiB)、100 MHz、MT41K256M16をDDR3-800で動かす`A7DDRPHY`、J3のLiteSDCard、RGMIIのLiteEth。こちらのものを何も挟まずに、ボード、100 MHzでのDDR3、SDのスロット、ギガビットのポートを確かめ、比べるためのLinuxを得る。

**生成**(`scripts/build_stock.sh`、VMで): SoCのVerilog、XDC、Vivadoのtcl、BIOS(128 KiBのROMのうち43.6 KiB)。マップ(mmRISC-2と同じ): ROM 0x1000_0000、SRAM 0x1100_0000(8 KiB)、CSR 0x1200_0000、Ethernetのバッファ 0x3000_0000、CLINT 0x0200_0000、PLIC 0x0C00_0000、**メインRAM 0x8000_0000、512 MiB**。クロック100 MHz。

**標準のターゲットではなくmmRISC-2の立ち上げから取ったもの**: SDカードの出力のレジスタをI/Oブロックに(mmRISC-2のBRINGUP 13: これがないと、あるビルドはBIOSではカードを読めたがLinuxではCRCエラーになった)。配置後と配線後の物理最適化(AggressiveExplore)、mmRISC-2のビルドと同じ。**この手順ではそのまま**(`Doc/BOARD_J.md` 2、2.1で扱う): スイッチの`LVCMOS25`(標準のSoCは使わない)、8つのLEDすべてを使うLEDチェイサー、固定のアドレス(ターゲットにDHCPがない: ボード192.168.1.50、TFTPサーバ192.168.1.100。どちらも`litex>`のプロンプトで`eth_local_ip` / `eth_remote_ip`で、または生成時に`ETH_IP` / `REMOTE_IP`で変えられる)。

**見つけたこと**: mmRISC-2のvenvには`pythondata-cpu-rocket`がない(リポジトリはワークスペースにあるが、インストールされていない)。`build_stock.sh`は`PYTHONPATH`で見つけ、venvはそのままにする。

**次**: Vivadoの実行(作者、`build_nexys_video.bat`): 100 MHzでのタイミング(ArtyでのRocketは50 MHzで+0.409 ns。-1のデバイスで100 MHzは閉じないかもしれない: そのときクロックを下げたRocketはDDR3-800には使えないので、この手順の代わりはボードの確認にVexRiscvを100 MHzで、Rocket上のLinuxは2.2のCPU自身のクロック乗せ換えまで待つ)、LUT、`report_power`(`Doc/BOARD_J.md` 10、13)。ボードでは: BIOSのプロンプト、LiteDRAMのメモリテスト、`sdcardboot` / カードの読み出し、TFTP。その後Rocket上のLinux(linux-on-litex-rocketはこのボードに対応している)。

## 2. 手順2.0: 100 MHzのRocketは閉じない。VexRiscv-SMPを生成(2026-11-24)

**実行**(作者、1節の出力で`build_nexys_video.bat`、Vivado 2025.1、33分): ビットストリームは書かれたが、**WNS −5.208 ns、TNS −31,934 ns、失敗するエンドポイント14,607**(100 MHzのドメインの59,393中)。ホールド +0.034 ns。他のクロックはすべて達成: 100 MHzの入力 +7.755 ns、DDR3の`clkout3` +1.246 ns、EthernetのRX +1.272 ns。**LUT 37,563(28.1 %)**、FF 19,417、BRAM 40.5タイル、DSP 15。`report_power`はチップで**1.04 W**(ダイナミック0.87 W)、周囲25 °Cでジャンクション28.4 °C: この大きさでは冷却の問題なし(`Doc/BOARD_J.md` 10、13)。

**経路**: すべてRocketの中: I$の出力(`frontend/icache/s2_dout`) → デコード → EXのオペランドのレジスタのイネーブル(`core/ex_reg_rs_msb`)、14.66 ns、15段、配線84 %。Rocketのパイプラインは-1のデバイスで約15 ns(約65 MHz)を要する。Arty上の50 MHz(+0.409 ns)が示していたとおり。システムのクロックを下げても抜け道にならない: DDR3はそこから動き(1:4)、75 MHz未満ではDLLオンのDDR3の最低のデータレート(DDR3-600、`Doc/BOARD_J.md` 4)を下回る。乗せ換えの後ろで独自のクロックのRocketは手順2.2の仕事で、LiteXのターゲットそのままではない。

**`build_stock.sh`で見つけたこと**: LiteXのXDCは改行なしで終わり、付け足したコメントがその最後の行に続いてしまったので、Vivadoは`set_clock_groups ... sys_clk ... main_crg_clkin_signal -asynchronous`を落とした(CRITICAL WARNING 17-170)。この結果への影響はない(2つの間の1つの経路は+2.717 nsで達成、失敗は100 MHzのドメインの中)。直した(先に改行)。標準のままの警告: 合成が名前を変えた`eth_rx_clk` / `eth_tx_clk`のネットへの`create_clock`。

**そこで1節の計画どおり**: ボードの確認は**100 MHzのVexRiscv-SMP**で(`CPU=vexriscv_smp ./LitexSystem/scripts/build_stock.sh`、`build_stock_vexriscv_smp/`へ): RV32IMAでSv32、1コア、L1キャッシュ4 KiB、LiteDRAMの128ビットのポートに直接、コヒーレントなDMA(SDカードのもの)。linux-on-litex-vexriscvがこのボードで100 MHzで動かすもの。そのネットリストは生成済みのもの(`..._Ldw128_Cdma_Ood`、`--hardware-breakpoints 0`で: 既定の1ではLiteXがsbtでSpinalHDLを動かし、ダウンロードが要る)。マップはVexRiscvのもの: ROM 0x0000_0000、SRAM 0x1000_0000、メインRAM **0x4000_0000、512 MiB**、CSR 0xF000_0000、Ethernet 0x8000_0000。他は1節のとおり(DDR3-800、SD、192.168.1.50 / .100のEthernet、SDのレジスタをI/Oブロックに)。64ビットの基準のRocket上のLinuxは、2.2の乗せ換え(Rocketを50 MHz、LiteXを100 MHz)を待つか、mmRISC-2自身のものに代えてやめる。

**次**: `build_stock_vexriscv_smp`のVivadoの実行(作者、そこで`build_nexys_video.bat`)。

## 3. 手順2.0: 100 MHzのVexRiscv-SMP: 達成(2026-11-24)

**実行**(作者、`build_stock_vexriscv_smp/gateware`で`build_nexys_video.bat`、8分): **すべての制約を達成: WNS +0.631 ns、TNS 0、ホールド +0.026 ns**。100 MHzの入力 +7.914 ns、DDR3の`clkout3` +1.215 ns、EthernetのRX +1.272 ns。**LUT 9,262(6.9 %)**、FF 8,433、BRAM 27.5タイル、DSP 4。`report_power`は**0.76 W**(ダイナミック0.60 W)、ジャンクション27.5 °C。クリティカルな警告は標準のものだけ(名前の変わった`eth_rx_clk` / `eth_tx_clk`のネットへの`create_clock`)。2節で落ちていた`set_clock_groups`は読まれるようになった(改行の修正が効いている)。

**最悪の経路はCPUではなくLiteDRAMのもの**: バンクマシンのコマンドのアドレス → そのtRASのカウンタのリセット(`bankmachine7 ... trascon_count`)、10段、+0.631 ns。100 MHzのLiteX自身のロジックの余裕は約0.6 ns。2.2と2.6で覚えておく価値がある(そこではLiteXは50 MHzのCPUの周りで100 MHzのまま)。

ほかに: 作者による1節のRocketのビルドの2回目の実行(`build_stock/`で、これと取り違えて)は、桁まで同じ結果(WNS −5.208 ns、14,607エンドポイント、LUT 37,563、1.04 W): フローに再現性がある。

**手順2.0のVivadoの部分は完了**: このデバイスで100 MHz、DDR3-800、SDカード、EthernetのLiteX自身のSoCのビットストリーム(`build_stock_vexriscv_smp/gateware/digilent_nexys_video.bit`)。**次はボードで**(届いたら): UART(115,200ボー)でBIOSのプロンプト、LiteDRAMのキャリブレーションと512 MiBのメモリテスト、SDカード(`sdcardboot`、ブロックの読み出し)、ギガビットのポートで192.168.1.100からTFTP。その後、基準としてLinux(このボード用のlinux-on-litex-vexriscvのイメージ)。

## 4. ボードでの手順2.0: 手順(2026-11-24)

ボードが届いた。**始める前に見つけたこと**: LANは192.168.0.0/24(TFTPサーバ、ブリッジ接続のこのUbuntuのVMは192.168.0.42)で、192.168.1.xではない。またBIOSの`eth_local_ip` / `eth_remote_ip`のコマンドは動的なIPのときだけあり、このターゲットはそれを与えられない(`Doc/BOARD_J.md` 2)。1節でプロンプトで変えられると書いたのは誤り。`build_stock_vexriscv_smp`を**ボード192.168.0.50**(事前にそこはARPに応答なし)、**サーバ192.168.0.42**で生成し直した(`CPU=vexriscv_smp ETH_IP=192.168.0.50 REMOTE_IP=192.168.0.42`)。変わるのはBIOSの定数だけなので3節のタイミングは保たれるが、TFTPにはVivadoをもう一度要する。3節のビットストリーム(192.168.1.x)はTFTP以外のすべてに使える。

**ここで新しく**: `scripts/program_nexys_video.bat` / `.tcl`(ビットストリームをVivadoのハードウェアマネージャからJ12でFPGAへ、揮発)、`scripts/build_demo.sh`(メインRAMにリンクしたLiteXのベアメタルのデモ、SDカード用の`boot.json`とTFTP用の`vex.json`付き: サーバの`boot.json`はmmRISC-2のLinuxで、このSoCではRAMでないアドレスなので、取らせてはいけない)。

**確認、この順に**(J12はWindowsのVMへ書き込み用、J13は115,200 8N1、フロー制御なしの端末へ。JP4はJTAG。最初はSDカードなし):
1. **書き込み**: `build_stock_vexriscv_smp\gateware`で`program_nexys_video.bat`。期待: LiteXのバナー、`CPU: VexRiscv SMP-LINUX @ 100MHz`、ビルド日付きの識別子`LiteX SoC on Nexys Video`。
2. **DDR3**: BIOSが起動時にキャリブレーションする(`Initializing SDRAM @0x40000000...`、ライトレベリング、モジュールごとのリードレベリング、`Memtest OK`、速度)。その後`litex>`で: `mem_test 0x40000000 0x20000000`(512 MiB全部、数分)と`mem_speed 0x40000000 0x1000000`。起動時にQかESCで自動のブートを止める。
3. **UARTでのロード**(カードもネットワークも要らない): デモのフォルダで`litex_term --kernel demo.bin --kernel-adr 0x40000000 /dev/ttyUSB0`、その後`reboot`: デモのプロンプト(`help`、`led`、`donut`)。
4. **SDカード**: 予備のFATのカード(mmRISC-2の`LITEXBOOT`ではない)のルートに`demo.bin`と`boot.json`、Macから書く(mmRISC-2の古いマウントの問題)、ボードの下のJ3へ。`sdcard_init`、`sdcardboot`: デモ。
5. **TFTP**(生成し直したSoCのVivadoの実行の後): このVMで`sudo cp demo.bin vex.json /srv/tftp/`、RJ-45をギガビットのスイッチへ。`netboot vex.json`: デモ。

その後、基準としてLinux(このボード用のlinux-on-litex-vexriscvのイメージ、取ってくる必要あり)。

## 5. ボードでの手順2.0: BIOSとDDR3(2026-11-25)

**書き込み**: `program_nexys_video.bat`は`open_hw_target`で失敗した(「There is no current hw_target」): 起動したばかりのhw_serverがまだケーブルを挙げていなかった。代わりにVivadoのGUIから書き込んだ。tclは最大20秒ターゲットを探し直し(`refresh_hw_server`)、最初のものを開くようにした。

**BIOS**(3節のビットストリーム、2026-11-24 17:02のBIOS、ローカルIP 192.168.1.50): バナー、`CPU: VexRiscv SMP-LINUX @ 100MHz`、`SDRAM: 512.0MiB 16-bit @ 800MT/s (CL-6 CWL-5)`。**ボード、100 MHzのクロック、J13のUART、BIOSが動く**。

**DDR3**: リードレベリングは両方のバイトレーンでbitslip 2に窓を見つけた(m0、m1: 遅延9 ± 7タップ、32中15が良)。bitslip 3にも2つ目の窓(タップ19から最後まで)。BIOSの2 MiBで`Memtest OK`。**書き込み156.6 MiB/s、読み出し77.8 MiB/s**(連続、CPUの32ビットのWishbone。DDR3の限界ではない)。**このボードの部品でDDR3-800のキャリブレーションが通る**(`Doc/BOARD_J.md` 4、懸念4)。

**止まったところ**: シリアルブートのタイムアウトの後(`sL5DdSMmkekro`は`litex_term`への要求で、別の端末では普通)、`Booting from SDCard in SD-Mode...`、`Booting from boot.json...`、その後何も出ない。J3にカードがあり、BIOSはそのFATのパーティションと`boot.json`を読んだ(つまりSDのスロット、カードの初期化、LiteSDCardの読み出しは動く)。カードがmmRISC-2の`LITEXBOOT`なら、その`boot.json`は`Image`(15 MB)を0x8020_0000へ、`fw_jump.bin`を0x8000_0000へロードする。このSoCではそこはRAMではない(0x8000_0000はEthernetのバッファ、0x8000_2000より上には何もない): ロードはどのメモリにも行かず、BIOSは戻ってこない。4節は最初はカードなしと頼んでいた。カード自身の`boot.json`はデモのもの(`build_demo.sh`)でなければならない。

**次**: カードなしで(または「Press Q or ESC」でQ / ESC)、`mem_test 0x40000000 0x20000000`。その後UARTでのロード、デモのカード、TFTP、4節のとおり。

## 6. LinuxのVMからの書き込み(2026-11-25)

5節の再試行は効かなかった: バッチのVivadoのhw_serverは20秒間ケーブルを挙げなかった(`ERROR: no JTAG cable found`)。一方でGUIはボードに書き込める。Windows側ではこれ以上追わない(GUIを代わりの手段として残す)。

**代わりにこのVMから**: `scripts/program_nexys_video.sh`が`openFPGALoader -b nexysVideo <bit>`を実行する(`/usr/local/bin`にインストール済み、そのボードの一覧に`digilent_b`のケーブルで`nexysVideo`がある。Digilentのudevのルールもある)。J12のFT2232H(0403:6010)をParallelsでこのVMにつなぐ必要がある。J13のFT232R(0403:6001)はすでにつながっている(`/dev/ttyUSB0`、作者のminicom)。両方ここにあれば、書き込みとコンソールが一つの側にそろう。

## 7. ボードでの手順2.0: Linuxから書き込み、512 MiBを試験(2026-11-25)

J12をこのVMにつないだ: `openFPGALoader -b nexysVideo`が3節のビットストリームをFPGAにロードした(rc 0。J12のポートBは`/dev/ttyUSB1`、J13のUARTは`/dev/ttyUSB0`として見える)。**Linuxからの書き込みは動く**(`program_nexys_video.sh`)。コンソールはここから操作した(115,200のpyserial: 「Press Q or ESC」でQ、その後コマンド)。今回はJ3にカードなし。

- キャリブレーションは5節のとおり(m0 bitslip 2、9 ± 7タップ。m1 8 ± 6)、2 MiBで`Memtest OK`。
- **`mem_test 0x40000000 0x20000000`: 512 MiB全体で`Memtest OK`**(全体の書き込みの後に読み出し)。
- `mem_speed 0x40000000 0x1000000`(16 MiB): 書き込み159.6 MiB/s、読み出し78.0 MiB/s。

**このボードでDDR3-800のDDR3は良好。**(スクリプトはプロンプトを素の`litex>`として待ったが、BIOSはANSIのコードで色を付けるので、各コマンドの後に待ち時間いっぱい待った。今はコードを取り除く。)

**次**: UARTでのデモ(`litex_term --kernel`)、デモのSDカード、生成し直したSoCのVivadoの実行の後にTFTP。

## 8. ボードでの手順2.0: UARTとTFTPでデモ(2026-11-25)

作者の実行。生成し直したSoCのビットストリーム(Vivadoを再実行。バナーに`Local IP: 192.168.0.50`)。

- **UARTでデモ: OK。** `litex_term --kernel demo.bin --kernel-adr 0x40000000 /dev/ttyUSB0`: BIOSのシリアルブートが要求し、7,072バイトを10.6 KB/sでアップロード、`Liftoff!`、デモのプロンプト`litex-demo-app>`とそのコマンド(`help`、`led`、`donut`、`helloc`)。
- **TFTP: OK。** `litex>`で(「Press Q or ESC」でQ): `netboot vex.json`: Local IP 192.168.0.50、Remote IP 192.168.0.42(このVMのtftpd-hpa)、`Copying demo.bin to 0x40000000... (7072 bytes)`、`Liftoff!`、デモのプロンプト。**Ethernet(RGMIIのPHY)とTFTPの経路は動く。**
- **SDカード: まだ試していない。** `sdcard_init`と`sdcardboot`はデモのプロンプト`litex-demo-app>`で入力されたが、デモはこれらを知らない(何も答えない)。これらはBIOSのコマンドで、`litex>`で使う。もう一度: `demo.bin`と`boot.json`のカードをJ3に挿し、シリアルブートのタイムアウトを待つ(BIOSは自分でSDカードへ進む: 「Booting from SDCard in SD-Mode...」)か、Qを押して`litex>`で`sdcardboot`と入力する。

**次**: `litex>`でSDカード。その後、基準としてVexRiscv-SMPでLinux(linux-on-litex-vexriscvのイメージ)。

## 9. ボードでの手順2.0: SDカードはファイルをロードする前に止まる(2026-11-25)

デモのカード(`boot.json` 33バイト、`demo.bin` 7,072バイト、Macから書き込み)で、`litex>`での`sdcardboot`は`Booting from SDCard in SD-Mode...`、`Booting from boot.json...`と出し、その後何も出ない: **5節と同じ止まり方**。

**5節の説明は誤りだった。** BIOS(`boot.c`)では、`boot.json`自身はメッセージなしで読まれる(`fatfs_load_file(..., progress 0)`)。次にその各イメージが`Copying <file> to <addr> (<n> bytes)...`と出し、途中のどのエラーも1行出す(`filesystem mount failed`、`cannot open`、`invalid boot JSON`)。ここでは`Copying demo.bin`もエラーも出なかった: **BIOSはSDカードへの最初のアクセスの中で止まっている**(FatFsのマウント、または`boot.json`の読み出し)。`boot.json`のアドレスが使われるより前。5節が書いたようにカードのFATと`boot.json`を読んだのではない。mmRISC-2のカードも同じ理由で止まったのであり、そのロードアドレスのせいではない。

LiteSDCardのドライバ(`liblitesdcard/sdcard.c`)で止まりうる所: `sdcard_wait_cmd_done()`と`sdcard_wait_data_done()`はコアのイベントを時間の制限なしにポーリングする(制限があるのはDMAの待ちだけで、1秒)。したがって次のどちらか:

1. **コマンドかデータ転送が終わらない**(カードの初期化かブロックの読み出し: SDのクロック、`rst` V20でのカードの電源、CMD / DATの線)。
2. **DMAがBIOSの読み込み先に書けない。** BIOSのバッファ(FatFsのセクタ、`boot_json_buffer`)は0x1000_0000の8 KiBのSRAMにある。`--with-coherent-dma`では、LiteSDCardの`block2mem`のDMAはVexRiscv-SMPのコヒーレントなDMAポートを通り(`soc.h`: `CONFIG_CPU_HAS_DMA_BUS`)、そこからはメインRAMにしか届かないかもしれない。DMAが止まるとデータの経路が詰まり、`sdcard_wait_data_done()`は永久に待つ。

**確かめ方**(リセットボタンの後、「Press Q or ESC」でQを押して`litex>`で)、この順に:

| コマンド | わかること |
|---|---|
| `sdcard_detect` | カード検出のピン(`inserted`) |
| `sdcard_init` | 初期化: `Initialize SDCard: OK` / `Failed`、または止まる(場合1) |
| `sdcard_read 0 0x40000000` | ブロック0をDMAでメインRAMへ: `55 aa`で終わるダンプ |
| `sdcard_read 0` | ブロック0をDMAでSRAMへ(コマンドのスタックのバッファ): ここだけで止まれば場合2 |

## 10. ボードでの手順2.0: SDカードが止まる原因: LiteSDCardのカードのリセットとBIOSのタイミング(2026-11-25)

このVMから操作した(作者のminicomを閉じてもらった): ボードは`openFPGALoader`で書き込み、コンソールはpyserialで。BIOSの`mem_read` / `mem_write`でSDのコアのCSR(0xF000_4000)を操作し、カードを手で動かした。

**止まるのは`sdcard_init`。** `sdcard_detect`: `SDCard inserted.`。`sdcard_init`: 240秒答えがない(その制限つきのループのどれよりも長い)。その後ボードは新しいビットストリームでしか答えない。9節の場合2ではない: DMAは両方のメモリに書ける(下)。

**手で行うと、初期化のどの手順も動く**(PHYを初期化し、各コマンドのイベントを読み返す):

| 手順 | 結果 |
|---|---|
| 400 kHzでCMD0、CMD8(0x1AA) | 完了。R7 `08 000001AA`: カードは答える。ver2.00のカード |
| CMD55 + ACMD41(0x70FF8000) | 2回目のACMD41が`C0FF8000`: 準備完了、CCS = 1(SDHC)。BIOSと同じくCMD8の後クロックを25 MHzにしても同じ |
| CMD2、CMD3、CMD9、CMD7、CMD16(512) | 完了。CID `SMT02...`、RCA 0x13AB |
| CMD6(SDR25へ切り替え、64バイトをDMAでメインRAMへ) | 完了、DMA完了、ステータス`00 C8 80 01 ...` |
| `sdcard_freq 25000000`、`sdcard_read 0 0x40002000` | MBR(FAT32のパーティション、タイプ0x0C、LBA 8192から、とLinuxのもの0x83)、`55 AA` |
| CMD55 + ACMD51(SCR、8バイトをDMAで) | `02 85 80 83 ...`: 1ビットと4ビットのバス |
| CMD55 + ACMD6(4ビット)、PHYを4X、`sdcard_read 0 0x40004000` | 再びMBR |
| `sdcard_read 0`(SRAMへ、0x1000_1CE0) | 再びMBR: **コヒーレントなDMAはSRAMに届く** |

つまりカード、ピン、PHY、コア、DMAはすべて動く。BIOSが違うのはタイミング。

**原因。** LiteSDCardのb0d2771(2026-06-19、「phy: Reset SD card during initialization when available」)は`SDPHYInit`に`RESET`状態を加えた。`rst`のパッドがあるボード(Nexys VideoのV20、カードの電源スイッチ)では`phy_init_initialize`を書くたびに入る: `card_reset`を1(カードの電源オフ)、CMD / DATを1に駆動して4096 SDクロック、初期化の400 kHzで約10 ms、その後`INITIALIZE`の80クロック。PHYは全サブモジュールのパッド出力のORを取るので、その間に送ったコマンドは全部1になって、電源のないカードへ出る。BIOSの`sdcard_init()`(変更なし)は`phy_init_initialize`を書き、1 ms待ち(`busy_wait(1)`)、CMD0とCMD8を送る: CMD8はタイムアウトし(コマンドのタイムアウトは1秒: `add_sdcard`の`cmd_timeout=10e-1`)、ループは最大1000回やり直す。毎回`phy_init_initialize`を書くので毎回新しいリセット: **約1000 × 1秒、17分たってから`sdcard_init`はあきらめる**。`sdcardboot`(FatFsの`disk_initialize`)も同じ。手で行ったときはUART自体の速さで書き込みとCMD0の間に数十msあったので、リセットは終わっていた。

**測定: `sdcard_init`を最後まで走らせると、1,003.3秒後に`Initialize SDCard: failed`と出た**: 1秒のタイムアウトを1000回と、各回の`busy_wait`の3 ms、計算どおり: ループのどのCMD8もリセット中に出た。

**対策(mmRISC-3の側)。** `scripts/nexys_video_target.py`はLiteXのターゲットを、`SDPHYInit`をリセットなし(`with_reset=False`)で作って実行する: 状態機械はb0d2771の前と同じく`IDLE`から`INITIALIZE`へ進み、`card_reset`は0のまま(`rst`のパッドは低、カードはコンフィギュレーションから給電)。`build_stock.sh`はこれを実行するようにした(`SD_CARD_RESET=1`で元のPHY)。VexRiscv-SMPのSoCを生成し直した(LANのIPは前と同じ): Verilogで違うのは状態機械の`IDLE`の遷移だけ(`next_state = 2'd2`、`1'd1`ではない)。Vivadoがもう一度要る。前のビットストリームは`digilent_nexys_video_sdreset.bit`として残した。(BIOSで`phy_init_initialize`の後10 msより長く待つのが上流での直し方だろう。それはLiteXのツリー、mmRISC-2のワークスペースなので、ここでは変えない。)

## 11. ボードでの手順2.0: SDカードから起動(2026-11-26)

**Vivado(10節のSoCを作者が実行): 達成**: WNS +0.758 ns、TNS 0、ホールド+0.021 ns、全クロック達成。9,244 LUT、27.5 BRAMタイル、0.757 W(3節: 9,262 LUT、0.76 W。PHYのリセットのカウンタがなくなった)。2つのクリティカルワーニングは3節の実行と同じ。

**ボードで**(このVMから書き込み、9節と同じデモのカード):

- バナー: `Local IP: 192.168.0.50`。
- `sdcard_detect`: `SDCard inserted.`。**`sdcard_init`: 0.1秒で`Initialize SDCard: OK`**(前は1,003秒で`failed`)。
- `sdcard_read 0`(SRAMへ): MBR、`55 AA`。
- **`sdcardboot`**: `Booting from boot.json...`、`Copying demo.bin to 0x40000000 (7072 bytes)...`、`Liftoff!`、デモのプロンプト。
- **書き込みの後に何も押さないと**: シリアルブートの`Timeout`、次に`Booting from SDCard in SD-Mode...`、同じロードと`Liftoff!`: BIOSは自分でカードから起動する。

**手順2.0のボードでの確認は、Linuxを除いて完了**: BIOS、DDR3-800(512 MiB全体)、UARTでのロード、EthernetでのTFTP、SDカード。**次**: 基準としてVexRiscv-SMPでLinux(linux-on-litex-vexriscvのイメージ、ダウンロードが要る)、または手順2.1。

## 12. ボードでの手順2.0: VexRiscv-SMPでLinux(2026-11-26)

**イメージ**: linux-on-litex-vexriscvのビルド済みのもの(そのissue 164、`linux_2022_03_23.zip`、5.4 MB、作者の許可を得てダウンロード): Linux 5.14.0(Buildroot 2021.08、GCC 10.3)、Buildrootの`rootfs.cpio`、OpenSBI v0.8(`LiteX / VexRiscv-SMP`のプラットフォーム)。アーカイブの`rv32.dtb`はこのSoCのものではない(64 MiB、別の割り込み番号)ので、デバイスツリーはこのSoCの`csr.json`から生成する(`litex_json2dts_linux`): 512 MiB、UARTは0xF000_1000、`liteeth`(割り込み3)、`litex,mmc`(割り込み4、4ビット)、PLICは0xF0C0_0000、CLINTは0xF001_0000。`scripts/build_linux_vexriscv.sh`がすべてを行い(ダウンロードは一度)、ファイルをTFTPのフォルダ`vexlinux/`(サーバの`Image`と`boot.json`はmmRISC-2のもの)とSDカード用の一式に置く。起動したファイルをバイト単位で再現する。作者が`vexlinux/`を`/srv/tftp`へコピーした(sudo)。

**起動**(このVMから書き込み、`litex>`で`netboot vexlinux/boot.json`):

- TFTP: `Image` 7,531,468バイト、`rv32.dtb`、`rootfs.cpio` 3,781,632バイト、`opensbi.bin`。0x40F0_0000で`Liftoff!`。
- OpenSBI v0.8: `Platform Name: LiteX / VexRiscv-SMP`、`Boot HART ISA: rv32imas`、ファームウェアは0x40F0_0000。
- Linux: `Machine model: digilent_nexys_video`、メモリは0x4000_0000から0x5FFF_FFFF、`Memory: 503476K/524288K available`、SBI v0.2(TIME、IPI、RFENCE、HSM)、PLICの32割り込み、100 MHzのタイマ、200 BogoMIPS、CPU 1個。
- `liteeth f0002000.mac eth0: irq 2 slots: tx 2 rx 2`。`litex-mmc`: `mmc0: new SDHC card at address 13ab`、`mmcblk0: mmc0:13ab SE032 28.8 GiB`、`p1 p2`、カードは25 MHz。
- `Initramfs unpacking failed: invalid magic`は3.8 MBのアーカイブより先の8 MiBのinitrdの窓のこと(アーカイブ自体は展開された: `/init`が動く)。カーネルの行の`ip=`は無視される(このカーネルにIPの自動設定はない)。
- **`netboot`から81秒で`Welcome to Buildroot`、`buildroot login:`**(大部分はTFTP)。rootでログイン。

**シェルで確かめたこと**:

| コマンド | 結果 |
|---|---|
| `uname -a` | `Linux buildroot 5.14.0 #1 SMP ... riscv32 GNU/Linux` |
| `cat /proc/cpuinfo` | `isa: rv32i2p0_ma`、`mmu: sv32` |
| `free` | 合計511,872 kB、空き501,592 kB |
| `ip addr add 192.168.0.50/24 dev eth0`、`ip link set eth0 up` | `UP,LOWER_UP`。LANのルータからIPv6のアドレスも |
| `ping -c 5 192.168.0.42` | 5回中5回、8.5から45 ms |
| `cat /proc/partitions` | `mmcblk0` 30,220,288ブロック、`p1` 512 MiB、`p2` 4.7 GiB |
| `mount -o ro /dev/mmcblk0p1 /mnt` | `boot.json`、`demo.bin`。`demo.bin`のmd5はコピー元のファイルと同じ |
| `cat /proc/interrupts` | `eth0` 29、`litex-mmc` 80、`riscv-timer`(UARTはポーリング) |

**手順2.0完了**: LiteXのターゲットそのままを、BIOS、DDR3-800、UART、TFTP、SDカード、Linuxでボードで動かした。CPUはVexRiscv-SMP(このデバイスでRocketは100 MHzを閉じない、2節。Rocket上のLinuxは2.2の乗せ換えを待つ)。元のターゲットからの変更が1つ要る: SDカードのPHYにLiteSDCardのカードのリセットを入れない(10節)。

作者が手でもう一度起動した(2026-11-26): `/dev/ttyUSB0`でminicom、CPU RESETボタン、「Press Q or ESC」でQ、`netboot vexlinux/boot.json`、Buildrootのログイン。

## 13. 手順2.1: Nexys VideoにmmRISC-2、生成(2026-11-26)

**内容**: LiteXのNexys Videoのターゲットそのまま(手順2.0と同じく`nexys_video_target.py`経由)に、**CPUとしてmmRISC-2**(Rev.02)、SoC全体を50 MHzで: このプロジェクト自身のCPUでのボードの最初の点灯。

- `cpu/mmrisc/`: mmRISC-2のLiteXのラッパ(`core.py`とBIOSの`crt0.S`、`boot-helper.S`、ヘッダ)を`mmRISC-2/LitexSystem/cpu/mmrisc`からコピー。変更は2つ: RTLはコピーせずmmRISC-2のリポジトリから読む(`MMRISC2_HOME`、既定は`../mmRISC-2`。そのRTLはRev.02から変わっていない)。デバッグポートの既定は`none`(そのピン、スイッチ、LEDはArtyのもの。Nexys Videoのものは手順2.4で)。
- `scripts/build_soc.sh`: `--cpu-type mmrisc --sys-clk-freq 50e6 --l2-size 0`、配置と配線の後にAggressiveExplore(mmRISC-2と同じ)、出力は`LitexSystem/build/`(gitには入れない)。tclのパスは相対(このリポジトリ、mmRISC-2のRTL: `../../../../mmRISC-2/RTL/...`)。Windows側の`build_nexys_video.bat`を横にコピー。
- まだ入れないもの: SDカードとEthernet(手順2.3)、デバッグポート(2.4)。BIOSはシリアルブートのタイムアウトの後プロンプトへ行く。

**生成したSoC**: MMCMはsys 50 MHz、sys4xとsys4x_dqs 200 MHz、IDELAYCTRL 200 MHz。mmRISC-2のマップ(ROM 0x1000_0000、SRAM 0x1100_0000、CSR 0x1200_0000、CLINT 0x0200_0000、PLIC 0x0C00_0000)、**メインRAM 0x8000_0000、512 MiB**。CPUのDMAバスを宣言(`CONFIG_CPU_HAS_DMA_BUS`)。メモリバスは64ビットからLiteDRAMの128へ。BIOSは23.4 KiB。**DDR3は4 × 50 MHz、DDR3-400で動く**(CL 6、CWL 5)。JEDECの範囲より下: `Doc/BOARD_J.md` 4の案D、BIOSのプロンプトのための試行だけ。手順2.2でLiteXを100 MHz、CPUを50 MHzにしてクロック乗せ換えでつなぐ。

**次**: WindowsのVMでVivado(`LitexSystem\build\gateware\build_nexys_video.bat`)、その後ボード(`program_nexys_video.sh LitexSystem/build/gateware/digilent_nexys_video.bit`): バナー、`CPU: mmRISC-2 (RV64GC) @ 50MHz`、400 MT/sでのDDR3のキャリブレーション、プロンプト。

## 14. ボードでの手順2.1: mmRISC-2でBIOSのプロンプト(2026-11-26)

**Vivado(13節のSoCを作者が実行): 達成**: 20 nsでWNS +0.387 ns(sys、78,032エンドポイント)、TNS 0、ホールド+0.035 ns、全クロック達成。クリティカルワーニングなし。**45,954 LUT(34.3 %)**、25,949 FF、94.5 BRAMタイル、32 DSP、0.824 W。

**ボードで**(作者が書き込み、J13でminicom):

- バナー: `CPU: mmRISC-2 (RV64GC) @ 50MHz`、`SDRAM: 512.0MiB 16-bit @ 400MT/s (CL-6 CWL-5)`、`MAIN RAM: 512.0MiB`、2026-11-26 01:09:57のBIOS。
- **400 MT/sでDDR3のキャリブレーションが通る**: 窓は1つ、両バイトレーンでbitslip 1、遅延16 ± 14タップ(32中30が良: 400 MT/sではビット時間2.5 nsが78 psのタップ32個ほぼ全部)。0x8000_0000の2 MiBで`Memtest OK`。
- Memspeed: 書き込み52.6 MiB/s、読み出し38.9 MiB/s(50 MHzのmmRISC-2のキャッシュを通したBIOSのループ。100 MHzのVexRiscvでは5節: 156.6 / 77.8)。
- シリアルブートの`Timeout`、`No boot medium found`(このSoCにSDカードもEthernetもない)、**`litex>`**。

**手順2.1のゲート達成: mmRISC-2でボードにLiteX BIOSのプロンプト。** DDR3-400のDDR3はJEDECの範囲外で、Artyと同じくこのボードの部品で動いた(試行だけ、`Doc/BOARD_J.md` 4の案D)。**次**: 手順2.2、LiteXを100 MHz(手順2.0と同じDDR3-800)、CPUを50 MHzにしてクロック乗せ換えでつなぐ。ゲートは512 MiB全体のメモリテスト。

## 15. 手順2.2: LiteXは100 MHz、CPUは50 MHzでクロック乗せ換え、生成(2026-11-26)

**内容**(`Doc/BOARD_J.md` 4、案A): LiteXをこのボードでの既定の100 MHzに。するとLiteDRAMはDDR3を手順2.0と同じDDR3-800で動かし、ボードに載りうるどの部品でもJEDECの範囲内。mmRISC-2は自分のクロックドメインで50 MHz。その3つのバスはラッパの中で乗せ換える。

**`cpu/mmrisc/core.py`**:

- `--cpu-clk-freq`(`build_soc.sh`: `CPU_CLK`、既定50e6。`SYS_CLK`の既定は100e6)。sysと違うとき、`add_soc_components`がCRGのMMCMにクロックドメイン`mmrisc`を加える(`create_clkout`、リセットはLiteXの他のドメインと同じくMMCMのロックから)。同じクロックなら何も乗せ換えない(`SYS_CLK=50e6 CPU_CLK=50e6`は手順2.1のSoC)。
- CPU_TOPのバスに自分の名前を付けた(`cpu_mem`、`cpu_mmio`、`cpu_dma`、CPUのドメイン)。LiteXが見るもの(`mem_axi`、`mmio_axil` → Wishbone、`dma_bus`、sys)とはLiteXの乗せ換えでつなぐ: メモリバスは`AXIClockDomainCrossing`(CPU → sys、その後LiteXの64 → 128ビットの変換でLiteDRAMへ)、周辺バスは`AXILiteClockDomainCrossing`(CPU → sys、その後`AXILite2Wishbone`)、DMAバスは`AXILiteClockDomainCrossing`(sys → CPU)。各チャネルは深さ4の`AsyncFIFO`(グレイコードのポインタを`MultiReg`で)。
- 割り込み(LiteXのイベントマネージャのレベル)とLiteXのCPUリセット(ctrlの`cpu_rst`、レベル)は`MultiReg`でCPUのドメインへ。SoCのリセット(`soc_rst`)はMMCMをリセットするので全ドメイン。CPU_TOPの`clk`、`rst_n`、`rst_dbg_n`は`mmrisc`ドメインから。
- `CLINT_TICK_DIV`はCPUのクロックから(`cpu_clk / 500 kHz` = 100): `mtime`は500 kHzのまま。
- BIOSのバナーはsysのクロックを表示するので、CPUの名前に自分のクロックを入れた: `mmRISC-2 (RV64GC, CPU 50MHz)`。

**生成したSoC**: MMCM(VCO 1,200 MHz)はsys 100 MHz(÷12)、sys4xとsys4x_dqs 400 MHz(÷3、後者は90°)、IDELAYCTRL 200 MHz(÷6)、clk100(÷12)、**mmrisc 50 MHz(÷24)**を出す: MMCMは1つなので2つのクロックは関係があり、VivadoはFIFOのデータの経路を10 nsで調べる。`MultiReg`はフォールスパス(LiteXの`mr_ff`の制約)。`CONFIG_CLOCK_FREQUENCY`は100 MHz(BIOSのタイマとUART)、DDR3は800 MT/s(CL 6、CWL 5)、マップは同じ。Verilogで: CPU_TOPは`mmrisc_clk`、`rst_n = ~(mmrisc_rst | cpu_reset)`、`CLINT_TICK_DIV`は100、割り込みは`MultiReg`経由、非同期FIFOが15本(メモリバスの5チャネル、周辺バスとDMAバスの各5)。手順2.1のビットストリームは`LitexSystem/build/digilent_nexys_video_step21.bit`として残した。

全体はシミュレーションしていない(LiteXの乗せ換えはLiteX自身のものをそのまま使う。配線はVerilogで確かめた)。ゲートはボードで。

**次**: Vivado、その後ボード: バナー、800 MT/sのDDR3、次に`mem_test 0x80000000 0x20000000`(ゲート、512 MiB全体)と`mem_speed`。

## 16. 手順2.2の最初の実行: CPUの中で−16.4 ns、割り込みの乗せ換えが原因(2026-11-26)

**実行結果**(著者のVivado 2025.1): WNS **−16.423 ns**、TNS −15,629.8 ns、違反エンドポイント7,580。すべてCPU自身のクロック(`main_basesoc_clkout`、MMCMのCLKOUT5、50 MHz)の中です。ホールドは満たしています(+0.015 ns)。sys(`main_crg_clkout0`、100 MHz)は+0.342 ns、2つのクロックの間の乗せ換えは+6.072 / +6.667 ns、LiteXの非同期グループは+4.451 nsで満たしています。**乗せ換えとLiteXは問題なく、CPUが満たしていません**。LUTは48,085(手順2.1: 45,954)。

**最悪のパス**: 46段(36.2 ns)。PLICの`threshold`レジスタから、ソース全体の優先度の選択(`u_plic/pending[...]_i_*`)を通り、`irq_s_ext`、CSRユニットの割り込み要求、`ex_exc_tval_r`へ。同じCPUが手順2.1では50 MHzを満たしていました(+0.387 ns)。

**原因**: 手順2.1ではCPU_TOPの`ext_irq`をLiteXの割り込みベクタから直接つないでいました。このSoCが使うのはそのうち2本(uart 0、timer0 1)で、残り29本は定数0でした。そのためVivadoがそれらのソースとPLICの選択の大半を取り除いていました。手順2.2では31ビットのベクタ全体を1つの`MultiReg`で乗せ換えました。LiteXはそのフリップフロップに`async_reg, dont_touch`を付けます。そのため定数の29本が生きたフリップフロップになり、31ソース全体のPLICの木が残りました(PLICはLUT 1,371)。

**修正**(`cpu/mmrisc/core.py`): 割り込みは`do_finalize`で1本ずつ、LiteXが駆動する線だけを乗せ換えます。LiteXの`SoC.finalize`はサブモジュールをfinalizeする前に割り込みをつなぐ(`_finalize_irq`)ので、CPUの`do_finalize`が動く時には`soc.irq.locs`は揃っています。使う線ごとに`MultiReg`を置き、ほかの線は1つのクロックドメインの時と同じく定数0にします。生成し直した結果: `ext_irq[0]`と`[1]`は2つの`MultiReg`から、`[2]`から`[30]`は0。Vivadoはまだです。

手順2.3ではSDカードとEthernetの線(2本)が加わります。mmRISC-2は自身のボードで、これらを含めて50 MHzで動いていました。

**次**: もう一度Vivado、その後15節のとおりボードで確かめます。

## 17. 手順2.2の2回目の実行: 達成(2026-11-26)

使う割り込み線だけを乗せ換えるようにした結果(16節)、著者のVivadoの実行で**タイミングを満たしました**。クリティカル警告はありません。

| クロック | セットアップWNS | ホールドWHS |
| --- | --- | --- |
| sys(`main_crg_clkout0`、100 MHz) | **+0.256 ns**(設計全体の最悪) | +0.068 ns |
| CPU(`main_basesoc_clkout`、50 MHz) | +0.622 ns | +0.055 ns |
| sys → CPU / CPU → sys | +5.877 / +6.685 ns | +0.051 / +0.025 ns |
| IDELAYCTRL(200 MHz) / clk100 | +1.215 / +8.578 ns | |

LUT 46,315(1回目48,085、手順2.1 45,954)、フリップフロップ26,740、BRAMタイル94.5、DSP 32、0.904 W。PLICは1,371から**405 LUT**になりました。ビットストリームは`LitexSystem/build/gateware/digilent_nexys_video.bit`です。

**次**: ボードで(15節): バナー、800 MT/sのDDR3、`mem_test 0x80000000 0x20000000`、`mem_speed`。

## 18. 手順2.2をボードで: CPU 50 MHzからDDR3-800の512 MiB全体、手順2.2完了(2026-11-26)

著者が17節のビットストリームを書き込み、UARTでBIOSを動かしました。

- バナー: `CPU: mmRISC-2 (RV64GC, CPU 50MHz) @ 100MHz`、`SDRAM: 512.0MiB 16-bit @ 800MT/s (CL-6 CWL-5)`。
- 800 MT/sでのリードレベリング: 両レーンともbitslip 2、m0は9 ± 7タップ、m1は8 ± 6タップ(bitslip 3も25 ± 6で通る)。
- BIOS自身の`Memtest OK`(2 MiB)。Memspeedは書き込み51.7 MiB/s、読み出し36.2 MiB/s。
- **`mem_test 0x80000000 0x20000000`: 512 MiB全体で`Memtest OK`。手順2.2のゲートです。**
- `mem_speed 0x80000000 0x1000000`(16 MiB): 書き込み54.3 MiB/s、読み出し36.3 MiB/s。
- このSoCにはSDカードもEthernetもないので、`No boot medium found`のあと`litex>`。

速度は手順2.1(DDR3-400、全体50 MHzで52.6 / 38.9 MiB/s)とほぼ同じです。BIOSのループは50 MHzのCPUで律速され、乗せ換えがミスごとに数サイクルを足します(読み出し−7 %)。DDR3は手順2.0と同じく、JEDECの範囲内(DDR3-800)で動いています。

**手順2.2完了。** 次は手順2.3: このSoCにmicroSDカード(J3)とEthernet(RGMII、RTL8211E)を加えます。ゲートはSDカードからのBIOSの起動とTFTPです。

## 19. 手順2.3: mmRISC-2のSoCにSDカードとEthernet、生成(2026-11-26)

**内容**(`Doc/STRATEGY_J.md` 2.3): 手順2.2のSoC(LiteX 100 MHz、CPU 50 MHz、乗せ換え経由)にmicroSDのスロットJ3とEthernet(RGMII、RTL8211E)を加えます。ゲートは、BIOSがSDカードから起動することと、DHCPでのTFTPです。

**`scripts/build_soc.sh`**: `--with-sdcard --with-ethernet --eth-dhcp --remote-ip ${REMOTE_IP:-192.168.0.42}`。SDカードの出力レジスタをI/Oブロックに置きます(`build_stock.sh`とmmRISC-2のXDCの行)。

**`scripts/nexys_video_target.py`**: LiteXのNexys Videoのターゲットにない`--eth-dhcp`を加えました(`Doc/BOARD_J.md` 2)。コマンドラインから取り除き、`add_ethernet`を`with_dhcp=True`、固定のIPなしで作らせます。Artyのターゲットと同じです(`--eth-dynamic-ip`だけでは、ターゲットの既定の`eth_ip`のために失敗します)。SDカードのPHYは引き続きカードのリセットなしです(10節)。

**生成したSoC**:

- 割り込み: uart 0、timer0 1、**ethmac 2、sdcard 3**。Verilogで`ext_irq[0]`から`[3]`はそれぞれ自身の`MultiReg`から、`[4]`から`[30]`は0(16節の規則。PLICの木は2ソースから4ソースに)。
- `ETH_WITH_DHCP`、`ETH_DYNAMIC_IP`、`ETH_UDP_BROADCAST`。`REMOTEIP`は192.168.0.42。LiteEthのパケットバッファは0x3000_0000(8 KiB、mmRISC-2のマップ)で、CPUの周辺バスから届きます。RGMIIのPHYは1 Gb/sだけで動きます(125 MHzのクロック、`eth_clocks_rx` 8 ns)。つまり動くリンクは1 Gb/sのリンクです。
- SDカードの2つのDMAマスタ(`sdcard_block2mem`、`sdcard_mem2block`)はCPUのDMAバスに、sys → CPUの乗せ換えを通ります(`CONFIG_CPU_HAS_DMA_BUS`)。
- BIOSは48.5 KiB(128 KiB中)。

**mmRISC-2のマップ用のデモ**: `build_demo.sh LitexSystem/build mm2`(名前を付けると、TFTPサーバの`<name>/demo.bin`のための`<name>.json`を作ります。サーバの`demo.bin`はVexRiscvのもの): `LitexSystem/build/demo/demo.bin`(RV64、0x8000_0000)、カード用の`boot.json`、`netboot mm2.json`用の`mm2.json`。

手順2.2のビットストリームは`LitexSystem/build/digilent_nexys_video_step22.bit`として残しました。

**次**: Vivado。その後ボードで: BIOSでのDHCPのアドレス、`netboot mm2.json`(サーバの`mm2/`にデモ)、デモの`demo.bin`と`boot.json`を入れたカード(Macから書き込む)、`sdcardboot`とBIOS自身のカードからの起動。

## 20. 手順2.3のVivadoの実行: 達成(2026-11-26)

著者が19節のSoCを実行し、**タイミングを満たしました**。

| クロック | セットアップWNS | ホールドWHS |
| --- | --- | --- |
| CPU(50 MHz) | **+0.117 ns**(設計全体の最悪) | +0.055 ns |
| sys(100 MHz) | +0.455 ns | +0.059 ns |
| sys → CPU / CPU → sys | +5.715 / +6.558 ns | +0.045 / +0.017 ns |
| Ethernet RX / TX(125 MHz) | +1.262 / +0.851 ns | +0.096 / +0.117 ns |
| IDELAYCTRL(200 MHz) / clk100 | +1.215 / +8.135 ns | |

最悪のパスはCPUの中のアドレス変換(`ma_size` → `mr_paddr`、20段)で、PLICではありません。4ソースのPLICは452 LUT(2ソースで405)。LUT 48,995(手順2.2: 46,315)、フリップフロップ29,000、BRAMタイル108.5(94.5。LiteEthのバッファとSDカードのFIFO)、1.112 W。2つのクリティカル警告はLiteX自身のもの(ネット`eth_rx_clk` / `eth_tx_clk`への`create_clock`。合成中はネットが未知、手順2.0の実行と同じ)。どちらのクロックも実装では時間解析されています(上の表)。

**次**: ボードで: DHCP、`netboot mm2.json`、SDカード。

## 21. 手順2.3をボードで: DHCPでのTFTPとSDカードからの起動、手順2.3完了(2026-11-26)

著者が20節のビットストリームを書き込み、UARTでBIOSを動かしました。

- バナーは手順2.2と同じ。`Ethernet init...`、`Local IP: 192.168.1.50`(LiteXの既定値。BIOSは起動シーケンスのネットワークの段階でだけDHCPを使います。下記)。DDR3-800のキャリブレーションが通る(両レーンともbitslip 2、9 ± 7タップ)。
- **TFTP**: `litex>`で`netboot mm2.json`は最初失敗しました(`Network boot failed.`、192.168.1.50のままでサーバのネットワークにいない)。**`eth_dhcp`: `Local IP: 192.168.0.10`**。そのあと`netboot mm2.json`: `Copying mm2/demo.bin to 0x80000000... (5784 bytes)`、`Liftoff!`、デモのプロンプト。RGMIIのPHYは1 Gb/sだけで動くので、このリンクは1 Gb/sです。
- **SDカード**(デモの`demo.bin`と`boot.json`をMacから書き込み): `sdcard_init` OK、**`sdcardboot`**: `Copying demo.bin to 0x80000000 (5784 bytes)`、`Liftoff!`、デモのプロンプト。
- **リセット後に何も押さないと**: シリアルブートの`Timeout`のあと`Booting from SDCard in SD-Mode...`、同じロードと`Liftoff!`: **BIOSが自分でカードから起動します**。

**DHCPが動く所**: LiteXのBIOSが`dhcp_get_ip()`を呼ぶのは、ネットワークブートの方法の中(と`eth_dhcp`コマンド)だけです。Ethernetの初期化では呼ばず、`netboot`コマンドも呼びません。QかESCは起動シーケンスをシリアルブートの段階で、ネットワークの段階の前に止めるので、`litex>`では`eth_dhcp`までアドレスはLiteXの既定値です。そのため`litex>`での順番は`eth_dhcp`、次に`netboot <json>`です(ArtyでのmmRISC-2の記録も同じ)。Qを押さずカードもなければ、BIOSは自分でDHCPを使い、サーバの`boot.json`をnetbootします。

**未解決の観察**: 起動時のBIOS自身のMemspeedは書き込み35.0 MiB/s、読み出し36.2 MiB/s(手順2.2: 51.7 / 36.2)。CPU、乗せ換え、DDR3は同じで、加わったのはLiteEthとSDカードだけなのに、書き込みが約3分の1低くなっています。ここでは調べていません。手順2.5で乗せ換え経由のDRAMのレイテンシを測ります。

**手順2.3完了**: ゲートを通過しました(BIOSがSDカードから起動、DHCPでTFTP)。次は手順2.4: JAのJTAG / cJTAG、スイッチとLED(`Doc/BOARD_J.md` 7、8)。

## 22. BIOSのMemspeedの書き込み51.7 → 35.0 MiB/s: DRAMではなくROMからのキャッシュしないフェッチ(2026-11-26)

**疑問**(21節): BIOSのMemspeedの書き込みが51.7 MiB/s(手順2.2)から35.0 MiB/s(手順2.3)に下がり、読み出しは36.2 MiB/sのままでした。CPU、乗せ換え、DDR3は同じです。

**mmRISC-2がLiteXのROMをどう扱うか**: `MEM_BASE`(0x8000_0000)より下はキャッシュしません。I$はそこから、アレイを使わずに周辺バス(AXI4-Lite)で64ビットずつフェッチします(mmRISC-2の`ICACHE.sv`、`CPU_CACHE_SPEC_J.md` 4: 「LiteXのROMを動かすため」)。BIOSは0x1000_0000のROMから動くので、ループの8バイトのワードごとに、CPU → sysの乗せ換え、`AXILite2Wishbone`、ROMを通るキャッシュしない読み出しが毎回起きます。

**2つのBIOSのビルド**(比較のため手順2.2のものを生成し直した): `memspeed`は同じコードで、置かれた場所だけが違います(0x1000_2BC8 / 0x1000_4320。LiteEthとSDカードでBIOSが大きくなった)。そのループ(8バイトのアクセス4つ、`addi`、分岐。16バイト)がまたがる範囲:

| ループ | 手順2.2 | ワード | 手順2.3 | ワード | 速度 2.2 → 2.3(MiB/s) |
| --- | --- | --- | --- | --- | --- |
| 書き込み | 0x…2C68–0x…2C77 | **2** | 0x…43AE–0x…43BD | **3** | 51.7 → 35.0 |
| 読み出し | 0x…2D12–0x…2D21 | 3 | 0x…4446–0x…4455 | 3 | 36.2 → 36.2 |

速度はメモリではなく、フェッチするワードの数に従っています。手順2.3の書き込みループはハーフワード(0x…AE)から始まり、手順2.2では2ワードだったところが3ワードにまたがります。51.7 / 35.0 = 1.48で、3 / 2に対応します。3ワードのループは書き込みでも読み出しでも約36 MiB/sです。1回32バイトを36.2 MiB/sで回すと42 CPUサイクルで、乗せ換えを通したROMからのキャッシュしないフェッチ1回が**約14 CPUサイクル(28 sysサイクル)**です。DRAMの分はその下に隠れています。

**結論**: ハードウェアは何も遅くなっていません。このCPUでのBIOSのMemspeedは、DDR3ではなくROMからの命令フェッチを測っていて、リンカがループを置く場所で変わります。DRAM自身のスループットとレイテンシには、メインRAMからI$で動くプログラムが要ります(手順2.5: 乗せ換え経由のDRAMのレイテンシ)。この節のためにボードでは測っていません。原因は2つのビルドのコードと、18節と21節の速度から読み取ったものです。

## 23. 手順2.4: Pmod JAのデバッグポート、スイッチとLED、生成(2026-11-26)

**内容**(`Doc/STRATEGY_J.md` 2.4、`Doc/BOARD_J.md` 7、8): mmRISC-2のJTAG / cJTAGのデバッグポートを、Artyと同じくNexys VideoのPmod JAに出します。ゲートは、4つの組み合わせ(JTAG / cJTAG × 認証なし / あり)で`jtag_check.tcl`がPASSすることです。

**`cpu/mmrisc/core.py`**(`add_jtag`):

- Pmodの位置はどちらのボードでも同じ(LiteXのプラットフォームの`pmoda:0`から`pmoda:5`)なので、ケーブルとmmRISC-2のOpenOCDの設定は変わりません: JA1 TCK/TCKC AB22、JA2 TDI AB21、JA3 TDO AB20、JA4 TMS/TMSC AB18、JA7 nTRST Y21、JA8 nSRST AA21。LVCMOS33、バンク14(3.3 V、SDカードとUARTと同じ)、プルとキーパはArtyと同じ。
- 状態のLED: Artyでは従来どおり減光したRGB LED。プラットフォームに`rgb_led`がない場合(Nexys Video)は、**LD0 halted、LD1 running、LD2 dmactive、LD3 cJTAG online**(100 Ω、2.5 V、減光なし)。
- JTAGのクロック(TCK、TMSC、100 ns)はsysとだけ非同期にしていました。デバッグモジュールはCPU自身のクロックでコアとつながり、それはsysとは兄弟のMMCMの出力なので(手順2.2)、**`mmrisc`とも非同期**にしました(`set_clock_groups`)。

**`scripts/nexys_video_target.py`**:

- **スイッチとボタンはLVCMOS12**(Digilentのマスタ XDC。VADJはボードの抵抗で1.2 V、`SET_VADJ`はそのまま): プラットフォームのLVCMOS25では、上げたSW2 / SW3をLowと読みます(`Doc/BOARD_J.md` 10、懸念9)。`user_btn` 5(G4、DDR3の1.5 VバンクにあるCPU RESETのピン)はそのまま。
- **LEDチェイサーは残りのLEDに**: ターゲットの`request_all("user_led")`は番号0から順に要求するので、LD0-LD3がCPUのものになると1つも見つけられません。`request_remaining`でLD4-LD7を渡します(Verilogのポートは`user_led`、`user_led_1`から`_3`、V15、W16、W15、Y13)。

**`scripts/build_soc.sh`**: `--cpu-jtag pmoda`。**`scripts/jtag_check.tcl`**: mmRISC-2のものに、このSoCの識別子("LiteX SoC on Nexys Video ..."、Artyと同じ0x1200_2000)も受け付けるようにしたもの。mmRISC-2の設定(`mmRISC-2/FPGA/ARTY_A7_100T/openocd/ft2232h_jtag.cfg`、`ft2232h_cjtag.cfg`)で動かします。これらは外付けのFT2232Hを説明文字列("Dual RS232")で選び、ボード自身のUSB-JTAGは選びません。

**生成したSoCで**: CPU_TOPの`cjtag_en`は`user_sw3`(G22)、`dbg_auth_en`は`user_sw2`(G21)から、どちらもLVCMOS12。`rst_n = ~(mmrisc_rst | cpu_reset) & mmrisc_jtag_srst_n`、`rst_dbg_n = ~mmrisc_rst`。`user_led0`から`3`は`dbg_halted`、`dbg_running`、`dbg_dmactive`、`cjtag_online`から。LEDチェイサーはLD4-LD7。`jtag_tck`と`jtag_tmsc`は100 nsで、`sys_clk`、`mmrisc_clk`、お互いとのクロックグループ。両方に`CLOCK_DEDICATED_ROUTE FALSE`。手順2.3のビットストリームは`LitexSystem/build/digilent_nexys_video_step23.bit`として残しました。

**次**: Vivado。その後ボードで(FT2232HをArtyと同じくJAに配線、そのUSBをLinuxのVMへ。`LitexSystem/`から):

1. SW3下、SW2下: `openocd -f ../../mmRISC-2/FPGA/ARTY_A7_100T/openocd/ft2232h_jtag.cfg -f scripts/jtag_check.tcl`(`AUTH_KEY=none`でも)。BIOSが動いている間はLD1、停止中はLD0が点灯。
2. SW2上(OpenOCDを起動する前に): 同じく、設定が正しいキーを書き込む。間違ったキーが拒否されること(`AUTH_KEY=0x12345678`: `examination failed`)。
3. SW3上(LD3点灯): `ft2232h_cjtag.cfg`(4線 → 2線のアダプタ経由)、SW2下と上。

## 24. 手順2.4のVivadoの実行: 達成(2026-11-28)

著者が23節のSoCを実行し、**タイミングを満たしました**。

| クロック | セットアップWNS | ホールドWHS |
| --- | --- | --- |
| CPU(50 MHz) | **+0.129 ns**(設計全体の最悪) | +0.037 ns |
| sys(100 MHz) | +0.138 ns | +0.024 ns |
| sys → CPU / CPU → sys | +6.173 / +6.715 ns | +0.016 / **+0.007 ns**(最悪のホールド) |
| Ethernet RX / TX(125 MHz) | +0.729 / +0.267 ns | +0.070 / +0.156 ns |
| JTAG TCK / TMSC(10 MHz) | +40.861 / +96.600 ns | +0.117 / +0.816 ns |
| IDELAYCTRL(200 MHz) / clk100 | +1.215 / +8.594 ns | |

JTAGのクロックとsysやCPUのクロックの間のパスは、時間解析されていません(23節のクロックグループ)。TCKの+40.9 nsは半周期のパスです(TDOは立ち下がりエッジ)。`CLOCK_DEDICATED_ROUTE FALSE`は両方のJTAGのネットに効いています(TMSCのものはVivadoが親のネットに移す。INFO)。LUT 50,683(手順2.3: 48,995。デバッグモジュール、TAP、cJTAG)、フリップフロップ30,497、BRAMタイル108.5、1.072 W。2つのクリティカル警告は、20節と同じくLiteX自身のもの(合成中のネット`eth_rx_clk` / `eth_tx_clk`への`create_clock`)。

**次**: ボードで: 4つの組み合わせで`jtag_check.tcl`(23節)。

## 25. 手順2.4: nSRSTのないアダプタ用のOpenOCDとボードでの手順(2026-11-28)

**著者のアダプタにはnSRSTがありません。** mmRISC-2の設定はそれを駆動します: `ft2232h_jtag.cfg`は`reset_config trst_and_srst`でnSRSTはACBUS1(オープンドレイン)、`ft2232h_cjtag.cfg`は`reset_config srst_only`。

**ハードウェアに必要なこと**: ありません。JA8(AA21、nSRST)にはFPGAのプルアップがあるので(23節)、開放のままでCPUはリセットされません。JA7(nTRST)も同じで、OpenOCDはいずれにしてもTMSでTAPをリセットします。

**`openocd/nexys_jtag.cfg`、`openocd/nexys_cjtag.cfg`**(新規、このボード用): mmRISC-2の2つの設定を`reset_config none`にし、nSRSTの信号をなくしてACBUS1を入力のままにしたもの(4線のものはACBUS0のnTRSTを解除のHighで駆動したままなので、nTRSTのあるケーブルでも何も変わりません)。そのほかはmmRISC-2と同じ(FT2232Hは"Dual RS232"で選択、1 MHz、IDCODE 0x26D6D001、システムバスのアクセス、物理アドレス、鍵0xBEEFCAFEか`AUTH_KEY`)。OpenOCDの`reset` / `reset halt`は、デバッグモジュールの`ndmreset`でCPUをリセットします。mmRISC-2ではこれはnSRSTと同じくCPUだけをリセットします(mmRISC-2の`LitexSystem/docs/JTAG_J.md` 2)。`jtag_check.tcl`はリセットを使いません。どちらの設定も、FT2232HをつないだこのVMのriscv-openocdで読み込めました(スキャンはすべて1: ボードがまだ手順2.4のビットストリームでないか、未配線)。

**ボードでの手順**(`LitexSystem/`から。FT2232HはArtyと同じ配線でJAに、JA8は開放。BIOSが`litex>`か、デモが動いている状態で):

| ケース | スイッチ | コマンド | 期待 |
| --- | --- | --- | --- |
| 1 | SW3下、SW2下 | `openocd -f openocd/nexys_jtag.cfg -f scripts/jtag_check.tcl` | `JTAG CHECK RESULT : PASS` |
| 2 | SW3下、SW2上(OpenOCDの起動前に) | 同じ | PASS(設定が鍵を書く) |
| 2a | SW3下、SW2上 | `AUTH_KEY=0x12345678 openocd -f openocd/nexys_jtag.cfg` | `Debugger is not authenticated ... (dmstatus=0x3)`、`examination failed` |
| 3 | SW3上(LD3点灯)、SW2下 | `openocd -f openocd/nexys_cjtag.cfg -f scripts/jtag_check.tcl`(4線 → 2線のアダプタ経由) | PASS |
| 4 | SW3上、SW2上 | 同じ | PASS |

CPUが動いている間はLD1、停止中はLD0、デバッグモジュールが動作中はLD2が点灯します。OpenOCDは結果のあとも動き続けます(次のケースの前にCtrl-Cで終了)。任意、nSRSTなしで: `telnet localhost 4444`で`reset halt`を実行すると、CPUはBIOSの最初の命令の前で止まり(`ndmreset`経由)、`resume`でBIOSが再び動きます。

**デバッグ用のアダプタをつないだままの書き込み**(同日に追記): J12のFT2232H("Digilent USB Device")とデバッグポートの外付けFT2232H("Dual RS232")は同じ0403:6010で、`openFPGALoader -b nexysVideo`は最初に見つけたものを使います。`scripts/program_nexys_video.sh`は、sysfsの製品名でJ12を選び、そのUSBのバス番号とデバイス番号を渡すようにしました(`--busdev-num`)。FTDIのシリアル番号は使えません。libftdiが、シリアル番号を持たない外付けFT2232Hで止まるためです("unable to fetch serial number")。3つのFTDIデバイスをこのVMにつないだ状態で、J12経由の`--detect`がXC7A200T(IDCODE 0x3636093)を見つけます。

## 26. 手順2.4をボードで: 4つの組み合わせすべてでデバッグポート、手順2.4完了(2026-11-28)

著者がこのVMから24節のビットストリームを書き込み(`program_nexys_video.sh`、J12は名前で選択、25節)、FT2232HをJAにつなぎ、JA8(nSRST)を開放して、`openocd/nexys_jtag.cfg` / `nexys_cjtag.cfg`で25節のケースを実行しました。

| ケース | スイッチ | 結果 |
| --- | --- | --- |
| 1 | SW3下(JTAG)、SW2下 | **PASS** |
| 2 | SW3下、SW2上(認証) | **PASS** |
| 2a | SW3下、SW2上、間違った鍵 | 期待どおり拒否 |
| 3 | SW3上(cJTAG)、SW2下 | **PASS** |
| 4 | SW3上、SW2上 | **PASS** |

さらに`telnet localhost 4444`で手で: `reset halt`(`ndmreset`経由、nSRSTなし)、`resume`、`step`、`reg pc`が動作しました。

**手順2.4完了**: ゲートを通過しました(JTAG / cJTAG × 認証なし / ありの4つの組み合わせで`jtag_check.tcl`がPASS)。mmRISC-2のLiteXのSoCは、Artyと同じくNexys Videoで動いています(BIOS、DDR3-800の512 MiB、SDカード、DHCPとTFTPのEthernet、デバッグポート)。LiteXは100 MHz、CPUは50 MHzで乗せ換え経由です。次は手順2.5: 立ち上げの記録と、乗せ換え経由のDRAMのレイテンシの測定(メインRAMのプログラムで、22節)、その結果をシミュレーションのメモリモデルに反映。

## 27. 手順2.5: 乗せ換え経由のDRAMのレイテンシを実測し、シミュレーションのメモリモデルへ(2026-11-28)

**専用のプログラムにした理由**: BIOSの`mem_speed`はDRAMではなく、ROMからのキャッシュしないフェッチを測っています(22節)。**`software/dramlat/dramlat.c`**はメインRAMから動き(コードはI$に入る)、計測するループはすべてasmで値をレジスタに置きます(スタックとデータはLiteXのSRAMで、キャッシュされない)。計測中は割り込みを止めます:

- **ポインタチェイス**: 64バイトの各ラインの先頭を8バイトでロードし、各ロードのアドレスは直前のロードのデータ。ロードは1つずつ進むので、1回のサイクル数がそのレイテンシです。ラインの順番は4 KBから64 MBではランダムな1つの巡回(Sattolo)、16 MBと64 MBではアドレス順(DRAMの行がヒットする)。
- **スループット**: 16 MBを1ラインにロード8回で読み、1ラインにストア8回で書く。
- サイクルはCPUのもの(`rdcycle`)で、LiteXのtimer0と照合しました: CPUの10,000,053サイクルがsysの20,000,104サイクル、50 MHz対100 MHz。

`scripts/build_dramlat.sh`がビルドのBIOSに合わせて作り(LiteXのデモと同じ)、`scripts/run_dramlat.py`がBIOSのシリアルブートでJ13から読み込み(`litex>`から、またはLiteXのデモから`reboot`で)、出力を表示します。このVMから手順2.4のビットストリーム(mmRISC-2は50 MHz、LiteXは100 MHz、DDR3-800)で2回実行し、小数第2位まで同じでした:

| チェイス(ランダム) | 4-16 KB | 32 KB | 64 KB | 128-256 KB | 384 KB-64 MB | アドレス順 16 / 64 MB |
| --- | --- | --- | --- | --- | --- | --- |
| サイクル / ロード | **2.12**(D$ヒット) | 9.12 | 10.84 | **11.00**(L2ヒット) | **31.90-32.17**(DRAM) | **27.92** |

スループット: 読み出し54.6 MiB/s(1ライン55.9サイクル)、書き込み62.5 MiB/s(1ライン48.9サイクル)。mmRISC-2のD$は16 KB、L2は256 KBです。キャッシュより大きい範囲を巡回すると、ほぼ毎回ミスします(疑似LRU)。そのため段差になります。

**つまりボードでは**: L2をミスするロードは、L2にヒットするロードより、ランダムな順で**21.2サイクル多く**(ほぼ毎回DRAMの行ミス)、アドレス順で**16.9サイクル多く**(行ヒット)かかります。乗せ換え(50 → 100 MHzと戻り)、LiteDRAM、800 MT/sのDDR3を合わせたもので、CPUの50 MHzで数えた値です。

**シミュレーションのモデルとの比較。** `tb_core`の`Axi4Mem`(`OOO_CPU`のL2の後ろ)は、読み出しの最初のビートをアドレスの`-mlat`から`-mlat` + 20サイクル後に返していました。`run_coremark.sh`は`-mlat 25`(25から45)で、乗せ換えのないArtyのmmRISC-2から決めたものです(「L2経由のL1のフィルで30から50サイクル」、Plan/OOC 29.58)。同じチェイスを`OOO_CPU`で(`SIM/CORE/lat/`: `gen_chase.py`がアセンブリで書き、`run_lat.sh`が動かす。64 KBは128 KBのD$に、256 KBは512 KBのL2に入り、2 MBはその外):

| `OOO_CPU`、tb_core | 64 KB | 256 KB(L2ヒット) | 2 MB、`-mlat 5` | 2 MB、`-mlat 25` | 2 MB、`-mlat 16 -mspread 5` |
| --- | --- | --- | --- | --- | --- |
| サイクル / ロード | 2.0 | 42.15(D$ミス1回あたり) | 57.66 | 77.50 | 61.15 |

(256 KB: 計測した周回でD$ミス3,140回はすべてL2ヒット、D$ヒット956回: (134,256 − 956 × 2.0) / 3,140。)2 MBのコストはモデルと1対1で動く(42.66 + モデルの平均)ので、シミュレーションではメモリはL2ヒットに対して**モデルの平均 + 0.5**を加えます(L2はどちらもmmRISC-2のもの)。ボードの16.9から21.2に合わせるには、L2のポートで平均16.4から20.7が必要で、これまでの35より小さく、ばらつきは20ではなく約4です。

**今のモデル**: `-mspread s`(新規。最初のビートは`-mlat`から`-mlat` + s、書き込みの応答は`-mlat` / 2から`-mlat` / 2 + s / 2。既定は20なので、これまでの実行はすべて同じ乱数で変わりません)。`run_coremark.sh`は**`-mlat 16 -mspread 5`**(16から21、平均18.5)を使います: チェイスはL2ヒットに対して19.0多くなり、ボードの16.9と21.2の間です。ボードのメモリでのCoreMark: g14-o2の計測区間1,213,063 → **1,212,298サイクル、8.244 → 8.249 CoreMark/MHz**(g13-o2 1,276,322 → 1,275,571)。CoreMarkのミスはラインの読み出し数百回なので、モデルはほとんど効きません。`run_coremark.sh` PASS(5実行)。ほかの実行の計測区間は変わりません(g14-sflto の総サイクルは同じ実行の前のプログラムに依存し、`results/coremark.txt`を最後に書いたK1以降に動いたもので、今回の変更によるものではありません)。

**`OOO_CPU`についての未解決の観察**: シミュレーションで、`OOO_CPU`のD$をミスしてL2にヒットするロードは**約42サイクル**かかります。同じL2でボードのmmRISC-2は11です。DRAMのミスは約61(ボードのモデル)で、mmRISC-2は32です。CoreMarkには出ません(データがD$に収まる)が、D$をよくミスするコード(Linux、大きなバッファのmemcpy)には出るはずです。`Plan/OOC_J.md` 29.108で調べました: ロードのD$ミスは毎回コミット時にリプレイし(フラッシュとフェッチし直し、43サイクルのうち約13)、ポート1のミスはポート0を回ります(6)。DRAMからのアドレス順の読み出しはシミュレーションで41.4 MiB/s、ここでのmmRISC-2は54.6。選択肢A〜Dはそちらに。

## 28. 手順2.6: mmRISC-2の代わりにmmRISC-3を生成、シミュレーションでBIOS(2026-11-28)

**CPUを1つのブロックに: `RTL/CPU/TOP/CPU_TOP.sv`**(新規。`RTL/CPU/TOP/README_J.md`): `OOO_CPU`と`DBG_TOP`(`SIM/OCD`のベンチと同じつなぎ方)、起動(リセットの数サイクル後に`OOO_CPU`を`RESET_VECTOR`からboot。それまでDMにはハートが使えないと見せる)、そしてLiteXのDMAマスタ(SDカード)のための**DMAポート**。DMAポートはAXI4-Liteスレーブで、`OOO_CPU`のバスマスタポート(`OOO_DMISS2`のデバッガポート)を通るので、D$経由でメモリを読み書きし、コアともL2とも一貫しています(mmRISC-2の`DMA_CACHE`と同じ)。1度に1アクセスで、DMのAccess MemoryとSBAと共用(DMが優先)。書き込みはストローブで8、4、2、1バイトの整列した部分に分けます。`CPU_TOP`は`verilator -Wall`で警告なし(DMAアドレスの下位3ビットと、`rst_bus_n`をレベルとして使う点の2つは抑止)。

- `SIM/TOP/run_top.sh`(新規): DMAポートとD$: コアがD$でダーティにした語をDMAで読む、コアがD$のラインで見る2回の分割書き込み、ストローブなしの書き込み、デバイスの語、SLVERR: **PASS**。
- `SIM/OCD/run_ocd.sh top`(新しいモード): OpenOCDの50項目を`CPU_TOP`経由で(その起動、その調停): **認証あり/なしともPASS**。これまでのモードも変わらずPASS。

**LiteXのラッパー: `cpu/mmrisc3/`**(新規、`--cpu-type mmrisc3`。`cpu/mmrisc`はmmRISC-2用に残す)。`cpu/mmrisc`と同じ点: CPUは自分のドメインで50 MHz、3つのバスを乗せ換え(`AXIClockDomainCrossing`、`AXILiteClockDomainCrossing` × 2)、`MultiReg`を通すのはLiteXが使う割り込み線だけ(16節)、デバッグポートはPmod JAでLD0〜LD3に状態(23節)、メモリマップ(ROM 0x1000_0000、SRAM 0x1100_0000、CSR 0x1200_0000、メインRAM 0x8000_0000)。新しい点:

- **ROMからのフェッチはメモリバスを通ります。** `OOO_ICACHE`はフェッチするものをすべてキャッシュする(ヘッダに「メモリの外のブートROMはSoCを待つ」)ので、ROMのラインもL2のAXI4に出ます。sys側で乗せ換えの後、バスをアドレスで分けます(`AXIDecoder`): メインRAMはLiteDRAMへ(`memory_buses`)、**ROMの領域**はSoCバスへ(`AXI2Wishbone`、Wishboneマスタ`mmrisc3_fetch`)、**それ以外は`AXIErrorSlave`へ**(`core.py`に新規: すぐにDECERR)。mmRISC-2はROMをキャッシュせず、周辺バスで1語ずつフェッチしていました(1語約14 CPUサイクル、22節)。mmRISC-3はI$とL2にキャッシュします。
- **エラースレーブを置いた理由**: 最初のシミュレーションは何も表示しませんでした。トレースでは、BIOSが`litex_startup_init`の戻りまで来たところで、フロントエンドが0番地を投機的にフェッチし(戻りの`ld ra`がSRAMから返る前の予測)、そのラインがSoCバスに出て、0を受け持つスレーブがないため、バスはタイムアウト(100万サイクル)まで保持し、1度に1ミスのI$はそれを待っていました。アウトオブオーダーのコアは予測が指す所ならどこでもフェッチします。投機的なフェッチは、止まってもいけないし、デバイスを読んでもいけません(読むと副作用のあるCSR)。分けたので、SoCバスからフェッチするのはROMだけで、残りはすぐに応答します(I$もL2もエラー応答のラインは保持しない)。
- D$のキャッシュ可能なメモリは`OOO_CPU`の`[0x8000_0000, 0x1_0000_0000)`。それ以外(SRAM、CSR、Ethernetのバッファ、ROMの読み出し専用データ)はmmRISC-2と同じく周辺バスで、キャッシュしません。
- BIOSのヘッダはmmRISC-2のもの(`fence.i`がD$をL2へ書き戻してI$を無効にする。L2はCPUの中にあり、DMAはD$を通るので、フラッシュはこれで足ります)。
- デバイスツリー用の設定: I$とD$は128 KB、8ウェイ、64バイトのライン。TLBは64エントリ、2ウェイ。
- OpenOCD(`openocd/nexys_jtag.cfg`、`nexys_cjtag.cfg`)は両方のIDCODE(mmRISC-2 0x26d6d001、mmRISC-3 0x36d6d001)を受け付け、`scripts/jtag_check.tcl`は両方のmisa(mmRISC-3はBを含む: 0x800000000014112f)を受け付けます。

**シミュレーションでBIOS: `sim/run_sim.sh`**(新規)。LiteXの`litex_sim`は自分のモジュールにlibeventが必要で、このVMにはありません。そこでLiteXにはシミュレーション用SoC(同じ`cpu/mmrisc3`、SDRAMモデル付きのLiteDRAM、ストリームとしてのUART。クロック1つで乗せ換えなし)の生成だけをさせ、`sim/sim_main.cpp`(新規)がクロックを与えてUARTを表示し、最初の`litex>`でコマンドを打ち、次の`litex>`で終わります。mmRISC-3でのBIOS: バナー(`CPU: mmRISC-3 (RV64GC)`)、BIOSのCRC通過(ROMを周辺バスで読む)、LiteDRAMの初期化、**Memtest OK**(シミュレーションでは0x8000_0000の8 KB: 書いて、`fence.i`でフラッシュして、読み返す)、シリアルブートの待ち、**339万1,565サイクル目に`litex>`**。`help`を打つと一覧が表示され、417万7,047サイクル目に再び`litex>`: **PASS**(毎秒約4万サイクル、2分以内)。

**生成**: `CPU=mmrisc3 ./LitexSystem/scripts/build_soc.sh`(新規: `CPU=mmrisc3`で`LitexSystem/build3/`へ。既定の`CPU=mmrisc`はこれまでどおりmmRISC-2を`build/`へ): BIOSは48.6 KB、SoCの残りは手順2.4と同じ(SDカード、DHCP付きEthernet、デバッグポート、100 / 50 MHz)。

**次(作者)**: WindowsのVMでVivado、`LitexSystem\build3\gateware\build_nexys_video.bat`。チップ全体のLUTをここで初めて測ります: アウトオブコンテキストで`OOO_CPU` 105,963、`DBG_TOP` 836(`Plan/OOC_J.md` 29.105)、LiteXのSoCは約5.3k(29.105の見積もり、Artyから)なので、133,800のうち約112k(84 %)、Artyから見積もった上限107.7kを約4.4k超えます。タイミング: CPUはアウトオブコンテキストで20 nsを満たしました(+0.035 ns)が、チップ全体の配置で動くかもしれません。その後ボードで(ゲートS2): `program_nexys_video.sh LitexSystem/build3/gateware/digilent_nexys_video.bit`でビットストリームを入れ、J13の端末でBIOS。

## 29. 手順2.6の最初のVivado実行: チップには収まる。TMSピンのDRCで停止(2026-11-28)

**リソース不足ではありません。** 合成は完了しました(18分): **LUT 114,778(134,600の85.3 %。ロジック97,297 + LUT RAMとシフトレジスタ17,481)、FF 35,247(13.1 %)、ブロックRAMタイル313(365の85.8 %。RAMB36 293 + RAMB18 40)、DSP 42**。そのうち`CPU_TOP`が108,113(`OOO_CPU`は107,158で、アウトオブコンテキストの合成後107,332、`Plan/OOC_J.md` 29.105。残りは起動、調停、`DBG_TOP`)、LiteXのSoCが6,665。アウトオブコンテキストでは合成から配線後までにLUTが1,369減ったので、配線後は約113.4k(84 %)の見込みです。合成後のタイミングの見積もり: WNS +0.383 ns、ホールド +0.015 ns、違反なし(配置前なので目安)。

**止まった理由**: `opt_design`のDRC、**MDRV-1: ネット`mmrisc_jtag_tms_iobuf/IO`に2つのドライバ**、IOBUFのOBUFTと`mmrisc_jtag_tms_inst/O`。合成のタイミングレポートで正体がわかります: 合成がTMSのピン(`mmrisc_jtag_tms`)とIOBUFのIOピンの間に入れた**LUT1**です。このピンは双方向で、LiteXは周期制約を付けた信号をすべて`dont_touch`にします。TMSCのクロック(cJTAGのエスケープ検出、23節)はピンに制約していたので、双方向ポートに`dont_touch`が付き、合成はポートのネットをバッファして残しました。手順2.4のmmRISC-2の実行は、同じピン、同じ制約、同じXDCとスクリプトで、そこにLUT1はありませんでした(その合成は別の判断をした)。mmRISC-3のRTLにこのピンを駆動するものはありません。

**修正**(`cpu/mmrisc3/core.py`): TMSCのクロックを、ピンではなくIOBUFの入力側のネット(`tms_i`、エスケープ検出のクロックになるネット)に付けます。TCKはこれまでどおりピンに(入力なので)。作り直したSoC: 双方向ポートに`dont_touch`はなく、`create_clock -name jtag_tmsc ... [get_nets main_basesoc_mmrisc3_mmrisc3_tms_i]`、sysとCPUのクロックとのクロックグループもそのネットを指します。`cpu/mmrisc`(mmRISC-2)は変えていません。

**次(作者)**: もう一度Vivado、`LitexSystem\build3\gateware\build_nexys_video.bat`(最初の実行のログとレポートはリポジトリの外に残してあります。上書きされるため)。

## 30. 手順2.6の2回目のVivado実行: 配線は完了、混雑でWNS −0.443 ns。CPUを固定する階層化はせずフラットのまま(2026-11-29)

**実行**(作者、2bac033のSoC、4時間28分): 29節のDRCは消え、全ネット配線済み、ビットストリームも出たが、**CPUのクロックが未達: WNS −0.443 ns、TNS −40.676 ns、238エンドポイント**。ホールドは満足(+0.012 ns)。他のクロックはすべて満足: sys 100 MHz +0.003 ns、Ethernetのクロック +0.102 / +0.131 ns、JTAG +42 ns、乗せ替え +2.554 / +6.196 ns。配置後: **LUT 113,251(84.6 %。ロジック95,858 + LUT RAM 17,393)、FF 35,232、ブロックRAMタイル313(85.8 %)、スライス30,844(92.2 %)**。`OOO_CPU`はLUT 105,906(OOCでは105,963)、LiteXは6,418。

**どこで失ったか: 配線、混雑による。** 配置と`phys_opt_design`の後の見積もりは +0.006 ns。配置の混雑見積もりはEast 32x32(グローバル)。配線は`Route 35-447`(タイミングより混雑の解消を優先)を警告し、3時間16分かかって −1.176 ns で終わり、配線後の`phys_opt_design`が −0.443 ns まで戻しました。最悪10経路は配線遅延が87〜97 %で、1つのループではなくコア全体に散っています:
- L2の読み出しデータ → D$のデータRAM(`u_l2/f_rp` → LUT 2段 → `u_dch`のRAMB36 DI、配線だけで19.5 ns。L2のRチャネルは4段FIFOを`f_rp`で読んだもので、レジスタではなく、ファンアウト134)。I$へも同様;
- `OOO_CTRL`の`ns_ok`や発行キュー → `OOO_BUSY`とキューのready(12〜15段);
- `OOO_FREN`のチェックポイント、ポート1の書き込み先 → 整数レジスタファイルのLUT RAM、LSUのE。

**階層化(CPUだけ配置配線して固定し、その後で周辺)か、フラットか: フラット。**
- CPUはLUTの79 %、ブロックRAMの78 %を占め、OOCではデバイス全体を自由に使ってやっと +0.035 ns でした。その配置を固定すると、LiteXのLUT 6.4k、RAMB36 26個 + RAMB18 5個、DDR3のPHY(I/Oバンクに固定、400 MHz)は、スライス使用率92 %のチップに散らばったCPUのセルの隙間に入ることになり、今 +0.003 ns のsysが今度は未達になります。Vivadoの階層設計フロー(UG905)はモジュールにPblockを与えますが、デバイス全体より狭い領域のCPUはOOCより配置が悪くなり、そのOOCには譲れる余裕がありませんでした。
- OOCのクロックは理想的なポートでしたが、ここではMMCMとBUFGを通ります(不確かさ0.074 ns)。
- 固定したブロックで得られるのは、実行時間と、周辺が変わっても同じ結果になることです。ここで変わるのはCPUのほうです。

**次の実行への提案**(作者の選択):
- **A、RTLは変えない**: 混雑向けのディレクティブを`build_soc.sh`から(LiteXの`--vivado-*-directive`): 配置`AltSpreadLogic_high`、配線`AggressiveExplore`、opt`Explore`。phys_optは既に`AggressiveExplore`。
- **B、RTLの小さな変更**: L2のRチャネルをレジスタから出す(FIFOの先頭をレジスタに、レイテンシは同じ)。D$とI$へチップを横切るフィルが`f_rp`のマルチプレクサなしにフリップフロップから始まる。実行前にロックステップで確認。
- それでも足りなければ、配線済みチェックポイントで`report_design_analysis -congestion`と、238エンドポイントのブロック別内訳。

## 31. 手順2.6: 3回目のVivado実行に向けたAとB(2026-11-29)

作者は30節の提案を両方選びました(`Plan/OOC.md` 29.110):
- **A**: `CPU=mmrisc3`の`build_soc.sh`はVivadoに`opt_design -directive Explore`、`place_design -directive AltSpreadLogic_high`、`route_design -directive AggressiveExplore`を指定します(`OPT_DIR`、`PLACE_DIR`、`ROUTE_DIR`で変更可。mmRISC-2のビルドは`default`のまま)。
- **B**: `CPU_L2`のRチャネルをレジスタ出力に(FIFOの先頭をレジスタに)、サイクル単位で同じ。D$とI$へのフィルは`f_rp`のマルチプレクサではなくフリップフロップから始まります。
- 確認: `SIM/L2` 6/6、`run_core.sh`(ロックステップ3,327本)、全状態ゼロで`OOO_CPU`の1,242本がHEADと同一、CoreMarkの計測区間は不変(8.249)、`SIM/TOP`、`CPU_TOP`経由のOpenOCD 50 + 50、シミュレーションのBIOSはHEADと同じサイクル: すべてPASS。
- `build3`を作り直しました。2回目の実行のログ、レポート、配線済みチェックポイントはリポジトリの外に残してあります。
- 29.108の案A(ミスの経路)は今回の実行には入れません。タイミングが閉じてゲートS2の後、Vivado実行を別に取って。

**次(作者)**: もう一度Vivado、`LitexSystem\build3\gateware\build_nexys_video.bat`(AltSpreadLogicとAggressiveExploreは、2回目の4時間28分より長くかかるかもしれません)。

## 32. 手順2.6の3回目のVivado実行: タイミング制約をすべて満足(2026-11-29)

作者は31節のAとBを入れた`build3`をもう一度実行しました(`Plan/OOC.md` 29.111)。**配線まで完了し、タイミング制約をすべて満たしました**。所要は2時間1分です(2回目は4時間28分): 合成20分、配置12分、配線1時間18分、ビットストリーム2分。

| クロック | セットアップWNS | ホールドWHS | 2回目 |
| --- | --- | --- | --- |
| CPU、`main_basesoc_mmrisc3_clkout`(50 MHz) | **+0.218 ns**(222,123エンドポイント) | +0.032 ns | −0.443 ns、238本違反 |
| sys、`main_crg_clkout0`(100 MHz) | +0.394 ns | +0.028 ns | +0.003 ns |
| Ethernet RX / TX(125 MHz) | +0.443 / +0.273 ns | +0.077 / +0.121 ns | +0.102 / +0.131 ns |
| CPU ↔ sysの乗り換え | +6.074 / +6.621 ns | +0.021 / +0.014 ns | |
| 設計全体 | +0.218 ns、TNS 0 | +0.014 ns | |

**配線がたどった経過**(`route_design -directive AggressiveExplore`):
- 配置の終わりで+0.339 ns、その後の`phys_opt_design`で+0.307 nsでした。
- 配線の1回目は再び混雑に当たり(Route 35-447)、−0.365 nsで終わりました。
- AggressiveExploreはそこで、配線の結果を見て配置を変え(+0.273 ns)、配線し直しました: +0.218 ns。配線後の`phys_opt_design`は直すものがありませんでした。
- 混雑そのものは残っています(配線後、East 16x16で91 %、South 8x8で91 %)。ただしタイミングを失う原因ではなくなりました。

**配置後**: LUT 113,157(84.6 %。うちメモリとして17,392)、フリップフロップ35,392、ブロックRAMタイル313(85.8 %)、DSP 42。スライス31,625(94.5 %。2回目は92.2 %で、AltSpreadLogicが論理を広げたため)。`CPU_TOP`はLUT 106,764(`OOO_CPU` 105,835)、LiteXは6,394。

**いまの最悪経路**:
- フロントエンド: フェッチの履歴(`hge`)からuBTBの`pc_q`へ(+0.218 ns、21段、配線81 %)と、uBTBの`pc_q`からPTWの`r_ptag`のリセットへ(+0.221 ns、22段)。
- 発行キューから`OOO_BUSY`へ(+0.316 ns)。
- L2の`f_rp`(B)は上位から消えました。

**その他**:
- DRC: 警告のみで、規則も件数も2回目と同じです。
- クリティカル警告3件は、合成の時点ではまだ存在しないネットへの`create_clock`です(`jtag_tmsc`、`eth_rx_clk`、`eth_tx_clk`)。インプリメンテーションでは適用され、3つのクロックはすべてタイミングレポートにあります。2回目も同じ3件でした。
- 消費電力の見積もり1.658 W、ジャンクション温度30.5 °C。
- `digilent_nexys_video.bit`(md5 `fedd34f4…`)。ログとレポートはリポジトリの外に控えてあります。

**次はゲートS2(作者が、またはこのVMから)**: ボードでBIOS。
1. **書き込み**: J12をこのVMにつないで(Parallels: デバイス > USB)
   `./LitexSystem/scripts/program_nexys_video.sh LitexSystem/build3/gateware/digilent_nexys_video.bit`。
   またはWindowsのVivadoのハードウェアマネージャから。
2. **コンソール**: J13のUART(`/dev/ttyUSB0`、115200ボー)。
3. **期待する出力**:
   - バナーに`CPU: mmRISC-3 (RV64GC, CPU 50MHz)`。
   - BIOSのCRCが通る。
   - LiteDRAMの初期化と較正。
   - 0x8000_0000で**Memtest OK**。
   - シリアルブートの待ちのあと**`litex>`**。
4. **続けて**: `help`と`mem_speed 0x80000000 0x1000000`(mmRISC-2は書き込み54.3 MiB/s、読み出し36.3 MiB/s、18節)。

## 33. ゲートS2通過: mmRISC-3でボードのBIOS、手順2.6完了(2026-11-29)

作者は32節のビットストリームを書き込み、J13のコンソールを貼ってくれました:
- バナー: BIOS built on Nov 29 2026 09:41:53、**BIOS CRC passed**、`CPU: mmRISC-3 (RV64GC, CPU 50MHz) @ 100MHz`、ROM 128 KiB、SRAM 8 KiB、SDRAM 512 MiB 16ビット @ 800 MT/s(CL-6 CWL-5)。
- Ethernetの初期化、`Local IP: 192.168.1.50`。
- LiteDRAMのソフトウェア較正、リードレベリング: m0はbitslip 3が最良で24 ± 5タップ(bitslip 2も8 ± 5で通る)。m1はbitslip 2が最良で8 ± 6タップ(bitslip 3も24 ± 5で通る)。mmRISC-2は両レーンともbitslip 2で、9 ± 7と8 ± 6でした(18節)。同じPHYなので、窓も似ています。
- **Memtest OK**(0x8000_0000から2 MiB。D$とL2を通して書いて読み戻し)。
- シリアルブートの待ちを取り消して**`litex>`**。`help`に全一覧で応答。

**ゲートS2通過: mmRISC-3でBIOSがボードで動きました。手順2.6は完了です。** mmRISC-3は手順2.4のLiteXのSoC(LiteXは100 MHz、CPUは乗り換えを通して50 MHz、DDR3-800 512 MiB)の中にあり、ROMからI$を通して動いています。

**Memspeed**:

| | 書き込み | 読み出し |
| --- | --- | --- |
| 起動時、2 MiB | 52.9 MiB/s | 62.5 MiB/s |
| `mem_speed 0x80000000 0x1000000`(16 MiB) | **54.0 MiB/s** | **70.8 MiB/s** |
| mmRISC-2、16 MiB(18節) | 54.3 MiB/s | 36.3 MiB/s |

- 同じ条件の比較ではありません。mmRISC-2はROMをキャッシュせず、乗り換えを通して1語ずつフェッチしていたので、そのMemspeedはBIOS自身のフェッチを測っていました(22節)。mmRISC-3のI$はROMのラインもキャッシュするので、ループはI$から走り、数字はメモリのものです。
- 16 MiBの読み出し70.8 MiB/sは、**64バイトのライン1本あたりCPUの約43サイクル**です(8バイトのロード8回)。シミュレーションのメモリモデルでは、DRAMからの連続読み出しで1ライン73.7サイクル、L2からで42.7サイクルでした(`Plan/OOC_J.md` 29.108、`-mlat 16 -mspread 5`)。
- つまりボードでは、連続読み出しのミスが、シミュレーションでのL2ヒットとほぼ同じ速さです。モデルが連続したラインに対して悲観的なのか(DRAMの行ヒット)、BIOSのループが`gen_chase.py`の連続読み出しと違うのか、どちらかです。29.108の案A(ミスの経路)はシミュレーションの数字で判断したので、先にボードでのミスの重さを測るべきです: mmRISC-3で`software/dramlat`(RV64でのビルド)。

**mmRISC-3ではまだ確認していないもの**:
- SDカード(`sdcardboot`)。LiteSDCardのDMAは、いまは`CPU_TOP`のDMAポートとD$を通ります(28節。`SIM/TOP`で確かめたのはD$に対してだけ)。BIOSのバッファはSRAMにあり(9節)、DMAはそこへ周辺バスを通してキャッシュなしで届きます。
- Ethernet: `netboot`、`ping`。
- ボードでのデバッグポート: JAを通したOpenOCD、`jtag_check.tcl`。

**次**(作者の選択):
- 上のボードでの確認と、`dramlat`でのDRAMの測定。
- その後、29.108の案AをVivado実行を別に取って入れるか、そのままボードでLinux(手順3)へ進むか。

## 34. Linuxの前にmmRISC-3でボード確認: 準備(2026-11-29)

作者はボードでの確認を先にすることを選びました(33節の一覧)。`build3`(32節のビットストリームのSoC。作り直しもVivado実行も不要)に対して、ここでビルドしたもの:
- `scripts/build_dramlat.sh LitexSystem/build3` → `build3/dramlat/dramlat.bin`(4,672バイト、RV64、0x8000_0000)。`software/dramlat`は変更不要でした。もともと全部64ビットです(`ld`、`sd`、`rdcycle`を64ビットで)。TFTP用に`build3/dramlat/dramlat.json`も作りました。
- `scripts/build_demo.sh LitexSystem/build3 mm3` → `build3/demo/demo.bin`(5,784バイト、0x8000_0000)、カード用の`boot.json`、`netboot mm3.json`用の`mm3.json`。mmRISC-2の`demo.bin`とは別物(md5が違う)なので、カードとサーバーにはこちらを置く必要があります。

**手順**(CPU RESETの後、BIOSが`litex>`にいる状態。シリアルブートでQかESC):

1. **DRAMのレイテンシとスループット**(このVMから。J13を接続し、minicomは閉じて):
   `python3 LitexSystem/scripts/run_dramlat.py LitexSystem/build3/dramlat/dramlat.bin 0x80000000 dramlat3.log`
   をLiteXのPythonで(`source ../mmRISC-2/LitexRocket/.venv/bin/activate`)。`serialboot`を打って読み込み、出力を表示し、`DRAMLAT DONE`で終わります(プログラムがSoCをリセット)。1分ほどです。
   - minicomからTFTPでも実行できます: 手順3のコピーの後、`eth_dhcp`と`netboot dramlat.json`。
   - 期待するのはポインタチェイスの表です:
     - D$(128 KB)とL2(512 KB)がそれぞれ平らな段になる。
     - 1 MBを超えるとDRAM。
     - 16 / 64 MBの連続。
     - 読み出しと書き込みのMiB/s。
   - 比べる数字: 27節(ボードのmmRISC-2)と`Plan/OOC_J.md` 29.108(mmRISC-3のモデル: L2ヒットで1ライン42.7サイクル、DRAMで73.7)。
2. **SDカード**(Macから書き込み、FAT): ルートに`build3/demo/demo.bin`と`boot.json`を置き、手順2.3のもの(mmRISC-2のデモ)と置き換えます。`litex>`で`sdcard_init`、続けて**`sdcardboot`**。
   - 期待: `Copying demo.bin to 0x80000000 (5784 bytes)`、`Liftoff!`、デモのプロンプト。そこで`help`、`donut`。
   - 続けて何も押さずにCPU RESET: シリアルブートのタイムアウトの後、BIOSが自分でカードから起動します。
   - DMAの経路は新しいものです(`CPU_TOP`のDMAポートとD$を通してSRAMのバッファへ。33節)。
3. **Ethernet**:
   - このVMで(sudo): `sudo mkdir -p /srv/tftp/mm3`、続けて
     `sudo cp LitexSystem/build3/demo/demo.bin LitexSystem/build3/dramlat/dramlat.bin /srv/tftp/mm3/`、続けて
     `sudo cp LitexSystem/build3/demo/mm3.json LitexSystem/build3/dramlat/dramlat.json /srv/tftp/`。
   - `litex>`で**`eth_dhcp`**(期待は`Local IP: 192.168.0.x`)、`ping 192.168.0.42`、続けて**`netboot mm3.json`**。
   - 期待: `Copying mm3/demo.bin to 0x80000000... (5784 bytes)`、`Liftoff!`、デモのプロンプト。
4. **デバッグポート**(FT2232HをJAに、JA8は開放。`LitexSystem/`から。BIOSが`litex>`にいるかデモが動いている状態): 25節の4つのケースを、今度はmmRISC-3で(IDCODE 0x36D6D001、misa 0x800000000014112f):

| ケース | スイッチ | コマンド | 期待 |
| --- | --- | --- | --- |
| 1 | SW3下、SW2下 | `openocd -f openocd/nexys_jtag.cfg -f scripts/jtag_check.tcl` | `JTAG CHECK RESULT : PASS` |
| 2 | SW3下、SW2上(OpenOCDを起動する前に) | 同じ | PASS |
| 2a | SW3下、SW2上 | `AUTH_KEY=0x12345678 openocd -f openocd/nexys_jtag.cfg` | `Debugger is not authenticated`、`examination failed` |
| 3 | SW3上(LD3点灯)、SW2下 | `openocd -f openocd/nexys_cjtag.cfg -f scripts/jtag_check.tcl` | PASS |
| 4 | SW3上、SW2上 | 同じ | PASS |

J12、J13、FT2232HをこのVMにつないでいただければ、4つとも私がこのVMから実行できます。そうでなければ、コンソール(minicomとOpenOCD)の出力をそのまま貼ってください。

## 35. 34節の確認1: mmRISC-3でのDRAMのレイテンシとスループット、シミュレーションのモデルを確認(2026-11-29)

作者は34節の`dramlat.bin`を`run_dramlat.py`でこのVMから実行しました。クロックの確認は、sysの20,000,160サイクルの間にCPUの10,000,093サイクル(100 MHzに対して50 MHz)です。比べたのはシミュレーションのモデルで、同じプログラム(`SIM/CORE/lat/gen_chase.py`)を`OOO_CPU`で`-mlat 16 -mspread 5`(手順2.5から使っているモデル)で実行したものです:

| チェイス、1ロードのサイクル | ボード、mmRISC-3 | モデル | ボードのmmRISC-2(27節) |
| --- | --- | --- | --- |
| 4-64 KB(D$ヒット) | **1.99-2.00** | | 2.12(4-16 KB) |
| 128 KB(D$の容量) | 2.34 | | |
| 192 KB | 25.58 | 24.29 | |
| 256 KB | 33.49 | 32.50 | 11.00(L2ヒット) |
| 384 KB | 38.84 | 38.58 | |
| 512 KB(L2の容量) | **40.42** | 40.21 | |
| 1 MB | 59.62 | 60.69 | |
| 4-64 MB(DRAM) | **60.31-60.51** | 61.15(2 MB) | 31.90-32.17 |
| 連続 16 / 64 MB | **55.80 / 55.84** | 61.15(2 MB) | 27.92 |

| スループット、16 MB | ボード、mmRISC-3 | モデル(2 MB) | ボードのmmRISC-2 |
| --- | --- | --- | --- |
| 読み出し、1ラインに8ロード | **44.22 / 44.10 MiB/s**、1ライン69.0サイクル | 1ライン73.7サイクル(41.4 MiB/s) | 54.6 MiB/s、55.9サイクル |
| 書き込み、1ラインに8ストア | **54.17 MiB/s**、1ライン56.3サイクル | | 62.5 MiB/s、48.9サイクル |

**わかること**:
- **モデルは正しい**: ランダムのチェイスは、L2からDRAMまでボードと約1サイクル以内で一致します。29.108のミスの内訳(L2から43サイクル、DRAMから61、うちリプレイが13)はこのモデルで求めたもので、29.108の案Aもこのモデルで見積もったので、どちらもそのまま使えます。
- **モデルにないのはDRAMの行ヒット**: ボードの連続チェイスはランダムより4.7サイクル短く、モデルではランダムと同じです。連続読み出しの69.0と73.7の差もほぼ同じ4.7です。
- **L2ヒットはmmRISC-3で約40サイクル**、mmRISC-2は11です。DRAMミスは60.5と32です。DRAMが足す分はどちらのCPUでも約20サイクル(mmRISC-2は21.2)なので、差はCPUのミスの経路にあります: リプレイ、ポート1の回り道、試行の前にライン全体を待つこと(29.108)。
- **連続読み出しは44 MiB/s**で、mmRISC-2は54.6です。各ラインのミスがリプレイするので、ラインどうしが重なりません。
- **書き込みは以前と同じ**: 54.2 MiB/sで、BIOSのMemspeed(54.0)とも同じです。

**BIOSのMemspeedの読み出しが速い理由**(70.8 MiB/s、33節):
- そのループはmmRISC-3向けのコンパイルで、同じレジスタへの4ロードと1回あたり32バイトです(`ld a5, 0/8/16/24(s0)`、`addi s0, s0, 32`、`bgeu`)。
- モデル(新設の`gen_chase.py 2048 bios`)では**1ライン37.2サイクル**で、連続読み出しの73.7の半分です。リプレイは1ラインに2回(32,768ラインに65,275回)で、連続読み出しの1回より多いにもかかわらずです。
- つまりこの形のループでは、リプレイがフラッシュする時点で次のラインのミスがもう要求されていて、ミスが重なります。連続読み出しの形では重なりません。
- ボードでは1ライン43.1サイクルで、モデルの37.2より遅いです。モデルのメモリは重なった要求を待たせずに受けますが、乗り換えを通したLiteDRAMはそうではない、と推測しています(未確認)。
- どのロードがどのポートでラインを要求するかで、これが決まります。案Aの最初の部分(ポート1のミスが自分でラインを要求する)はここに関わります。案Aに取りかかるときに`SIM/CORE/lat/probe.sv`で追います。

**次**: 34節の確認2から4(SDカード、Ethernet、デバッグポート)を、作者の結果から。

## 36. 34節の確認2から4: mmRISC-3でSDカード、Ethernet、デバッグポート(2026-11-29)

**作者の実行**: 確認2、3、4はOK(SDカードからの起動、DHCPとTFTP、デバッグポートの4つのケース)。

**確認2と3をこのVMからもう一度**(作者の依頼)。J13のUARTを**`scripts/board_check.py`**(今回新設)で操作し、minicomは閉じた状態で:

| 確認 | 内容 | 結果 |
| --- | --- | --- |
| 2a | `litex>`で`sdcard_init`、`sdcardboot` | `Initialize SDCard: OK`。`Booting from boot.json...`、`Copying demo.bin to 0x80000000 (5784 bytes)`、`Liftoff!`、デモのプロンプト、`help`に応答: **PASS** |
| 2b | デモの`reboot`、何も押さない | バナー、Memtest OK、シリアルブートの`Timeout`、`Booting from SDCard in SD-Mode...`、同じ読み込み、`Liftoff!`、デモ: **BIOSが自分でカードから起動、PASS** |
| 3 | `litex>`で`eth_dhcp`、`ping 192.168.0.42`、`netboot mm3.json` | `Local IP: 192.168.0.10`。`32 bytes from 192.168.0.42: icmp_seq=1`。`Remote IP: 192.168.0.42`、`Copying mm3/demo.bin to 0x80000000... (5784 bytes)`、`Liftoff!`、デモ、`help`に応答: **PASS** |
| 3b | `netboot dramlat.json` | `Copying mm3/dramlat.bin to 0x80000000... (4672 bytes)`、dramlatが`DRAMLAT DONE`まで。数字はすべて35節(シリアルブート)と0.04以内: **PASS** |

`BOARD CHECK RESULT : PASS`。2回実行し、コミットした版でもう1回実行しました。

**メモ**:
- **スクリプトの1回目は14項目のうち6項目がFAILでしたが、原因はスクリプトで、ボードではありません。** BIOSのプロンプトは`litex` ESC`[0m` `>`なので、そのままの`litex>`では一致しませんでした。その回のログを見ると、中身は同じくPASSです(`Initialize SDCard: OK`、pingの応答、毎回`litex>`に到達)。スクリプトは色のコードを取り除いてから照合するように直しました。
- **SDカードのDMAは新しい経路で動きます**: LiteSDCardの`block2mem`が`CPU_TOP`のDMAポートとD$を通ってSRAMのBIOSのバッファ(FatFsのセクタ、`boot.json`)へ、続いて`demo.bin`をメインRAMへ。
- **起動時のBIOS自身のMemspeed**(2 MiB)は、読み出しが起動ごとに58.7から72.7 MiB/sまで変わり、書き込みは毎回53.0でした。読み出しループはミスを重ねるので(35節)、その重なり方がループの前のキャッシュの中身で変わるのかもしれません。調べていません。

**34節の確認は完了**: DRAMの測定(35)、SDカード、Ethernet(DHCP、ping、TFTP)、デバッグポート(作者の4ケース)を、mmRISC-2が手順2.3と2.4で確かめたのと同じようにmmRISC-3で確認しました。

**次**(作者の選択): 29.108の案A(ミスの経路。Vivado実行を別に取って)か、ボードでLinux(手順3)か。

## 37. 手順3.1: ボードのmmRISC-3向けLinux、準備(2026-11-29)

作者は29.108の案AよりLinuxを先にすることを選びました。手順3.1の関門は、SDカード(J3)からBusyBoxまでLinuxが起動することです。ビットストリームは32節のもので、変更はありません。

**mmRISC-2から流用するもの**(mmRISC-2のLinuxはそのボードで動いています):
- **カーネル**: mmRISC-2の`Image`をそのまま(md5 `1d886448…`)。litex-hub/linux 4929f78c(7.2.0-rc2)をmmRISC-2の`linux.config`でビルドしたもので、LiteUART、LiteSDCard、LiteEth、initramfs、ext4を含みます。同じカーネルが手順1.8のシミュレーションで`OOO_CPU`上で起動しています(そこではSBIコンソールだけを追加)。
- **OpenSBI**: 3593a5fにmmRISC-2の`opensbi_patches`を当て、mmRISC-2の`build_opensbi.sh`と同じ方法でビルド(generic、fw_jump、デバイスツリーを内蔵して0x8240_0000へコピー、カーネルは0x8020_0000)。
- **BusyBox**: `initrd_bb`に、mmRISC-2の`software/rootfs`を重ねたもの(inittab: マウント、eth0のDHCP、コンソールのシェル。udhcpcのスクリプト)。

**今回新しく作ったもの**:
- **`software/boot/mmrisc3_nexys.dts`**: mmRISC-2のArty用のツリーを次のように変えたもの:
  - 周辺の番地と割り込みはLiteXのもので、`build3/csr.csv`と突き合わせました。SDカードのレジスタのオフセットも含めてArtyと同じです。
  - メモリは512 MiB。
  - `sys_clk`は100 MHz(SDカードの分周とLiteXのタイマーがこれで数える)。
  - タイムベースは500 kHz(`CPU_TOP`の`CLINT_TICK_DIV`は100)。
  - CPUノードは`SIM/LINUX/bench.dts`のものに、`OOO_CPU`のキャッシュ(128 KB、8ウェイ)とTLB(64、2ウェイ)を加えたもの。
  - PMUノードもbench.dtsのもの(カウンタ2本)。
- **`scripts/build_linux.sh`** → `build3/linux/`:
  - `fw_jump.bin`: ルートはカードの第2パーティション。
  - `fw_jump_initrd.bin`: ルートは0x8200_0000のinitramfs、`rdinit=/init`、カード不要。
  - `Image`、`initrd.cpio.gz`(832 KB)。
  - カード用の`boot.json`。
  - TFTP用の`mm3linux.json`(initramfs)と`mm3linux_sd.json`(ルートはカード)。
  - BIOSはJSONの最後のファイル(0x8000_0000のfw_jump)へジャンプします。
- **`scripts/linux_check.py`**: このVMからJ13を通して実行します。
  - `eth_dhcp`と`netboot <json>`(または`sdcardboot`)、続いてOpenSBIのバナー、Linux、BusyBoxのシェル。
  - シェルで: `uname`、`/proc/cpuinfo`、`free`、割り込み、LiteXのデバイスについてのカーネルのメッセージ、TFTPサーバーへの`ping`、SDカードのデバイス、第1パーティションを読み取り専用でマウント。
  - 最後に`reboot`で`litex>`へ戻ります。

**順序**:
1. **A、initramfsをTFTPで**(カード不要): Linuxの下でCPU、MMU、タイマー、割り込み、UART、Ethernet、SDカードのドライバ。
2. **B、カーネルはTFTP、ルートはカード**: `mm3linux_sd.json`。mmRISC-2と同じ2パーティションのカードが必要です(`LITEXBOOT` FAT16、`rootfs` ext4。mmRISC-2の`software/boot/README.md`と`scripts/sd_rootfs.sh`)。
3. **C、関門: すべてカードから**: 第1パーティションに`build3/linux/{Image,fw_jump.bin,boot.json}`をMacから書き込みます。BIOSが自分で起動します。

**次(作者、このVMでsudo)**: AとBのために:
```
sudo cp LitexSystem/build3/linux/{Image,fw_jump.bin,fw_jump_initrd.bin,initrd.cpio.gz} /srv/tftp/mm3/
sudo cp LitexSystem/build3/linux/{mm3linux.json,mm3linux_sd.json} /srv/tftp/
```
その後、Aは私がこのVMから実行します: `python3 LitexSystem/scripts/linux_check.py linux_a.log`。

## 38. 手順3.1のA: ボードのmmRISC-3でLinux、BusyBoxのシェルまで(2026-11-29)

作者は37節のファイルをTFTPサーバー(`/srv/tftp/mm3/`。md5は`build3/linux/`と一致を確認)にコピーし、minicomを閉じました。このVMから`scripts/linux_check.py`(`netboot mm3linux.json`: initramfs)で起動を操作しました。**ハードウェアもmmRISC-2のカーネルも変えずに、Linuxは最初の試みでBusyBoxのシェルまで起動しました。**

**起動の経過**:
- **BIOS**: `eth_dhcp`(192.168.0.10)、`netboot mm3linux.json`: `initrd.cpio.gz`(832,361バイト)、`Image`(15,464,960)、`fw_jump_initrd.bin`(279,048)、`Liftoff!`。読み込みには約2分かかります。BIOSのTFTPは約140 KB/sです。
- **OpenSBI v1.9**:
  - `Platform Name: mmRISC-3 on Digilent Nexys Video`、タイマー`aclint-mtimer @ 500000Hz`、コンソール`litex_uart`、リブート`litex-reset`。
  - `Base ISA rv64imafdcb`、拡張`sscofpmf,sstc,zicntr,zihpm,smcntrpmf,zicboz,sdtrig,f,d`。
  - PMP 8、`MHPM Info: 2 (0x00000018)`、デバッグトリガー4本。
- **Linux 7.2.0-rc2**(mmRISC-2の`Image`): `Machine model: mmRISC-3 on Digilent Nexys Video`、LiteUARTでearlycon、524,288Kのうち495,776Kが使用可能、Sstcによる`riscv-timer`、割り込み5本をマップしたPLIC、LiteXのSoCコントローラ、`ttyLXU0`、`liteeth ... eth0: irq 13 slots: tx 2 rx 2`、`riscv-pmu-sbi: 16 firmware and 4 hardware counters`、`litex-mmc ... initialized`。2.37秒で`Run /init`。
- **BusyBox**: inittabのマウント、続いてeth0のudhcpc: `lease of 192.168.0.10 obtained from 192.168.0.1`、シェル`# `。

**シェルでの確認**(`LINUX CHECK RESULT : PASS`):

| コマンド | 結果 |
| --- | --- |
| `uname -a` | `Linux litex 7.2.0-rc2-g4929f78c004e-dirty #1 SMP PREEMPT ... riscv64 GNU/Linux` |
| `cat /proc/cpuinfo` | `isa: rv64imafdc_zicboz_zicntr_zicond_zicsr_zifencei_zihintntl_zihintpause_zihpm_zaamo_zalrsc_zca_zcd_zba_zbb_zbc_zbs_sscofpmf_sstc`、`mmu: sv39`、`uarch: mmrisc,mmrisc-3` |
| `free` | 合計500,672 KB、使用13,320 |
| `cat /proc/interrupts` | riscv-timer、liteuart(PLIC 1)、eth0(PLIC 3)、litex-mmc(PLIC 4)、riscv-pmu |
| `ifconfig eth0`、`ping 192.168.0.42` | 192.168.0.10、RX / TXともエラーなし。`192.168.0.42 is alive!` |
| `ls /dev/mmcblk*` | `mmc0: new SDHC card`、`mmcblk0: 28.8 GiB`、`p1 p2` |
| `mount -o ro /dev/mmcblk0p1 /mnt` | カードのFATを読めた: `boot.json`、`demo.bin`と、VexRiscvの手順2.0のファイル |
| `reboot` | LiteXのSoCコントローラで`reboot: Restarting system`、BIOSが最初から起動して`litex>` |

**途中で直したスクリプトの不具合**:
- 1回目は起動メッセージを1つずつ順に待っていて、待つたびに次のメッセージまで読み進めてしまっていました。そのためOpenSBI、Linux、シェルがFAILと出ましたが、ログにはすべて出ています。今は起動ログ全体をまとめて確認します。
- このBusyBoxの`ping`には`-c`がないので、`ping`だけで実行し`is alive!`の応答を確認するようにしました。
- 3回実行し、3回目は全項目PASSです。

**カードの第2パーティション**(読み取り専用で中を見ただけで、使っていません): ext4で、完全なディストリビューションのツリーが入っています(`/bin/7z`があり、`/etc/inittab`がないので、mmRISC-2のBusyBoxのrootfsではありません)。読み取り専用でマウントしたとき、カーネルは先にジャーナルを再生しました(「recovery required on readonly filesystem」「recovery complete」)。以前、正しくアンマウントされていなかったためです。カードへの書き込みは、この再生だけです。

**次**: BとCには、カードの第2パーティションにBusyBoxのルートが必要です。mmRISC-2の`scripts/sd_rootfs.sh`で書き込みます(sudoが必要で、カードはこのVMのカードリーダーに入れます)。Cでは第1パーティションに`build3/linux/{Image,fw_jump.bin,boot.json}`も必要で、これはMacから書き込みます。このカードに何を残したいかは作者次第です。

## 39. 手順3.1: ボードのLinuxからカードを準備、中断。コンソールが無応答に(2026-11-29)

作者はこのカードの第2パーティションを上書きすることを選びました。カードをボードに入れたまま(カードリーダーもsudoも、Macの書き戻しも不要)にするため、**`scripts/sd_linux.py`**(新設)でLinux自身から行います:
1. initramfsをTFTPで起動。
2. 第2パーティションを`lost+found`以外空にし、動いているBusyBoxのルートをコピー(mmRISC-2の`sd_rootfs.sh`が書くのと同じツリー)。
3. 第1パーティションのファイルを`old/`へ移し、`tftp`で`Image`、`fw_jump.bin`、`boot.json`を取得してmd5を確認。
4. `reboot`。

`linux_check.py`には、BとC用に、ルートがカードの第2パーティション(ext4、書き込み可)であることと、そこにファイルを書いて読み戻せることの確認を加えました。

**起きたこと**(15:56から16:40):
- initramfsからシェルまでLinuxが起動。第2パーティションを読み書き可でマウント(1Kブロック4,762,816のうち4,084,408使用: 別のディストリビューションのツリー)。削除を開始。
- 約30分たっても削除は終わりませんでした。作者が席を外してボードの電源を切る必要があり、作業を中断しました。
- スクリプトを止めてコンソールにCtrl-CとEnterを送りましたが、**何も返ってきませんでした**。打った文字のエコーもありません。Linuxが最後に出した行は`[  122.478422] random: crng init done`です。

**Linux自体は動いていました**:
- このVMから`ping 192.168.0.10`: 3回とも応答。
- デバッグポート経由(OpenOCD、JTAG、JAのFT2232H。`jtag_check.tcl`の設定)で:
  - ハートは停止も再開もできました。
  - 50 ms間隔の12回のサンプルはすべて`default_idle_call`(アイドルループの`wfi`)で、`wfi`のときと同じくS-modeの割り込みはマスクされていました。
  - `mtime`は進んでいます(0x57a44cbb → 0x57ab0491。500 kHzでリセットから約49分)。
  - `stimecmp`は`time`に追従し、STIPが立ったり消えたりしているので、タイマーは動いています。
  - それより前のサンプルは`__timekeeping_advance`と`_raw_spin_lock_irqsave`でした。
  - `mcycle`と`minstret`が止まっているのは、`mcountinhibit`が0x1dだからです(LinuxのSBI PMUドライバが使わないカウンタを止める)。クロックが止まったわけではありません。
- PLIC: 保留中の割り込みなし。Sコンテキストではソース1(UART)、3(Ethernet)、4(SDカード)が有効。

**つまり**: カーネルは動いていてアイドル状態で、ネットワークにも応答しますが、コンソールは出力もエコーもしません。Linuxの下でのLiteUARTの経路が疑わしいです: 送信か受信のイベントの取りこぼし、PLICのclaim / complete、またはtty。削除が終わったかどうか、その後に打ったコマンド(`sync`、`umount`)が実行されたかどうかはわかりません。**未解決で、ボードの電源を入れたときに調べます。** BusyBoxには`telnetd`があるので、initramfsにネットワーク越しのシェル(`telnetd -l /bin/sh`)を入れておけば、コンソールが無応答のときでも`/proc/interrupts`やUARTのレジスタを読めます。

**電源を切ったときのカードの状態**:
- 第1パーティションは手つかず(今回はマウントしていません)。
- 第2パーティションは一部だけ空になり、マウントされたままでした(ext4のジャーナルが守っていて、どのみち書き直します)。

**次の作業に向けて(作者の希望: カードをMacから書き込む)**: `build_linux.sh`は第1パーティションのファイルを2通りの構成でも作るようにしました:
- **`build3/linux/sdcard_initrd/`**: `Image`、`fw_jump_initrd.bin`、`initrd.cpio.gz`と、この3つを読む`boot.json`。カードからBusyBoxを起動し、ルートはRAMに置きます。**Macだけで書き込めます**(FATのみ)。第2パーティションなしで関門「J3からBusyBoxまでLinuxが起動」を満たします。
- **`build3/linux/sdcard_ext4/`**: `Image`、`fw_jump.bin`、`boot.json`で、ルートは第2パーティション。そのパーティションの書き込みにはLinuxが必要です(ボードで`sd_linux.py`、またはこのVMでsudoを使ってmmRISC-2の`sd_rootfs.sh`)。

Macから(カードの第1パーティションが`/Volumes/<名前>`にマウントされている状態。今あるファイルは`old/`に残します):
```
cd /Volumes/<名前> && mkdir -p old && mv Image boot.json demo.bin opensbi.bin rootfs.cpio rv32.dtb old/ 2>/dev/null
cp ~/Documents/CQ/RISCV/mmRISC/mmRISC-3/LitexSystem/build3/linux/sdcard_initrd/* /Volumes/<名前>/ && sync
md5 /Volumes/<名前>/{Image,fw_jump_initrd.bin,initrd.cpio.gz,boot.json}
```
期待するmd5: `Image` 1d886448…、`fw_jump_initrd.bin` 00fe6528…、`initrd.cpio.gz` cc86ed6e…、`boot.json` 5f7377e8…。その後、カードをJ3に入れ、このVMから`linux_check.py linux_c.log sdcard`を実行します(minicomは閉じた状態で)。

## 40. 手順3.1のC: SDカードからLinux、手順3.1の関門を通過(2026-11-29)

作者は39節の`build3/linux/sdcard_initrd/`をMacからカードの第1パーティションに書き込み、ボードをセットアップし直しました。電源を切ったあとFPGAはフラッシュからDigilentのデモを動かしていたので、32節のビットストリームをこのVMから書き込み直しました(`program_nexys_video.sh`、J12。md5 `fedd34f4…`)。J13のUARTは今は`/dev/ttyUSB2`です。スクリプトは名前で探すので、そのまま動きます。

**カードからの自動起動**: ビットストリームを書き込んだ後、何も押さないと、BIOSはシリアルブートのタイムアウトの後にカードの`boot.json`で起動しました。`linux_check.py`を始めた時点で、LinuxはもうBusyBoxのシェルにいました。スクリプトはそれをリブートし、改めて`sdcardboot`で起動しました:
- `Booting from boot.json...`、続いて`Copying initrd.cpio.gz to 0x82000000 (832361 bytes)`、`Image to 0x80200000 (15464960 bytes)`、`fw_jump_initrd.bin to 0x80000000 (279048 bytes)`、そして`Liftoff!`。
- OpenSBI、Linux、2.34秒で`Run /init`、**コマンドから15秒でBusyBoxのシェル**(カードからの読み込みはBIOSのTFTPの約8倍速い)。

| 確認 | 結果 |
| --- | --- |
| `uname`、`/proc/cpuinfo`、`free` | 38節と同じ: riscv64、ISA文字列、Sv39、`mmrisc,mmrisc-3`、500,672 KB |
| カード | `mmcblk0: p1 p2`。第1パーティションの`Image` 1d886448…、`fw_jump_initrd.bin` 00fe6528…、`initrd.cpio.gz` cc86ed6e…、`boot.json` 5f7377e8…: Macでコピーしたものとバイト単位で同じ |
| ルートでファイルを書いて読み戻す | PASS |
| `reboot` | BIOSへ戻り`litex>` |
| Ethernet | **リンクがないため**FAIL: udhcpcは`no lease`、`LITEETH_READER_READY not ready`、eth0のRXは0。BIOSでも`DHCP: no offer`、`ARP failed`。PHYのMDIOの状態(アドレス0と1で同じ): BMSR 0x7949(リンクダウン、オートネゴシエーション未完了)、リンク相手0x0000、RTL8211EのPHYSR 0x4000(リアルタイムのリンクなし)。ケーブルかスイッチのポートの問題です。同じEthernetは38節では動きました |

**手順3.1の関門を通過: LinuxはJ3のSDカードからBusyBoxのシェルまで起動します**(ルートはカードから読み込んだinitramfs)。ルートをカードの第2パーティションに置く構成(ext4、mmRISC-2の方式)は後に残します。そのパーティションは今も別のディストリビューションのツリーが一部削除された状態で(39節)、書き込むにはLinuxが必要です。

**スクリプト**: この実行では、ルートが第2パーティションにないことをFAILと報告しましたが、この構成ではそれが設計どおりです。`linux_check.py`は、ルートの場所をファイルの読み込み方ではなく、カーネルのコマンドライン(`root=/dev/mmcblk0p2`の有無)で判断するようにしました。ルートがinitramfsのときは`rootfs / rootfs rw`を確認し、第2パーティションは中を見るだけにします。

**今回は出なかったもの**: 39節のコンソールの無応答。今回のセッションは短かった(起動1回、確認、リブート)ので、未解決のままです。

**次**: Ethernetのケーブルを確認し、`linux_check.py ... sdcard`をもう一度実行して全項目PASSを取ります。その後、手順3.2(LinuxでのEthernet)、ルートをカードの第2パーティションに置く構成、長時間動かしたときのコンソールの無応答の調査です。

## 41. ケーブルをつないで手順3.1のCをもう一度: 全項目PASS(2026-11-29)

作者がEthernetのケーブルをつなぎ直しました。40節の修正(ルートの場所を`/proc/cmdline`で判断)を入れた`linux_check.py linux_c.log sdcard`をもう一度実行: **`LINUX CHECK RESULT : PASS`、14項目すべて。**
- `sdcardboot`: カードから3つのファイル、`Liftoff!`、2.34秒で`Run /init`、**コマンドから6秒でBusyBoxのシェル**。
  - 40節の15秒には、リンクがない状態でのudhcpcの応答のない3回のdiscoverが含まれていました(シェルの前に約9秒)。
  - つまりカードは16.5 MBを約3秒で読み込み、BIOSのTFTPの約2分(38節)と比べると約40倍速いです。40節の「約8倍」は誤りでした。
- Ethernet: `lease of 192.168.0.10 obtained from 192.168.0.1`、eth0はRX 7パケットでエラーなし、`192.168.0.42 is alive!`。
- ルート: `rootfs / rootfs rw`(コマンドラインの指定どおりinitramfs)。ファイルを書いて読み戻し、`reboot`で`litex>`へ。
- カードの第2パーティション(読み取り専用で中を見ただけ): 39節で電源を切ったときマウントされたままだったので、カーネルはまたジャーナルを再生しました。残っているのは`lost+found`、`usr`、`var`だけで、39節の削除はそこまで進んでいました。

**手順3.1の関門は全項目PASSで通過です。** 40節のとおり、カードのext4にルートを置く構成と、39節の長時間動かしたときのコンソールの無応答は後に残します。

## 42. ボードのLinuxでCoreMark: 8.189 CoreMark/MHz(2026-11-29)

作者は次にボードでのCoreMarkを選びました(プロジェクトの第一の目標。ゲートS3: ボードのLinuxで、Linuxを動かすのと同じビットストリームで`-O2`が7.8以上)。同じビットストリーム(32節)、カードから起動したLinux(41節)の上で、EEMBCのCoreMarkをPOSIX版そのままで実行しました(`ITERATIONS=0`: 6,000回を選び13.6から17.8秒。有効な結果に必要な10秒を超えています)。

**ビルド**:
- **`software/bench/build_coremark.sh`**(新設)で、シミュレーションの数字と同じコンパイラを使います: Debian 13のgcc 14.2を、そのルートファイルシステムの中でqemu-userで動かし、`Plan/icount`と同じく`-fno-pie -no-pie -fno-stack-protector -static`。
  - `coremark_o2_zbsc`: `-O2 -march=rv64imafdc_zicsr_zifencei_zba_zbb_zbs_zicond`。シミュレーションの8.249のビルドです。
  - `coremark_sflto_zbsc`: mmRISC-2の「最大の最適化」(`-O3 -funroll-all-loops ...`)に`-flto`、march同じ。
  - どちらも先にqemuでvalidatedを確認しました。
- `coremark_mm2_o2`: TFTPサーバーにあるmmRISC-2自身のバイナリ(gcc 13.2、`-march=rv64imafdc -O2 -static`)。mmRISC-2がそのボードで2.794を出したビルドです。

**実行**: このVMからJ13を通して**`scripts/coremark_board.py`**(新設)で:
- `sdcardboot`、続いてDHCPのリースを取ったLinuxのシェルまで。
- 各バイナリをBusyBoxの`tftp`で`/tmp`に取り、静かな状態で順に実行。
- `reboot`。
- バイナリはTFTPサーバー(`/srv/tftp/mm3/`。作者がsudoでコピー)に置きます。最初はこのVMからHTTPで配ろうとしましたが、VMのファイアウォール(ufw)がTFTPは通しても他のポートは通さないため、ボードの`wget`がタイムアウトしました。ファイアウォールはそのままにしています。

| ビルド | Iterations/s | **CoreMark/MHz**(50 MHz) | Ticks(ms) | シミュレーション | mmRISC-2(そのボード) |
| --- | --- | --- | --- | --- | --- |
| `coremark_o2_zbsc`(gcc 14、`-O2`、Zba/Zbb/Zbs/Zicond) | 409.445 | **8.189** | 14,654 | 8.249(`OOO_CPU`、ボードのメモリ、ベアメタル) | |
| `coremark_sflto_zbsc`(gcc 14、`-O3 ... -flto`) | 441.176 | **8.824** | 13,600 | | |
| `coremark_mm2_o2`(mmRISC-2のバイナリ、gcc 13、rv64gc `-O2`) | 336.776 | **6.736** | 17,816 | | **2.794** |

3つとも`Correct operation validated`(seedcrc 0xe9f5、crcfinal 0xa14c)。`COREMARK BOARD RESULT : PASS`。

**わかること**:
- **ゲートS3のCoreMarkの条件を満たしました: 7.8に対して8.189**(ボードのLinux上、Linuxを動かすのと同じビットストリーム)。RTLでの作業上の目標は8.0でした。
- シミュレーションとの差は**−0.7 %**(8.249に対して8.189)。計測区間のベアメタル実行と、カーネルのタイマー割り込み(HZ 100)とPOSIX版の時計があるLinuxのプロセスとの差です。コア、キャッシュ、メモリのシミュレーションのモデルはボードでも成り立っています。
- mmRISC-2との比較: 同じバイナリでMHzあたり**2.41倍**(2.794に対して6.736)。mmRISC-3の調整に使ったコンパイラと拡張では2.93倍(8.189)。
- 最も最適化したビルド: 8.824。

**ゲートS3に残るもの**: 120分のストレステスト(メモリ、Ethernet、SDカードを同時に)。39節のコンソールの無応答が出るとすればそこです。手順3.3の「ボードでCoreMarkをビルド」には、カードにDebianが必要です。

## 43. ストレステストの10分の試験: データの誤りはないが、ボードが24分間止まった(2026-11-29)

作者は次にストレステストを選びました(ゲートS3: 120分、メモリ、Ethernet、SDカードを同時に)。**`scripts/stress_board.py`**(新設)で、このVMからJ13を通して操作します:
1. `sdcardboot`、続いてDHCPのリースを取ったLinuxのシェルまで。
2. `telnetd -l /bin/sh`: コンソールが無応答になったとき(39節)のための、ネットワーク越しのシェル。
3. カードの第2パーティションを`/mnt/sd`にマウント。
4. mmRISC-2の`stress.sh`をそのまま(mmRISC-2のrootfsからinitramfsに入っている。`Image`のmd5はTFTPサーバーのものと一致)、`STRESS_SD=/mnt/sd/stress.d`で実行。3つの作業を同時に動かし、それぞれ自分のデータを確かめます: net(ImageをTFTPで、md5)、sd(2 MBを書き、sync、ページキャッシュを捨てて読み戻し)、mem(/tmpに64 MB)。
5. コンソールが15分無応答なら、telnetでログインして中を見て、待ち続けます。
6. 最後に件数を出し、`reboot`。

**10分の試験**(21:13から21:41):
- カードからLinux、パーティションのマウント、`telnetd started`。`stress.sh`は`crng init done`を待ち(224秒)、21:17頃に10分間を始めました。
- **そこからコンソールは何も出さず、ボードはネットワークにも応答しなくなりました**: 192.168.0.10のARPに応答なし、pingは3回中0回、21:32のtelnetは「No route to host」。
- 21:40頃にJTAGで見ると:
  - ハートはS-modeで動いていて、16回のサンプルのすべてでS-modeの割り込みがマスクされていました。
  - どれもカーネルのタイマーティックの中です: `tick_handle_periodic`、`update_process_times`、`hrtimer_run_queues`、`account_process_tick`、`rcu_sched_clock_irq`、`update_wall_time` / `timekeeping_valid_for_hres`、`sched_clock`、スケジューラの負荷平均。
  - `stimecmp`は0xffffffffffffffff(RISC-Vタイマーの割り込みハンドラが、ティックを呼ぶ前に残す値でタイマーは停止)、STIPは0、`time` = `mtime`(0x3b4323ce。起動からの29分と一致)、PLICに保留中の割り込みなし。
- **21:41、そのJTAGで見てから約1分後に、ボードは自分で復帰しました。** `stress.sh`は終わりの出力を出し、リブートも動きました。

| 作業 | 回数 | OK | NG |
| --- | --- | --- | --- |
| mem | 12 | 12 | 0 |
| sd | 20 | 20 | 0 |
| net | 3 | 2 | 1(最後に`tftp: timeout`) |

問題らしいカーネルのメッセージは新たになし。最後の`uptime`は28分で正しく、ボードの時計は飛んでいません。割り込み: タイマー56,110、eth0 80,204、litex-mmc 12,779、liteuart 1,359。

**どう見えるか**:
- カーネルはこの24分間、割り込みをマスクしたままティックのハンドラの中にいました。`tick_handle_periodic`は、次の周期のイベントがまだ未来であるうちに設定できるまでループします(`tick_periodic`、続いて次の周期の`clockevents_program_event`)。その間タイマーは停止したままなので、ティックの遅れを取り戻すループです。ティックが時計に追いついたときにだけ終わります。
- 何が遅れの原因だったのか、あるいは1周を遅くしたのかはわかっていません。
- **mmRISC-2は同じカーネルで同じ`stress.sh`を240分動かしています**(mmRISC-2の`software/boot/README.md`)。したがって、まず疑うのはmmRISC-3の側です: `time` CSRと`stimecmp`(Sstc)、STIP、タイマー割り込みの配送と復帰、乗り換えを通したCLINTの`mtime`。
- 39節のコンソールの無応答も、おそらく同じ種類のものです。あのときはpingには応答していました。
- JTAGでの停止と再開が復帰のきっかけになったかどうかはわかりません。

**ゲートS3の120分の実行は、この原因がわかるまで保留します。** 作業が確かめたデータは、どの回も正しいものでした。

## 44. 停止を調べた: ROBの先頭のロードが完了しない(2026-11-29)

作者は120分の実行の前に、43節の停止を調べることを選びました。

**カーネルのティック**: mmRISC-2のカーネルは`HZ_PERIODIC`、`HZ=100`で、高分解能タイマーなしでビルドされています。そのため`tick_handle_periodic`は通常のティックで、設定する次のティックがまだ未来であれば終わり、そうでなければ遅れを取り戻すためにループします。

**新しい道具**(すべて`LitexSystem/`から):
- `scripts/tick_probe.tcl`: 数回停止して、`time`、`stimecmp`、`jiffies_64`、`tick_next_period`、CPUごとの`riscv_clock_event`の`next_event`を読みます。デバッグモジュールは物理メモリしか読めないので、カーネルの番地は手で物理番地に直します。
- `scripts/tick_watch.tcl`: システムバスアクセスで、停止させずに`mtime`と`jiffies_64`を毎秒読みます。
- `scripts/hang_dpc.tcl`と`openocd/nexys_jtag_raw.cfg`(`-defer-examine`、`poll off`): 生のDMIスキャン。システムバスで停止させずに`jiffies`を見張り、`jiffies`が5秒止まったらスナップショットを取ります:
  - まず何よりも先に`dmstatus`。
  - 停止要求を1回。
  - アブストラクトコマンドで`dpc`、`dcsr`、CSR、レジスタ。
  - 再開。
- `scripts/board_shell.py`: J13を通してボードのLinuxでコマンドを実行。

**わかったこと(順に)**:
1. **22:05、2回目のストレス実行**: 停止中に`tick_probe.tcl`で見ると、ティックは70秒遅れていました(約492秒の時計に対して`next_event`は422.6秒)。`stimecmp`は停止、ハートは遅れを取り戻すループの中。**その停止から3秒以内に73秒分すべてを取り戻し**(`jiffies` +7,300。1周約0.4 ms)、以後は正常に動きました。43節の停止も、JTAGで見てから1分後に終わっていました。24分を取り戻すのにかかる時間です。
2. **22:10、停止させない見張り**: 22:10:14に`jiffies`が完全に止まり、28分間止まったままでした。その間もシステムバスの読み出し(SDカードのDMAと同じくD$のミス処理を通る)は毎秒エラーなく動いていたので、ミス処理は止まっていませんでした。止まりを終わらせたのは、接続時にハートを一瞬停止させるOpenOCD自身のexamineでした。つまり**どんな停止要求でも止まりは終わり**、それ以外では終わりません。
3. **途中で起きた、私自身の作業による不具合**: BIOSの`Liftoff!`の直後、OpenSBIのバナーより前で起動が止まりました。ハートはデバッグモードで停止していて、`dcsr`の原因は1(`ebreak`)、場所はOpenSBIのセミホスティングの確認(`slli x0,x0,0x1f; ebreak; srai x0,x0,7`)、`dcsr.ebreakm/s/u`が立っていました。
   - OpenOCDはハートをexamineするときにこれらのビットを立て、終了しても消しません。CPUのリセットで消えます。
   - 私のテストのセッションがハートをexamineし、その後リセットなしにBIOSが起動していました。
   - **OpenOCDのセッションの後は、Linuxを起動する前にボードをリセットする必要があります。** そうしないとOpenSBIの確認で止まり、カーネルの`ebreak`(`WARN`、`BUG`)でもハートが黙って止まります。
   - FPGAを書き込み直し、それ以降は実行中に生のスクリプトだけを使いました。
4. **23:41、止まった瞬間を捉えた**(`hang_dpc.tcl`、60分の実行、ストレス開始から約6分、それ以前に停止なし):

| | |
| --- | --- |
| 停止前の`dmstatus` | allrunning 1: **ハートは動いていた**(停止していない) |
| `dpc` | `__fstate_restore`(`__schedule`から呼ばれる)の0xffffffff80013e8a: **`lw t0,256(a0)`**。`task_struct`に保存したタスクの`fcsr`の読み出し(0xffffffd6014cb068、通常のキャッシュ可能なメモリ)。番地計算の直後の最初の命令で、`csrs sstatus`と32個の`fld`の前 |
| `dcsr` | 原因3(停止要求)、S-mode |
| `mstatus` | SIE 0(コンテキスト切り替え中、割り込みはマスク) |
| `mip` / `mie` | STIPとSEIPが保留(0x220)、STIEとSEIEは有効 |
| `stimecmp` / `time` | 0x0b5518af / 0x0b81cb59: ティックは5.9秒遅れ |
| `scause` | 8(最後のトラップはユーザーモードからのシステムコール) |
| 再開後 | `jiffies`は追いつき、毎秒100に戻った |

**つまり**:
- 止まりの正体は、**ROBの先頭のロードが完了しないこと**です。割り込みがマスクされていると、他にそれを流すものがありません。`OOO_SYS` / `OOO_TRAP`は、先頭の非投機のµopが発行済みのあいだは割り込みを取らないので、割り込みが有効でも、発行済みのロードは割り込みをふさぎます。
- デバッグの停止要求はそれを流します: ロードがもう一度実行されて完了し、カーネルはティックの遅れを取り戻します。
- これはコアのD$のミスの経路、`OOO_LSU4`(リプレイ、ポート1からポート0への回り道)と`OOO_DMISS2`の不具合です。おそらく、待っているロードを起こすイベントが、次のような混ざったトラフィックの下で失われています: D$を通るSDカードのDMA(`OOO_DMISS2`はこれをコア自身のミスより先に扱う)、ネットワークのキャッシュなしの読み出し、メモリ作業の連続アクセス。
- ロックステップの回帰テストでは、DMAとコアのミスを同時に動かしたことがなく、そこで初めて現れる種類のものです。
- mmRISC-2の240分の実行はコアが別物でした。カーネルとそれ以外は同じです。

**次(提案)**:
1. ボードで、ストレスの作業を1つずつ(`stress.sh`のsd、net、memを別々に)`hang_dpc.tcl`で見張りながら動かし、引き金になるトラフィックを特定します。
2. シミュレーションで、DMAが同時に読み書きしているラインに対してコアがロードとストアを行う`CPU_TOP`のベンチを作り、上限時間内に完了しないロードを止まりとして数えます。そこで見つけた修正を入れ、回帰テスト全体を通し、Vivadoを実行します。

ゲートS3の120分の実行は保留のままです。

## 45. シミュレーションのストレスベンチ。見つけた不具合: アクセス中にフラッシュされたデバイスへのロード(2026-11-30)

ボードは電源が切られています。作者の依頼は、44節で提案したシミュレーションのベンチと回帰テストでした。

**`SIM/STRESS`**(新設。詳細はそのREADME): コアとDMAを同時に動かす`CPU_TOP`。
- **メモリ**: ボードのDDR3のようなランダムな遅延。
- **自分で確かめるプログラム**: M-modeと、`PROG=vm`ではSv39のS-mode。
  - 領域A(D$の3倍)を連続アクセスし、ある順で書いて別の順で確認(`fld`も使う)。
  - キャッシュなしの読み出し(既知の値と照合)。
  - アトミック、`cbo.zero`、FPのストアとロード。
  - `PROG=vm`ではDTLBより多くのページに4 KBページを使い、仮想インデックスの違う別名でも読む。
  - 16ワードごとに、1ページずつ離れたタスク構造体の間でコンテキスト切り替えのFPの保存と復元(256の`fcsr`の`sw` / `lw`。44節で止まった`__fstate_restore`と同じ形)。
  - マシンタイマーの割り込みが20,000サイクルごと。
- **DMA**: SDカードのようなブロックで、ワードの間の待ちなし。
  - コアのラインの読み出し。
  - ベンチ自身の領域への書き込み(確認つき)。
  - コアが同時に読んでいる領域への書き込み。
- **検出**: プログラム自身の確認と、止まり(2Mサイクル進みなし)。さらに**滞り: ROBの先頭が3,000サイクル動かないこと**。ミスは長くて数百サイクルで、割り込みは止まったロードを流してしまうためです。

84回の実行、約15億サイクルで**滞りも止まりもありませんでした**。段階は5つです:
- 連続アクセスだけ。
- 激しいDMA。
- ページウォークとシノニムのあるS-mode。
- 割り込み、滞りの検出、コアが読むラインへのDMA。
- コンテキスト切り替えの形。

ROBの先頭が止まっていたのは最長でも約1,120サイクルでした。**44節の止まったロードはまだ再現できていません。**

**代わりにベンチが見つけたもの**: トラップハンドラの割り込み回数(周辺のワードへのキャッシュなしの`ld` / `addi` / `sd`)が、別の周辺ワードの中身に回数を足した値になっていました。HEADのRTLで8シード中7です。ベンチのデバイスロードの追跡が、その順序を示しました(シード43):
1. 6320935: LQエントリ9のキャッシュなしのロードが、デバイスにワード19(0x1200_0098)を要求。
2. 6320959: そのアクセスが出ている最中に割り込みを取り、パイプラインをフラッシュ。
3. 6320983: エントリ9への応答が来る(0x1313…13、ワード19)。
4. 6320989: ハンドラのワード4(0x1200_0020)のロードが、いまエントリ9にいて(フラッシュの後LQは最初から使われる)、それを取る。

**原因**:
- `OOO_TRAP`は`ns_busy`のあいだ、割り込みも停止要求も取りません。
- そのヘッダには「MMIOのロード」も含むと書いてあります。しかし`ns_busy`を立てるのは非投機としてデコードされたµop(CSRアクセス、アトミック、WFI)だけで、ロードがデバイスへのものだとわかるのは実行したときです。
- そのため、アクセスが出たあとのキャッシュなしのロードがフラッシュされることがありました。そのロードはもう一度実行され(**デバイスを2回読む**)、遅れた応答が同じLQエントリの次のデバイスロードを完了(`lucd`)にし、それが`uc_q`を取っていました(**誤った値**)。

**ボードでは**: LiteUART、LiteEth、LiteSDCardのドライバはこの形でレジスタを読み、ストレステストのあいだ割り込みは絶えず来ています。
- 読み出しに作用があるレジスタ(FIFO、イベントの保留ビット)を2回読むと、データが失われます。
- 次のデバイスの読み出しが、前のレジスタの値を返すことがあります。
- これで39節のコンソール(ネットワークは動いていたのに無応答のまま)を説明できそうです。
- ただし44節の止まったキャッシュ可能なロードは、これだけでは説明できません。遅れた応答が完了にするのはデバイスロードの印(`luc`)があるエントリだけで、キャッシュ可能なロードにはその印は付きません。

**修正**(`OOO_LSU4`、`OOO_CORE`。`OOO_TRAP`は変更なし):
- `OOO_LSU4`が`uc_hold`を出します: デバイスロードの要求からLQを出るまで(コミット)と、要求そのもののサイクル。後者が必要なのは、`OOO_TRAP`の`flush_all`が判断の1サイクル後に来る(`OOO_CTRL`の`flush_q`)ので、要求のサイクルに判断された割り込みでは要求が取り消されないからです。
- `OOO_CORE`は`OOO_TRAP`に`ns_busy || uc_hold`を渡すので、割り込みと停止要求は待ちます。
- 要求のサイクルはフリップフロップだけで覆います(ポート0のWにデバイスロードの試行があること。要求するかどうかは問わない)。判断の経路を短く保つためで、この経路はフロントエンドにつながり、前回のVivado実行は0.218 nsの余裕しかありませんでした。割り込みを1サイクル余分に待たせても損はありません。
- 要求のサイクルを覆わない最初の版では、8シード中2でまだFAILしました。
- `Doc/UARCH_J.md`のAとRTLのヘッダにも書きました。

**確認**:
- 同じベンチとシード(`PROG=vm`、41から48、20Mサイクル、`dgap=0 bgap=50`)で、HEADのRTLは8中7でFAIL、修正したRTLは8中8でPASS。
- verilator -Wall: HEADのRTLと同じ31件の警告で、新しいものはありません。

**修正したRTLでの回帰テスト**(すべてPASS):

| ベンチ | 結果 |
| --- | --- |
| `SIM/CORE/run_core.sh` | 14セット、Spikeとのロックステップ3,277本。HEADの結果と同じ本数 |
| 全状態をゼロにしてHEADのビルドと比較(`+verilator+rand+reset+0`) | 7セット中6セット(1,127本)が完全に同じ。デバッガのセット(115本、ランダムに停止)はすべてPASSで、1本だけ26サイクル長い(`htif.elf`、`tohost`経由のコンソール: 停止要求がデバイスロードのコミットを待った。意図した変更) |
| `run_coremark.sh` | PASS。計測区間は変わらず(ボードの遅延で1,212,298 / 1,275,571サイクル: 8.249) |
| `SIM/LINUX` | Spikeとのロックステップで、Linuxの起動から`poweroff`まで: 138,342,268サイクル、135,201,998命令 |
| `SIM/STRESS` | `PROG=vm`を8シード、M-modeのプログラムを8シード、各20Mサイクル、激しいDMA: 失敗も滞りもなし |
| `SIM/TOP`、`SIM/OCD/run_ocd.sh top`、`SIM/L2` | PASS。OpenOCDの50 + 50項目。6/6 |
| LiteXのシミュレーションのBIOS | HEADと同じサイクル3,391,542で`litex>`(ビルド日時を固定)、`help`に応答 |

`results/core.txt`はサイクル数だけが変わりました: 新しいフリップフロップのため、`+rand+reset+2`の乱数の割り当てが変わったためです。

**次**: 作者によるVivado実行(`build3`はリポジトリのRTLを直接読むので、作り直しは不要)、続いてボード: ストレステストをもう一度、`hang_dpc.tcl`で44節の止まったロードを見張りながら。

## 46. 45節の修正を入れたVivado実行: CPUのクロックが0.553 ns足りない(2026-11-30)

作者が45節のRTLで`build3`を実行しました(Vivado 2025.1、32節と同じExplore / AltSpreadLogic_high / AggressiveExplore)。**配線は完了しましたが、CPUのクロックのタイミングを満たしていません**。ビットストリームは書き出されています(md5 `fc3d9026...`)が、ボードには書き込んでいません。

| | 32節の実行(ゲートS2のビットストリーム) | 今回 |
| --- | --- | --- |
| CPUクロック(50 MHz)のWNS / TNS | +0.218 ns / 0 | **−0.553 ns / −33.430 ns(175エンドポイント)** |
| sys 100 MHzのWNS | +0.394 ns | +0.022 ns |
| WHS(全体) | +0.014 ns | +0.005 ns |
| 配置後 | +0.339 ns | **−1.377 ns** |
| 配線 | 1時間18分、混雑(Route 35-447) | 2時間49分、混雑(Route 35-447)、その後phys_optで23分かけて−1.236 → −0.553 |
| 配置後のLUT / スライス | 113,157 / 94.5 % | 114,188 / 94.6 % |

**失敗したパスは修正の部分ではありません。**
- 報告された10本はすべてフェッチデコーダの`c_v`(`OOO_FDEC2`)から始まります。I$の応答、プリデコードの最初の分岐の探索、マイクロBTBのターゲットを通って、`pc_q` / `pi_q`(`OOO_UBTB2`)と`OOO_FBUF3`の`hj`のリセットに至ります。
- 論理段数は18〜21段で、遅延の約82 %は配線です。
- 32節の最悪パス(フェッチの`hge` → マイクロBTBの`pc_q`、+0.218 ns)と同じ系統で、フロントエンドの次PCのループです。
- `uc_hold`が`OOO_LSU4`に足したのはフリップフロップ2個とLUT数個です。その`OOO_TRAP`への経路は、失敗したパスに入っていません。

**0.77 nsも動いた理由。**
- ネットリストの変更は数ゲートですが、合成はパイプラインのステージの境界を越えて論理を動かしました。最大1,100 LUT増えたステージも、最大500 LUT減ったステージもあり、コア全体では+420 LUTです。
- その結果、配置が違うところに落ち着きました。
- スライス使用率が94.5 %なので、どちらの実行も配線の混雑に当たっています。32節の+0.218 nsは、約±0.8 nsのばらつきの中の良い引きでした。
- 残り3件のクリティカル警告は、これまでと同じく、合成の後にしか存在しないネットへの`create_clock`です。

**ボードにとっての意味。**
- 足りないのはslowコーナー(商用品の最悪温度と最低電圧)での値です。室温のボードでは、このようなビットストリームはたいてい動きます。
- それでもゲートに使えるビットストリームではなく、これで見えた不具合はタイミングによるものと切り分けられません。

**進め方**(作者の選択):
- 診断用のストレステストとしてボードに書き込み、45節の修正を確かめ、44節の止まったロードを見張る。ゲートS3には数えません。
- 別の配置ディレクティブでVivadoをもう一度実行し、タイミングを満たすビットストリームを得る。約3.5時間かかります。
- 長期的には、余裕が引きに左右されないよう、フロントエンドの次PCのループを短くする。フロントエンドのタイミングが変わるので、CoreMarkを測り直す必要があります。

レポートはリポジトリの外(スクラッチパッドの`gw4`)に保存しました。32節のものは`gw3`にあります。

## 47. 配線しやすさを狙った合成: 5回目の実行のための`build3`(2026-11-30)

46節までの混雑対策は、すべて実装の工程(30節のディレクティブ: optは`Explore`、placeは`AltSpreadLogic_high`、routeと2回のphys_optは`AggressiveExplore`)とRTL(`CPU_L2`のRチャネルをレジスタから出す)でした。合成は`-directive default`のままでした。46節の実行は32節と同じ混雑に当たっています(北と東で16x16の領域、ピーク90〜93 %、どちらもRoute 35-447)。

**変更**:
- `LitexSystem/scripts/build_soc.sh`がLiteXの`--vivado-synth-directive`を渡すようにし、`SYNTH_DIR`で設定できるようにしました。
- `CPU=mmrisc3`の既定値は`AlternateRoutability`です。合成がMUXF7/F8とCARRY4を減らし、配線を楽にします。46節の配置後の設計には、MUXF7が3,547個、MUXF8が1,029個、CARRY4が2,700個あります。
- mmRISC-2のビルドは`default`のままです。

**`build3`を作り直しました**。`SOURCE_DATE_EPOCH`はBIOSの前回のビルド時刻にしています:
- tclは46節のものと1行だけ違います: `synth_design -directive AlternateRoutability`。
- SoCのVerilogはコードとして同じです。変わったのはヘッダ(日時と階層のコメントの順序)だけです。
- `.xdc`、`build_nexys_video.bat`、BIOS(`bios.bin`、ROMとSRAMのinit)はバイト単位で同一です。
- 識別文字列の時刻が変わりました(`mem.init`)。
- RTLは45節のもの(`uc_hold`)で、リポジトリから読みます。

**変更は1つずつ**: フロントエンドへの`keep_hierarchy`は入れていません。46節の最悪パスは、合成が`u_icache`の階層に移した論理を通っているので、階層を保つとそのパスが長くなるおそれがあります。今回で満たせなかった場合の次の手として残します。

46節のビットストリーム(−0.553 ns)はリポジトリの外(スクラッチパッドの`gw4`)に保存しました。必要なら診断用のボード実行に使えます。`build3/gateware`にあるものは次の実行で上書きされます。

**次**: 作者による実行。これまでと同じく`LitexSystem\build3\gateware\build_nexys_video.bat`です。

## 48. 5回目の実行: 配線しやすさを狙った合成でタイミングを満たした(2026-11-30)

作者が47節の`build3`(合成は`AlternateRoutability`、ほかは46節と同じ)を実行しました。**配線は完了し、すべてのタイミング制約を満たしました**。所要時間は1時間30分です(46節は4時間00分、32節は2時間01分)。ビットストリームのmd5は`6e9db79e...`です。

| | 32節(3回目) | 46節(4回目) | **今回(5回目)** |
| --- | --- | --- | --- |
| 合成のディレクティブ | default | default | **AlternateRoutability** |
| CPUクロック(50 MHz)のWNS / TNS | +0.218 / 0 | −0.553 / −33.430 | **+0.193 / 0** |
| sys 100 MHzのWNS | +0.394 | +0.022 | +0.147 |
| WHS(全体) | +0.014 | +0.005 | +0.012 |
| 配置後 | +0.339 | −1.377 | −0.160 |
| 配線 | 1時間18分 | 2時間49分 | **48分** |
| LUT / スライス | 113,157 / 94.5 % | 114,188 / 94.6 % | 114,777 / 94.7 % |
| MUXF7 / MUXF8 / CARRY4 | — | 3,547 / 1,029 / 2,700 | **96 / 24 / 2,382** |

**変わったこと。**
- 合成は、幅の広いマルチプレクサをスライスのMUXF7/F8ではなくLUTで作り、キャリーチェーンも減らしました。その分LUTは約590個増え、スライス使用率は94.7 %のままです。
- 混雑はなくなっていません。配置後も北・東・西が16x16の領域で、配線のRoute 35-447も出ています。それでも、配置後のタイミングは46節より1.2 ns良く、配線は3分の1以下の時間で終わりました。
- 約±0.8 nsのばらつき(46節)に対して1回の結果なので、この余裕がこの先の変更でも保たれるとは限りません。ただ、46節で失敗したフロントエンドのループは今回+0.380 nsです。

**今の最悪パス**(CPUクロック):
- +0.193 ns: ALU 3の書き戻しの`out_valid` → PRFの書き込みポート(`OOO_PRF`のバンク0のLUTRAM)、29段、配線75 %。
- +0.361 ns: `CPU_L2`の状態`st` → データRAMのアドレス、配線96 %。
- +0.380 ns: 46節で失敗した系統、フェッチの`hge` → マイクロBTBの`pc_q`。今回は30段でCARRY4が11個。
- sysクロック+0.147 ns: CPUのAXIからWishboneへのブリッジ → SRAMの書き込みイネーブル。

DRCは警告のみです。3件のクリティカル警告は、これまでと同じく、合成の後にしか存在しないネットへの`create_clock`です。レポートはリポジトリの外(スクラッチパッドの`gw5`)に保存しました。

**次**: このビットストリームをボードで使います。
- まず34節の確認(BIOS、Linux)。
- 次に、45節の修正が入った状態で、`hang_dpc.tcl`で44節の止まったロードを見張りながらストレステストをもう一度。
- 問題がなければ、ゲートS3の120分の実行。

## 49. 48節のビットストリームでボード: ストレステストは34回止まり、すべてキャッシュ可能なロード(2026-11-30)

**カードからのLinux**: `scripts/linux_check.py ... sdcard`、LINUX CHECK RESULTは14項目すべてPASS、`sdcardboot`から6秒でBusyBoxのシェル。

**120分のストレステスト**(`scripts/stress_board.py 120`、19:37から。`hang_dpc.tcl`が19:37:39から見張り):
- 作業ごとの回数: メモリ184/184、SD 314/314、ネットワーク38/40。TFTPのタイムアウト2回は、下の2回の長い停止の中でした。
- データの誤りはなく、カーネルの新しいメッセージもありません。
- スクリプトの結果はFAILです(NGの行と、15分を超えるコンソールの無応答)。
- **19:42から21:42までに34回止まりました**。最初はストレス開始から5分後です。毎回、見張りの停止要求で動き出し、カーネルは遅れたティックを取り戻しました。そのため、この実行はゲートS3には数えません。

どの停止も44節と同じでした:
- ハートは動いていて、S-modeで割り込みはマスク(割り込みのハンドラかスケジューラの中)。
- **キャッシュ可能な**ロードがROBの先頭にあり、停止要求まで完了しませんでした。
- ビットストリームはタイミングを満たしている(48節)ので、原因はタイミングではありません。
- 45節の`uc_hold`の修正とは別の問題です: デバイスへのロードは関わっていません。

| 場所(dpc) | 回数 | ロード | アドレスの出どころ |
| --- | --- | --- | --- |
| `add_interrupt_randomness`(タイマー割り込み) | 11 | `ld ra,0(a4)`: 割り込まれたタスクのカーネルスタック上の`pt_regs.epc`(vmalloc、4 KBページ。9通りのスタック) | 2命令前の`ld a4,0(a5)`(`__irq_regs`)、続いて`beqz a4` |
| `__fstate_restore`(`__schedule`) | 11 | `lw t0,256(a0)`: 次のタスクの`task_struct`の`fcsr`(4通りのアドレス、1つは6回。11-29の停止のアドレスも1回) | 引数`a0`に0xaa8を足したもの。直前のタスクへの32個の`fsd`と`sw t0,256`のすぐ後 |
| `update_se`(割り込み) | 5 | `lw a5,368(a3)`(1つのアドレスが4回) | 3命令前の`ld a3,1824(s4)`、間に2つのストア |
| `__schedule` | 3 | `ld a5,-32(s2)`: 次のタスクのカーネルスタックの一番上の`pt_regs->status` | `ld s2,80(s1)`(`task->stack`)に`+ 0x4000` |
| `kick_pool` | 1 | `ld s1,88(a4)` | `ld a0,744(a5)`、`lbu a3,72(a0)`と3つのスタックへのストアの後 |
| `kthread_is_per_cpu`(タイマー割り込み) | 1 | `ld a0,0(a5)`(`kick_pool`と同じページ) | `ld a5,1480(a0)`、続いて`beqz a5` |
| `crng_fast_key_erasure` | 1 | `ld a5,1272(tp)`: スタックカナリア | `tp`はロードされたものではない。7つのスタックへのストアのすぐ後 |

場所に共通すること:
- 7か所中5か所で、ロードのアドレスのレジスタが数命令前にロードされています。
- ほとんどで、ロードの直前にストアがあります。
- コアはロードの依存先を、ヒットでもミスでも発行の2サイクル後に起こし、コミット時に再実行します(`OOO_LSU4`のヘッダ)。そのため、止まったロードはたいてい一度誤ったアドレスで実行されていて、古いストアがまだSQに残っていることが多いはずです。

これらは手がかりで、原因ではありません。

**見張りの改良**(`scripts/hang_dpc.tcl`):
- スナップショットで全整数レジスタと`satp`も読みます。
- `REARM=1`はスナップショットの後も見張りを続けます。
- `ARMED=1`は最初から見張るので、すでに起きている停止も捉えます。

**途中で2回の長い停止を見逃しました**:
- 19:45:50〜20:12:35: 入れ替えた見張りは`jiffies`が動くのを見てから監視を始める作りで、停止はその数秒前に始まっていました。20:12に手で取ったスナップショットは`__fstate_restore`でした。
- 20:14:20〜20:21:48: スナップショット後の20秒の間に始まった停止を数えていませんでした。監視の再開時にカウントを戻すよう直しました。

**シミュレーション**(`SIM/STRESS`、`SIM/STRESS/README_J.md`)を、これらのロードに似せる変更を1つずつ加えました:
- 1 MBでのポインタたどり(`ld; beqz; ld`、D$とDTLBのミス、同じD$のセットにあらゆる種類の誤ったアドレス)。
- タイマーのハンドラをLinuxと同じ入り方に: 1ページずつ離れた`pt_regs`のフレーム、`irq_regs`、それを通した`epc`の読み出しと確認。`TICKS=40`で4,000サイクルごとの割り込み。
- 約280 KBのコードでI$をミスさせる。

結果は6.4億サイクル、約134,000回の割り込みで、すべてPASS、滞りなし。ボードは数分に1回(数十億サイクル)止まります。シミュレーションは8コアで毎分約1億サイクルなので、その1区間のごく一部しか覆いません。

**次(提案)**: 止まったロードの状態をボードそのもので捉えます。
- デバッグの停止要求はその状態を流してしまいますが、システムバスは停止させずにデバイスを読めます。見張りが毎秒`mtime`を読んでいるのと同じです。
- そこで、コアに小さな記録器を置きます。`OOO_LSU4`の最近の出来事(Wの結果、再試行、イベント、フィル、ウォーク、SQの排出)をリングに残し、ROBの先頭が長い間(たとえば2^16サイクル)動かなければ凍結します。
- それをMMIOの窓から、停止させずに読みます。
- RTL、回帰テスト、Vivado実行が必要です。スライスが94.7 %なので、小さく、パラメータで外せるものにします。

## 50. 止まりの記録器、6回目のVivado実行に向けて(2026-11-30)

**まずボードで**(作者、5回目のビットストリーム): `stress.sh`で止まりが再現し、デバッガの停止と再開で動き出しました。49節と同じです。

**記録器を作る理由。** 止まりを終わらせる停止要求は、止まったロードとその状態も流してしまいます。シミュレーションはボードの頻度に届きません(49節)。そこで、ROBの先頭が止まるまでにメモリ側がしたことをコアがチップ上に残し、デバッガがハートを動かしたまま読みます。

**MMIOの窓ではなくDebug Module経由で読む**(49節ではMMIOの窓を提案):
- DMはコアと同じクロック領域にあり、コアのすぐ隣です。
- OpenOCDはすでに、ターゲットを調べずに直接DMと話しています(`hang_dpc.tcl`)。
- LiteXの側に変更が要らず、止まっているのがコアのバスやミスハンドラでも読めます。
- 独自レジスタ0x70〜0x7f(Debug Spec 1.0のcustom0〜custom15)を`DBG_TOP`から`OOO_CPU`へ出します(`rec_*`)。DMと同じく有効かつ認証済みのときだけです。`DBG_DM`そのものは変えず(これらに0を返す)、`DBG_TOP`がその代わりに記録器の語を返します。

**`OOO_REC`**(`RTL/CPU/OOO/OOO_REC`、`OOO_CPU`の中。パラメータ`REC` = 1と`REC_TH` = 16を`CPU_TOP`から。`REC = 0`で外れる):
- **リング**: ブロックRAMに512エントリ。各エントリは`{サイクルの下位16ビット, 56ビットの出来事の語}`です。メモリ側に出来事があるサイクルに書き、ROBの先頭が最後に動いてからは256エントリまでです。止まりの間の出来事(何度も試し直されるロード)が、止まりの始まりをリングから追い出さないようにするためです。
- **出来事の語**:
  - `OOO_LSU4`: ポート0のW(有効、ロード、再試行、成功、例外、ミス、ウォーク、デバイス、ストアのデータ待ち、LQ / SQのエントリ)とポート1のW(LQのエントリ)。再試行の発射とその対象。ミスハンドラかウォークの応答とその宛先。`fill_done`、`tlb_done`。ストアのミス、SQを出るストア、排出の差し戻し。デバイスへの要求と応答。`restore`、`flush_all`、`tlb_flush`。ストアのデータ、Mにあるストアのアドレス。
  - `OOO_CORE`: コミット、トラップか割り込みの受け付け、リプレイ、リストア、先頭がロードかストアか、先頭が完了済みか、保留中の割り込み、`uc_hold`。
- **凍結**: 先頭にロードかストアがあり、ハートがデバッグモードでないまま、ROBの先頭が2^16サイクル(50 MHzで1.3 ms)動かないとき。またはデバッガの要求で。リングは止まり、512ビットの状態をそのサイクルとともに取り込みます:
  - LQのフラグ(有効、待ち、再試行、デバイス、デバイスの応答済み、データ待ちだった、ポート1の写し)とSQのフラグ(有効、変換済み、待ち、再試行、データ、完了、アトミック、CBO.ZERO)
  - 各ロードの割り当て以来の履歴(ポート0のW、ポート1のW、ミス、ウォーク、その他の待ち、それへの応答、発射された再試行を3まで)。`OOO_LSU4`のLQエントリごとに新しく8ビット
  - ポインタ、再試行の選択(`r_busy`、`r_q`、`p_v`など)、アトミックの段階、デバイスの状態、排出
  - ROBの先頭(番号、ロード / ストア、完了、例外、リプレイ)、保留中の割り込み、デバッグモード、`uc_hold`、`ns_busy`、特権、`tr_on`
  - `OOO_PTW`の状態、要求元、レベル。`OOO_DMISS2`の状態、要求されたライン、保留中のアクセス、フィルのビートと要求元
  - D$、I$、L2、周辺バスのvalid / ready
- **入力はまずフリップフロップを通します**(出来事の語はWと回復の遅い信号から来て、リングのブロックRAMはデータを早く欲しがるため)。エントリとそのサイクルは一様に1サイクル遅れます。
- **レジスタ**:

| DMI | 名前 | |
| --- | --- | --- |
| 0x70 | STATUS | 読み: {0x5c, 凍結, 一周, TH, 書き込み位置}。書き: ビット0で再び有効に、ビット1で今すぐ凍結 |
| 0x71 | INDEX | DATAが読む語: リングのエントリごとに4語(ビット31:0、63:32、残り、0)、2,048から状態の16語 |
| 0x72 | DATA | INDEXの語。INDEXは1つ進む |
| 0x73 / 0x74 / 0x75 | CYCLE / FCYC / MCYC | サイクルカウンタ。凍結のサイクル。先頭が最後に動いたサイクル |
| 0x76 | CONF | 0x09381010: 2^9エントリ、出来事56ビット、状態16語、時刻16ビット |

- **大きさ**(Yosys、`FPGA/OOO_OOC/yosys_size.sh OOO_REC`): LUT 570、フリップフロップ719、CARRY4 27、リングはRAMB36 1つ。`OOO_LSU4`の履歴でフリップフロップ128が加わります。5回目の実行のLUT 114,777、スライス94.7 %に対して約+0.5 %です。

**読み方**:
- `scripts/hang_dpc.tcl`は見張りの間、毎秒STATUSも読みます。記録器が凍結していれば、ハートを動かしたまますぐに全部を吐き出します(「REC ...」の行: STATUS、各サイクル、CONF、INDEX / DATAで2,064語)。その後`jiffies`が10秒進めば、止まりは自然に終わったとして記録器を再び有効にします。`jiffies`が止まれば、これまでどおりスナップショット(停止、レジスタ、再開)が続きます。凍結なしのスナップショットでは、まず要求で記録器を凍結して吐き出すので、別の種類の止まりでもメモリ側の最後の出来事が残ります。再開のたびに記録器を再び有効にします。記録器のないビットストリームは0を返し、吐き出しはそう記します。
- `scripts/rec_decode.py <log> [-n N]`は、ログの最後の吐き出しを読み解きます: 止まりの長さ、LQをエントリごとに履歴とともに(最も古いロードに印)、SQの有効なエントリ、再試行、ROBの先頭、ウォーカー、`OOO_DMISS2`、バス、そしてリングを古い順に、凍結と先頭の最後の移動からの各エントリのサイクルとともに。

**シミュレーションで確かめたこと**:
- `SIM/OCD/run_ocd.sh`と`run_ocd.sh top`: `test_ocd.tcl`に記録器の14項目(ハートを動かしたままデバッガが読み、凍結し、再び有効にする。最後のエントリ、取り込んだLQの状態)。**両方のトップ、認証あり/なしとも64項目中64**。
- `SIM/STRESS`の`REC_TH=8`(256サイクル): M-modeのプログラムのシード1が3Mサイクルで1回、自然に凍結させました。先頭のロードが257サイクルミスし続けたものです。ベンチがhang_dpc.tclと同じ形で吐き出し、読み解いたもの:

```
LQ head 15 tail 3 (4);  SQ head 11 committed 11 tail 13;  drain dp 11 dk 0
  L15 1 1 0 0 0 0 1 | 1 1 1 0 1 0 3 <- the oldest load
DMISS2 AR, lines asked 3, write out 1, device 0 entry 0 debugger 1/0, beat 0, fill for L15
 164      -14      243 M   fill_done
 165      -11      246 M   try L15
 168       -8      249 M   W0[L15 ld try miss]
 169       -5      252 M   try L15
 170       -2      255 M   W0[L15 ld try miss]
```

- 回帰テスト、すべてPASS:
  - 設計全体の`verilator -Wall`: HEADと同じ35行(`REC = 0`では予想どおりの未使用信号のみ)。
  - `run_core` 14セット、3,277実行。全状態ゼロで**7セットすべてHEADと同一**(デバッガのセットも)。
  - `run_coremark`: 計測区間は変わらず(1,212,298 / 1,275,571サイクル)。
  - Linuxの`poweroff`までの起動: 138,267,117サイクル(45節: 138,342,268。命令数も135,232,524と135,201,998で異なり、ランダムリセットのシードによるもの)。
  - `SIM/STRESS` 8 + 8シード(Sv39のS-mode、M-mode。各20Mサイクル)、`REC_TH` 16で凍結なし。`REC_TH=8`は上のとおりPASS。
  - `SIM/TOP`、両方のトップでのOpenOCD(64 + 64)、`SIM/L2` 6中6、BIOSはHEADと同じサイクル3,391,542。

**`build3`を作り直しました**(6回目の実行用。47節と同じくBIOSのビルド時刻の`SOURCE_DATE_EPOCH`): Vivadoのスクリプトの違いは`OOO_REC.sv`の2行だけ。BIOS、`.xdc`、`.bat`はバイト単位で同じ。SoCのVerilogの違いは、ヘッダの日付と階層のコメントだけです。

**ボードでの手順**(作者のVivado実行の後):
1. 書き込み、カードからLinuxを起動し、これまでどおりストレスを始める(`stress.sh`)。
2. `LitexSystem/`から見張る: `ARMED=1 REARM=1 WATCH_S=7200 openocd -f openocd/nexys_jtag_raw.cfg -f scripts/hang_dpc.tcl 2>&1 | tee hang_rec.log`。
3. 読み解く: `python3 scripts/rec_decode.py hang_rec.log`。

## 51. 記録器を入れた6回目の実行: タイミングを満たした(2026-12-01)

作者が50節の`build3`(記録器入り。Vivado 2025.1、その他は48節と同じ)を実行しました。**すべてのタイミング制約を満たして配線**でき、2時間59分でした(48節は1時間30分)。ビットストリームのmd5は`6b596648...`。ボードにはまだ載せていません。

| | 48節(5回目) | **今回(6回目)** |
| --- | --- | --- |
| CPUクロック(50 MHz)WNS / TNS | +0.193 / 0 | **+0.314 / 0** |
| sys 100 MHz WNS | +0.147 | +0.492 |
| WHS(全体) | +0.012 | +0.006 |
| 配置後 / その`phys_opt_design`後 | −0.160 / — | −0.467 / +0.075 |
| 配線 | 48分 | **2時間16分** |
| LUT / スライス | 114,777 / 94.7 % | 115,666 / 95.5 % |
| MUXF7 / MUXF8 / CARRY4 | 96 / 24 / 2,382 | 96 / 24 / 2,391 |

**配置後の記録器**: `g_rec.u_rec`はLUT 289、フリップフロップ711、RAMB36 1つ(Yosysの見積もりはLUT 570。Vivadoは読み出しのマルチプレクサをより詰めて組みます)。`OOO_LSU4`の履歴と配線を含め、設計全体で5回目よりLUTが889多く、スライスは94.7 %から95.5 %になりました。記録器の経路はセットアップの最悪経路に入っていません。入力レジスタからリングのデータ入力へはホールドの経路だけです(満たしている)。

**配線の経過。** 配線の1回目は2時間07分後に−0.016 nsで終わり、これまでと同じ混雑でした(南・東・西でレベル4、Route 35-447)。そこで`route_design -directive AggressiveExplore`が自分でクリティカルなセルを配置し直し(インクリメンタル配置、+0.453 ns)、9分でもう一度配線して+0.314 nsになりました。タイミングは満たしましたが、配線の2回目の試行によるものです。スライスが95.5 %なので、今後の追加は小さく保つべきです。

**今の最悪経路**(CPUクロック):
- +0.314 ns: 46節と同じ系統。`OOO_FDEC2`の`c_v` → `OOO_FBUF3`の`hj`のリセット、23段、配線83 %。
- +0.484 ns: 発行キューのエントリの有効 → `OOO_CTRL`の`ns_busy`(実行中の非投機µop)、14段、配線88 %。
- +0.497 ns: `c_v` → `OOO_UBTB2`の`pc_q`、21段。
- +0.504 ns: デバッガの状態 → CSRのPMPマスク、28段(CARRY4が15)。
- sysクロック +0.492 ns: CPUのAXIデコーダ → LiteXのFIFOのLUTRAM。

DRCは警告のみ。3つのクリティカル警告は、これまでどおり合成後にしか存在しないネットへの合成時の`create_clock`です。レポートは`LitexSystem/build3/gateware`(リポジトリの外)にあります。

**次**: ボード(50節の手順):
1. 書き込み、34節のとおりBIOSとカードからのLinuxを確かめる。
2. `stress.sh`を始め、`LitexSystem/`から: `ARMED=1 REARM=1 WATCH_S=7200 openocd -f openocd/nexys_jtag_raw.cfg -f scripts/hang_dpc.tcl 2>&1 | tee hang_rec.log`。
3. 最初の止まりで`python3 scripts/rec_decode.py hang_rec.log`。

## 52. ボードの記録器: フラッシュの後に失われるウォークの要求、その修正(2026-12-01)

**実行**(作者、51節のビットストリーム): カードからLinux、`stress.sh`を120分、`hang_dpc.tcl`が`ARMED=1 REARM=1 WATCH_S=7200`で20:45から22:45まで見張り(`hang_rec.log`、8 MB)。
- 記録器は新しい中身で87回凍結しました。最初は20:46:57、49節と同じく約1分に1回です。そのうち38回は自然に終わり(`jiffies`が進んだ)、48回はスナップショットの停止要求で終わりました。
- **22:07:54の87回目は終わりませんでした。** 22:08:01からは停止要求がすべて失敗し(`dmstatus`が`allhalted`にならず、抽象コマンドは`cmderr4`)、見張りが終わる22:45まで26秒ごとに続きました。カーネルの`jiffies`は止まったままなので、コンソールの最後の表示がどうであれ、`stress.sh`はもう動いていませんでした。
- スナップショットの`dpc`(停止要求がハートを止めた場所): `update_se` 20回、`__fstate_restore` 14回、`liteuart_interrupt` 7回、ほか4か所が各1〜3回。

**記録器が示したもの**(`rec_decode.py`、新しい`-s`: 吐き出しごとに1行。`-d K`: K番目の吐き出し):
- 87回すべてで、ROBの先頭のいちばん古いロードが待っていて、その履歴はウォークを要求したことを示し(`walk` 1、`answered` 0)、`OOO_PTW`も`OOO_DMISS2`も空いています。それを起こせるものは何も動いていません。
- 新しいリングを持つ86回(吐き出し45は再び有効にした直後、止まりが続いたまま凍結し、リングは空)では、リングに毎回同じ並びがあります:
  1. `flush_all`。ミスしたロードがフィルの後に完了した(`answer Ln fill_done`、`W0[Ln ld try ok]`)3サイクル後で、そのロードのコミットでのリプレイです(リングはメモリ側の出来事でエントリを書くので、コミットそのものはほとんど載りません)。
  2. 平均18サイクル後、最大46サイクル後に、止まるロード(再びフェッチされたもの)がウォークを要求します(`W0[Ln ld try walk]`)。1回または数回。
  3. その後ウォークの終わり(`tlb_done`)は二度と来ず、メモリ側は静かになります。
- 87回目の吐き出し(22:07:54)も同じですが、止まったロードは非投機です(`ns 1`、`ns_busy 1`)。`OOO_TRAP`は非投機のµopが出ていないときだけ割り込みや停止要求を受けるので、停止要求はロードを待ち、ロードは出来事を待つ、リセットでしか終わらないデッドロックになりました。

**原因**(`OOO_PTW`、`OOO_LSU4`):
- ウォークは1度に1つです。ウォーカーが忙しいときの要求は捨てられ、要求元は出来事を待ちます(コメントには「ウォークの終わりは出来事」とある)。しかし出来事になるのは答え、`tlb_done`だけでした。
- フラッシュはウォークを取り消します(`cancel`)。そのエントリの読み出しが出ていれば、ウォーカーは`S_DROP`でそれを待ち、**答えなしで**、つまり出来事なしで空きに戻ります。ボードではその読み出しはDDR3へのD$ミスで、ミスハンドラのほかの仕事の後ろにあるため、`S_DROP`は数十サイクル続きます。
- フラッシュはロードも再フェッチに戻しています。ロードはその数十サイクルのうちに同じウォークを要求し、捨てられて待ちます。メモリ側にほかに何も起きなければ(S-mode、割り込みはマスク、先頭はまさにこのロードを待っている)、割り込みか停止要求がフラッシュするまで待ち続けます。43節からの止まりはすべてこれでした。短いものは割り込みが終わらせ(`jiffies`が進む)、ほかは停止要求が終わらせ、ロードが非投機のときは何も終わらせられませんでした。

**修正**(ロジックはRTL 2行):
- `OOO_PTW`: 新しい出力`ended`(フリップフロップ)。ウォーカーが答えなしで空きに戻った(`S_REQ`、読み出しの戻った`S_WAIT`、`S_DONE`で取り消し。`S_DROP`の読み出しが戻った)。
- `OOO_CORE`: `OOO_LSU4`の`tlb_done`入力を`w_done || w_ended`に。`OOO_LSU4`でこの入力は出来事としてだけ使われる(DTLBは`tlb_we`で書かれ、要求元は`done_v`が示す)ので、ウォーカーが空いた1サイクル後に、待っているµopはすべてもう一度試されます。

**記録器とその道具**:
- `OOO_REC`: MCYCは凍結中も先頭の移動を追う(`mlive`)ので、再び有効にした直後の凍結でも止まりの本当の始まりがわかります(吐き出し45は12秒と表示していた)。
- `hang_dpc.tcl`: 停止要求が失敗したらそう表示し(`NOT halted ...: the hart cannot be stopped (a reset is needed)`)、レジスタを読みません。
- `rec_decode.py`: `-s`と`-d K`(上記)。

**シミュレーションで**(`SIM/STRESS`は約24億サイクル滞りなしでした):
- `tb_STRESS`がその性質そのものを検査するようにしました: 要求が捨てられた後、ウォーカーが答えなしで空きに戻ったら、そのサイクルか次のサイクルにLSUへの出来事がなければならない。**HEADのRTLは試したすべてのシードで、83万サイクル以内にこれに違反しました**(`PROG=vm`のシード41、42、71: 各1回の失われた出来事。下の`PROG=walk`: 28万サイクルで6回と3回)。ベンチではいつもすぐ後にほかの何か(別のロードのフィル、ストアのデータ)が来てロードを救ったので、止まりませんでした。ボードでは何も来ませんでした。
- `PROG=walk`(新規、`walk.c`、`walk.S`): S-modeで、ウォークの最下位のエントリをD$とL2から追い出し、乗算の鎖でタイミングを決めたフラッシュをウォークにかぶせる。修正版では2Mサイクルで、要求が捨てられた後の答えなしのウォークの終わりが4,568回と4,571回、出来事なしは0回。
- `tb_ptw`: `ended`を毎サイクル、ウォーカーの状態と照合(終わり1,036回、取り消しと同数、不一致なし)。
- 回帰テスト: すべてPASS:
  - 設計全体の`verilator -Wall`: HEADと同じ36行。
  - `run_core` 14セット、3,277実行。全状態ゼロで**7セットすべてHEADと同一**。CoreMarkの計測区間は不変(1,212,298 / 1,275,571サイクル)。
  - Linuxの`poweroff`までの起動: 138,226,045サイクル。
  - `SIM/STRESS`: `PROG=vm` 8シード(各20Mサイクル: 要求が捨てられた後の答えなしのウォークの終わり56,403回、すべて出来事あり)、M-modeのプログラム8シード、DMAありの`PROG=walk` 4シード(5Mサイクル: 55,171回、すべて出来事あり)、50節と同じ`REC_TH=8`。
  - `tb_ptw`、`SIM/TOP`、両方のトップでのOpenOCD(64 + 64)、`SIM/L2` 6中6、BIOSはHEADと同じサイクル3,391,542。

**次**: この修正での7回目のVivado実行。その後、`hang_dpc.tcl`で見張りながら、もう一度ボードで120分のストレステスト。止まりがなければ、それがゲートS3の実行です。

## 53. 修正を入れた7回目の実行: 最後の段でタイミングを満たした(2026-12-02)

作者が52節の修正を入れた`build3`を実行しました(Vivado 2025.1、ほかは51節と同じ)。**配線まで終わり、タイミング制約はすべて満たしました**が、満たしたのは配線後の`phys_opt_design`の後です。ビットストリームのmd5は`669a9246...`。まだボードには載せていません。

| | 51節(6回目) | **今回(7回目)** |
| --- | --- | --- |
| CPUクロック(50 MHz)WNS / TNS | +0.314 / 0 | **+0.016 / 0** |
| sys 100 MHz WNS | +0.492 | +0.048 |
| WHS(全体) | +0.006 | +0.016 |
| 配置後 / その`phys_opt_design`後 | −0.467 / +0.075 | −0.793 / +0.084 |
| 配線(`route_design`) | 2時間16分 | **8時間00分** |
| 配線後 / 配線後の`phys_opt_design`後 | +0.314 / +0.314 | **−0.398 / +0.016** |
| 開始からビットストリームまで | 2時間59分 | 11時間51分(コマンド自体の時間は8時間41分) |
| LUT / スライス | 115,666 / 95.5 % | 115,670 / 94.9 % |
| フリップフロップ | 36,143 | 36,253 |
| MUXF7 / MUXF8 | 96 / 24 | 96 / 24 |

**配置後の修正の規模**: 6回目よりLUTが4個多いだけです。`OOO_PTW`は572 LUTと124フリップフロップ、`OOO_REC`は332 LUTと743フリップフロップ(`mlive`で+32)。

**配線の経過**:
1. 配線の1回目は、これまでと同じ混雑(レベル4、Route 35-447)で5時間39分かかり、−0.553 nsで終わりました。
2. `AggressiveExplore`の差分配置と2回目の配線(2時間19分、ここでも混雑)は−0.398 nsで終わりました。配線はクリティカル警告を出しています(Route 35-39: タイミング未達)。
3. その後、配線後の`phys_opt_design -directive AggressiveExplore`が3分で閉じました。変更は4か所です: `OOO_FBUF3`の`hj`レジスタを置き直し、`OOO_FBUF3`の`sn` / `rem` / `n1`と`OOO_BUSY`の`busy[21]`をつなぎ直しました。結果は+0.016 nsです。

タイミング解析ではすべての制約を満たしているので、ボードには使えます。ただし余裕はこれまでで最も薄く、LUT 4個の変更で実行時間は4倍になりました。スライスが95 %に達し、配線の結果はRTLの変更よりも実行ごとのばらつきで大きく変わるようになっています。これ以上RTLに何かを足すと、そのたびに何時間もの実行や、満たさない実行になるおそれがあります。

**いまの最悪パス**(CPUクロック):
- +0.016 ns: I$の応答データ → `OOO_FBUF3`の`hj`のリセット、20段、配線85 %。51節と同じく46節の系統です。
- +0.024 ns: 発行キューのエントリの`rq` → `OOO_BUSY`のビジービット。
- +0.053 ns: `OOO_LSU4`のポート1の書き込み先 → `OOO_FPRF`のバンクのLUTRAMの書き込みアドレス。
- +0.056 ns: LiteXのAXIクロック乗り換え(書き込みアドレス) → そのFIFOのLUTRAM。
- sysクロック +0.048 ns: LiteXのバスハンドラのカウンタ → FIFOのLUTRAMのデータ。

クリティカル警告は、phys_optが解消した配線の1つのほかに、これまでと同じ合成の`create_clock`の3つです。レポートは`LitexSystem/build3/gateware`にあります(リポジトリの外)。今回のビットストリームとレポートは`run7/`に、6回目のものは`run6/`に写してあります。

**次**: このビットストリームで、50節の手順どおりボードへ:
1. 書き込み、34節のとおりBIOSとカードからのLinuxを確認する。
2. `stress.sh`を起動し、`LitexSystem/`から`ARMED=1 REARM=1 WATCH_S=7200 openocd -f openocd/nexys_jtag_raw.cfg -f scripts/hang_dpc.tcl 2>&1 | tee hang_rec.log`。
3. 修正が効いていれば、次のようになります:
   - 記録器は一度も凍結しない(`REC FROZEN`の行が出ない。ロードかストアがROBの先頭に2^16サイクルいることは、普通の動作では起きないはず)。
   - `jiffies`が毎秒進む。
   - `stress.sh`が`=== PASS ===`で終わる。
   これがゲートS3のストレステストです。凍結したら、`python3 scripts/rec_decode.py -s hang_rec.log`で一覧を、`-d K`でK番目の吐き出しを見ます。

## 54. ゲートS3通過: 止まりのない120分のストレステスト、ステップ3.4完了(2026-12-02)

**実行**(作者、53節のビットストリーム、md5 `669a9246...`):
- 41節のとおりカードからLinux。
- `STRESS_SD=/mnt/sd/stress.d sh /root/stress.sh 192.168.0.42 120`。
- `hang_dpc.tcl`が`ARMED=1 REARM=1 WATCH_S=7200`で15:36:07から17:36:06まで見張り(`hang_rec.log`)。

**`stress.sh`: `=== PASS ===`**:

| ワーカー | 49節(5回目、止まり34回) | **今回** |
| --- | --- | --- |
| mem(`/tmp`に64 MBを書いて検査) | 184 / 184 | **268 / 268** |
| sd(カードに2 MBを書いて読み戻す) | 314 / 314 | **479 / 479** |
| net(TFTPで`Image`、md5を検査) | 38 / 40 | **56 / 56** |
| 問題らしい新しいカーネルメッセージ | なし | **なし** |

- 乱数生成器は245秒で準備できました(`crng init done`)。これまでと同じです。
- 実行は稼働時間で2時間04分、10分ごとの行は各65〜70回でした。
- 回数は49節より、mem 46 %、sd 53 %、net 47 %多くなっています。49節は止まりで多くの時間を失っていました。

**見張り**(ログ全体を確認):
- 7,076サンプル、ほぼ1秒に1回(`mtime`で1.009〜1.098秒間隔、抜けなし)。
- **`jiffies`は毎サンプル進みました**。各101〜110、合計で`mtime`の7,199.0秒に719,902。100.0 Hz、ちょうど`HZ`です。
- **記録器は一度も凍結しませんでした**: `REC`の行も、スナップショットも、停止要求もありません。2時間のあいだ、ロードやストアがROBの先頭に2^16サイクルいたことは一度もありません。52節の実行では81分に87回ありました。
- 52節の修正をボードで確認できました。

**ゲートS3通過**(STRATEGY 3.4: `-O2`が7.8以上、ストレステストPASS):
- **CoreMark**: ボードのLinuxで8.189 CoreMark/MHz(42節)。32節のビットストリームでの測定です。その後の45節と52節の修正で、シミュレーションのCoreMarkの計測区間(1,212,298 / 1,275,571サイクル)は変わっていないので、コアは同じサイクル数でCoreMarkを実行します。このビットストリームでは測り直していません。
- **ストレステスト**: 上のとおりPASS。
- これでステップ3.4は完了です。
- ステップ3.3(2つ目のパーティションのDebian 13、ボード上のgcc)は残っています。CoreMarkは代わりにqemu-userでDebianのgccを使ってビルドしました(42節)。

**通過したビットストリーム**: `669a9246...`。レポートとともに`LitexSystem/build3/gateware/run7/`(リポジトリの外)に保存しています。

## 55. ゲートS3のビットストリームでCoreMarkを再測定: 8.187 CoreMark/MHz(2026-12-02)

54節では、ゲートS3のCoreMarkに42節の値を使いました。これは32節のビットストリームでの測定です。ゲートの2つの条件を1つのビットストリームで揃えるため、54節のストレステストの直後に、53節のビットストリーム(`669a9246...`)でCoreMarkを測り直しました。

**実行**: 42節の`scripts/coremark_board.py`をそのまま使い、この VM から J13 経由で動かしました(`coremark_board_run7.log`)。
- ボードを`litex>`に戻し、`sdcardboot`でカードからLinuxを起動。
- 各バイナリをTFTPで`/tmp`に取り、静かな状態で実行。
- 最後に`reboot`でBIOSへ。
バイナリは42節と同じものです。TFTPサーバー上のものを`build3/bench`とmd5で照合しました。

| ビルド | Iterations/s | **CoreMark/MHz**(50 MHz) | Ticks(ms) | 42節(32節のビットストリーム) |
| --- | --- | --- | --- | --- |
| `coremark_o2_zbsc`(gcc 14、`-O2`、Zba/Zbb/Zbs/Zicond) | 409.333 | **8.187** | 14,658 | 8.189(14,654) |
| `coremark_sflto_zbsc`(gcc 14、`-O3 ... -flto`) | 440.885 | **8.818** | 13,609 | 8.824(13,600) |
| `coremark_mm2_o2`(mmRISC-2のバイナリ、gcc 13、rv64gc `-O2`) | 336.003 | **6.720** | 17,857 | 6.736(17,816) |

3つとも`Correct operation validated`(seedcrc 0xe9f5、crcfinal 0xa14c)、各6,000回です。`COREMARK BOARD RESULT : PASS`。

**わかること**:
- **1つのビットストリームでゲートS3**: `669a9246...`でCoreMarkは8.187(基準7.8)、ストレステストもPASS(54節)。ゲートはこのビットストリームで閉じました。
- 3つとも42節より、それぞれ0.02 %、0.07 %、0.23 %低い値です。
  - シミュレーションでは、45節と52節の修正の前後でCoreMarkのサイクル数は同じなので、コアが遅くなったのではありません。
  - 差は実行ごとの条件によるものです: 実行中のカーネルのタイマー割り込み、ページがキャッシュのどこに載るか、POSIX版のミリ秒の時計(13.6〜17.9秒のうち4〜41 ms)。
  - 同じビットストリームで実行を重ねたときのばらつきは測っていません。
- シミュレーションの8.249に対しては−0.75 %です。

## 56. -O2と-O3のCoreMarkとDhrystoneを、ボードで手で走らせる: 準備(2026-12-02)

作者は、ボードでCoreMarkとDhrystoneを`-O2`と`-O3`で走らせ、その表示を自分で見たいとのことです。

**ビルド**: **`software/bench/build_bench.sh`**(新規)が4つのバイナリを`build3/bench/`に作ります:
- `coremark_o2`、`coremark_o3`: EEMBCのCoreMark。POSIX版をそのまま使います(`ITERATIONS=0`)。
- `dhrystone_o2`、`dhrystone_o3`: riscv-testsのDhrystone 2.2。mmRISC-2の`software/bench/Makefile`と同じ作り方です:
  - タイマーはマイクロ秒単位の`CLOCK_MONOTONIC`で、表示はLinuxの関数を使います(**`software/bench/dhry_shim.c`**、mmRISC-2のものをそのまま)。最初に出る「Using rdcycle()」はソースに書かれた文字列です。
  - 2秒未満の実行は、回数を10倍にしてやり直します。
  - 規則どおり2つのファイルを別々にコンパイルし、`-flto`は使いません。
- 4つとも42節と同じコンパイラとmarchです: qemu-user上のDebian 13のgcc 14.2、静的リンク、`-march=rv64imafdc_zicsr_zifencei_zba_zbb_zbs_zicond`。`-O2`と`-O3`はそれだけで、ほかの最適化オプションは付けていません。
- `coremark_o2`は、42節の`coremark_o2_zbsc`とバイト単位で同じものになります(md5 `46b62c2f...`)。
- スクリプトは各バイナリをqemu-userで1回ずつ走らせて確認します: CoreMarkは検証を通ること、Dhrystoneは結果と検査値を出すこと。4つとも通りました。

**ボードで**: **`software/bench/bench3.sh`**(新規、BusyBoxの`ash`):
- TFTPサーバーの`mm3/`から4つを`/tmp/bench3`(RAM)に取ってきます。
- 順に実行し、それぞれの出力をすべてコンソールに表示します(`/tmp/bench3.log`にも残します)。
- 最後に、50 MHzでのCoreMark/MHzとDMIPS/MHz(1 DMIPS = 毎秒1,757 Dhrystone)をまとめて表示します。
- 全部で約2分です。

まだボードでは走らせていません。TFTPサーバーへはsudoで置きます(作者):
```bash
sudo cp LitexSystem/build3/bench/{coremark_o2,coremark_o3,dhrystone_o2,dhrystone_o3} LitexSystem/software/bench/bench3.sh /srv/tftp/mm3/
sudo chmod 644 /srv/tftp/mm3/{coremark_o2,coremark_o3,dhrystone_o2,dhrystone_o3,bench3.sh}
```
その後、ボードのLinuxのシェルで:
```
cd /tmp && tftp -g -r mm3/bench3.sh 192.168.0.42 && sh bench3.sh 192.168.0.42
```
1つずつ手で走らせることもできます。例: `tftp -g -r mm3/dhrystone_o3 192.168.0.42 && chmod 755 dhrystone_o3 && ./dhrystone_o3`。

## 57. ボードでの-O2 / -O3のCoreMarkとDhrystone。-O3のCoreMarkが低い理由: コードの配置(2026-12-02)

**実行**(作者、56節の`bench3.sh`、ゲートS3のビットストリーム`669a9246...`):

| ビルド | CoreMark/MHz | Dhrystone(毎秒) | DMIPS/MHz |
| --- | --- | --- | --- |
| `-O2` | **8.188**(409.389回/秒、検証済み) | 328,934 | **3.744** |
| `-O3` | **7.781**(389.055回/秒、検証済み) | 413,333 | **4.705** |

- `-O2`のCoreMarkは3回とも同じです: 8.189(42節)、8.187(55節)、8.188。ボードでの実行ごとのばらつきは約0.02 %なので、`-O3`が5.0 %低いのは雑音ではありません。
- Dhrystoneは`-O3`で26 %速くなります。主に、規則で認められている各ファイル内の手続きのインライン化によるものです。

**`-O3`のCoreMarkが低い理由**

1. **`-O3`は命令を多く実行しているわけではありません。**
   - Spike(`Plan/icount`、ベアメタル版、同じコンパイラとmarch)では、1回あたり`-O3`が296,881命令、`-O2`が311,890命令で、4.8 %少なくなっています。
   - ボードの`-O3`バイナリのCoreMarkの計測対象の関数は、ベアメタルの`-O3`ビルドとサイズがまったく同じです。違うのはアドレスだけです。
   - つまり損失は命令数ではなく、1サイクルあたりの命令数の側にあります。
2. **シミュレーションも同じ向きを示しますが、差は小さくなります。** ボードのメモリレイテンシの`OOO_CPU`で、ベアメタルの配置のまま:
   - `-O2`: 1,212,298サイクル(8.249)、10回で分岐予測ミス4,961回。
   - `-O3`: 1,233,101サイクル(8.110、1.7 %遅い)、予測ミス6,007回。
3. **コードの配置でCoreMarkが3.4 %動きます**(**`Plan/icount/pad.sh`**、新規): 同じオブジェクトを、コード全体を0〜30バイト(と1,980、3,000バイト)ずらしてリンクし、各ビルド18通りの配置で測りました。

   | ビルド | 計測区間(サイクル) | CoreMark/MHz | 予測ミス(10回) |
   | --- | --- | --- | --- |
   | `-O2` | 1,205,525〜1,246,832(平均1,224,041) | 8.020〜8.295 | 4,810〜7,421(平均5,904) |
   | `-O3` | 1,212,768〜1,254,583(平均1,234,520) | 7.971〜8.246 | 4,933〜7,659(平均6,321) |

   - サイクル数は予測ミスの数に従って動きます。
   - フロントエンドは32バイトのブロック単位で予測します(`Doc/UARCH_J.md`): uBTBはブロックの次のブロックを出し、TAGEはブロック内の1番目、2番目、3番目の条件分岐のカウンタを持ちます。どの分岐が同じブロックに入り、何番目になるかは、コードがどこに置かれるかで決まります。
   - 配置で平均すると、`-O3`は`-O2`より0.9 %遅いだけです。命令数で得た4.8 %を、7 %多い予測ミスで失っています。
4. **ボードの配置**(**`Plan/icount/place.sh`**、新規): CoreMarkのファイルの各関数を、ボードのバイナリでのアドレス + 0x8000_0000に置きました。
   - `-O3`は全関数を正確なアドレスに置けました: 1,261,753サイクル、**7.925**(ボードは7.781)、予測ミス7,277回。ずらした配置のどれよりも低く、ボードの`-O3`は悪い配置に当たっています。
   - `-O2`は正確には写せません: ここでは`core_bench_list`が6バイト長くなるため、その後の関数が6〜8バイト後ろにずれます。結果は8.003(ボードは8.188)で、写しが近くないため、これ以上は言えません。
   - `-O3`で残る1.8 %は再現できていません。考えられるのは0x8000_0000より上のアドレスビット(Linuxのバイナリは0x1_0000、シミュレーションは0x8001_0000)と、Linux自身の動きですが、確かめていません。

**意味すること**:
- このコアのCoreMark/MHzは、1つのビルドでもコードの置き場所で約±1.7 %動きます。ボードの`-O2`ビルドは良い場所に、`-O3`ビルドは悪い場所に当たったため、平均0.9 %の差が5 %になりました。
- ゲートの数値(8.188)は良い場所に当たっていますが、測ったどの配置でも7.8を上回っています(最低7.971)。
- ビルド同士(コンパイラオプションなど)を比べるときは、1つずつのバイナリではなく、いくつかの配置で比べる必要があります。

## 58. このコアのCoreMarkの公式値: 8.188(-O2)と8.815(-O3 + 最適化)(2026-12-02)

作者が、ゲートS3のビットストリーム(`669a9246...`)で、カードから起動したLinux上で42節の`coremark_sflto_zbsc`を手で走らせ、**その結果をこのコアの`-O3`(+ 最適化)のCoreMarkの公式値にしました**:

```
CoreMark Size    : 666
Total ticks      : 13613
Total time (secs): 13.613000
Iterations/Sec   : 440.755161
Iterations       : 6000
Compiler version : GCC14.2.0
seedcrc          : 0xe9f5
[0]crclist       : 0xe714
[0]crcmatrix     : 0x1fd7
[0]crcstate      : 0x8e3a
[0]crcfinal      : 0xa14c
Correct operation validated. See README.md for run and reporting rules.
```

| ビルド(gcc 14.2、`-march=rv64imafdc_zicsr_zifencei_zba_zbb_zbs_zicond`、静的リンク) | **CoreMark/MHz**(50 MHz) | ボードでの実行 |
| --- | --- | --- |
| `-O2` | **8.188** | 8.189(42節)、8.187(55節)、8.188(57節) |
| **`-O3 -funroll-all-loops -finline-functions --param max-inline-insns-auto=20 -falign-functions=4 -falign-jumps=4 -falign-loops=4 -flto`** | **8.815**(440.755回/秒) | 8.824(42節)、8.818(55節)、8.815(今回) |

- `-O2`の値は57節の実行で、同じビットストリームでの`-O2`の公式値です。`-O2`の3回は0.02 %以内、このビルドの3回は0.10 %以内で一致しています。
- このビルドはSpikeで1回あたり280,958命令で、`-O2`の311,890命令より9.9 %少なくなります(`Plan/icount`)。主にループ展開と、ファイルをまたぐインライン化(`-flto`)によるものです。
- CoreMarkの規則は、結果とともにコンパイルオプションを報告することを求めています。バイナリ自身が`CoreMark 1.0 : ...`の行でそれを表示します。
- 57節で見たとおり、1つのビルドでもコードの置き場所で約±1.7 %動きます。この値は1つの配置、つまりボードのバイナリでの値です。

`README_J.md`に両方の値を載せました(実機、2026-12-02)。

## 59. ステップ3.3: カードの第2パーティションにDebian 13、準備(2026-12-02)

mmRISC-2は、この同じカーネル(`Image`、7.2.0-rc2)とOpenSBIで、カードの第2パーティションからDebian 13を動かしていました(mmRISC-2の`LitexSystem/docs/DEBIAN_J.md`)。mmRISC-3はその構成をそのまま使います。

**ツリー**: **`scripts/build_debian.sh`**(新規)は、mmRISC-2のスクリプトのホスト名を`mmrisc3`にし、tarballを別の名前にしたものです。
- `mmdebstrap`でDebian 13(trixie)riscv64を作ります。rootは不要で、パッケージのスクリプトはqemu-userで動かします。
- sysvinit、`ttyLXU0`の`getty`(シリアルコンソールではrootにパスワードなし)、DHCPの`eth0`、時計用のchrony、初回起動時に作る512 MBのスワップファイル。
- gcc 14.2、make、gdb、git、strace、OpenSSH、busybox。
- ここで6分で作りました: `~/mmlitex_build/debian-riscv64-mm3.tar`、1,029,926,400バイト、Debian 13.8。ツリーの中のgccがCプログラムをコンパイルし、qemuで実行できることも確認しています。
- そのgccは、このプロジェクトのCoreMarkの値をビルドしたものと同じ、Debianのgcc-14 14.2.0-19です。

**書き込み**: **`scripts/sd_debian.sh`**(新規、mmRISC-2のものをこのtarballで)が第2パーティションを消し、所有者付きでツリーを展開します。sudoが必要で、カードはこのVMにつないだリーダーに入れます。
- 第2パーティションには今、別のディストリビューションの残り(`usr`、`var`: 4.7 GB中3.7 GB、41節)があります。作者は39節で上書きを選んでいるので、これは消します。
- 第1パーティションのBusyBoxのファイル(`Image`、`fw_jump_initrd.bin`、`initrd.cpio.gz`)は残し、`boot.json`だけを替えます。替えるファイルは**`build3/linux/sdcard_debian/`**(`build_linux.sh`に追加)の3つです:
  - `fw_jump.bin`: デバイスツリーに`root=/dev/mmcblk0p2`を持つOpenSBI。
  - `boot.json`: `Image`と`fw_jump.bin`。
  - `boot_initrd.json`: BusyBoxのカードの`boot.json`。これを`boot.json`に上書きすれば戻せます。
- 第1パーティションはMacから書きます(このVMから書いたFATはmacOSに戻されることがある: mmRISC-2の`software/boot/README_J.md`)。第2パーティション(ext4)はこのVMから書きます。

**ボードでのCoreMarkのビルド**(このステップの完了条件): **`software/bench/coremark_onboard.sh`**(新規)。
- EEMBCのCoreMarkをcloneし、ホストがビルドしているコミット`d5fad6b`に合わせます。
- 58節の2つの公式ビルドを、ホストとまったく同じオプションでビルドし、md5を表示してから、それぞれを実行します。
- 同じコンパイラ、ソース、オプションなら同じバイトになります。ここのDebianのルートファイルシステムでこのスクリプトのビルドを走らせると、`46b62c2f...`(`-O2`)と`2e69b5cc...`(`-O3 ... -flto`)になりました。55〜58節で測ったバイナリと同じです。つまりボードでもmd5が一致すれば、ボードのgccが測ったCoreMarkそのものを作ったことになります。

**手順**(作者):
1. ボードの電源を切り、カードを抜きます。
2. このVMで: カードをUSBリーダーに入れ、リーダーをVMにつなぎます。
   - 第2パーティションのマウント先を探します: `lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT`(ext4、約4.7 GB)。
   - 書き込みます: `sudo ./LitexSystem/scripts/sd_debian.sh <マウント先>`で、`y`と答えます。数分かかります。
   - 確認: `ls -l <マウント先>/sbin/init <マウント先>/usr/bin/gcc`。
   - その後`sync`し、両方のパーティションを`sudo umount`して、リーダーをVMから外します。
3. Macで: `/Volumes/<名前>`としてマウントされたカードの第1パーティション(39節と同じ)に:
   ```
   cp ~/Documents/CQ/RISCV/mmRISC/mmRISC-3/LitexSystem/build3/linux/sdcard_debian/* /Volumes/<名前>/ && sync
   ```
   その後カードを取り出します。
4. 手順6のため、このVMで: `sudo cp LitexSystem/software/bench/coremark_onboard.sh /srv/tftp/mm3/ && sudo chmod 644 /srv/tftp/mm3/coremark_onboard.sh`。
5. カードをボードに入れ、Ethernetをつなぎ、電源を入れて、`litex>`で`sdcardboot`。
   - ログインは約3分後に出ます(DHCPが`crng init done`を待つため)。
   - `root`でログインし、`cat /etc/debian_version`、`free -m`、`gcc --version`、`date`(chronyが時計を合わせる)で確認します。
6. ボードでCoreMark:
   ```
   busybox tftp -g -r mm3/coremark_onboard.sh 192.168.0.42 && sh coremark_onboard.sh
   ```
   `git clone`のためにインターネットが必要です。

まだ実施していません。カードには何も書いていません。

## 60. ステップ3.3完了: ボードでDebian 13、そこでCoreMarkをビルド。スコアが低い理由(2026-12-02)

**mmRISC-3でDebian 13が動きました**(作者、59節の手順、ゲートS3のビットストリーム):
- `Debian GNU/Linux 13 mmrisc3 ttyLXU0`、`root`でログイン。`DEBIAN_VERSION_FULL=13.8`。
- `/proc/cpuinfo`: `uarch mmrisc,mmrisc-3`、`mmu sv39`。
- `free -m`: メモリ488 MB、スワップ511 MB。`gcc version 14.2.0 (Debian 14.2.0-19)`。
- chronyが時計を合わせました(`Wed Dec 2 11:32:16 UTC 2026`)。

**ボードでCoreMarkをビルド**(`coremark_onboard.sh`):
- ボードのEthernetでGitHubから`git clone`。
- ボードのgccで、50 MHzで`-O2`は202秒、`-O3 ... -flto`は283秒でビルドできました。
- どちらも検証を通りました(crcfinal 0xa14c)。
- **ステップ3.3の完了条件を満たしたので、ステップ3.3は完了です。** これで`Doc/STRATEGY_J.md` 5章のすべてのステップが完了しました。

| ビルド | md5 | Iterations/s | CoreMark/MHz | 測ったビルド(BusyBoxのroot、58節) |
| --- | --- | --- | --- | --- |
| `-O2` | `b7365cd4...` | 404.476 | 8.090 | 8.188(`46b62c2f...`) |
| `-O3 ... -flto` | `198a2cae...` | 424.929 | 8.499 | 8.815(`2e69b5cc...`) |

**md5が違う理由**
- バイナリは静的リンクなので、Cライブラリも一緒に入ります。
- ボードのツリーのglibcは2.41-12+deb13u5です。測ったバイナリを作った、このVMの古いDebianのルートファイルシステムは+deb13u4です。gcc(14.2.0-19)とbinutils(2.44-3)はどちらも同じです。
- tarballから展開したボードのツリー(`~/mmlitex_build/debian-mm3-root`)の中で、ここでスクリプトのビルドを走らせると`b7365cd4...`と`198a2cae...`になり、ボードのバイトと完全に一致しました。つまりボードのgccは、このVMのgccと同じ仕事をしています。
- `coremark_onboard.sh`には、このmd5を書くようにしました。

**スコアが低い理由: コードではありません**
- ボードでビルドしたバイナリと測ったバイナリでは、CoreMarkの関数はすべて同じアドレス、同じサイズです。`.data`、`.bss`、`_end`(ヒープの始まり)も同じです。
- 動いたのはglibc自身のコードだけです: `-O2`では`memset`、`malloc`、`clock_gettime`が約30バイト、`-O3 ... -flto`では何も動いていません。
- したがって57節のコードの配置では説明できません。それなのに`-O3 ... -flto`のビルドは3.6 %遅くなっています。

**違うのはシステムです**
- CoreMarkのPOSIX版は`clock_gettime(CLOCK_REALTIME)`で時間を測ります(`posix/core_portme.c`)。
- Debianでは、chronyがこの時計をNTPに合わせ続けます。起動時に一度時刻を飛ばしたあと、残りのずれは時計の進む速さを変えて少しずつ詰めます。chronyの既定では最大8.3 %です。
- BusyBoxのrootはNTPのクライアントを動かしていません。
- chronyが追いつかせている間に時計が速く進むと、CoreMarkの14秒が長く見えます: ticksは14,834対14,654(+1.2 %)、14,120対13,609(+3.8 %)でした。
- **これは仮説で、まだ確かめていません。** ボードでの確認:
  ```
  chronyc tracking                       # 時計のずれと、詰めている速さ
  /etc/init.d/chrony stop
  cd ~/coremark && ./coremark_o2 && ./coremark_sflto
  busybox tftp -g -r mm3/coremark_o2_zbsc 192.168.0.42 && chmod 755 coremark_o2_zbsc && ./coremark_o2_zbsc
  /etc/init.d/chrony start
  ```
  chronyを止めれば、ボードでビルドしたものも測ったものも、8.19と8.81に戻るはずです。戻らなければ、次に疑うのはDebian自身のプロセスと、ページがメモリのどこに載るかです。

## 61. chronyを止めたDebianでのCoreMark: -O2は1.2 %低いまま、原因はバイナリではない(2026-12-02)

作者が60節の確認を行いました: chronyを止め、ボードでビルドした2つのバイナリと、測った`-O2`のバイナリ(`coremark_o2_zbsc`、`46b62c2f...`、TFTPで取得)を実行。3つとも検証を通りました(crcfinal 0xa14c)。

| バイナリ(Debian上) | chrony動作中(60節) | **chrony停止** | BusyBoxのroot(公式値、58節) |
| --- | --- | --- | --- |
| ボードでビルドした`-O2`(`b7365cd4...`) | 8.090 | **8.088** | |
| 測った`-O2`(`46b62c2f...`) | | **8.093** | 8.188 |
| ボードでビルドした`-O3 ... -flto`(`198a2cae...`) | 8.499 | **8.786** | 8.815(測った`2e69b5cc...`) |

**わかること**:
1. **glibcの違いは何も損をしていません。** Debian上で、ボードでビルドした`-O2`と測った`-O2`は同じ値です(8.088と8.093。ticksは14,836と14,828)。ボードのgccは、測ったものと同じ速さのCoreMarkを作ります。
2. **chronyで説明できるのは`-O3 ... -flto`の低下で、`-O2`の低下ではありません。**
   - chronyを止めると、`-O3 ... -flto`は8.499から8.786になり、公式値8.815より0.33 %低いだけになりました。
   - `-O2`は動きませんでした(8.090、その後8.088)。
   - 起動から約10分後の最初の実行は、chronyが時計を調整している間に測られた可能性が高く、その実行については60節の仮説が成り立ちます。ただ`chronyc tracking`の数値は取っていないので、データと矛盾しないというだけで、証明はできていません。
3. **Debian上では、まったく同じバイナリでも`-O2`がBusyBoxのrootより1.2 %遅くなります。** chronyを止めても同じで、3回とも同じ値でした(8.090、8.088、8.093)。
   - コード(同じバイト)でも、chronyでもありません。
   - 低下は一様ではなく、`-O2`は1.2 %、`-O3 ... -flto`は0.33 %です。ほかのプロセスがCPU時間を取っているなら、どのビルドもほぼ同じだけ遅くなるはずなので、むしろアドレスに依存した効果に見えます。
   - 候補: スタックとヒープの開始位置(環境変数と起動のしかたで変わる。Debianの環境を持つログインシェルと、スクリプトからのBusyBoxの`sh`では違う)。ページが物理メモリのどこに載るか(ここではSDカードのext4から、BusyBoxではRAM上の`/tmp`から実行)。
   - 確かめていません。ボードでの簡単な確認: `env -i ./coremark_o2_zbsc`と、`cp coremark_o2_zbsc /tmp && cd /tmp`したあとの同じもの。

**公式値は58節のまま**です(BusyBoxのroot、静かな最小のシステム)。Debian上では、chronyを止めて8.09(`-O2`)と8.79(`-O3 ... -flto`)。Debian上のベンチマークは、chronyを止めるか、起動から十分時間がたってから走らせるのがよいです。

## 62. Debianでの-O2の差: 環境変数でも、実行する場所でもない(2026-12-02)

作者が、chronyを止めたDebianで61節の確認を行いました。バイナリはどれも測った`coremark_o2_zbsc`です。
- `randomize_va_space`は1: スタック、`mmap`、vDSOはランダム化され、ヒープの開始位置(`brk`)はランダム化されない設定です。
- ログインシェルの環境変数は217バイトです。

| 実行する場所 | 環境変数 | Iterations/s | CoreMark/MHz |
| --- | --- | --- | --- |
| `~/coremark`(カードのext4) | ログインシェルのまま | 404.913 | 8.098 |
| `~/coremark` | なし(`env -i`) | 404.995 | 8.100 |
| `/tmp`(tmpfs、RAM上) | ログインシェルのまま | 405.159 | 8.103 |
| `/tmp` | なし | 404.886 | 8.098 |

- 4つは0.07 %以内で一致し、61節の8.088 / 8.093とも一致します。環境変数(つまりスタックの開始位置)も、バイナリを実行するファイルシステムも、何も変えていません。
- スタックは実行のたびにランダム化され、物理ページも毎回違います。それでも値が一致するので、ここでのCoreMarkは、スタックやページがどこに載るかに左右されていません。
- したがって、BusyBoxのroot(8.188、−1.1 %)との差は、バイナリやそのアドレスではなく、動いているシステムの側にあります。

**BusyBoxでの実行の様子**(`coremark_board_run7.log`、3つの実行後の`/proc/interrupts`、稼働約87秒):
- タイマー8,527回(毎秒約100回、`HZ`)、liteuart 6,134回(スクリプトが操作するコンソール)、eth0 7,288回(TFTPのダウンロード)、SDカード4回。
- タスク54個、NTPのクライアントなし、スワップなし。

Debianでは、initの`getty`、`sshd`、`dhclient`、chronyd(ここでは停止)と、511 MBのスワップファイルが少し多く動いています。その分は小さいはずですが、測っていません。

**残る容疑: カーネルの時計の速さ**
- chronyは`adjtimex`(カーネルの`tick`と`freq`)を通して時計を調整します。
- chronydが調整の途中で止まったり、大きな周波数補正を設定していたりすると、chronydが終わったあとも、カーネルはその速さで`CLOCK_REALTIME`を進め続けるかもしれません。そうなると、それ以降の実行はどれも一様に遅く(または速く)見えます。chronyを止めてからの`-O2`は、どの実行も1.1 %低くなっています。
- Debianのbusyboxには`adjtimex`があるので、ボードでの確認:
  ```
  busybox adjtimex                      # tickが10000、freqが0なら時計は調整されていない
  busybox adjtimex -t 10000 -f 0        # そうでなければ調整を戻す
  cd /tmp && ./coremark_o2_zbsc | grep Iterations/Sec
  cat /proc/interrupts; ps -e | wc -l
  ```

## 63. Debianでの-O2の差: 時計でもない。次はperf(2026-12-02)

作者が62節の確認を行いました。
- **カーネルの時計は調整されていません。** `busybox adjtimex`: `tick`は10000 µs、`freq.adjust`は156,817、つまり156,817 / 65,536 = **2.4 ppm**で、chronyが残したものです。1.1 %には小さすぎます。
- これを0に戻しても(`adjtimex -t 10000 -f 0`)、`/tmp`の`coremark_o2_zbsc`は404.667回/秒(8.093)で、前と同じでした。
- **割り込みの頻度も高くありません。** 稼働約47分のあと: タイマー282,107回(毎秒約100回、BusyBoxと同じ)、liteuart 40,326回、eth0 4,856回、SDカード31,151回(ルートファイルシステム: clone、ビルド)、タスク60個(BusyBoxは54個)。

ここまで、chronyを止めたDebianで`-O2`は9回の実行で8.088〜8.103、BusyBoxでは8.187〜8.189です:
- バイナリ(glibc)、環境変数、スタックの開始位置、実行するファイルシステム、時計の速さではありません。
- タイマーの頻度でもありません。
残るのは、何かほかのものがCPU時間を取っているか、ユーザーのコード自体がDebianで遅く走っているか(例えばカーネルの処理でキャッシュや予測器が冷えるなど)のどちらかです。

**コアのPMUで数える**: `perf`(mmRISC-2の静的ビルドで、TFTPサーバーに`perf`として置いてある。カーネルには`CONFIG_RISCV_PMU_SBI`があり、`/proc/interrupts`に`riscv-pmu`がある。mmRISC-3にはSmcntrpmfがあるので、ユーザーとカーネルのサイクルを分けて数えられる)。DebianとBusyBoxで同じコマンドを打ちます:
```
cd /tmp && busybox tftp -g -r perf 192.168.0.42 && chmod 755 perf    # BusyBoxでは: tftp -g -r perf 192.168.0.42
./perf stat -e cycles:u,instructions:u,cycles:k,instructions:k ./coremark_o2_zbsc
```
- カードを触らずにBusyBoxで測る方法: `litex>`でまず`eth_dhcp`(これがないとBIOSは固定の192.168.1.50を使い、`netboot`は失敗する)、次に`netboot mm3linux.json`(TFTPのinitramfs、38節)。そのあと`mm3/coremark_o2_zbsc`と`perf`を`/tmp`に取ってきます。
- 読み方:
  - `cycles:u`が両方で同じで、Debianの`cycles:k`が多ければ、ほかの処理が時間を取っています。
  - `instructions:u`が同じなのにDebianで`cycles:u`そのものが多ければ、ユーザーのコードがDebianで遅く走っています。

## 64. DebianとBusyBoxでのperf: 同じ。その間の電源の入れ直し(2026-12-02)

作者が63節の`perf stat`を、まずDebianで、次に`eth_dhcp` + `netboot mm3linux.json`で起動したBusyBox(TFTPのinitramfs、カードは触らない)で走らせました。どちらも測った`coremark_o2_zbsc`で、どちらも検証を通りました。

| | Debian | BusyBox(netboot) |
| --- | --- | --- |
| Iterations/s(CoreMark/MHz) | 397.825(7.957) | 397.430(7.949) |
| Total ticks | 15,082 | 15,097 |
| `cycles:u` + `cycles:k` | 440.6 M + 443.3 M = 883.9 M | 441.9 M + 443.1 M = 885.0 M |
| `instructions:u` + `instructions:k` | 1,113.2 M + 1,113.3 M = 2,226.5 M | 1,115.1 M + 1,118.6 M = 2,233.8 M |
| 1サイクルあたりの命令数 | 2.519 | 2.524 |
| elapsed / user / sys | 17.920 / 17.879 / 0.030秒 | 17.938 / 17.888 / 0.040秒 |

**モードのフィルタが効いていません。**
- `cycles:u`と`cycles:k`はほぼ同じで、2つを足すと実行全体のサイクル数(17.9秒 × 50 MHz = 896 M)になります。
- `instructions:u` + `instructions:k`はプログラム全体の命令数です: CoreMarkの較正の実行を含めて約7,111回 × 311,890 = 2,218 M。
- つまり、各イベントはユーザーとカーネルを分けずにすべてのモードを、時間の半分ずつ数えています(2つの`cycles`イベントがサイクルカウンタを共有して多重化された)。カーネル自身の分(`sys` 0.03秒)は半分よりはるかに小さいはずです。
- なぜ`:u` / `:k`のフィルタが効かないのか(SBI PMUの経路、Smcntrpmf)は、ここでは調べていません。
- それでも合計は実行全体の正しい数です。IPC 2.52は、シミュレーションでのプログラム全体の2.50と合っています。

**perfを動かした状態では、DebianとBusyBoxは同じ速さで走ります**: 回数、サイクル数、1サイクルあたりの命令数とも0.1 %以内。perf自体は、なしの実行に比べてどちらでも約2.8 %の負担です(多重化のタイマー)。

**これで変わること**: 60〜63節の差(Debian 8.09対BusyBox 8.19)は、電源を入れ直したあとの同じセッションで両方を走らせたここでは現れません。55〜58節のBusyBoxの実行とDebianの実行の間に、カードを入れ替えるためボードの電源を切っています(59節の手順1)。
- `scripts/program_nexys_video.tcl`はJTAGでFPGAに書くだけで、フラッシュには書きません。電源を入れ直すと、ビットストリームを書き直さない限り、FPGAはフラッシュの中身を読み込みます。
- Debianとnetbootの実行が以前と違うビットストリームで動いていたなら、それだけで差が出るかもしれません(シミュレーションではコアもキャッシュも同じですが、古いビットストリームのすべてについてわかっているわけではありません)。
- 確認すること:
  - その電源の入れ直しのあと、ビットストリームをJTAGで書き直したか。
  - このセッションのBusyBoxで、perfなしで: `cat /proc/uptime; ./coremark_o2_zbsc | grep Iterations/Sec`。ここで8.19なら差はDebianに、8.09なら電源の入れ直し以降のボードの状態にあります。

## 65. CoreMarkが低かった原因: 決してクリアされないロード待ちテーブルが、それまでに動いたもので埋まる(2026-12-02)

60〜64節では、DebianでCoreMarkが1.1 %低い理由を探してきました。原因はDebianではありませんでした。

**ボードでの確認の順序**(バイナリはどれも測ったもの、ビットストリームはすべてゲートS3の`669a9246...`。`coremark_board.py`に2つのオプションを加えた: `BOOT=net`は、カードを触らずに`eth_dhcp` + `netboot mm3linux.json`でBusyBoxを起動する。`LATE=<s>`は、稼働時間が`<s>`秒を過ぎたらもう一度走らせる):
1. **電源を入れ直したあとのセッションで、perfなしのBusyBox**(作者、64節の問い): 404.858回/秒、**8.097**で、Debianと同じでした。ビットストリームは`669a9246...`で、作者がJTAGで書いたものです。
2. **稼働時間ではありません**(`coremark_board_late.log`): netbootしたBusyBoxで、3つのビルドを稼働31〜49秒で走らせ、664〜699秒でもう一度:
   - `-O2`は8.097、次に8.087。
   - `-O3 ... -flto`は8.789、次に8.785。
   - mmRISC-2のバイナリは6.672、次に6.714。
   - BIOSのDRAMのレベリング(bitslip b02、delays 08 / 09)とメモリの速度(53.0 / 72.7 MiB/s)は、55節の実行と同じです。
3. **起動ファイルでもありません**: TFTPサーバーの`Image`、`fw_jump_initrd.bin`、`initrd.cpio.gz`は、カードのものとmd5が同じです。
4. **FPGAを新しくコンフィグすると元に戻ります**(`coremark_board_fresh.log`): 同じビットストリームをこのVMからJTAGで書き直し、BIOSの自動起動の前で止め、手順2と同じくnetbootしたBusyBoxで:

   | ビルド | 新しいコンフィグ | Debianのあとのセッション(手順1、2) | 55節(新しいコンフィグ、ストレステストのあと) |
   | --- | --- | --- | --- |
   | `-O2` | **8.197** | 8.087〜8.103 | 8.187 |
   | `-O3 ... -flto` | **8.828** | 8.785〜8.789 | 8.818 |
   | mmRISC-2のバイナリ | **6.743** | 6.672 / 6.714 | 6.720 |

   つまり遅い状態はFPGAの中にありました。Linuxの`reboot`(SoCのリセット)では消えず、書き直してはじめて消えました。そしてその状態は、Debian、`git`、2回のgccのビルドを走らせたあとに現れています。

**原因**
- `OOO_CORE`の**ロード待ちテーブル**(ステップ1.5b G3、`Plan/OOC_J.md` 29.50)は、`pc[8:1]`で引く256ビットの表で、タグはありません。
- 古いストアのデータを待たされたロードがコミットされると、そのビットが立ちます。ビットの立ったロードは、以後`OOO_IQ3`で、古いストアすべてのデータを待ちます。
- コメントには「決してクリアしない(1つのプログラムにそういうロードは少ない)」とあります。シミュレーションでの1つのプログラムなら、それで成り立ちます。しかしLinuxが動くボードでは、すべてのプログラムとカーネルがビットを立て、新しいコンフィグ以外にそれを消すものがありません: リセットのない、`initial`値だけを持つLUT RAMです。
- Debianの起動、`git`、gcc(`cc1`は大きい)のあとでは、多くのビットが立っています。`pc[8:1]`がそれと重なるCoreMarkのロードは、必要もないのに古いストアを待つようになります。
- 各ビルドの損は、ホットなロードのうち、どれだけが立ったビットと重なるかで決まります。ここでは1.1 %、0.3 %、0.4 %でした。
- 55節の前の2時間のストレステストは、BusyBoxのわずかなプログラムしか走らせておらず、CoreMarkは全速のままでした。

**影響の大きさ(シミュレーション)**(`OOO_CPU`、ボードのメモリレイテンシ。テーブルの`initial`値を0でなく1にしたRTLの写しで):

| ビルド | テーブル空 | テーブル満杯 | 損 |
| --- | --- | --- | --- |
| `-O2`、計測区間 | 1,212,298サイクル | 1,253,579 | **+3.41 %** |
| `-O2`、実行全体 | 1,259,267 | 1,301,213 | +3.33 % |
| `-O3 ... -flto`、実行全体 | 1,189,635 | 1,230,652 | +3.45 % |

満杯のテーブルはCoreMarkで約3.4 %の損です。ボードのように一部が埋まっていれば、その一部の損になります。ほかのプログラムはもっと損をするかもしれません: CoreMarkのロードだけでなく、ストアの後ろにあるロードがすべて待つからです。

**意味すること**:
- 60〜64節の「Debianは1.1 %遅い」は、このテーブルの状態であって、Debianではありませんでした。Debian、chrony、glibc、環境変数、時計は、どれも無実です。新しいコンフィグなら、Debian自身のプログラムがテーブルを埋めるまでは、Debianでも公式値が出るはずです。
- 公式値(58節: 8.188と8.815)は、BusyBoxのプログラムしか見ていないテーブルで測った値です。新しいコンフィグでは8.197と8.828で、0.15 %以内です。
- **RTLでの修正**は、テーブルを時々クリアして、ビットが役に立つ間だけ生きるようにすることです。
  - 例えば、テーブルへの書き込みがないとき、256サイクルに1エントリずつ0を書くゆっくりした掃除(65,536サイクル、50 MHzで1.3 msで一巡)。カウンタ1つと、LUT RAMの書き込みアドレスとデータのマルチプレクサで済みます。
  - 待つ必要のあるロードは、1回のリプレイで覚え直します。
  - そのためには、回帰テスト、シミュレーションでのCoreMarkの測定(テーブルが途中でクリアされる状態で)、スライス95 %でのVivado実行が必要です。
  - まだ行っていません。作者の判断です。

## 66. ロード待ちテーブルを掃除する、ボードから記録器を外す(2026-12-03)

65節のあとの作者の提案: 50節のデッドロックを探すために入れた止まりの記録器を外し、ロード待ちテーブルをクリアする論理を入れる。

**記録器を外す**(`RTL/CPU/TOP/CPU_TOP.sv`):
- `CPU_TOP`のパラメータ`REC`の既定値を0にしました。コードは残すので、パラメータ1つで記録器を戻せます。
- `build3`が`CPU_TOP`に渡すのは`CLINT_TICK_DIV`、`L2_SIZE`、`RESET_VECTOR`だけで、RTLはパスで読みます。だから何も作り直さずに、次のVivado実行で記録器が外れます。
- 7回目の配置では、`OOO_REC`は**332 LUT、743フリップフロップ、ブロックRAM 1個**でした。これがボードに戻ります。
- 記録器がないと、DMのレジスタ0x70〜0x76は0を返します。`hang_dpc.tcl`はこれを「記録器なし」と読みます(50節)。
- `OOO_CPU`自体の既定値は1のままで、記録器を確かめるベンチも記録器を入れたままです: `SIM/OCD`(`tb_OCD`が`REC`を取り、`REC=0 ./run_ocd.sh top`は7つのレジスタが0を返すことを確かめる)と`SIM/STRESS`(`REC_TH`)。

**ロード待ちテーブルの掃除**(`RTL/CPU/OOO/OOO_CORE/OOO_CORE.sv`、パラメータ`WT_SWEEP`、既定値10):
- `WT_SWEEP` + 8ビットのカウンタを置きます。2^`WT_SWEEP`サイクルごとに256エントリの次の1つを指し、テーブルへの書き込みがないサイクルにそのエントリに0を書きます(書き込みがあれば次の周回まで待つ)。
- 10では1,024サイクルごとに1エントリ、表全体を**262,144サイクル(50 MHzで5.2 ms)**で一巡します。LUT RAMの書き込みポートのアドレスとデータに切り替えが入ります(カウンタと合わせて約20 LUT)。`WT_SWEEP`を0にすると、以前の決してクリアしない表になります。
- 本当にストアを待つ必要のあるロードは、次のやり直しでまたビットを立てます。

**どのくらいの速さで掃除するか**(シミュレーション、ボードのメモリ遅延の`OOO_CPU`、`-mlat 16 -mspread 5`、サイクル数):

| `WT_SWEEP`(一巡の時間) | `-O2`、計測区間 | `-O3 ... -flto`、全体 |
| --- | --- | --- |
| 掃除なし(65節のRTL) | 1,212,298 | 1,189,635 |
| 8(1.3 ms) | 1,211,622(−0.06 %) | 1,196,006(**+0.54 %**) |
| **10(5.2 ms)** | **1,210,515(−0.15 %)** | **1,190,740(+0.09 %)** |
| 12(21 ms) | 1,212,729(+0.04 %) | 1,189,975(+0.03 %) |

- 8では、`-O3 ... -flto`のビルドが待つべきロードを覚え直す回数が多すぎます。やり直し1回の損が、空いたエントリの得を上回ります。10と12では、測れるほどの損はありません。
- 10を選びました。ほかのものが5.2 ms動けば表はきれいになるので、シェルから始めたベンチマークは、それまでに動いたものの影響を受けません。
- **満杯の表から始めると**(`initial`の値を1に。ボードでDebianとgccが動いたあとに当たる): `-O2`の計測区間は1,216,147サイクル(掃除ありの空の表より+0.32 %)、`-O3 ... -flto`の全体は1,197,442(+0.56 %)。掃除がなければ1,253,579と1,230,652(+3.4 %)でした。残る差は最初の一巡、126万サイクルの実行のうちの262,144サイクルの分です。ボードのCoreMarkは約7億サイクル(14秒)走るので、最初の5.2 msは見えません。

**回帰テスト**(`OOO_CPU`は記録器あり、`CPU_TOP`は記録器あり/なしの両方):
- `run_core`: 14セット、3,277本、失敗0。`tb_core`でLinuxが起動。`SIM/TOP` PASS、`SIM/L2` PASS、BIOSは`litex>`に着いてPASS。
- 全状態ゼロで65節のRTLと比べると、セット2と3は同一。セット1、4、5、6、7はサイクル数だけが違う(どちらもすべてPASS)。たとえば`fp-16`は19,024 → 19,071、`rv64ui-p-ld_st`は7,641 → 7,661、CoreMark `-O2`の計測区間は1,212,298 → 1,210,515。
- `SIM/STRESS`: vmのシード41〜48、mのシード71〜78、walkのシード1〜4(500万サイクル)がPASS。`REC_TH=8`: 記録器が1回凍結し、実行はPASS(以前と同じ)。
- `SIM/OCD`: 記録器ありの`OOO_CPU`と`CPU_TOP`は、認証あり/なしとも64項目中64。`REC=0`の`CPU_TOP`は**51項目中51**。
- lint: `REC=0`では65節のRTLと同じ36行。`REC=1`も以前と同じ。

**次**: 8回目のVivado実行(`build3`はそのまま)。そのあとボードで、書き直した直後に公式のCoreMarkの値が出ること、Debianとgccが動いたあとも同じ値が出ることを確かめます。

## 67. 8回目の実行: CoreMarkの公式値8.409(-O2)と9.126(-O3 + 最適化)、gccのあとのDebianでも同じ(2026-12-04)

作者が66節のRTL(待ちテーブルを5.2 msごとに掃除、記録器なし)で`build3`を実行しました。ほかは変えていません。ビットストリームのmd5は`67c3f703...`。

| | 53節(7回目) | **今回(8回目)** |
| --- | --- | --- |
| CPUクロック(50 MHz)のWNS / TNS | +0.016 / 0 | **+0.624 / 0** |
| sys 100 MHzのWNS | +0.048 | +0.080 |
| WHS(全体) | +0.016 | +0.017 |
| 配置後 / その`phys_opt_design`の後 | −0.793 / +0.084 | −0.319 / +0.277 |
| 配線(`route_design`) | 8時間00分 | **2時間28分** |
| 配線後 / 配線後の`phys_opt_design`の後 | −0.398 / +0.016 | +0.080 / +0.080 |
| 開始からビットストリームまで | 11時間51分 | **3時間12分** |
| LUT / スライス | 115,670 / 94.9 % | 115,819 / 95.2 % |
| フリップフロップ | 36,253 | 35,391(−862) |
| ブロックRAMタイル | 314 | 313 |

- 配線そのものでタイミングを満たし、クリティカル警告もありません。最悪のパスは100 MHzのLiteX側に移り、CPU側には0.624 nsの余裕があります。
- フリップフロップとブロックRAMは記録器の分(743と1)だけ減りました。LUTは減らず149増えました。記録器は332 LUTで、掃除は約20 LUT足すだけです。合成と配置は実行ごとに数百LUT動きます。`OOO_CORE`は98,715 LUTです。

**書き直した直後のボード**(`coremark_board_run8.log`): このVMからJTAGで書き、自動起動の前にBIOSで止め、`BOOT=net`でBusyBox:

| ビルド | 65節、書き直した直後(7回目) | **今回、書き直した直後** | |
| --- | --- | --- | --- |
| `-O2`(`46b62c2f...`) | 8.197 | **8.397**(419.874回/秒) | +2.4 % |
| `-O3 ... -flto`(`2e69b5cc...`) | 8.828 | **9.123**(456.170) | +3.3 % |
| mmRISC-2のバイナリ | 6.743 | **6.842**(342.075) | +1.5 % |

6,000回の反復にかかったCoreMarkのticks: 14,639 → 14,290、13,593 → 13,153、17,795 → 17,540。

**時計は正しい**(`coremark_board_clock8.log`): 同じバイナリに反復回数を与え(`0x0 0x0 0x66 6000`、回数の見積もりなし)、このVMでコマンドからCoreMarkの`Total ticks`行までを計りました:
- `-O2`: このVMで14.366秒、CoreMark自身は14.289秒。
- `-O3 ... -flto`: 13.248秒に対し13.170秒。
- 0.077秒はプログラムの読み込みとUARTの分です。タイマーの1秒は1秒で、向上は本物です。
- `-O3 ... -flto`のあとの3回目の`-O2`は415.599(8.312、14.437秒)でした。ほかの`-O2`は419.07〜419.90なので、1回の実行が1 %ほどずれることがあります。512 KBのL2でページがどこに置かれるかによると思われます(未確認)。

**65節の書き直した直後の値より高い理由**: 書き直すと表は空になりますが、シェルがCoreMarkを走らせる前に、Linuxの起動が表の多くを埋めていました。
- シミュレーション(`OOO_CPU`、掃除なしの65節のRTL、`SIM/LINUX`の起動、立ったビットを数える写し): カーネルの起動3,000万サイクル(0.6秒)で256ビット中144ビットが立ち、`/init`を走らせるころ(1億サイクル、2.0秒)に約170、シミュレーションの短いシェルの操作(`uname`、`cat /proc/cpuinfo`、`ls`、`free`)が終わる1億3,800万サイクルで**211(82 %)**。ボードの起動は、CoreMarkの前にもっと多くのこと(ネットワーク、`udhcpc`、`tftp`)をします。
- 65節のとおり、シミュレーションで満杯の表はCoreMarkを3.4 %遅くします。起動でほぼ埋まった表は、ここで見た1.5〜3.3 %を説明します。
- つまり今回より前のボードの値は、公式値(58節: 8.188 / 8.815)も含めて、起動で埋まった表で測ったものでした。掃除があれば、表は5.2 msで起動のことを忘れます。

**gccのあとのDebian**(`coremark_board_deb8.log`): 同じセッションで`litex>`から`sdcardboot`(カードのDebian 13.8)、`coremark_onboard.sh`(gccが2つのビルドを161秒と276秒で作る。md5は60節と同じ)、そのあと測ったバイナリ:

| ビルド | 60節(7回目、Debian) | **今回、gccのあとのDebian** |
| --- | --- | --- |
| 測ったもの `-O2`(`46b62c2f...`) | 8.090(61節で8.088) | **8.382** |
| 測ったもの `-O3 ... -flto`(`2e69b5cc...`) | | **9.052** |
| ボードでビルド `-O2`(`b7365cd4...`) | 8.090 | **8.389** |
| ボードでビルド `-O3 ... -flto`(`198a2cae...`) | 8.499 | **8.923** |

- Debianの起動と2回のgccのあとでも、`-O2`は8.382で、書き直した直後の8.397と0.2 %以内です。表はもう、それまでに動いたものを覚えていません。
- `-O3 ... -flto`はBusyBoxより0.8 %低い(9.123に対し9.052)。ボードでビルドしたものは、測ったものとglibcのコードが違います(60節)。

**意味すること**:
- 60〜65節の問題はボードで直りました。Debian、gcc、実行の順序でCoreMarkが下がることはもうありません。
- この修正は、これまでのボードの値すべてにあった損も取り除きます。58節の公式値(8.188 / 8.815)もその損を含んで測ったものです。
- ボードの値は、シミュレーションの計測区間(`-O2`で8.261、66節)を上回りました。シミュレーションは10回、ボードは6,000回の反復で、ボードのほうが予測器が長く温まるためと思われます(未確認)。

**作者の測定、各5回**(2026-12-04、minicom、上の測定のあとの同じセッション。CoreMark/MHzは50 MHzで):

| | 各回 | 最高 | 中央値 |
| --- | --- | --- | --- |
| BusyBox、測ったもの `-O2`(`coremark_o2_zbsc`) | 8.404、8.407、8.354、**8.409**、8.287 | **8.409**(420.462509) | 8.404 |
| BusyBox、測ったもの `-O3 ... -flto`(`coremark_sflto_zbsc`) | 9.106、**9.126**、9.112、9.116、9.124 | **9.126**(456.308465) | 9.116 |
| Debian、`coremark_o2`(ボードでビルド、`~/coremark`) | 8.256、8.390、8.405、8.396、8.375 | 8.405(420.226923) | 8.390 |
| Debian、`coremark_sflto`(ボードでビルド) | 9.102、8.940、9.117、9.010、9.101 | 9.117(455.857772) | 9.101 |

- BusyBoxの`-O3 ... -flto`のばらつきは0.22 %。BusyBoxの`-O2`とDebianの両方は1.5〜1.9 %ばらつき、いつも上限から下に外れます。ときどき最大2 %失い、上に出ることはありません。物理アドレスで引くL2のどこにページが置かれるかが原因と思われます(未確認)。
- Debianでも、ボードでビルドしたバイナリはBusyBoxの最高値の0.1 %以内に届きます。

**公式値**(作者の決定: ボードで走らせた各ビルドの最高値):

| ビルド(gcc 14.2、`-march=rv64imafdc_zicsr_zifencei_zba_zbb_zbs_zicond`、static) | **CoreMark/MHz**(50 MHz) | 回/秒 |
| --- | --- | --- |
| `-O2`(`46b62c2f...`) | **8.409** | 420.462509 |
| `-O3 -funroll-all-loops -finline-functions --param max-inline-insns-auto=20 -falign-functions=4 -falign-jumps=4 -falign-loops=4 -flto`(`2e69b5cc...`) | **9.126** | 456.308465 |

58節の8.188と8.815に代わるもので、8回目のビットストリーム(`67c3f703...`)、netbootのBusyBoxで測りました。`README_J.md`に載せています。

## 68. 8回目のビットストリームでDhrystone: 3.953(-O2)と5.087(-O3)DMIPS/MHz(2026-12-04)

56節の`dhrystone_o2`と`dhrystone_o3`(riscv-testsのDhrystone 2.2、gcc 14.2、`-march=rv64imafdc_zicsr_zifencei_zba_zbb_zbs_zicond`、static。2つのファイルは別々にコンパイルし`-flto`なし。md5は`8bc6c997...`と`46060c13...`)を、8回目のビットストリームで、67節と同じセッションで各5回走らせました(`dhrystone_board_run8.log`)。
- ボードはこのVMから操作しました: `litex>`から`eth_dhcp` + `netboot mm3linux.json`でBusyBox、2つのバイナリを`tftp`で`/tmp`に取り、順に走らせる。
- コンソールは、作者のターミナルパネルのタブに実時間で表示しました(ログの`tail -f`)。
- 1 DMIPS = 1,757 Dhrystones/秒、50 MHzで。

| ビルド | 各回(Dhrystones/秒) | **DMIPS/MHz**(最高) | 中央値 | 57節(7回目) | |
| --- | --- | --- | --- | --- | --- |
| `-O2` | 347,243 / 347,226 / 347,222 / **347,264** / 347,201 | **3.953** | 3.952 | 328,934(3.744) | +5.6 % |
| `-O3` | **446,892** / 446,256 / 446,378 / 446,329 / 446,405 | **5.087** | 5.081 | 413,333(4.705) | +8.1 % |

- **どの実行も正しい**: どれも結果と確かめる値を出しました。期待値が決まっている210個の値はすべて一致します。`Ptr_Comp`はアドレスなので違ってよい値です。1行は、カーネルの`random: crng init done`が途中に割り込んで分かれただけで、値の誤りではありません。
- **ばらつきは小さい**: `-O2`は0.02 %、`-O3`は0.14 %。Dhrystoneは数KBなので、CoreMarkの`-O2`のように(67節)ページの置き場所には左右されません。
- **向上はCoreMark(書き直した直後で+2.4 %と+3.3 %、67節)より大きい**: Dhrystoneはレコードのフィールドにストアしてすぐ読み返すので、ストアの直後のロードが多い。起動で埋まった表では、そうしたロードや、立ったビットに重なるロードが、すべての古いストアのデータを待っていました。
- `-O3`は`-O2`より28.7 %速い。主に各ファイルの中のインライン展開によるもので、Dhrystoneの規則で認められています(57節は26 %)。

**Dhrystoneの公式値**(作者、2026-12-04。CoreMarkと同じく各ビルドのボードでの最高値): `-O2`で**3.953 DMIPS/MHz**(347,264回/秒)、`-O3`で**5.087 DMIPS/MHz**(446,892回/秒)。`README_J.md`にmmRISC-2の1.501 / 1.545と並べて載せています。

## 69. 8回目のビットストリームをQuad-SPIフラッシュへ: 電源投入でボードがそれを起動する(2026-12-04)

作者の希望は、電源投入でボードがmmRISC-3を動かすこと。Quad-SPIフラッシュ(Spansion S25FL256S、Vivadoの部品名`s25fl256xxxxxx0`)から読ませます。これまで`program_nexys_video.sh`はJTAGでFPGAだけにビットストリームを入れていて(揮発)、電源を入れ直すとフラッシュの中身に戻っていました(64節)。

**スクリプト**: **`scripts/flash_nexys_video.sh [bitstream] [backup]`**(新規)。
- J12は`program_nexys_video.sh`と同じように見つけます。そのあと`openFPGALoader -b nexysVideo -f --verify`が、SPI-over-JTAGのブリッジをFPGAに入れ、フラッシュをアドレス0から消して書き、読み返します。
- 2つ目の引数があれば、先にフラッシュの先頭16 MiBをそのファイルに吸い出します(`--dump-flash`)。
- 最後にopenFPGALoaderがFPGAをリセットし、モードジャンパJP4がQSPIならFPGAはフラッシュのビットストリームを読みます(リファレンスマニュアル2.2)。
- ビットストリームには何も足す必要がありません: `build3`はもう`BITSTREAM.CONFIG.SPI_BUSWIDTH 4`を設定していて、ボードはフラッシュのquadビットを立てた状態で出荷されています。コンフィグのクロックは既定のままなので、電源投入でFPGAは9.3 MiBを数秒で読みます。

**実行**(このVMから、コンソールは作者のターミナルパネルのタブに表示。`~/mmlitex_build/flash_write_20261204.log`):
1. 先に4 KiBだけ吸い出し: フラッシュは応答し、0x20にビットストリームの同期ワードがありました。
2. **バックアップ**: 先頭16 MiBを`~/mmlitex_build/flash_backup_20261204.bin`へ(リポジトリの外)。中のイメージは11,187,648バイトで、ここにある15個のビットストリームのどれとも一致しません。吸い出しのあとのopenFPGALoaderのリセットでこれが読み込まれ、UARTに「Nexys Video demo application」と出ました: **Digilentの出荷時のデモ**です。必要なら`flash_nexys_video.sh <そのファイル>`で戻せます。
3. **書き込み**: 8回目のビットストリーム(`67c3f703...`)。S25FL256Sを検出(512セクタ、256 Mb)、消去、書き込み、**読み返して一致**。6 MHzのJTAGで全体約29分: 吸い出し7分、消去・書き込み・読み返し22分。
4. **フラッシュから起動する**: openFPGALoaderのリセットでFPGAがフラッシュを読み、BIOSが起動し、止めなかったのでカードのDebianを自分で起動しました(自動起動)。Debianから`reboot`でBIOSに戻りました。
5. **8回目の設計である**(`coremark_board_flash8.log`、`BOOT=net`): `-O2`は**8.357**(417.856回/秒)、`-O3 ... -flto`は**9.131**(456.552)。7回目なら約8.2と8.8です。BIOSの表示では区別できません: どちらの設計も11月29日にビルドしたBIOSを持っています。

**これからの電源投入**: FPGAはフラッシュからmmRISC-3の8回目のビットストリームを読み(DONEのLED)、J13のUARTでBIOSが起動し、カウントダウンのあとSDカード(今のカードではDebian 13)を起動します。`litex>`に留まるには「Press Q or ESC」でQを押します(そのあと`eth_dhcp` + `netboot mm3linux.json`でBusyBox)。**作者が電源の入れ直しで確認**(2026-12-04): 電源を切って入れると、ボードはフラッシュからmmRISC-3のBIOSを起動し、BIOSがカードのDebian 13を起動しました(`Debian GNU/Linux 13 mmrisc3 ttyLXU0`、rootでログイン、`/proc/cpuinfo`は`uarch mmrisc,mmrisc-3`、`mmu sv39`、`isa rv64imafdc_zicboz_zicntr_zicond_...`)。別のビットストリームを試すときは、今までどおり`program_nexys_video.sh`でJTAGから入れれば、フラッシュはそのままです。

**CoreMark**: 今回の`-O3 ... -flto`の9.131(456.551514回/秒)は、67節の9.126を上回りました。作者の決めた方法(ボードでの最高値)により、**これを今後の`-O3`(+ 最適化)の公式値とします**(作者、2026-12-04): **8.409**(`-O2`、67節)と**9.131**。`README_J.md`に載せています。
