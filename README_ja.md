<p align="center">
  <img src="assets/banner.jpg" alt="OpenWrt-Action" width="100%">
</p>

<p align="center">
  GitHub Actions 上で OpenWrt x86_64 と Ruijie X60 New・qualcommax/ipq60xx ファームウェア（6 MiB カーネルパーティションの5台、または残りの ipq60xx 19台）を手動ビルドします。デフォルトの 7.4 カーネルを使います。
</p>

<p align="center">
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml"><img src="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml/badge.svg" alt="ビルド"></a>
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/qc.yml"><img src="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/qc.yml/badge.svg" alt="品質チェック"></a>
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/releases"><img src="https://img.shields.io/github/v/release/MinimaxFlora/OpenWrt-Action" alt="リリース"></a>
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/releases"><img src="https://img.shields.io/github/downloads/MinimaxFlora/OpenWrt-Action/total" alt="ダウンロード数"></a>
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/stargazers"><img src="https://img.shields.io/github/stars/MinimaxFlora/OpenWrt-Action" alt="スター"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/MinimaxFlora/OpenWrt-Action" alt="ライセンス"></a>
</p>

<p align="center">
  <a href="README.md">简体中文</a> · <a href="README_zh_TW.md">繁體中文</a> · <a href="README_en.md">English</a> · 日本語 · <a href="README_ko.md">한국어</a>
</p>

<p align="center">
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/releases">ダウンロード</a> ·
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml">ビルド</a> ·
  <a href="docs/README.md">ドキュメント</a>
</p>

## ✨ 特長

- 手動ビルドのみ：コードをプッシュしてもファームウェアはコンパイルされず、自動実行されるのは品質チェックのワークフローだけです。
- `ubuntu-26.04` ランナー上で `zerowrt/zerowrt` の `zerowrt-25.12` ブランチの x86_64、Ruijie X60 New（mediatek/filogic）または qualcommax/ipq60xx ファームウェアをそのデフォルト 7.4 カーネルでビルドします。ワークフロー開始時にアーキテクチャを選択し、qualcommax_ipq60xx_6m は6 MiB カーネルパーティションの5台（JDCloud RE-CS-02/RE-CS-07/RE-SS-01、Link NN6000 v1/v2）を、qualcommax_ipq60xx は残りの ipq60xx 19台を一度にビルドします。
- 設定の情報源はデバイスごとの diffconfig（`config/x86_64.config`、`config/mediatek_filogic.config`、`config/qualcommax_ipq60xx_6m.config`, `config/qualcommax_ipq60xx.config`）で、`CONFIG_ALL_KMODS=y` と `CONFIG_ALL_NONSHARED=y` を含みます。
- キャッシュは GHCR 上のプリビルド済みツールチェーンイメージのみで、MinimaxFlora/zerowrt_cache が生成します。`actions/cache` は使わないため、リポジトリの 10 GB キャッシュ上限に当たりません。復元前にソースの mtime を各ファイルの最終コミット時刻に戻すため、stamp 名はチェックアウト時刻ではなくキャッシュと一致し、ソース更新は触れたファイルだけを無効化します。
- 各ビルドはデバイスの固定リリース（`x86_64`、`mediatek_filogic` または `qualcommax_ipq60xx`、タグと名前は同じ）を公開して前回分を置き換え、デフォルト名のファームウェアイメージ、マニフェスト、展開済み `.config`、ダウンロード後そのまま検証できる `sha256sums` を含みます。
- 専用のクリーンアップワークフローが古いリリースと実行履歴を削除し、`x86_64`、`mediatek_filogic`、`qualcommax_ipq60xx`、`uboot`、共有の `kmod-snapshot` リリースは決して削除しません。
- 手動の U-Boot ワークフローが [Yuzhii0718/bl-mt798x-dhcpd](https://github.com/Yuzhii0718/bl-mt798x-dhcpd) から全 MT798x モデル向けの FIP と BL2 イメージをビルドし、短縮したアセット名で固定の `uboot` リリースへ公開します。

## 🔨 ビルド方法

> [!WARNING]
> **ビルドは手動のみで、コードをプッシュしてもファームウェアはコンパイルされません**。自動実行されるのは QC ワークフローだけです。ツールチェーンキャッシュは [MinimaxFlora/zerowrt_cache](https://github.com/MinimaxFlora/zerowrt_cache) が生成します。ビルド前にアーキテクチャ対応のキャッシュイメージがあることを確認してください。なければビルドは即座に失敗します。

1. まず対象デバイスのプリビルド済みツールチェーンキャッシュイメージが GHCR にあることを確認します（`ghcr.io/minimaxflora/x86_64`、`ghcr.io/minimaxflora/mediatek_filogic`、qualcommax の両バリアントは `ghcr.io/minimaxflora/qualcommax` を共用）。イメージは [MinimaxFlora/zerowrt_cache](https://github.com/MinimaxFlora/zerowrt_cache) の toolchain ワークフローが生成します。再実行はツールチェーン、gcc、設定が変わったときだけ、そちらで行います。ファームウェアビルドはカーネル vermagic が変わるたびに署名済みカーネルモジュールを公開します。両デバイスとも target プレフィックス付きアーカイブ（`x86_64-7.4-<vermagic>-r1.tar.gz` / `mediatek_filogic-7.4-<vermagic>-r1.tar.gz` / `qualcommax_ipq60xx_6m-7.4-<vermagic>-r1.tar.gz` / `qualcommax_ipq60xx-7.4-<vermagic>-r1.tar.gz`）を、共有で蓄積される 1 つの `kmod-snapshot` リリースへ追加します（追加または同名置換のみで、旧カーネルの資産は決して削除しません）。https://kmod.tatalvpai.vip/x86_64/ と https://kmod.tatalvpai.vip/mediatek_filogic/ / https://kmod.tatalvpai.vip/qualcommax_ipq60xx_6m/ / https://kmod.tatalvpai.vip/qualcommax_ipq60xx/ へ同期され、自分のデバイス項目を共有 OTA インデックス https://api.tatalvpai.vip/openwrt-25.12.json へマージします（もう一方のデバイス項目は消えません）。**Debug package** は単一パッケージを詳細ビルドして正確なエラーを表示します。
2. [Actions タブ](https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml)を開き、**Build OpenWrt** を選択し、`x86_64` または `mediatek_filogic` または `qualcommax_ipq60xx_6m` / `qualcommax_ipq60xx` を選びます。
3. **Run workflow** をクリックします。
4. 実行が終わるのを待って、選択したデバイスの成果物またはリリースアセットをダウンロードします。ソースブランチとカーネルは固定です。

ローカルビルド：`bash build.sh x86_64` または `bash build.sh mediatek_filogic`, or `bash build.sh qualcommax_ipq60xx_6m` / `bash build.sh qualcommax_ipq60xx`（`BUILD_SKIP_CACHE=1` で GHCR キャッシュ復元をスキップ）。

ビルドを開始できるのは書き込み権限を持つメンテナだけです。自分でビルドする場合はこのリポジトリをフォークしてください。

> [!IMPORTANT]
> **BTF はファームウェアに含まれません**。dae / honk ユーザーは独立した `vmlinux-btf` apk を自分でダウンロードしてインストールしてください。kmod フィードはバリアントごとに分かれており、6m デバイスは専用の `qualcommax_ipq60xx_6m` を使い、標準版 `qualcommax_ipq60xx` と混用しません。

## ⚙️ 設定

ファームウェアを変更するには `config/x86_64.config`、`config/mediatek_filogic.config`、`config/qualcommax_ipq60xx_6m.config` または `config/qualcommax_ipq60xx.config` を編集します。これは diffconfig で、`make defconfig` がソースのデフォルトに対して展開するため、デフォルトと異なる項目だけを書きます。デフォルト設定は x86_64 汎用ターゲット、簡体字中国語付き LuCI、944 MB のルートファイルシステムパーティションを選択します。

固定スイッチ `CONFIG_ALL_KMODS=y` と `CONFIG_ALL_NONSHARED=y` は設定ファイル自体に書かれています。`scripts/prepare-config.sh` は `defconfig` の後に `CONFIG_TARGET_x86_64=y` と `CONFIG_LINUX_7_4=y` を検証します。詳しくは [docs/config.md](docs/config.md) を参照してください。

## 📦 成果物とリリース

各ビルドはデバイスの成果物をアップロードし（14 日間保持）、タグと名前がともにデバイス名（`x86_64`、`mediatek_filogic` または `qualcommax_ipq60xx`）のリリースを公開します。公開前に前回のリリースとタグを削除するため、アセットは蓄積しません。ファイルはデフォルトのビルド名のままです。例：`zerowrt-x86-64-generic-squashfs-combined-efi.img.gz`。

書き込む前にダウンロードを検証してください。

```sh
sha256sum -c *sha256sums
```

UEFI ブートには `combined-efi` イメージ、レガシー BIOS ブートには通常の `combined` イメージを使います。デフォルト LAN アドレスは `10.0.0.1` です。事前に設定をバックアップしてください。書き込みは自己責任です。

> [!CAUTION]
> **フラッシュで文鎮化する恐れがあります**。事前に設定をバックアップし、機種とイメージを正確に合わせてください。6m の 5 機種と標準版 19 機種のイメージは互いに使えず、x86 の UEFI / レガシー BIOS イメージも互換性がありません。

## 🧱 U-Boot

**Build U-Boot** ワークフローは手動専用で、[Yuzhii0718/bl-mt798x-dhcpd](https://github.com/Yuzhii0718/bl-mt798x-dhcpd) の `master` ブランチから、固定パラメータ（バージョン 2025、デフォルトバリアント、bootstrap フェイルセーフテーマ、`MULTI_LAYOUT` と `FIXED_MTDPARTS` 有効、ビルドログ保存、BL2 イメージのコピー）で全 MT798x モデル向けの FIP と BL2 イメージをビルドします。固定の `uboot` リリース（タグと名前は同じ）を公開して前回分を置き換え、アセット名からは上流のバージョン、作者、md5、タイムスタンプの部分を取り除きます。例：`fip-mt7981_comfast_cf-wr632ax_dhcpd-fixed-parts-multi-layout.bin`。U-Boot を書き込む前に上流の README を読んでください。書き込みは自己責任です。

> [!CAUTION]
> U-Boot をフラッシュする前に上流 README を読み、工場出荷時パーティションをバックアップしてください。機種違いのイメージは起動不能の原因になります。

## 🧹 クリーンアップ

**Cleanup** ワークフローは手動専用で、デフォルトでは実際に削除します。削除対象を表示するだけにするには `dry_run` をオンにしてください。固定の `x86_64`、`mediatek_filogic`、`qualcommax_ipq60xx`、`uboot`、`kmod-*` リリース（決して削除しません）とは別に最新のリリース 10 件を保持し、30 日より古い完了済み実行履歴を削除します（各ワークフローの最新 10 件は常に保持）。開始時に `keep_releases`、`keep_run_days`、`keep_runs_per_workflow`、`dry_run` を調整できます。

## 🔧 仕組み

ビルドはまずディスク容量を解放し（`MinimaxFlora/actions@free-disk`。マージしたボリュームをワークスペースにマウントするため、チェックアウトより前に実行します）、このリポジトリをチェックアウトし、`MinimaxFlora/actions` の setup ブランチでビルド依存関係と LLVM 23.0.1 をインストールし、OpenWrt ソースをクローンし、feeds を更新し、ソースの mtime を各ファイルの最終コミット時刻に戻し、GHCR ツールチェーンキャッシュを復元し、設定を準備・検証し、ソースをダウンロードし、コンパイルし（失敗時はシングルスレッドの詳細出力で自動再試行）、最後に整理、アップロードし、選択ターゲットのリリースを公開します（x86_64/mediatek は前回分を置き換え、qualcommax の両バリアントは共有タグへ追加します）。vermagic が変わった場合は署名済みカーネルモジュールアーカイブも公開し、共有 OTA インデックスの自分の項目を更新します。全体の流れと設計判断は [docs/architecture.md](docs/architecture.md) を参照してください。

## 📚 ドキュメント

- [docs/README.md](docs/README.md) — ドキュメント索引
- [docs/build.md](docs/build.md) — ビルド手順
- [docs/config.md](docs/config.md) — diffconfig の規則
- [docs/release.md](docs/release.md) — 成果物、リリース、クリーンアップ
- [docs/troubleshooting.md](docs/troubleshooting.md) — よくある失敗と対処法

## ❓ よくある質問

**コードをプッシュしてもファームウェアがビルドされないのはなぜですか？**
フルビルドには数時間かかるため、コンパイルは意図的な手動操作にしています。プッシュでは高速な品質チェックだけが実行されます。

**7.4 以外のカーネルをビルドするには？**
設定だけではできません。`zerowrt-25.12` ソースブランチでは 7.4 がデフォルトカーネルで、テストカーネルのスイッチはありません。別のカーネルにはフォーク側でソースブランチとターゲットカーネルの変更が必要です。このリポジトリは常に 7.4 をビルドします。

**パッケージはどこで追加しますか？**
イメージに入れるパッケージは `config/x86_64.config` に `CONFIG_PACKAGE_<名前>=y` を追加してください。すべてのカーネルモジュールと非共有パッケージはすでにインストール可能なパッケージとしてビルドされます。

**ルーターなど他のターゲットもビルドできますか？**
対応するのは x86_64、Ruijie X60 New と上記の qualcommax/ipq60xx デバイスのみです。他のターゲットには専用の設定、キャッシュイメージ、リリースが必要です。

## 🙏 謝辞

- ディスク解放、依存関係セットアップ、LLVM インストールのブランチを提供する [MinimaxFlora/actions](https://github.com/MinimaxFlora/actions) と、その参照である [sbwml/actions](https://github.com/sbwml/actions)（MIT）。
- キャッシュキーや保持クリーンアップなど、ビルドワークフローのアイデアを提供する [ophub](https://github.com/ophub) と [VIKINGYFY](https://github.com/VIKINGYFY)。
- ファームウェア自体を提供する [OpenWrt](https://openwrt.org/) プロジェクトとその貢献者。

## 📄 ライセンス

このリポジトリは [MIT ライセンス](LICENSE) です。OpenWrt、その feeds、ファームウェア内のパッケージはそれぞれのライセンスを保持します。ここでの MIT ライセンスは、このリポジトリ内のワークフロー、スクリプト、設定、ドキュメントのみを対象とします。ファームウェアの書き込みは自己責任です。
