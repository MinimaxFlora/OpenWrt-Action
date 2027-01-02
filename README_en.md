<p align="center">
  <img src="assets/banner.jpg" alt="OpenWrt-Action" width="100%">
</p>

<p align="center">
  Build OpenWrt x86_64, Ruijie X60 New, and qualcommax/ipq60xx firmware (five 6 MiB-kernel devices, or the other 19 ipq60xx devices) on GitHub Actions, manually, with the default 7.4 kernel.
</p>

<p align="center">
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml"><img src="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml/badge.svg" alt="Build"></a>
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/qc.yml"><img src="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/qc.yml/badge.svg" alt="QC"></a>
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/releases"><img src="https://img.shields.io/github/v/release/MinimaxFlora/OpenWrt-Action" alt="Release"></a>
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/releases"><img src="https://img.shields.io/github/downloads/MinimaxFlora/OpenWrt-Action/total" alt="Downloads"></a>
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/stargazers"><img src="https://img.shields.io/github/stars/MinimaxFlora/OpenWrt-Action" alt="Stars"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/MinimaxFlora/OpenWrt-Action" alt="License"></a>
</p>

<p align="center">
  <a href="README.md">简体中文</a> · <a href="README_zh_TW.md">繁體中文</a> · English · <a href="README_ja.md">日本語</a> · <a href="README_ko.md">한국어</a>
</p>

<p align="center">
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/releases">Download</a> ·
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml">Build</a> ·
  <a href="docs/README.md">Docs</a>
</p>

## ✨ Highlights

- Manual builds only: pushing code never compiles firmware; only the QC workflow runs automatically.
- Builds the `zerowrt-25.12` branch of `zerowrt/zerowrt` for x86_64, Ruijie X60 New (mediatek/filogic), or qualcommax/ipq60xx on an `ubuntu-26.04` runner with its default 7.4 kernel; pick the architecture when starting the workflow, and qualcommax_ipq60xx_6m builds the five 6 MiB-kernel devices (JDCloud RE-CS-02/RE-CS-07/RE-SS-01, Link NN6000 v1/v2) and qualcommax_ipq60xx builds the other 19 ipq60xx devices, each in one run.
- One diffconfig per device (`config/x86_64.config`, `config/mediatek_filogic.config`, `config/qualcommax_ipq60xx_6m.config`, `config/qualcommax_ipq60xx.config`) is the single source of truth, including `CONFIG_ALL_KMODS=y` and `CONFIG_ALL_NONSHARED=y`.
- One cache only: the prebuilt tools/toolchain image on GHCR, produced by MinimaxFlora/zerowrt_cache. No `actions/cache`, so no 10 GB repository cache limit to blow. Source mtimes are restored to each file's last-commit time before the restore, so stamp names match the cache instead of the checkout time and a source update only invalidates the files it touched.
- Every build publishes its fixed release (`x86_64`, `mediatek_filogic`, or `qualcommax_ipq60xx`, tag and name), replacing the previous one, with default-named firmware images, the manifest, the expanded `.config`, and a `sha256sums` file that verifies as downloaded.
- A separate cleanup workflow prunes old releases and workflow runs and never deletes the `x86_64`, `mediatek_filogic`, `qualcommax_ipq60xx`, `uboot`, or shared `kmod-snapshot` releases.
- A manual U-Boot workflow builds FIP and BL2 images for every MT798x model from [Yuzhii0718/bl-mt798x-dhcpd](https://github.com/Yuzhii0718/bl-mt798x-dhcpd) and publishes them to the fixed `uboot` release with shortened asset names.

## 🔨 How to build

> [!WARNING]
> **Builds are manual only; pushing code never compiles firmware** — only the QC workflow runs automatically. Toolchain caches are produced by [MinimaxFlora/zerowrt_cache](https://github.com/MinimaxFlora/zerowrt_cache); make sure the cache image for your architecture exists before a firmware build, or the build fails fast.

1. Make sure the prebuilt toolchain cache image for the device already exists on GHCR (`ghcr.io/minimaxflora/x86_64`, `ghcr.io/minimaxflora/mediatek_filogic`, or `ghcr.io/minimaxflora/qualcommax` for both qualcommax variants), produced by the toolchain workflow in [MinimaxFlora/zerowrt_cache](https://github.com/MinimaxFlora/zerowrt_cache); rebuild it there only when the toolchain, gcc, or config changes. The firmware build also publishes signed kernel modules whenever the kernel vermagic changes: all devices append their target-prefixed archive (`x86_64-7.4-<vermagic>-r1.tar.gz` / `mediatek_filogic-7.4-<vermagic>-r1.tar.gz` / `qualcommax_ipq60xx_6m-7.4-<vermagic>-r1.tar.gz` / `qualcommax_ipq60xx-7.4-<vermagic>-r1.tar.gz`) to the one shared accumulating `kmod-snapshot` release — only adding or same-name replacing, never deleting old kernels' assets — synced to https://kmod.tatalvpai.vip/x86_64/ and https://kmod.tatalvpai.vip/mediatek_filogic/ / https://kmod.tatalvpai.vip/qualcommax_ipq60xx_6m/ / https://kmod.tatalvpai.vip/qualcommax_ipq60xx/; it also merges its device entry into the shared OTA index at https://api.tatalvpai.vip/openwrt-25.12.json without dropping the other devices; **Debug package** verbose-builds one package to surface its exact error.
2. Open the [Actions tab](https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml) and choose **Build OpenWrt** and pick `x86_64` or `mediatek_filogic` or `qualcommax_ipq60xx_6m` / `qualcommax_ipq60xx`.
3. Click **Run workflow**.
4. Wait for the run to finish, then download the artifact or the release assets for the chosen device. The source branch and kernel are fixed.

Local build: `bash build.sh x86_64` or `bash build.sh mediatek_filogic`, or `bash build.sh qualcommax_ipq60xx_6m` / `bash build.sh qualcommax_ipq60xx` (`BUILD_SKIP_CACHE=1` skips the GHCR cache restore).

Only maintainers with write access can start a build. Fork the repository to run your own builds.

> [!IMPORTANT]
> **BTF is not in the firmware**: dae / honk users download and install the standalone `vmlinux-btf` apk themselves. Kmod feeds are split per variant — 6m devices use their own `qualcommax_ipq60xx_6m`, never mixed with the standard `qualcommax_ipq60xx`.

## ⚙️ Configuration

Edit `config/x86_64.config`, `config/mediatek_filogic.config`, or `config/qualcommax_ipq60xx_6m.config`, `config/qualcommax_ipq60xx.config` to change the firmware. It is a diffconfig: `make defconfig` expands it against the source defaults, so only list what differs. The default config selects the x86_64 generic target, LuCI with Simplified Chinese, and a 944 MB root filesystem partition.

The fixed switches `CONFIG_ALL_KMODS=y` and `CONFIG_ALL_NONSHARED=y` live in the config file. After `defconfig`, `scripts/prepare-config.sh` asserts `CONFIG_TARGET_x86_64=y` and `CONFIG_LINUX_7_4=y`. See [docs/config.md](docs/config.md).

## 📦 Artifacts and releases

Each build uploads a device artifact (kept for 14 days) and publishes the release tagged and named for the device (`x86_64`, `mediatek_filogic`, or `qualcommax_ipq60xx`), deleting the previous release and tag first so assets never accumulate. Files keep their default build names, for example `zerowrt-x86-64-generic-squashfs-combined-efi.img.gz`.

Verify downloads before flashing:

```sh
sha256sum -c *sha256sums
```

Use the `combined-efi` image for UEFI boot and the plain `combined` image for legacy BIOS boot. The default LAN address is `10.0.0.1`. Back up your configuration first; flashing is at your own risk.

> [!CAUTION]
> **Flashing can brick your device.** Back up your configuration first and match the image to your exact model: the five 6m devices and the 19 standard devices must not take each other's images, and x86 UEFI / legacy BIOS images are not interchangeable.

## 🧱 U-Boot

The **Build U-Boot** workflow is manual only and builds FIP and BL2 images for every MT798x model from the `master` branch of [Yuzhii0718/bl-mt798x-dhcpd](https://github.com/Yuzhii0718/bl-mt798x-dhcpd) with fixed parameters: version 2025, default variant, bootstrap failsafe theme, `MULTI_LAYOUT` and `FIXED_MTDPARTS` enabled, build log saved, BL2 images copied. It publishes the fixed `uboot` release (tag and name), replacing the previous one, and shortens asset names by dropping the upstream version, author, md5, and timestamp segments, for example `fip-mt7981_comfast_cf-wr632ax_dhcpd-fixed-parts-multi-layout.bin`. Read the upstream README before flashing U-Boot; flashing is at your own risk.

> [!CAUTION]
> Read the upstream README and back up the factory partitions before flashing U-Boot; a wrong-model image can leave the device unbootable.

## 🧹 Cleanup

The **Cleanup** workflow is manual only and deletes for real by default; turn `dry_run` on to only print what would be deleted. It keeps the newest 10 releases besides the fixed `x86_64`, `mediatek_filogic`, `qualcommax_ipq60xx`, `uboot`, and `kmod-*` releases, which it never deletes, and deletes completed workflow runs older than 30 days (always keeping the newest 10 runs per workflow). Adjust `keep_releases`, `keep_run_days`, `keep_runs_per_workflow`, and `dry_run` when starting it.

## 🔧 How it works

The build frees disk space first (`MinimaxFlora/actions@free-disk`, before checkout, because it mounts the merged volume on the workspace), checks out this repository, installs build dependencies and LLVM 23.0.1 (`MinimaxFlora/actions` setup branches), clones the OpenWrt source, updates feeds, restores source mtimes to each file's last-commit time, restores the GHCR toolchain cache, prepares and verifies the config, downloads sources, compiles (retrying single-threaded with verbose output on failure), then organizes, uploads, and publishes the chosen target's release (x86_64/mediatek replace the previous one; the qualcommax variants append to their shared tag), plus its signed kmod archive on a new vermagic and its entry in the shared OTA index. See [docs/architecture.md](docs/architecture.md) for the full chain and design decisions.

## 📚 Documentation

- [docs/README.md](docs/README.md) — documentation index
- [docs/build.md](docs/build.md) — build procedure
- [docs/config.md](docs/config.md) — diffconfig rules
- [docs/release.md](docs/release.md) — artifacts, releases, and cleanup
- [docs/troubleshooting.md](docs/troubleshooting.md) — common failures and fixes

## ❓ FAQ

**Why does pushing code not build firmware?**
A full build takes hours, so compilation is a deliberate manual action. Pushes only run the fast QC workflow.

**How do I build a different kernel instead of 7.4?**
You cannot from config alone: on the `zerowrt-25.12` source branch 7.4 is the default kernel and there is no testing-kernel switch. A different kernel means changing the source branch and target kernel in your fork; this repository always builds 7.4.

**Where do I add packages?**
Add `CONFIG_PACKAGE_<name>=y` lines to `config/x86_64.config` for packages that belong in the image. All kernel modules and non-shared packages are already built as installable packages.

**Can I build another target, such as a router board?**
Only x86_64, Ruijie X60 New, and the qualcommax/ipq60xx devices above are supported; other targets would need their own config, cache image, and release.

## 🙏 Acknowledgements

- [MinimaxFlora/actions](https://github.com/MinimaxFlora/actions) for the free-disk, dependency setup, and LLVM install branches, and [sbwml/actions](https://github.com/sbwml/actions) (MIT) as their reference.
- [ophub](https://github.com/ophub) and [VIKINGYFY](https://github.com/VIKINGYFY) for build-workflow ideas such as cache keying and retention cleanup.
- The [OpenWrt](https://openwrt.org/) project and its contributors for the firmware itself.

## 📄 License

This repository is licensed under the [MIT License](LICENSE). OpenWrt, its feeds, and the packages inside the firmware keep their own licenses; the MIT license here covers only the workflows, scripts, config, and documentation in this repository. Flashing firmware is at your own risk.
