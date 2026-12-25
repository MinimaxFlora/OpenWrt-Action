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

The same build also collects `bin/targets/x86/64/packages` as the
kmod feed. When the exact kernel version folder (`7.4~<vermagic>-r1`)
is not on the `kmod` branch of `MinimaxFlora/openwrt_core` yet, it
signs the apk index with the `APK_PRIVATE_KEY` secret and uploads
`x86_64-7.4-<vermagic>-r1.tar.gz` (the asset name replaces the tilde
with a dash, like sbwml) to the fixed `kmod-snapshot` release before
the firmware release and sends a `repository_dispatch` `sync` event
to `MinimaxFlora/openwrt_core` (via the `WORKFLOW_TOKEN` secret, a
fine-grained PAT with Contents read/write on that repository only);
`openwrt_core` then syncs that archive into the accumulating feed at
https://kmod.tatalvpai.vip/ right away, with an hourly poll as
fallback if the dispatch fails. This repository's
own Pages site only serves the OTA index at
https://api.tatalvpai.vip/openwrt-25.12.json from the `api` branch.
An unchanged vermagic skips kmod publishing. Kmod packages only install on a kernel with the identical
vermagic hash. The firmware overlay (`files/`) presets the public key
and a first-boot script that writes the matching feed URL.

**Actions → Debug package** verbose-builds one package by name or path
(`compile` or `host-compile` for host tools such as gn, cleaned first
by default) in the same environment, so the exact error line is
visible without a full build.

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
5. Restores the two separate Actions cache entries: ccache
   (`openwrt/.ccache`) and downloads (`openwrt/dl`, `dl-v2` namespace;
   see `architecture.md` "Caches" for why they are split and why v1
   `dl/` entries must never be restored).
6. Updates and installs all feeds, then clones third-party packages
   that stay out of the zerowrt feeds (Nikki; Argon now lives in the zerowrt luci feed)
   into `openwrt/package/` with `scripts/clone-extra-packages.sh`.
7. Pulls the GHCR toolchain cache image and restores
   `build_dir`/`staging_dir`/`dl` over the Actions entries
   (`scripts/cache-restore.sh`, touching `staging_dir`/`tmp` timestamps
   so make skips rebuilding the toolchain). The image excludes
   `dl/go-mod-cache`, which stays owned by the Actions `dl/` entry.
   Then installs the `files/` overlay.
8. Prepares and asserts the config (`scripts/prepare-config.sh`).
9. Downloads package sources and deletes truncated top-level tarballs
   in `dl/` (never recursing into `dl/go-mod-cache`, whose small
   `.mod`/`.info`/source files are valid module-cache content).
10. Compiles with `make -j$(nproc)`, retrying as `make -j1 V=s` on failure
   so the real error is visible in the log.
11. Organizes firmware into `upload/`, publishes the kmod archive
    when the vermagic is new, uploads the artifact, deletes the
    previous `x86_64` release, publishes the new `x86_64` release,
    and updates the OTA index on the `api` Pages branch.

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
