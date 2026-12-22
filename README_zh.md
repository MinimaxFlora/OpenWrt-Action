<p align="center">
  <img src="assets/banner.jpg" alt="OpenWrt-Action" width="100%">
</p>

<p align="center">
  在 GitHub Actions 上手动编译 OpenWrt x86_64 固件，默认使用 7.4 测试内核。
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
  简体中文 · <a href="README_zh_TW.md">繁體中文</a> · <a href="README.md">English</a> · <a href="README_ja.md">日本語</a> · <a href="README_ko.md">한국어</a>
</p>

<p align="center">
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/releases">下载</a> ·
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml">编译</a> ·
  <a href="docs/README.md">文档</a>
</p>

## 亮点

- 仅手动编译：推送代码不会编译固件，自动运行的只有质量检查工作流。
- 在 `ubuntu-26.04` 运行器上编译 `MinimaxFlora/openwrt` 的 x86_64 固件，默认使用 `kernel-7.4` 分支并启用 7.4 测试内核。
- 唯一配置来源是 `config/x86_64.config` 一份 diffconfig，编译开关由工作流输入注入。
- ccache 与下载缓存按源码引用、源码提交和配置哈希精确匹配，并带前缀回退。
- 每个版本都附带带前缀的固件镜像、清单文件、展开后的 `.config`，以及下载后可直接校验的 `sha256sums`。
- 独立的清理工作流负责删除旧版本与旧运行记录，默认先演练不真删。

## 如何编译

1. 打开 [Actions 页面](https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml)，选择 **Build OpenWrt x86_64**。
2. 点击 **Run workflow**。
3. 按需调整输入；默认编译 `kernel-7.4` 分支、启用 7.4 测试内核并发布版本。
4. 等待运行结束，下载构建产物或版本附件。

只有拥有写权限的维护者可以启动编译。如需自行编译，请复刻（Fork）本仓库。

## 输入参数

| 输入 | 类型 | 默认值 | 说明 |
| --- | --- | --- | --- |
| `source_ref` | 字符串 | `kernel-7.4` | 要编译的 `MinimaxFlora/openwrt` 分支、标签或引用。 |
| `testing_kernel` | 布尔 | `true` | 编译 7.4 测试内核（`CONFIG_TESTING_KERNEL=y`），而不是默认的 6.18 内核。 |
| `all_kmods` | 布尔 | `false` | 编译全部内核模块（`CONFIG_ALL_KMODS=y`）。 |
| `all_nonshared` | 布尔 | `false` | 编译全部非共享软件包（`CONFIG_ALL_NONSHARED=y`）。 |
| `publish_release` | 布尔 | `true` | 编译成功后发布 GitHub 版本。 |

## 配置

修改固件请编辑 `config/x86_64.config`。它是 diffconfig：`make defconfig` 会按源码默认值展开，所以只写与默认不同的项。默认配置选择 x86_64 通用目标、带简体中文的 LuCI，以及 512 MB 根文件系统分区。

不要把 `CONFIG_TESTING_KERNEL`、`CONFIG_ALL_KMODS`、`CONFIG_ALL_NONSHARED` 写死在配置文件里；`scripts/prepare-config.sh` 会根据工作流输入注入，并在 `defconfig` 后断言 `CONFIG_TARGET_x86_64=y`（启用测试内核时还断言 `CONFIG_LINUX_7_4=y`）。详见 [docs/config.md](docs/config.md)。

## 产物与版本

每次编译都会上传名为 `openwrt-x86-64-<日期>-kernel-<版本>` 的构建产物（保留 14 天）；开启 `publish_release` 时还会发布标签为 `x86_64-<日期>-kernel-<版本>` 的版本。日期使用 Asia/Shanghai 时区。文件内部也带相同前缀，例如 `openwrt-x86-64-2026.12.22-1030-kernel-7.4-openwrt-x86-64-generic-squashfs-combined-efi.img.gz`。

刷机前先校验下载文件：

```sh
sha256sum -c *sha256sums
```

UEFI 启动使用 `combined-efi` 镜像，传统 BIOS 启动使用普通的 `combined` 镜像。上游默认局域网地址为 `192.168.1.1`。刷机前请先备份配置，刷机风险自担。

## 清理

**Cleanup** 工作流仅手动触发，且默认演练模式，第一次运行只会打印将要删除的内容。它保留最新 10 个版本，删除 30 天前已完成的运行记录（每个工作流始终保留最新 10 条）。启动时可调整 `keep_releases`、`keep_run_days` 与 `dry_run`。

## 工作原理

编译先释放磁盘空间（`sbwml/actions@free-disk`，必须在检出代码之前，因为它把合并卷挂载到工作区），然后检出本仓库、安装 LLVM（`sbwml/actions@install-llvm`）、用运行器原生软件源安装编译依赖、克隆 OpenWrt 源码、恢复缓存、更新 feeds、准备并校验配置、下载源码、编译（失败时自动单线程详细重试），最后整理、上传并按需发布固件。完整链路与设计取舍见 [docs/architecture.md](docs/architecture.md)。

## 文档

- [docs/README.md](docs/README.md) — 文档索引
- [docs/build.md](docs/build.md) — 输入参数与编译流程
- [docs/config.md](docs/config.md) — diffconfig 与编译开关
- [docs/release.md](docs/release.md) — 产物、版本与清理
- [docs/troubleshooting.md](docs/troubleshooting.md) — 常见故障与修复

## 常见问题

**为什么推送代码不会编译固件？**
完整编译需要数小时，所以编译是刻意的手动操作。推送只运行快速的质量检查工作流。

**如何编译默认的 6.18 内核而不是 7.4？**
启动工作流时关闭 `testing_kernel`。x86 目标默认内核为 6.18，7.4 是测试内核。

**在哪里添加软件包？**
在 `config/x86_64.config` 中添加 `CONFIG_PACKAGE_<名称>=y`，或开启 `all_kmods` / `all_nonshared`，让本次编译产出全部可安装软件包。

**可以编译路由器等其他目标吗？**
不可以。本仓库刻意只做 x86_64，配置、脚本与版本命名都以该目标为前提。

## 致谢

- [sbwml/actions](https://github.com/sbwml/actions) 提供的释放磁盘与 LLVM 安装动作。
- [ophub](https://github.com/ophub) 与 [VIKINGYFY](https://github.com/VIKINGYFY) 的编译工作流思路，如缓存键设计与保留清理。
- [OpenWrt](https://openwrt.org/) 项目及其贡献者提供的固件本身。

## 许可证

本仓库使用 [MIT 许可证](LICENSE)。OpenWrt、其 feeds 以及固件内的软件包保留各自的许可证；这里的 MIT 许可证只覆盖本仓库的工作流、脚本、配置与文档。刷机风险自担。
