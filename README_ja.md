<p align="center">
  <img src="assets/banner.jpg" alt="OpenWrt-Action" width="100%">
</p>

<p align="center">
  GitHub Actions 上で OpenWrt x86_64 ファームウェアを手動ビルドします。デフォルトは 7.4 テストカーネルです。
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
  <a href="README_zh.md">简体中文</a> · <a href="README_zh_TW.md">繁體中文</a> · <a href="README.md">English</a> · 日本語 · <a href="README_ko.md">한국어</a>
</p>

<p align="center">
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/releases">ダウンロード</a> ·
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml">ビルド</a> ·
  <a href="docs/README.md">ドキュメント</a>
</p>

## 特長

- 手動ビルドのみ：コードをプッシュしてもファームウェアはコンパイルされず、自動実行されるのは品質チェックのワークフローだけです。
- `ubuntu-26.04` ランナー上で `MinimaxFlora/openwrt` の x86_64 ファームウェアをビルドし、デフォルトでは `kernel-7.4` ブランチと 7.4 テストカーネルを使います。
- 設定の唯一の情報源は diffconfig である `config/x86_64.config` で、ビルドスイッチはワークフローの入力から注入されます。
- ccache とダウンロードキャッシュはソース参照、ソースコミット、設定ハッシュで正確にキー付けされ、プレフィックスによるフォールバックがあります。
- 各リリースには、プレフィックス付きファームウェアイメージ、マニフェスト、展開済み `.config`、ダウンロード後そのまま検証できる `sha256sums` が含まれます。
- 専用のクリーンアップワークフローが古いリリースと実行履歴を削除し、デフォルトはドライランです。

## ビルド方法

1. [Actions タブ](https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml)を開き、**Build OpenWrt x86_64** を選択します。
2. **Run workflow** をクリックします。
3. 必要に応じて入力を調整します。デフォルトでは `kernel-7.4` ブランチを 7.4 テストカーネルでビルドし、リリースを公開します。
4. 実行が終わるのを待って、成果物またはリリースアセットをダウンロードします。

ビルドを開始できるのは書き込み権限を持つメンテナだけです。自分でビルドする場合はこのリポジトリをフォークしてください。

## 入力

| 入力 | 型 | デフォルト | 説明 |
| --- | --- | --- | --- |
| `source_ref` | 文字列 | `kernel-7.4` | ビルドする `MinimaxFlora/openwrt` のブランチ、タグ、または参照。 |
| `testing_kernel` | 真偽値 | `true` | デフォルトの 6.18 カーネルではなく 7.4 テストカーネル（`CONFIG_TESTING_KERNEL=y`）をビルドします。 |
| `all_kmods` | 真偽値 | `false` | すべてのカーネルモジュール（`CONFIG_ALL_KMODS=y`）をビルドします。 |
| `all_nonshared` | 真偽値 | `false` | すべての非共有パッケージ（`CONFIG_ALL_NONSHARED=y`）をビルドします。 |
| `publish_release` | 真偽値 | `true` | ビルド成功後に GitHub リリースを公開します。 |

## 設定

ファームウェアを変更するには `config/x86_64.config` を編集します。これは diffconfig で、`make defconfig` がソースのデフォルトに対して展開するため、デフォルトと異なる項目だけを書きます。デフォルト設定は x86_64 汎用ターゲット、簡体字中国語付き LuCI、512 MB のルートファイルシステムパーティションを選択します。

`CONFIG_TESTING_KERNEL`、`CONFIG_ALL_KMODS`、`CONFIG_ALL_NONSHARED` を設定ファイルに固定で書かないでください。`scripts/prepare-config.sh` がワークフローの入力から注入し、`defconfig` の後に `CONFIG_TARGET_x86_64=y`（テストカーネル有効時は `CONFIG_LINUX_7_4=y` も）を検証します。詳しくは [docs/config.md](docs/config.md) を参照してください。

## 成果物とリリース

各ビルドは `openwrt-x86-64-<日付>-kernel-<バージョン>` という成果物をアップロードし（14 日間保持）、`publish_release` が有効な場合は `x86_64-<日付>-kernel-<バージョン>` タグのリリースも公開します。日付は Asia/Shanghai 時間です。内部のファイルにも同じプレフィックスが付きます。例：`openwrt-x86-64-2026.12.22-1030-kernel-7.4-openwrt-x86-64-generic-squashfs-combined-efi.img.gz`。

書き込む前にダウンロードを検証してください。

```sh
sha256sum -c *sha256sums
```

UEFI ブートには `combined-efi` イメージ、レガシー BIOS ブートには通常の `combined` イメージを使います。上流のデフォルト LAN アドレスは `192.168.1.1` です。事前に設定をバックアップしてください。書き込みは自己責任です。

## クリーンアップ

**Cleanup** ワークフローは手動専用で、デフォルトはドライランのため、最初の実行では削除対象を表示するだけです。最新のリリース 10 件を保持し、30 日より古い完了済み実行履歴を削除します（各ワークフローの最新 10 件は常に保持）。開始時に `keep_releases`、`keep_run_days`、`dry_run` を調整できます。

## 仕組み

ビルドはまずディスク容量を解放し（`sbwml/actions@free-disk`。マージしたボリュームをワークスペースにマウントするため、チェックアウトより前に実行します）、このリポジトリをチェックアウトし、LLVM をインストールし（`sbwml/actions@install-llvm`）、ランナー標準の apt ソースからビルド依存関係をインストールし、OpenWrt ソースをクローンし、キャッシュを復元し、feeds を更新し、設定を準備・検証し、ソースをダウンロードし、コンパイルし（失敗時はシングルスレッドの詳細出力で自動再試行）、最後に整理、アップロード、任意で公開を行います。全体の流れと設計判断は [docs/architecture.md](docs/architecture.md) を参照してください。

## ドキュメント

- [docs/README.md](docs/README.md) — ドキュメント索引
- [docs/build.md](docs/build.md) — 入力とビルド手順
- [docs/config.md](docs/config.md) — diffconfig とビルドスイッチ
- [docs/release.md](docs/release.md) — 成果物、リリース、クリーンアップ
- [docs/troubleshooting.md](docs/troubleshooting.md) — よくある失敗と対処法

## よくある質問

**コードをプッシュしてもファームウェアがビルドされないのはなぜですか？**
フルビルドには数時間かかるため、コンパイルは意図的な手動操作にしています。プッシュでは高速な品質チェックだけが実行されます。

**7.4 ではなくデフォルトの 6.18 カーネルをビルドするには？**
ワークフロー開始時に `testing_kernel` をオフにしてください。x86 ターゲットのデフォルトカーネルは 6.18 で、7.4 はテストカーネルです。

**パッケージはどこで追加しますか？**
`config/x86_64.config` に `CONFIG_PACKAGE_<名前>=y` を追加するか、`all_kmods` / `all_nonshared` を有効にして、インストール可能な全パッケージを生成するビルドにしてください。

**ルーターなど他のターゲットもビルドできますか？**
できません。このリポジトリは意図的に x86_64 専用で、設定、スクリプト、リリース命名はすべてそのターゲットを前提にしています。

## 謝辞

- ディスク解放と LLVM セットアップのアクションを提供する [sbwml/actions](https://github.com/sbwml/actions)。
- キャッシュキーや保持クリーンアップなど、ビルドワークフローのアイデアを提供する [ophub](https://github.com/ophub) と [VIKINGYFY](https://github.com/VIKINGYFY)。
- ファームウェア自体を提供する [OpenWrt](https://openwrt.org/) プロジェクトとその貢献者。

## ライセンス

このリポジトリは [MIT ライセンス](LICENSE) です。OpenWrt、その feeds、ファームウェア内のパッケージはそれぞれのライセンスを保持します。ここでの MIT ライセンスは、このリポジトリ内のワークフロー、スクリプト、設定、ドキュメントのみを対象とします。ファームウェアの書き込みは自己責任です。
