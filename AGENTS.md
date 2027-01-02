# AGENTS.md

Read [`docs/ai-quickstart.md`](docs/ai-quickstart.md) first. It is the map for
this repository; this file only pins the hard rules. Before changing
workflows, caches, config, feeds, or release publishing, also read
[`docs/pitfalls.md`](docs/pitfalls.md) and do not repeat the traps
recorded there; treat its hypothesis/unresolved entries as unproven.

## Hard rules

- Firmware builds are manual only. Never add `push`, `pull_request`, or
  `schedule` triggers to `.github/workflows/build.yml`,
  `.github/workflows/build-mediatek.yml`, or
  `.github/workflows/build-qualcommax.yml`, and never trigger a build
  without the maintainer explicitly asking for one. Pushing code must
  not compile firmware; only the QC workflow runs on push.
- Tools/toolchain caches are produced by the toolchain workflow in
  `MinimaxFlora/zerowrt_cache`, not by this repository (its own
  toolchain workflows were deleted). Images are the plain arch names
  `ghcr.io/minimaxflora/x86_64:latest`,
  `ghcr.io/minimaxflora/mediatek_filogic:latest`, and
  `ghcr.io/minimaxflora/qualcommax:latest` (both qualcommax variants
  share the last one: same subtarget and toolchain, only the kernel
  config differs); `build.yml` and `debug.yml` restore them and fail
  fast if missing. Each cache must already exist from zerowrt_cache
  before that target's firmware build; rebuild it there when
  toolchain/gcc/config changes.
- All builds also publish signed kernel modules per exact kernel
  version (`7.4~<vermagic>-r1` folders) to the one shared fixed
  `kmod-snapshot` release. Asset names carry the target prefix
  (`x86_64-7.4-<vermagic>-r1.tar.gz`,
  `mediatek_filogic-7.4-<vermagic>-r1.tar.gz` / `qualcommax_ipq60xx_6m-7.4-<vermagic>-r1.tar.gz` / `qualcommax_ipq60xx-7.4-<vermagic>-r1.tar.gz`); a publish only adds
  its own archive or replaces the same-named one
  (`scripts/kmod-publish.sh`: `gh release upload --clobber`, creating
  the release only when it does not exist yet) and never deletes the
  release, the other targets' assets, or old kernels' assets. A new
  kernel only adds; old assets and old vermagic folders are never
  deleted. After publishing, `sha256sums` is recomputed over every
  asset in the release, all targets included. Publishing happens
  only when that target's vermagic folder
  (`x86_64/7.4~<vermagic>-r1`, `mediatek_filogic/7.4~<vermagic>-r1`, or
  `qualcommax_ipq60xx_6m/7.4~<vermagic>-r1`, or
  `qualcommax_ipq60xx/7.4~<vermagic>-r1`)
  is not yet on the `kmod` branch of `MinimaxFlora/openwrt_core`;
  after publishing, the build sends that repository a
  `repository_dispatch` `sync` event (secret `WORKFLOW_TOKEN`, a PAT
  scoped to `openwrt_core`) so it syncs the release archives into
  the kmod.tatalvpai.vip Pages feed
  (`https://kmod.tatalvpai.vip/x86_64/<kernel-version>/packages.adb`
  and `https://kmod.tatalvpai.vip/mediatek_filogic/ / https://kmod.tatalvpai.vip/qualcommax_ipq60xx_6m/ / https://kmod.tatalvpai.vip/qualcommax_ipq60xx/<kernel-version>/packages.adb`)
  immediately; there is no hourly poll, so a failed dispatch
  needs a manual sync run. This repository
  must not publish a kmod Pages branch. Its own Pages site is only
  the OTA API (`api` branch, api.tatalvpai.vip), one index shared by
  all targets: each build merges its own device entries into the
  existing index and must never drop the other targets' entries.
  Cleanup never prunes `x86_64`, `mediatek_filogic`, `qualcommax_ipq60xx`, `uboot`, or
  `kmod-*` releases (including `kmod-snapshot`). Signing uses the
  `APK_PRIVATE_KEY` secret; the public key is
  `.github/keys/key-build.pem`.
- GHCR is the only cache (details in `docs/architecture.md`
  "Cache"): never add `actions/cache` steps back. The old ccache and
  `dl/` entries blew the 10 GB repository cache limit (12.3 GB) and
  a restored `dl/` carried a go-mod-cache corrupted by a recursive
  small-file cleanup; never delete recursively under `dl/`
  (truncated-tarball cleanup is `-maxdepth 1` top-level only) and
  never `rm -rf dl/go-mod-cache` as a workaround. `CONFIG_CCACHE`
  stays off. `build.sh` runs
  `scripts/restore-mtime.py` after `clone-extra-packages.sh` and before
  the cache restore: stamp names hash file mtimes, and
  fresh checkout times would rename them all and rebuild tools despite
  the restored cache (see `docs/pitfalls.md`); do not remove or reorder
  it. Clones stay blobless (`--filter=blob:none`, feeds unshallowed
  blobless) so per-file last-commit times exist without historical
  blobs; a source commit then invalidates only touched directories,
  not the whole toolchain cache.
- The manual `debug.yml` workflow verbose-builds one input package
  (`compile` or `host-compile`) in the same environment, but without
  the free-disk expansion or docker data-root move; do not add them
  back. Its inputs reach shell only through `env:`, and
  `scripts/debug-resolve.sh` accepts a bare name (`quickfile`), the
  feed-clone path (`feeds/packages/net/quickfile`), or the make path
  (`package/feeds/packages/quickfile`).
- The build entry takes one arch choice input (`x86_64` default or
  `mediatek_filogic` or `qualcommax_ipq60xx_6m` / `qualcommax_ipq60xx`); qualcommax_ipq60xx_6m builds the five 6 MiB-kernel devices in one
  run (JDCloud RE-CS-02/RE-CS-07/RE-SS-01, Link NN6000 v1/v2) and
  qualcommax_ipq60xx builds the other 19 ipq60xx devices, both
  multi-profile with per-device rootfs; the other arches keep their
  single device. The two qualcommax variants share the release tag
  and OTA target identity, but publish kmods under separate prefixes
  (`qualcommax_ipq60xx_6m` / `qualcommax_ipq60xx`): fixed vermagic
  makes their kernel version strings identical while the kernel
  configs differ, so a shared folder would let the first variant's
  publish make the second variant skip its own forever, so publishing appends to the
  shared release (same-named assets clobbered, the other variant's
  assets and merged sha256sums entries kept) and the OTA merge keeps
  both variants' disjoint device entries. Builds always clone the `zerowrt-25.12`
  branch of zerowrt/zerowrt (kernel 7.4 is its default; never re-add
  `CONFIG_TESTING_KERNEL`) and always publish their fixed release (tag and
  name: `x86_64`, `mediatek_filogic`, `qualcommax_ipq60xx`;
  x86_64/mediatek replace the previous one, qualcommax variants
  append to the shared tag).
  `config/x86_64.config`, `config/mediatek_filogic.config`, and
  `config/qualcommax_ipq60xx_6m.config`, `config/qualcommax_ipq60xx.config` are the
  diffconfig sources, including `CONFIG_ALL_KMODS=y` and
  `CONFIG_ALL_NONSHARED=y`. All targets
  publish the kmod feed and the OTA index (one shared accumulating
  `kmod-snapshot` release, one merged OTA index; see the kmod rule
  above), and the first-boot overlay presets the target-prefixed
  kmod feed URL on all targets: the build bakes
  `/etc/zerowrt-kmod-target` (the arch name, so 6m firmware points
  at `qualcommax_ipq60xx_6m`) and 99-custom prefers that marker,
  falling back to the `DISTRIB_TARGET` mapping (`x86/64` → `x86_64`,
  `mediatek/filogic` → `mediatek_filogic`, `qualcommax/ipq60xx` →
  `qualcommax_ipq60xx`) for old firmware without the marker.
- Reusable build workflows run, in order,
  `MinimaxFlora/actions@free-disk` (before checkout: it mounts the merged
  volume on the workspace and clears `/opt`), checkout,
  `MinimaxFlora/actions@openwrt-build-setup` (ubuntu-26.04 dependencies),
  then `MinimaxFlora/actions@install-llvm` (clang 23.0.1 from
  MinimaxFlora/openwrt-llvm-toolchain into `/opt/clang`).
- Third-party packages (Nikki) stay out of the zerowrt feeds;
  all build workflows clone it into `openwrt/package/nikki`
  via `scripts/clone-extra-packages.sh` after feeds install.
- Comments are English only, one concise line explaining why, not what.
  Preserve copyright, license, and security headers.
- All five READMEs (`README.md`, `README_zh_TW.md`, `README_en.md`,
  `README_ja.md`, `README_ko.md`) change together, with the same section
  order and fully translated text. There is one shared banner,
  `assets/banner.jpg` (copied from the maintainer's ZeroWrt assets); do not
  generate per-language banners.
- Batch changes locally, verify, then push once. No empty commits.
- Cleanup workflow inputs always reach shell through `env:`, never
  interpolated directly into `run:` scripts. Cleanup is manual only
  and deletes for real by default; `dry_run` is opt-in (a default
  dry-run once made a successful run delete nothing).
- The manual `uboot.yml` workflow has no inputs and fixed parameters:
  all MT798x models from Yuzhii0718/bl-mt798x-dhcpd `master`, version
  2025 (the `uboot-mtk-20250711` tree; upstream's selectable values
  are 2025/SP1/SP2), default variant, bootstrap failsafe theme,
  `MULTI_LAYOUT` + `FIXED_MTDPARTS`, build log, BL2 copied, on
  `ubuntu-26.04` with upstream's 22.04 dependency list adapted
  (no python2.7, `qemu-user-binfmt`). It publishes the fixed `uboot`
  release (tag and name), replacing the previous one, with asset
  names shortened by `scripts/uboot-rename.sh` (version, author,
  md5, and timestamp segments dropped). Never add push/schedule
  triggers to it or trigger it without the maintainer asking.

## Verify

```sh
bash tests/run.sh
shellcheck build.sh scripts/*.sh tests/*.sh scripts/kmod-sign \
    files/etc/uci-defaults/99-custom.sh
shfmt -i 4 -d build.sh scripts tests files/etc/uci-defaults/99-custom.sh
actionlint
yamllint .github/ .yamllint.yml
```
