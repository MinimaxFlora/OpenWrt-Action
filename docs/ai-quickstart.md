# AI quickstart

> Goal: build `zerowrt/zerowrt` x86_64, mediatek/filogic
> (Ruijie RG-X60 New), and qualcommax/ipq60xx (five 6 MiB-kernel devices in qualcommax_ipq60xx_6m, the other 19 ipq60xx devices in qualcommax_ipq60xx) firmware manually on GitHub Actions
> (`ubuntu-26.04`) from the `kernel-7.4` branch with the 7.4 testing
> kernel, and publish the `x86_64`, `mediatek_filogic`, and `qualcommax_ipq60xx` releases.
> Pushing code must never compile firmware.
>
> Before changing workflows, caches, config, feeds, or release
> publishing, read [`pitfalls.md`](pitfalls.md): it records the
> failures that already cost full builds, which root causes are
> proven, and which are still hypotheses.

## What this is

A build pipeline only: twelve workflows, fourteen shell scripts in `scripts/`,
three diffconfigs,
five READMEs, and these docs. There is no OpenWrt source in this repository;
the build clones `https://github.com/zerowrt/zerowrt.git` at run time.
The x86 target defaults to kernel 6.18 and offers 7.4 as
`KERNEL_TESTING_PATCHVER`, so a 7.4 build requires
`CONFIG_TESTING_KERNEL=y`.

## Build chain

`free-disk` → checkout → `install-llvm` → `install-dependencies.sh` → clone
source → feeds → `clone-extra-packages.sh` → `restore-mtime.py`
(source mtimes restored to each file's last-commit time) → GHCR toolchain
restore (the only cache) → overlay →
`prepare-config.sh` → config assertions →
`make download` → compile → `organize-firmware.sh` → kmod collect and
conditional publish (shared accumulating `kmod-snapshot`) → artifact upload →
`release-notes.sh` → replace the device release → merge the device
entry into the shared OTA index. Details in
[`architecture.md`](architecture.md).

## Repository map

| Path | Role |
| --- | --- |
| `.github/workflows/build.yml` | Manual entry with arch choice (x86_64 default / mediatek_filogic / qualcommax_ipq60xx_6m / qualcommax_ipq60xx). |
| `.github/workflows/build-x86_64.yml` | Reusable x86_64 build; appends its kmod archive to the shared kmod-snapshot on a new vermagic and merges its OTA index entries. |
| `.github/workflows/build-mediatek.yml` | Reusable mediatek/filogic build; appends its kmod archive to the shared kmod-snapshot on a new vermagic and merges its OTA index entry. |
| `.github/workflows/toolchain-mediatek.yml` | Manual mediatek tools/toolchain prebuild into its own GHCR cache image. |
| `.github/workflows/build-qualcommax.yml` | Reusable qualcommax/ipq60xx build; appends its kmod archive to the shared kmod-snapshot on a new vermagic and merges its OTA index entry. |
| `.github/workflows/toolchain-qualcommax.yml` | Manual qualcommax tools/toolchain prebuild into its own GHCR cache image. |
| `.github/workflows/qc.yml` | Lint and tests on push, pull request, and manual runs. |
| `.github/workflows/cleanup.yml` | Manual retention cleanup; deletes for real unless `dry_run` is on. |
| `.github/workflows/uboot.yml` | Manual all-model U-Boot (FIP + BL2) build from Yuzhii0718/bl-mt798x-dhcpd master, fixed `uboot` release. |
| `.github/workflows/toolchain.yml` | Manual entry with arch choice for toolchain prebuilds. |
| `.github/workflows/toolchain-x86_64.yml` | Reusable x86_64 tools/toolchain prebuild into the GHCR cache image. |
| `.github/workflows/debug.yml` | Manual verbose single-package build for error diagnosis. |
| `.github/workflows/pages.yml` | Deploy the `api` branch (OTA index) to GitHub Pages. |
| `config/x86_64.config` | x86_64 diffconfig source. |
| `config/mediatek_filogic.config` | Mediatek/filogic diffconfig source (Ruijie RG-X60 New). |
| `config/qualcommax_ipq60xx_6m.config`, `config/qualcommax_ipq60xx.config` | Qualcommax/ipq60xx diffconfig sources (6m: five devices; standard: 19 devices; multi-profile). |
| `scripts/install-dependencies.sh` | Runner-native apt dependency install. |
| `scripts/prepare-config.sh` | Apply diffconfig, run `defconfig`, assert target/kernel. |
| `scripts/organize-firmware.sh` | Collect default-named artifacts, regenerate `sha256sums`. |
| `scripts/release-notes.sh` | Generate traceable release notes. |
| `scripts/cleanup.sh` | Prune releases and runs with the `gh` CLI. |
| `scripts/uboot-rename.sh` | Shorten upstream FIP/BL2 asset names for the `uboot` release. |
| `scripts/clone-extra-packages.sh` | Clone Nikki, swap in sbwml nginx (uhttpd out of LuCI deps), uwsgi/rpcd timeouts, bash root shell. |
| `scripts/restore-mtime.py` | Restore source mtimes to each file's last-commit time so stamp names survive the cache restore. |
| `scripts/cache-save.sh` | Pack build_dir/staging_dir/dl as GHCR image layers. |
| `scripts/cache-restore.sh` | Restore the GHCR cache so make skips the toolchain. |
| `scripts/docker-setup.sh` | Move docker data root onto the big volume. |
| `scripts/kmod-collect.sh` | Collect kmod apk files under the kernel version folder; all targets share the `kmod-snapshot` tag. |
| `scripts/kmod-published.sh` | Check whether a target's vermagic folder is already in openwrt_core. |
| `scripts/kmod-publish.sh` | Add/replace one target archive in the shared `kmod-snapshot` release and recompute its `sha256sums`; never deletes assets. |
| `scripts/debug-resolve.sh` | Resolve a package name or path to its make target. |
| `scripts/kmod-sign` | Sign kmod apk files and the packages.adb index. |
| `scripts/ota-index.py` | Generate one target's OTA entries, merging the other targets' from the existing index. |
| `scripts/ota-publish.sh` | Publish the merged OTA index to the `api` Pages branch (shared by all builds). |
| `files/` | Firmware overlay: 99-custom.sh first-boot defaults, sysctl tuning, root bashrc/profile (feed key copied from `.github/keys/`). |
| `.github/pages/` | Directory-listing assets for the api site (shared with openwrt_core). |
| `tests/run.sh` | Synthetic-fixture repository tests. |
| `assets/banner.jpg` | Single shared banner for all five READMEs. |

## Hard constraints

- Manual trigger gate: never add `push`, `pull_request`, or `schedule` to
  `build.yml`, and never start a build without the maintainer explicitly
  asking. Pushing runs QC only.
- Step order: the inlined free-disk step runs before `actions/checkout`
  (it mounts the merged volume on the workspace) and before the inlined
  LLVM install step (it clears `/opt`).
- Never use the upstream openwrt-build-setup action: it hardcodes noble
  (24.04) apt sources that break the `ubuntu-26.04` runner. Dependencies
  live in `scripts/install-dependencies.sh`.
- The build entry takes one arch choice: fixed `kernel-7.4` source
  branch, fixed per-device release tag and name (`x86_64` /
  `mediatek_filogic`), previous release replaced each build. Kmod
  kmod release is the one shared accumulating `kmod-snapshot` for
  all targets: asset names are target-prefixed
  (`x86_64-7.4-<vermagic>-r1.tar.gz` /
  `mediatek_filogic-7.4-<vermagic>-r1.tar.gz` / `qualcommax_ipq60xx-7.4-<vermagic>-r1.tar.gz`), a publish only adds
  or same-name replaces its own archive, old assets and old vermagic
  folders are never deleted, and the feed layout is
  `kmod.tatalvpai.vip/<x86_64|mediatek_filogic>/<kernel-version>/`.
  All builds also merge into one OTA index without dropping the
  other targets' entries.
- `config/x86_64.config` and `config/mediatek_filogic.config` are the
  config sources, including `CONFIG_TESTING_KERNEL=y`,
  `CONFIG_ALL_KMODS=y`, and `CONFIG_ALL_NONSHARED=y`.
- Cleanup workflow inputs reach shell only through `env:`, never
  interpolated into `run:` scripts. Cleanup deletes for real by
  default and never prunes `x86_64`, `mediatek_filogic`, `qualcommax_ipq60xx`, `uboot`, or
  `kmod-*` releases.
- `uboot.yml` is manual only with fixed parameters (all models,
  upstream master, version 2025, default variant, bootstrap theme,
  multi-layout + fixed mtdparts, build log, copy BL2) and publishes
  the fixed `uboot` release with shortened asset names.
- GHCR is the only cache (see `architecture.md` "Cache"): never add
  `actions/cache` steps back (old ccache/`dl/` entries blew the
  10 GB repository limit and carried a corrupted go-mod-cache),
  never delete files recursively under `dl/` (truncated-tarball
  cleanup is top-level `-maxdepth 1` only), and never
  `rm -rf dl/go-mod-cache` as a routine workaround. `CONFIG_CCACHE`
  stays off. `toolchain.yml` restores no cache: rerunning it
  rebuilds and republishes the GHCR image from scratch.
- Comments are English only, one concise why-line. Preserve license headers.
- All five READMEs change together, same section order, fully translated,
  one shared banner.
- Batch changes locally, verify, push once. No empty commits. Do not edit
  published releases; change the generating code instead.

## Verify

```sh
bash tests/run.sh
shellcheck scripts/*.sh tests/*.sh
shfmt -i 4 -d scripts tests
actionlint
yamllint .github/ .yamllint.yml
```

QC never compiles firmware. A green QC run does not prove a firmware build
works; only a maintainer-triggered manual build proves that.

## Failure ownership

- Config assertion failures (`CONFIG_TARGET_x86_64` or `CONFIG_LINUX_7_4`
  missing) belong to `config/x86_64.config` or `prepare-config.sh`; fix
  them before any compile starts.
- Dependency failures on the runner belong to
  `scripts/install-dependencies.sh`; check package names against the
  `ubuntu-26.04` archive, not noble.
- Source compile failures belong to `zerowrt/zerowrt`; reproduce with
  the exact commit recorded in the release notes or run
  log before changing this repository.
- Release or cleanup failures belong to `scripts/release-notes.sh`,
  `scripts/cleanup.sh`, or workflow permissions; cleanup deletes for
  real unless `dry_run` was turned on, and its summary line says how
  much was deleted.
- U-Boot build failures belong to the upstream tree or the 26.04
  dependency adaptation in `uboot.yml`; a red run with a published
  release means some boards failed and the release is partial.
