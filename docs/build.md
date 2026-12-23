# Build

## Trigger

Builds are manual only and take no inputs. Run **Actions → Build
toolchain x86_64** once first: it compiles only the toolchain and
publishes the fixed `toolchain-x86_64` release. Then run **Actions →
Build OpenWrt x86_64**, which downloads and restores that prebuilt
toolchain instead of compiling it again, and fails fast with a clear
message if the toolchain release is missing. Rerun the toolchain
workflow only when the source toolchain, gcc version, or config
changes. Pushing code never compiles firmware; it only runs QC. The
toolchain workflow deliberately restores no dl/ccache cache: its packed
`dl/` must contain only toolchain sources, or the asset exceeds the
2 GB GitHub release limit.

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
5. Restores `openwrt/.ccache` and `openwrt/dl` from cache.
6. Updates and installs all feeds, then clones third-party packages
   that stay out of the zerowrt feeds (Argon theme, which bundles its config page)
   into `openwrt/package/` with `scripts/clone-extra-packages.sh`.
7. Downloads the `toolchain-x86_64` release and restores it
   (`scripts/toolchain-restore.sh`, touching `staging_dir`/`tmp`
   timestamps so make skips rebuilding it).
8. Prepares and asserts the config (`scripts/prepare-config.sh`).
9. Downloads package sources and deletes truncated files under `dl/`.
10. Compiles with `make -j$(nproc)`, retrying as `make -j1 V=s` on failure
   so the real error is visible in the log.
11. Organizes firmware into `upload/`, uploads the artifact, deletes the
    previous `x86_64` release, and publishes the new `x86_64` release.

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
