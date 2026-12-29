# Build

## Trigger

Builds are manual only and take no inputs. Run **Actions → Build
toolchain x86_64** once first: it compiles tools and the toolchain
and pushes them as zstd chunks in GHCR image layers
(`ghcr.io/minimaxflora/openwrt-base-cache-x86_64:latest`, adapted from
smallprogram/OpenWrtAction; GHCR has no 2 GB release-asset limit).
Then run **Actions → Build OpenWrt x86_64**, which pulls and restores
that cache instead of compiling the toolchain again, and fails fast
with a clear message if the cache image is missing. Rerun the
toolchain workflow only when the source toolchain, gcc version, or
config changes. It never restores the old cache image: a manual run
always recompiles tools and toolchain from scratch and republishes a
fresh cache, so a stale or poisoned cache is replaced instead of
carried forward. `dl/` timestamps are backdated so make does not
rebuild over fresh tarballs. Pushing code never compiles firmware; it only
runs QC.

The same build also collects the target's `packages` directory
(`bin/targets/x86/64/packages` or `bin/targets/mediatek/filogic/packages`)
as the kmod feed. When the target's exact kernel version folder
(`x86_64/7.4~<vermagic>-r1` or `mediatek_filogic/7.4~<vermagic>-r1`)
is not on the `kmod` branch of `MinimaxFlora/openwrt_core` yet, it
signs the apk index with the `APK_PRIVATE_KEY` secret and uploads
`<target>-7.4-<vermagic>-r1.tar.gz` (the asset name replaces the tilde
with a dash, like sbwml) into the one shared `kmod-snapshot` release
all targets use, before the firmware release. The publish only adds
that archive or replaces the same-named one (`gh release upload
--clobber`, creating the release only when it does not exist yet);
it never deletes the release, the other targets' assets, or old
kernels' assets, and `sha256sums` is recomputed over every asset in
the release afterwards. It then sends a `repository_dispatch` `sync`
event to `MinimaxFlora/openwrt_core` (via the `WORKFLOW_TOKEN`
secret, a fine-grained PAT with Contents read/write on that
repository only); `openwrt_core` then syncs the archives into the
accumulating feed at https://kmod.tatalvpai.vip/x86_64/ and
https://kmod.tatalvpai.vip/mediatek_filogic/ / https://kmod.tatalvpai.vip/qualcommax_ipq60xx/ right away; there is no hourly poll, so a failed dispatch needs a
manual sync run in openwrt_core.
This repository's own Pages site only serves the OTA index at
https://api.tatalvpai.vip/openwrt-25.12.json from the `api` branch:
one index shared by all targets, each build merging its own device
entries and keeping the other targets' (`scripts/ota-publish.sh`).
An unchanged vermagic skips kmod publishing. Kmod packages only install on a kernel with the identical
vermagic hash. The firmware overlay (`files/`) presets the public key
and a first-boot script that writes the matching feed URL.

**Actions → Debug package** verbose-builds one package by name or path
(`compile` or `host-compile` for host tools such as gn, cleaned first
by default) in the same environment, so the exact error line is
visible without a full build.

**Actions → Build U-Boot** is a separate manual workflow with no
inputs: it builds FIP and BL2 images for every MT798x model from
Yuzhii0718/bl-mt798x-dhcpd `master` (version 2025, default variant,
bootstrap failsafe theme, `MULTI_LAYOUT` + `FIXED_MTDPARTS`, build
log, BL2 copied) on `ubuntu-26.04` and publishes the fixed `uboot`
release with shortened asset names. It does not need the toolchain
cache.

Every build clones the `kernel-7.4` branch of `zerowrt/zerowrt`
with `--depth 1`, builds the 7.4 testing kernel with all kernel modules
and non-shared packages (fixed in `config/x86_64.config`), and publishes
the `x86_64` release, replacing the previous one.

The job runs on `ubuntu-26.04` with a 350-minute timeout. Builds queue
instead of cancelling each other.

## What the run does

1. Frees disk space and adds swap (inlined free-disk step, before
   checkout).
2. Checks out this repository and installs LLVM 23.0.1 into `/opt/clang`
   (inlined step; tarball from sbwml/openwrt-llvm-toolchain releases).
3. Installs build dependencies with `scripts/install-dependencies.sh`.
4. Clones the source and records `SOURCE_SHA`.
5. Updates and installs all feeds, then clones third-party packages
   that stay out of the zerowrt feeds (Nikki; Argon now lives in the zerowrt luci feed)
   into `openwrt/package/` with `scripts/clone-extra-packages.sh`,
   then restores every source file's mtime to its last-commit time
   (`scripts/restore-mtime.py`, both build modes; clones are blobless
   so history is cheap), because stamp names hash mtimes and fresh
   checkout times would rename them all.
6. Pulls the GHCR toolchain cache image (the only cache; there is
   no `actions/cache`) and restores `build_dir`/`staging_dir`/`dl`
   (`scripts/cache-restore.sh`, touching `staging_dir`/`tmp`
   timestamps so make skips rebuilding the toolchain). Then installs
   the `files/` overlay.
7. Prepares and asserts the config (`scripts/prepare-config.sh`).
8. Downloads package sources and deletes truncated top-level tarballs
   in `dl/` (never recursing into `dl/go-mod-cache`, whose small
   `.mod`/`.info`/source files are valid module-cache content).
9. Compiles with `make -j$(nproc)`, retrying as `make -j1 V=s` on failure
   so the real error is visible in the log.
10. Organizes firmware into `upload/`, appends the kmod archive to
    the shared `kmod-snapshot` when the vermagic is new, uploads
    the artifact, deletes the
    previous device release, publishes the new one, and merges its
    entry into the shared OTA index on the `api` Pages branch.

## Local verification

These checks validate the pipeline without compiling firmware:

```sh
bash tests/run.sh
shellcheck scripts/*.sh tests/*.sh
shfmt -i 4 -d scripts tests
actionlint
yamllint .github/ .yamllint.yml
```

A real firmware build only happens when a maintainer starts the workflow.
