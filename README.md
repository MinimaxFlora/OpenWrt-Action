<p align="center">
  <img src="assets/banner.jpg" alt="OpenWrt-Action" width="100%">
</p>

<p align="center">
  在 GitHub Actions 上手动编译 OpenWrt x86_64、锐捷 X60 New 与qualcommax/ipq60xx 固件（五台 6 MiB 内核分区设备，或其余 19 台 ipq60xx 设备），使用默认的 7.4 内核。
</p>

<p align="center">
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml"><img src="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml/badge.svg" alt="编译"></a>
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/qc.yml"><img src="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/qc.yml/badge.svg" alt="质量检查"></a>
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/releases"><img src="https://img.shields.io/github/v/release/MinimaxFlora/OpenWrt-Action" alt="最新版本"></a>
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/releases"><img src="https://img.shields.io/github/downloads/MinimaxFlora/OpenWrt-Action/total" alt="下载量"></a>
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/stargazers"><img src="https://img.shields.io/github/stars/MinimaxFlora/OpenWrt-Action" alt="星标"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/MinimaxFlora/OpenWrt-Action" alt="许可证"></a>
</p>

<p align="center">
  简体中文 · <a href="README_zh_TW.md">繁體中文</a> · <a href="README_en.md">English</a> · <a href="README_ja.md">日本語</a> · <a href="README_ko.md">한국어</a>
</p>

<p align="center">
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/releases">下载</a> ·
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml">编译</a> ·
  <a href="docs/README.md">文档</a>
</p>

## ✨ 亮点

- 仅手动编译：推送代码不会编译固件，自动运行的只有质量检查工作流。
- 在 `ubuntu-26.04` 运行器上编译 `zerowrt/zerowrt` 的 `zerowrt-25.12` 分支 x86_64、锐捷 X60 New（mediatek/filogic）或 qualcommax/ipq60xx 固件，使用其默认的 7.4 内核，启动工作流时选择架构，qualcommax_ipq60xx_6m 一次编译五台 6 MiB 内核分区设备（京东云 RE-CS-02/RE-CS-07/RE-SS-01、Link NN6000 v1/v2），qualcommax_ipq60xx 一次编译其余 19 台 ipq60xx 设备。
- 每台设备一份 diffconfig（`config/x86_64.config`、`config/mediatek_filogic.config`、`config/qualcommax_ipq60xx_6m.config`, `config/qualcommax_ipq60xx.config`）是配置来源，包含 `CONFIG_ALL_KMODS=y` 与 `CONFIG_ALL_NONSHARED=y`。
- 只有一个缓存：GHCR 上的预编译工具链镜像，由 MinimaxFlora/zerowrt_cache 产出。不用 `actions/cache`，不会撞上仓库 10 GB 缓存上限。恢复缓存前会把源码文件时间还原为每个文件最后一次提交的时间，使 stamp 名称与缓存一致，而不是随检出时间变化；源码更新也只失效它改动过的文件。
- 每次编译都发布对应设备的固定版本（`x86_64`、`mediatek_filogic` 或 `qualcommax_ipq60xx`，标签与名称相同）并替换旧版本，附带默认命名的固件镜像、清单文件、展开后的 `.config`，以及下载后可直接校验的 `sha256sums`。
- 独立的清理工作流负责删除旧版本与旧运行记录，且永不删除 `x86_64`、`mediatek_filogic`、`qualcommax_ipq60xx`、`uboot` 与共享的 `kmod-snapshot` 版本。
- 手动的 U-Boot 工作流从 [Yuzhii0718/bl-mt798x-dhcpd](https://github.com/Yuzhii0718/bl-mt798x-dhcpd) 为所有 MT798x 型号编译 FIP 与 BL2 镜像，并以精简后的文件名发布到固定的 `uboot` 版本。

## 🔨 如何编译

> [!WARNING]
> **编译纯手动触发，推送代码不会编译固件**，自动运行的只有质量检查。工具链缓存由 [MinimaxFlora/zerowrt_cache](https://github.com/MinimaxFlora/zerowrt_cache) 产出，正式编译前请确认对应架构的缓存镜像已建好，缺失时编译会直接失败。

1. 先确认对应设备的预编译工具链缓存镜像已在 GHCR 上（`ghcr.io/minimaxflora/x86_64`、`ghcr.io/minimaxflora/mediatek_filogic`，qualcommax 两个变体共用 `ghcr.io/minimaxflora/qualcommax`），由 [MinimaxFlora/zerowrt_cache](https://github.com/MinimaxFlora/zerowrt_cache) 的 toolchain 工作流产出；工具链、gcc 或配置变化时才需在那边重跑。固件编译还会在内核 vermagic 变化时发布签名内核模块：两台设备都把带 target 前缀的归档（`x86_64-7.4-<vermagic>-r1.tar.gz` / `mediatek_filogic-7.4-<vermagic>-r1.tar.gz` / `qualcommax_ipq60xx_6m-7.4-<vermagic>-r1.tar.gz` / `qualcommax_ipq60xx-7.4-<vermagic>-r1.tar.gz`）追加到同一个共享累积的 `kmod-snapshot` 版本，只添加或同名替换、永不删除旧内核资产，并同步到 https://kmod.tatalvpai.vip/x86_64/ 与 https://kmod.tatalvpai.vip/mediatek_filogic/ / https://kmod.tatalvpai.vip/qualcommax_ipq60xx_6m/ / https://kmod.tatalvpai.vip/qualcommax_ipq60xx/；同时把本设备的条目合并进共享的 OTA 索引 https://api.tatalvpai.vip/openwrt-25.12.json，不会覆盖另一台设备的条目；**Debug package** 可详细编译单个包以查看确切报错。
2. 打开 [Actions 页面](https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml)，选择 **Build OpenWrt** 并选择 `x86_64` 或 `mediatek_filogic` 或 `qualcommax_ipq60xx_6m` / `qualcommax_ipq60xx`。
3. 点击 **Run workflow**。
4. 等待运行结束，下载所选设备的构建产物或版本附件。源码分支与内核固定。

本地编译：`bash build.sh x86_64` 或 `bash build.sh mediatek_filogic`, or `bash build.sh qualcommax_ipq60xx_6m` / `bash build.sh qualcommax_ipq60xx`（`BUILD_SKIP_CACHE=1` 跳过 GHCR 缓存恢复）。

只有拥有写权限的维护者可以启动编译。如需自行编译，请复刻（Fork）本仓库。

> [!IMPORTANT]
> **BTF 不在固件内**：dae / honk 用户请自行下载独立的 `vmlinux-btf` apk 安装。kmod 源按变体分开，6m 设备使用单独的 `qualcommax_ipq60xx_6m`，与标准版 `qualcommax_ipq60xx` 互不混用。

## ⚙️ 配置

修改固件请编辑 `config/x86_64.config`、`config/mediatek_filogic.config` 或 `config/qualcommax_ipq60xx_6m.config`, `config/qualcommax_ipq60xx.config`。它是 diffconfig：`make defconfig` 会按源码默认值展开，所以只写与默认不同的项。默认配置选择 x86_64 通用目标、带简体中文的 LuCI，以及 944 MB 根文件系统分区。

固定开关 `CONFIG_ALL_KMODS=y`、`CONFIG_ALL_NONSHARED=y` 就写在配置文件里。`scripts/prepare-config.sh` 在 `defconfig` 后断言 `CONFIG_TARGET_x86_64=y` 与 `CONFIG_LINUX_7_4=y`。详见 [docs/config.md](docs/config.md)。

## 📦 产物与版本

每次编译都会上传对应设备的构建产物（保留 14 天），并发布标签与名称均为设备名的版本（`x86_64`、`mediatek_filogic` 或 `qualcommax_ipq60xx`）；发布前先删除旧版本与旧标签，附件不会累积。文件保持默认编译名称，例如 `zerowrt-x86-64-generic-squashfs-combined-efi.img.gz`。

刷机前先校验下载文件：

```sh
sha256sum -c *sha256sums
```

UEFI 启动使用 `combined-efi` 镜像，传统 BIOS 启动使用普通的 `combined` 镜像。默认局域网地址为 `10.0.0.1`。刷机前请先备份配置，刷机风险自担。

> [!CAUTION]
> **刷机有变砖风险**，刷前务必备份配置，并认准设备型号与镜像：6m 的五台设备与标准版 19 台设备镜像不能刷错，x86 的 UEFI / 传统 BIOS 镜像也不能混用。

## 🧱 U-Boot

**Build U-Boot** 工作流仅手动触发，从 [Yuzhii0718/bl-mt798x-dhcpd](https://github.com/Yuzhii0718/bl-mt798x-dhcpd) 的 `master` 分支以固定参数为所有 MT798x 型号编译 FIP 与 BL2 镜像：版本 2025、默认变体、bootstrap 故障恢复主题、启用 `MULTI_LAYOUT` 与 `FIXED_MTDPARTS`、保存编译日志、复制 BL2 镜像。它发布固定的 `uboot` 版本（标签与名称相同）并替换旧版本，附件名去掉上游的版本、作者、md5 与时间戳片段，例如 `fip-mt7981_comfast_cf-wr632ax_dhcpd-fixed-parts-multi-layout.bin`。刷 U-Boot 前请先阅读上游 README，刷机风险自担。

> [!CAUTION]
> 刷 U-Boot 前请先阅读上游 README 并备份原厂分区，刷错型号可能导致设备无法启动。

## 🧹 清理

**Cleanup** 工作流仅手动触发，默认直接真删；打开 `dry_run` 则只打印将要删除的内容。它在固定的 `x86_64`、`mediatek_filogic`、`qualcommax_ipq60xx`、`uboot` 与 `kmod-*` 版本之外保留最新 10 个版本（这些固定版本永不删除），并删除 30 天前已完成的运行记录（每个工作流始终保留最新 10 条）。启动时可调整 `keep_releases`、`keep_run_days`、`keep_runs_per_workflow` 与 `dry_run`。

## 🔧 工作原理

编译先释放磁盘空间（`MinimaxFlora/actions@free-disk`，必须在检出代码之前，因为它把合并卷挂载到工作区），然后检出本仓库、用 `MinimaxFlora/actions` 的 setup 分支安装编译依赖和 LLVM 23.0.1、克隆 OpenWrt 源码、更新 feeds、把源码文件时间还原为每个文件最后一次提交的时间、恢复 GHCR 工具链缓存、准备并校验配置、下载源码、编译（失败时自动单线程详细重试），最后整理、上传并发布所选目标的版本（x86_64/mediatek 替换旧版本，qualcommax 两个变体追加到共享 tag），同时在 vermagic 变化时发布签名内核模块包，并更新共享 OTA 索引中本设备的条目。完整链路与设计取舍见 [docs/architecture.md](docs/architecture.md)。

## 📚 文档

- [docs/README.md](docs/README.md) — 文档索引
- [docs/build.md](docs/build.md) — 编译流程
- [docs/config.md](docs/config.md) — diffconfig 规则
- [docs/release.md](docs/release.md) — 产物、版本与清理
- [docs/troubleshooting.md](docs/troubleshooting.md) — 常见故障与修复

## ❓ 常见问题

**为什么推送代码不会编译固件？**
完整编译需要数小时，所以编译是刻意的手动操作。推送只运行快速的质量检查工作流。

**如何编译 7.4 以外的内核？**
只改配置做不到：在 `zerowrt-25.12` 源码分支上 7.4 是默认内核，没有测试内核开关。换内核需要在你的复刻仓库里改源码分支与目标内核；本仓库始终编译 7.4。

**在哪里添加软件包？**
要放进镜像的软件包在 `config/x86_64.config` 中添加 `CONFIG_PACKAGE_<名称>=y`。全部内核模块与非共享软件包已经会编译为可安装软件包。

**可以编译路由器等其他目标吗？**
只支持 x86_64、锐捷 X60 New 与上述 qualcommax/ipq60xx 设备；其他目标需要各自的配置、缓存镜像与版本。

## 🙏 致谢

- [MinimaxFlora/actions](https://github.com/MinimaxFlora/actions) 提供的释放磁盘、依赖安装与 LLVM 安装分支，以及作为其参考的 [sbwml/actions](https://github.com/sbwml/actions)（MIT）。
- [ophub](https://github.com/ophub) 与 [VIKINGYFY](https://github.com/VIKINGYFY) 的编译工作流思路，如缓存键设计与保留清理。
- [OpenWrt](https://openwrt.org/) 项目及其贡献者提供的固件本身。

## 📄 许可证

本仓库使用 [MIT 许可证](LICENSE)。OpenWrt、其 feeds 以及固件内的软件包保留各自的许可证；这里的 MIT 许可证只覆盖本仓库的工作流、脚本、配置与文档。刷机风险自担。
