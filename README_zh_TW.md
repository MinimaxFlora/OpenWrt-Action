<p align="center">
  <img src="assets/banner.jpg" alt="OpenWrt-Action" width="100%">
</p>

<p align="center">
  在 GitHub Actions 上手動編譯 OpenWrt x86_64 韌體，預設使用 7.4 測試核心。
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
  <a href="README_zh.md">简体中文</a> · 繁體中文 · <a href="README.md">English</a> · <a href="README_ja.md">日本語</a> · <a href="README_ko.md">한국어</a>
</p>

<p align="center">
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/releases">下載</a> ·
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml">編譯</a> ·
  <a href="docs/README.md">文件</a>
</p>

## 亮點

- 僅手動編譯：推送程式碼不會編譯韌體，自動執行的只有品質檢查工作流程。
- 在 `ubuntu-26.04` 執行器上編譯 `MinimaxFlora/openwrt` 的 x86_64 韌體，預設使用 `kernel-7.4` 分支並啟用 7.4 測試核心。
- 唯一設定來源是 `config/x86_64.config` 一份 diffconfig，編譯開關由工作流程輸入注入。
- ccache 與下載快取依原始碼參照、原始碼提交與設定雜湊精確比對，並帶前綴回退。
- 每個版本都附帶前綴的韌體映像、清單檔案、展開後的 `.config`，以及下載後可直接驗證的 `sha256sums`。
- 獨立的清理工作流程負責刪除舊版本與舊執行紀錄，預設先演練不真刪。

## 如何編譯

1. 開啟 [Actions 頁面](https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml)，選擇 **Build OpenWrt x86_64**。
2. 點擊 **Run workflow**。
3. 依需求調整輸入；預設編譯 `kernel-7.4` 分支、啟用 7.4 測試核心並發布版本。
4. 等待執行結束，下載建置產物或版本附件。

只有擁有寫入權限的維護者可以啟動編譯。如需自行編譯，請複刻（Fork）本儲存庫。

## 輸入參數

| 輸入 | 類型 | 預設值 | 說明 |
| --- | --- | --- | --- |
| `source_ref` | 字串 | `kernel-7.4` | 要編譯的 `MinimaxFlora/openwrt` 分支、標籤或參照。 |
| `testing_kernel` | 布林 | `true` | 編譯 7.4 測試核心（`CONFIG_TESTING_KERNEL=y`），而不是預設的 6.18 核心。 |
| `all_kmods` | 布林 | `false` | 編譯全部核心模組（`CONFIG_ALL_KMODS=y`）。 |
| `all_nonshared` | 布林 | `false` | 編譯全部非共享套件（`CONFIG_ALL_NONSHARED=y`）。 |
| `publish_release` | 布林 | `true` | 編譯成功後發布 GitHub 版本。 |

## 設定

修改韌體請編輯 `config/x86_64.config`。它是 diffconfig：`make defconfig` 會依原始碼預設值展開，所以只寫與預設不同的項目。預設設定選擇 x86_64 通用目標、帶簡體中文的 LuCI，以及 512 MB 根檔案系統分割區。

不要把 `CONFIG_TESTING_KERNEL`、`CONFIG_ALL_KMODS`、`CONFIG_ALL_NONSHARED` 寫死在設定檔裡；`scripts/prepare-config.sh` 會依工作流程輸入注入，並在 `defconfig` 後斷言 `CONFIG_TARGET_x86_64=y`（啟用測試核心時還斷言 `CONFIG_LINUX_7_4=y`）。詳見 [docs/config.md](docs/config.md)。

## 產物與版本

每次編譯都會上傳名為 `openwrt-x86-64-<日期>-kernel-<版本>` 的建置產物（保留 14 天）；開啟 `publish_release` 時還會發布標籤為 `x86_64-<日期>-kernel-<版本>` 的版本。日期使用 Asia/Shanghai 時區。檔案內部也帶相同前綴，例如 `openwrt-x86-64-2026.12.22-1030-kernel-7.4-openwrt-x86-64-generic-squashfs-combined-efi.img.gz`。

刷機前先驗證下載檔案：

```sh
sha256sum -c *sha256sums
```

UEFI 開機使用 `combined-efi` 映像，傳統 BIOS 開機使用普通的 `combined` 映像。上游預設區域網路位址為 `192.168.1.1`。刷機前請先備份設定，刷機風險自負。

## 清理

**Cleanup** 工作流程僅手動觸發，且預設演練模式，第一次執行只會列印將要刪除的內容。它保留最新 10 個版本，刪除 30 天前已完成的執行紀錄（每個工作流程始終保留最新 10 筆）。啟動時可調整 `keep_releases`、`keep_run_days` 與 `dry_run`。

## 運作原理

編譯先釋放磁碟空間（`sbwml/actions@free-disk`，必須在檢出程式碼之前，因為它把合併卷掛載到工作區），然後檢出本儲存庫、安裝 LLVM（`sbwml/actions@install-llvm`）、用執行器原生軟體來源安裝編譯相依性、複製 OpenWrt 原始碼、還原快取、更新 feeds、準備並驗證設定、下載原始碼、編譯（失敗時自動單執行緒詳細重試），最後整理、上傳並依需求發布韌體。完整鏈路與設計取捨見 [docs/architecture.md](docs/architecture.md)。

## 文件

- [docs/README.md](docs/README.md) — 文件索引
- [docs/build.md](docs/build.md) — 輸入參數與編譯流程
- [docs/config.md](docs/config.md) — diffconfig 與編譯開關
- [docs/release.md](docs/release.md) — 產物、版本與清理
- [docs/troubleshooting.md](docs/troubleshooting.md) — 常見故障與修復

## 常見問題

**為什麼推送程式碼不會編譯韌體？**
完整編譯需要數小時，所以編譯是刻意的手動操作。推送只執行快速的品質檢查工作流程。

**如何編譯預設的 6.18 核心而不是 7.4？**
啟動工作流程時關閉 `testing_kernel`。x86 目標預設核心為 6.18，7.4 是測試核心。

**在哪裡新增套件？**
在 `config/x86_64.config` 中新增 `CONFIG_PACKAGE_<名稱>=y`，或開啟 `all_kmods` / `all_nonshared`，讓本次編譯產出全部可安裝套件。

**可以編譯路由器等其他目標嗎？**
不可以。本儲存庫刻意只做 x86_64，設定、指令稿與版本命名都以該目標為前提。

## 致謝

- [sbwml/actions](https://github.com/sbwml/actions) 提供的釋放磁碟與 LLVM 安裝動作。
- [ophub](https://github.com/ophub) 與 [VIKINGYFY](https://github.com/VIKINGYFY) 的編譯工作流程思路，如快取鍵設計與保留清理。
- [OpenWrt](https://openwrt.org/) 專案及其貢獻者提供的韌體本身。

## 授權條款

本儲存庫使用 [MIT 授權條款](LICENSE)。OpenWrt、其 feeds 以及韌體內的套件保留各自的授權條款；這裡的 MIT 授權只涵蓋本儲存庫的工作流程、指令稿、設定與文件。刷機風險自負。
