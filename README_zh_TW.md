<p align="center">
  <img src="assets/banner.jpg" alt="OpenWrt-Action" width="100%">
</p>

<p align="center">
  在 GitHub Actions 上手動編譯 OpenWrt x86_64、銳捷 X60 New 與qualcommax/ipq60xx 韌體（五台 6 MiB 核心分割區裝置，或其餘 19 台 ipq60xx 裝置），使用預設的 7.4 核心。
</p>

<p align="center">
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml"><img src="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml/badge.svg" alt="編譯"></a>
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/qc.yml"><img src="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/qc.yml/badge.svg" alt="品質檢查"></a>
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/releases"><img src="https://img.shields.io/github/v/release/MinimaxFlora/OpenWrt-Action" alt="最新版本"></a>
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/releases"><img src="https://img.shields.io/github/downloads/MinimaxFlora/OpenWrt-Action/total" alt="下載量"></a>
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/stargazers"><img src="https://img.shields.io/github/stars/MinimaxFlora/OpenWrt-Action" alt="星標"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/MinimaxFlora/OpenWrt-Action" alt="授權條款"></a>
</p>

<p align="center">
  <a href="README.md">简体中文</a> · 繁體中文 · <a href="README_en.md">English</a> · <a href="README_ja.md">日本語</a> · <a href="README_ko.md">한국어</a>
</p>

<p align="center">
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/releases">下載</a> ·
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml">編譯</a> ·
  <a href="docs/README.md">文件</a>
</p>

## ✨ 亮點

- 僅手動編譯：推送程式碼不會編譯韌體，自動執行的只有品質檢查工作流程。
- 在 `ubuntu-26.04` 執行器上編譯 `zerowrt/zerowrt` 的 `zerowrt-25.12` 分支 x86_64、銳捷 X60 New（mediatek/filogic）或 qualcommax/ipq60xx 韌體，使用其預設的 7.4 核心，啟動工作流程時選擇架構，qualcommax_ipq60xx_6m 一次編譯五台 6 MiB 核心分割區裝置（京東雲 RE-CS-02/RE-CS-07/RE-SS-01、Link NN6000 v1/v2），qualcommax_ipq60xx 一次編譯其餘 19 台 ipq60xx 裝置。
- 每台裝置一份 diffconfig（`config/x86_64.config`、`config/mediatek_filogic.config`、`config/qualcommax_ipq60xx_6m.config`, `config/qualcommax_ipq60xx.config`）是設定來源，包含 `CONFIG_ALL_KMODS=y` 與 `CONFIG_ALL_NONSHARED=y`。
- 只有一個快取：GHCR 上的預編譯工具鏈映像，由 MinimaxFlora/zerowrt_cache 產出。不用 `actions/cache`，不會撞上儲存庫 10 GB 快取上限。還原快取前會把原始碼檔案時間還原為每個檔案最後一次提交的時間，使 stamp 名稱與快取一致，而不是隨檢出時間變化；原始碼更新也只失效它改動過的檔案。
- 每次編譯都發布對應裝置的固定版本（`x86_64`、`mediatek_filogic` 或 `qualcommax_ipq60xx`，標籤與名稱相同）並取代舊版本，附帶預設命名的韌體映像、清單檔案、展開後的 `.config`，以及下載後可直接驗證的 `sha256sums`。
- 獨立的清理工作流程負責刪除舊版本與舊執行紀錄，且永不刪除 `x86_64`、`mediatek_filogic`、`qualcommax_ipq60xx`、`uboot` 與共用的 `kmod-snapshot` 版本。
- 手動的 U-Boot 工作流程從 [Yuzhii0718/bl-mt798x-dhcpd](https://github.com/Yuzhii0718/bl-mt798x-dhcpd) 為所有 MT798x 型號編譯 FIP 與 BL2 映像，並以精簡後的檔名發布到固定的 `uboot` 版本。

## 🔨 如何編譯

> [!WARNING]
> **編譯純手動觸發，推送程式碼不會編譯韌體**，自動執行的只有品質檢查。工具鏈快取由 [MinimaxFlora/zerowrt_cache](https://github.com/MinimaxFlora/zerowrt_cache) 產出，正式編譯前請確認對應架構的快取映像已建好，缺失時編譯會直接失敗。

1. 先確認對應裝置的預編譯工具鏈快取映像已在 GHCR 上（`ghcr.io/minimaxflora/x86_64`、`ghcr.io/minimaxflora/mediatek_filogic`，qualcommax 兩個變體共用 `ghcr.io/minimaxflora/qualcommax`），由 [MinimaxFlora/zerowrt_cache](https://github.com/MinimaxFlora/zerowrt_cache) 的 toolchain 工作流程產出；工具鏈、gcc 或設定變化時才需在那邊重跑。韌體編譯還會在核心 vermagic 變化時發布簽名核心模組：兩台裝置都把帶 target 前綴的封存檔（`x86_64-7.4-<vermagic>-r1.tar.gz` / `mediatek_filogic-7.4-<vermagic>-r1.tar.gz` / `qualcommax_ipq60xx_6m-7.4-<vermagic>-r1.tar.gz` / `qualcommax_ipq60xx-7.4-<vermagic>-r1.tar.gz`）追加到同一個共用累積的 `kmod-snapshot` 版本，只新增或同名取代、永不刪除舊核心資產，並同步到 https://kmod.tatalvpai.vip/x86_64/ 與 https://kmod.tatalvpai.vip/mediatek_filogic/ / https://kmod.tatalvpai.vip/qualcommax_ipq60xx_6m/ / https://kmod.tatalvpai.vip/qualcommax_ipq60xx/；同時把本裝置的條目合併進共用的 OTA 索引 https://api.tatalvpai.vip/openwrt-25.12.json，不會覆蓋另一台裝置的條目；**Debug package** 可詳細編譯單個套件以查看確切錯誤。
2. 開啟 [Actions 頁面](https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml)，選擇 **Build OpenWrt** 並選擇 `x86_64` 或 `mediatek_filogic` 或 `qualcommax_ipq60xx_6m` / `qualcommax_ipq60xx`。
3. 點擊 **Run workflow**。
4. 等待執行結束，下載所選裝置的建置產物或版本附件。原始碼分支與核心固定。

本機編譯：`bash build.sh x86_64` 或 `bash build.sh mediatek_filogic`, or `bash build.sh qualcommax_ipq60xx_6m` / `bash build.sh qualcommax_ipq60xx`（`BUILD_SKIP_CACHE=1` 跳過 GHCR 快取還原）。

只有擁有寫入權限的維護者可以啟動編譯。如需自行編譯，請複刻（Fork）本儲存庫。

> [!IMPORTANT]
> **BTF 不在韌體內**：dae / honk 使用者請自行下載獨立的 `vmlinux-btf` apk 安裝。kmod 來源按變體分開，6m 裝置使用單獨的 `qualcommax_ipq60xx_6m`，與標準版 `qualcommax_ipq60xx` 互不混用。

## ⚙️ 設定

修改韌體請編輯 `config/x86_64.config`、`config/mediatek_filogic.config` 或 `config/qualcommax_ipq60xx_6m.config`, `config/qualcommax_ipq60xx.config`。它是 diffconfig：`make defconfig` 會依原始碼預設值展開，所以只寫與預設不同的項目。預設設定選擇 x86_64 通用目標、帶簡體中文的 LuCI，以及 944 MB 根檔案系統分割區。

固定開關 `CONFIG_ALL_KMODS=y`、`CONFIG_ALL_NONSHARED=y` 就寫在設定檔裡。`scripts/prepare-config.sh` 在 `defconfig` 後斷言 `CONFIG_TARGET_x86_64=y` 與 `CONFIG_LINUX_7_4=y`。詳見 [docs/config.md](docs/config.md)。

## 📦 產物與版本

每次編譯都會上傳對應裝置的建置產物（保留 14 天），並發布標籤與名稱均為裝置名的版本（`x86_64`、`mediatek_filogic` 或 `qualcommax_ipq60xx`）；發布前先刪除舊版本與舊標籤，附件不會累積。檔案保持預設編譯名稱，例如 `zerowrt-x86-64-generic-squashfs-combined-efi.img.gz`。

刷機前先驗證下載檔案：

```sh
sha256sum -c *sha256sums
```

UEFI 開機使用 `combined-efi` 映像，傳統 BIOS 開機使用普通的 `combined` 映像。預設區域網路位址為 `10.0.0.1`。刷機前請先備份設定，刷機風險自負。

> [!CAUTION]
> **刷機有變磚風險**，刷前務必備份設定，並認準裝置型號與映像：6m 的五台裝置與標準版 19 台裝置映像不能刷錯，x86 的 UEFI / 傳統 BIOS 映像也不能混用。

## 🧱 U-Boot

**Build U-Boot** 工作流程僅手動觸發，從 [Yuzhii0718/bl-mt798x-dhcpd](https://github.com/Yuzhii0718/bl-mt798x-dhcpd) 的 `master` 分支以固定參數為所有 MT798x 型號編譯 FIP 與 BL2 映像：版本 2025、預設變體、bootstrap 故障復原主題、啟用 `MULTI_LAYOUT` 與 `FIXED_MTDPARTS`、儲存編譯紀錄、複製 BL2 映像。它發布固定的 `uboot` 版本（標籤與名稱相同）並取代舊版本，附件名去掉上游的版本、作者、md5 與時間戳片段，例如 `fip-mt7981_comfast_cf-wr632ax_dhcpd-fixed-parts-multi-layout.bin`。刷 U-Boot 前請先閱讀上游 README，刷機風險自負。

> [!CAUTION]
> 刷 U-Boot 前請先閱讀上游 README 並備份原廠分割區，刷錯型號可能導致裝置無法啟動。

## 🧹 清理

**Cleanup** 工作流程僅手動觸發，預設直接真刪；開啟 `dry_run` 則只列印將要刪除的內容。它在固定的 `x86_64`、`mediatek_filogic`、`qualcommax_ipq60xx`、`uboot` 與 `kmod-*` 版本之外保留最新 10 個版本（這些固定版本永不刪除），並刪除 30 天前已完成的執行紀錄（每個工作流程始終保留最新 10 筆）。啟動時可調整 `keep_releases`、`keep_run_days`、`keep_runs_per_workflow` 與 `dry_run`。

## 🔧 運作原理

編譯先釋放磁碟空間（`MinimaxFlora/actions@free-disk`，必須在檢出程式碼之前，因為它把合併卷掛載到工作區），然後檢出本儲存庫、用 `MinimaxFlora/actions` 的 setup 分支安裝編譯相依性和 LLVM 23.0.1、複製 OpenWrt 原始碼、更新 feeds、把原始碼檔案時間還原為每個檔案最後一次提交的時間、還原 GHCR 工具鏈快取、準備並驗證設定、下載原始碼、編譯（失敗時自動單執行緒詳細重試），最後整理、上傳並發布所選目標的版本（x86_64/mediatek 取代舊版本，qualcommax 兩個變體追加到共用 tag），同時在 vermagic 變化時發布簽名核心模組包，並更新共用 OTA 索引中本裝置的條目。完整鏈路與設計取捨見 [docs/architecture.md](docs/architecture.md)。

## 📚 文件

- [docs/README.md](docs/README.md) — 文件索引
- [docs/build.md](docs/build.md) — 編譯流程
- [docs/config.md](docs/config.md) — diffconfig 規則
- [docs/release.md](docs/release.md) — 產物、版本與清理
- [docs/troubleshooting.md](docs/troubleshooting.md) — 常見故障與修復

## ❓ 常見問題

**為什麼推送程式碼不會編譯韌體？**
完整編譯需要數小時，所以編譯是刻意的手動操作。推送只執行快速的品質檢查工作流程。

**如何編譯 7.4 以外的核心？**
只改設定做不到：在 `zerowrt-25.12` 原始碼分支上 7.4 是預設核心，沒有測試核心開關。換核心需要在你的複刻儲存庫裡改原始碼分支與目標核心；本儲存庫始終編譯 7.4。

**在哪裡新增套件？**
要放進映像的套件在 `config/x86_64.config` 中新增 `CONFIG_PACKAGE_<名稱>=y`。全部核心模組與非共享套件已經會編譯為可安裝套件。

**可以編譯路由器等其他目標嗎？**
只支援 x86_64、銳捷 X60 New 與上述 qualcommax/ipq60xx 裝置；其他目標需要各自的設定、快取映像與版本。

## 🙏 致謝

- [MinimaxFlora/actions](https://github.com/MinimaxFlora/actions) 提供的釋放磁碟、相依性安裝與 LLVM 安裝分支，以及作為其參考的 [sbwml/actions](https://github.com/sbwml/actions)（MIT）。
- [ophub](https://github.com/ophub) 與 [VIKINGYFY](https://github.com/VIKINGYFY) 的編譯工作流程思路，如快取鍵設計與保留清理。
- [OpenWrt](https://openwrt.org/) 專案及其貢獻者提供的韌體本身。

## 📄 授權條款

本儲存庫使用 [MIT 授權條款](LICENSE)。OpenWrt、其 feeds 以及韌體內的套件保留各自的授權條款；這裡的 MIT 授權只涵蓋本儲存庫的工作流程、指令稿、設定與文件。刷機風險自負。
