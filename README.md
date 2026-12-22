<p align="center">
  <img src="assets/banner.jpg" alt="OpenWrt-Action" width="100%">
</p>

<p align="center">
  Build OpenWrt x86_64 firmware on GitHub Actions, manually, with the 7.4 testing kernel by default.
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
  <a href="README_zh.md">简体中文</a> · <a href="README_zh_TW.md">繁體中文</a> · English · <a href="README_ja.md">日本語</a> · <a href="README_ko.md">한국어</a>
</p>

<p align="center">
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/releases">Download</a> ·
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml">Build</a> ·
  <a href="docs/README.md">Docs</a>
</p>

## Highlights

- Manual builds only: pushing code never compiles firmware; only the QC workflow runs automatically.
- Builds `MinimaxFlora/openwrt` for x86_64 on an `ubuntu-26.04` runner, defaulting to the `kernel-7.4` branch with the 7.4 testing kernel enabled.
- One diffconfig (`config/x86_64.config`) is the single source of truth; build switches are injected from workflow inputs.
- ccache and download caches keyed by source ref, source commit, and config hash, with a prefix fallback.
- Every release ships prefixed firmware images, the manifest, the expanded `.config`, and a `sha256sums` file that verifies as downloaded.
- A separate cleanup workflow prunes old releases and workflow runs, defaulting to dry-run.

## How to build

1. Open the [Actions tab](https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml) and choose **Build OpenWrt x86_64**.
2. Click **Run workflow**.
3. Adjust the inputs if needed; the defaults build the `kernel-7.4` branch with the 7.4 testing kernel and publish a release.
4. Wait for the run to finish, then download the artifact or the release assets.

Only maintainers with write access can start a build. Fork the repository to run your own builds.

## Inputs

| Input | Type | Default | Description |
| --- | --- | --- | --- |
| `source_ref` | string | `kernel-7.4` | Branch, tag, or ref of `MinimaxFlora/openwrt` to build. |
| `testing_kernel` | boolean | `true` | Build the 7.4 testing kernel (`CONFIG_TESTING_KERNEL=y`) instead of the default 6.18 kernel. |
| `all_kmods` | boolean | `false` | Build all kernel modules (`CONFIG_ALL_KMODS=y`). |
| `all_nonshared` | boolean | `false` | Build all non-shared packages (`CONFIG_ALL_NONSHARED=y`). |
| `publish_release` | boolean | `true` | Publish a GitHub release after a successful build. |

## Configuration

Edit `config/x86_64.config` to change the firmware. It is a diffconfig: `make defconfig` expands it against the source defaults, so only list what differs. The default config selects the x86_64 generic target, LuCI with Simplified Chinese, and a 512 MB root filesystem partition.

Do not hardcode `CONFIG_TESTING_KERNEL`, `CONFIG_ALL_KMODS`, or `CONFIG_ALL_NONSHARED` in the config file; `scripts/prepare-config.sh` injects them from the workflow inputs and asserts `CONFIG_TARGET_x86_64=y` (and `CONFIG_LINUX_7_4=y` when the testing kernel is on) after `defconfig`. See [docs/config.md](docs/config.md).

## Artifacts and releases

Each build uploads an artifact named `openwrt-x86-64-<date>-kernel-<version>` (kept for 14 days) and, when `publish_release` is on, a release tagged `x86_64-<date>-kernel-<version>`. Dates use Asia/Shanghai time. Files inside carry the same prefix, for example `openwrt-x86-64-2026.12.22-1030-kernel-7.4-openwrt-x86-64-generic-squashfs-combined-efi.img.gz`.

Verify downloads before flashing:

```sh
sha256sum -c *sha256sums
```

Use the `combined-efi` image for UEFI boot and the plain `combined` image for legacy BIOS boot. The upstream default LAN address is `192.168.1.1`. Back up your configuration first; flashing is at your own risk.

## Cleanup

The **Cleanup** workflow is manual only and defaults to dry-run, so the first run only prints what would be deleted. It keeps the newest 10 releases and deletes completed workflow runs older than 30 days (always keeping the newest 10 runs per workflow). Adjust `keep_releases`, `keep_run_days`, and `dry_run` when starting it.

## How it works

The build frees disk space first (`sbwml/actions@free-disk`, before checkout, because it mounts the merged volume on the workspace), checks out this repository, installs LLVM (`sbwml/actions@install-llvm`), installs build dependencies from the runner-native apt sources, clones the OpenWrt source, restores caches, updates feeds, prepares and verifies the config, downloads sources, compiles (retrying single-threaded with verbose output on failure), then organizes, uploads, and optionally publishes the firmware. See [docs/architecture.md](docs/architecture.md) for the full chain and design decisions.

## Documentation

- [docs/README.md](docs/README.md) — documentation index
- [docs/build.md](docs/build.md) — inputs and build procedure
- [docs/config.md](docs/config.md) — diffconfig and build switches
- [docs/release.md](docs/release.md) — artifacts, releases, and cleanup
- [docs/troubleshooting.md](docs/troubleshooting.md) — common failures and fixes

## FAQ

**Why does pushing code not build firmware?**
A full build takes hours, so compilation is a deliberate manual action. Pushes only run the fast QC workflow.

**How do I build the default 6.18 kernel instead of 7.4?**
Start the workflow with `testing_kernel` turned off. The x86 target defaults to kernel 6.18, with 7.4 available as the testing kernel.

**Where do I add packages?**
Add `CONFIG_PACKAGE_<name>=y` lines to `config/x86_64.config`, or enable `all_kmods` / `all_nonshared` for a build that produces installable packages for everything.

**Can I build another target, such as a router board?**
No. This repository is intentionally x86_64-only; the config, scripts, and release naming all assume that target.

## Acknowledgements

- [sbwml/actions](https://github.com/sbwml/actions) for the free-disk and LLVM setup actions.
- [ophub](https://github.com/ophub) and [VIKINGYFY](https://github.com/VIKINGYFY) for build-workflow ideas such as cache keying and retention cleanup.
- The [OpenWrt](https://openwrt.org/) project and its contributors for the firmware itself.

## License

This repository is licensed under the [MIT License](LICENSE). OpenWrt, its feeds, and the packages inside the firmware keep their own licenses; the MIT license here covers only the workflows, scripts, config, and documentation in this repository. Flashing firmware is at your own risk.
