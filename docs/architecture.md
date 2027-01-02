# Architecture

## Build chain

```text
workflow_dispatch (manual only)
        |
        v
MinimaxFlora/actions@free-disk merged volume on workspace, swap 8 GB
        |
        v
actions/checkout@v7            this repository
        |
        v
MinimaxFlora/actions@openwrt-build-setup  ubuntu-26.04 apt packages
        |
        v
MinimaxFlora/actions@install-llvm         clang 23.0.1 into /opt/clang
        |
        v
git clone zerowrt/zerowrt   blobless, zerowrt-25.12, record SOURCE_SHA
        |
        v
feeds update -a && feeds install -a
        |
        v
scripts/clone-extra-packages.sh  Nikki clone, sbwml nginx swap, bash root shell
        |
        v
scripts/restore-mtime.py       source mtimes restored per file
        |
        v
scripts/cache-restore.sh       GHCR toolchain cache (fail fast if missing)
        |
        v
files/ overlay + feed key      first-boot defaults, forced 755/644 modes
        |
        v
scripts/prepare-config.sh      diffconfig + defconfig + asserts
        |
        v
make download                  then delete truncated top-level dl/ tarballs
        |
        v
make -j$(nproc) (parallel retry, then -j1 V=s)
        |
        v
scripts/organize-firmware.sh   default-named files in upload/, fresh sha256sums
        |
        v
kmod collect + published check sign/publish only on a new vermagic
        |
        v
actions/upload-artifact@v7     14-day artifact
        |
        v
release-notes.sh + delete old device release + publish device release
        |
        v
OTA index (merged per target) -> api branch (api.tatalvpai.vip)
shared kmod-snapshot (accumulating) -> repository_dispatch (sync) -> openwrt_core
```

## Design decisions

### Manual builds only

A full build takes hours, so `build.yml` accepts only `workflow_dispatch`.
Pushes run the fast QC workflow. The only input is the arch choice
(x86_64, mediatek_filogic, or qualcommax_ipq60xx_6m / qualcommax_ipq60xx): the source branch,
kernel, and per-arch release are fixed. Qualcommax builds five 6 MiB-kernel devices
(qualcommax_ipq60xx_6m) or the other 19 ipq60xx devices
(qualcommax_ipq60xx) in one run (multi-profile, per-device rootfs);
both variants share the release tag and OTA identity, so publishing
appends to the shared release and keeps the other variant's assets;
kmod prefixes and feed folders are separate per variant
(`qualcommax_ipq60xx_6m` vs `qualcommax_ipq60xx`), because fixed
vermagic hides their kernel config split.

### Own setup actions

The upstream openwrt-build-setup action hardcodes noble (24.04) apt
sources, which break the `ubuntu-26.04` runner. The maintainer's
`MinimaxFlora/actions` branches replace it: `free-disk`,
`openwrt-build-setup` (package set adapted to 26.04 names), and
`install-llvm` (clang 23.0.1 from the maintainer's
openwrt-llvm-toolchain fork).

### Step order

The free-disk action mounts its merged volume on the workspace and
clears `/opt`, so it must run before checkout (which populates the
workspace), before the dependency setup, and before the LLVM install
(which installs into `/opt/clang`).

### Cache: GHCR only, no actions/cache

There is exactly one cache per target, produced by the toolchain
workflow in `MinimaxFlora/zerowrt_cache` (this repository has no
toolchain workflow): `ghcr.io/minimaxflora/x86_64:latest`,
`ghcr.io/minimaxflora/mediatek_filogic:latest`, and
`ghcr.io/minimaxflora/qualcommax:latest` (both qualcommax variants),
holding zstd chunks (image layers, adapted from
smallprogram/OpenWrtAction) of `build_dir/`, `staging_dir/`, and
`dl/` whole, `dl/go-mod-cache` included. `build.yml` and
`debug.yml` restore it after feeds and `clone-extra-packages.sh`,
and fail fast if it is missing; the cache must already exist from
zerowrt_cache before a firmware build. Do not re-add `actions/cache` steps (ccache or
download entries): they were removed on purpose. The repository
Actions-cache limit is 10 GB total, and the old entries reached
12.3 GB (three ~4.1 GB entries) and started evicting; a restored
`dl/` entry also carried a go-mod-cache corrupted by a recursive
small-file cleanup (see `pitfalls.md`). With GHCR only, package
sources and Go modules not already in the toolchain image's `dl/`
download fresh each build, and `CONFIG_CCACHE` stays off: that is
the accepted trade-off, not an oversight to "fix" by adding cache
steps back.

Stamp names hash file mtimes, so `build.sh` runs
`scripts/restore-mtime.py` after `clone-extra-packages.sh` and before
the restore: every file in every repository in
the tree (main source, feeds, Nikki, the nested nginx swap) gets its
last-commit time back, the smallprogram Git Restore Mtime approach.
Clones are blobless (`--filter=blob:none`, feeds unshallowed the same
way after the feeds script's shallow clone), so history costs
commit/tree objects only, never historical blobs. Without it,
checkout times rename every stamp and the restored cache rebuilds
tools anyway; with it, a source commit invalidates only the
directories it touched, so the toolchain cache survives source
updates (see `pitfalls.md`).

Rebuild a cache in zerowrt_cache when the source toolchain, gcc
version, or config changes, or when a clean GHCR cache is wanted.

### Config

The four `config/<arch>.config` files are
minimal diffconfigs holding the fixed switches
(`CONFIG_ALL_KMODS=y` and `CONFIG_ALL_NONSHARED=y`; kernel 7.4 is
the source branch default, so no testing-kernel switch exists). `prepare-config.sh` appends nothing,
runs `make defconfig`, then asserts the target symbol and
`CONFIG_LINUX_7_4=y`. Failing here costs seconds instead of hours.

### Release naming

The firmware release tag and name are fixed per target (`x86_64` /
`mediatek_filogic` / shared `qualcommax_ipq60xx`); x86_64 and
mediatek builds delete the previous firmware release and its tag
before publishing, so their assets never accumulate, while the two
qualcommax variants append to the shared tag and keep each other's
assets (merged `sha256sums`).
Kmods are the opposite: all targets share the one fixed
`kmod-snapshot` release, asset names carry the target prefix
(`x86_64-7.4-<vermagic>-r1.tar.gz` /
`mediatek_filogic-7.4-<vermagic>-r1.tar.gz` / `qualcommax_ipq60xx_6m-7.4-<vermagic>-r1.tar.gz` / `qualcommax_ipq60xx-7.4-<vermagic>-r1.tar.gz`), and a publish only adds
its own archive or replaces the same-named one — a new kernel only
adds, and old assets and old vermagic folders are never deleted.
Firmware files keep their default build
names (`zerowrt-x86-64-generic-*.img.gz`,
`zerowrt-mediatek-filogic-ruijie_rg-x60-new-*-sysupgrade.bin`) with no
date or kernel prefix.

### One build for firmware and kmod

Firmware and kmod come from the same compile, so each build collects
the kmod feed after organizing firmware and checks the `kmod` branch
of `MinimaxFlora/openwrt_core` for the target's exact vermagic folder
(`<target>/7.4~<vermagic>-r1` for the four kmod targets).
A new vermagic (or the first run, with no folder yet) signs and
appends its target-prefixed archive to the shared `kmod-snapshot`
release (`scripts/kmod-publish.sh`: `gh release upload --clobber`,
creating the release only when missing, so a tag the other target
created first never blocks this one; `sha256sums` is then recomputed
over every asset in the release) before the firmware release, then
sends a `repository_dispatch` event (`event-type: sync`, like sbwml)
to `MinimaxFlora/openwrt_core` so its sync workflow runs immediately.
Cross-repository dispatch cannot use `GITHUB_TOKEN`; it needs the
`WORKFLOW_TOKEN` secret, a fine-grained PAT limited to `openwrt_core`
with Contents read/write. The dispatch step is `continue-on-error`
and there is no hourly poll, so a missing or expired token leaves
the feed stale until a manual sync run, without blocking the
firmware release.
`openwrt_core` downloads those archives and serves the accumulating
feed at kmod.tatalvpai.vip under `<target>/<kernel-version>/` for
the four kmod targets, keeping one Pages site per repository.
This repository's Pages site is only the OTA API on the `api` branch
(api.tatalvpai.vip): one index shared by all targets, where each
build merges its own device entries (`scripts/ota-publish.sh` +
`scripts/ota-index.py --merge`) and keeps the other targets'. An
unchanged vermagic skips signing and
publishing entirely. The trade-off: adding a kmod package without a
kernel change does not republish; delete the folder from the
`openwrt_core` `kmod` branch to force it.

### Debug workflow

`debug.yml` repeats the build environment without the free-disk
expansion or the docker data-root move (one package does not need the
merged volume; maintainer decision, 2026-12-25), then verbose-builds one
input package (`compile` or `host-compile`, cleaned first by default).
The input may be a bare name (`quickfile`), the feed-clone path
(`feeds/packages/net/quickfile`), or the make-target path
(`package/feeds/packages/quickfile`); `scripts/debug-resolve.sh`
normalizes all three to the `package/feeds/...` symlink target.
so the exact error line appears in minutes instead of after a full
parallel build and its single-thread retry. Clean and compile failures
do not fail the workflow: the outcome is written to the run summary and
the verbose log is still uploaded as the `debug-log` artifact.

### Cleanup without third-party actions

Retention is enforced by `scripts/cleanup.sh` with the `gh` CLI, so no
third-party deletion action receives write access. It is manual only,
deletes for real by default (`dry_run` is opt-in), and never deletes
the fixed `x86_64`, `mediatek_filogic`, `qualcommax_ipq60xx`, `uboot`, or `kmod-*` releases.

### U-Boot from upstream, fixed parameters

`uboot.yml` is manual only with no inputs: it clones
Yuzhii0718/bl-mt798x-dhcpd `master`, writes the all-boards `.config`
(version 2025, default variant, bootstrap theme, multi-layout plus
fixed mtdparts, build log, copy BL2), and runs upstream's own
`make ... build` on `ubuntu-26.04`. Upstream's dependency list only
exists for 22.04, so the workflow installs the same packages adapted
to 26.04 (no python2.7, `qemu-user-binfmt` instead of
`qemu-user-static`). Asset names are shortened by
`scripts/uboot-rename.sh` and published to the fixed `uboot` release.
