# Build

## Trigger

Builds are manual only and take no inputs. In GitHub, open **Actions →
Build OpenWrt x86_64 → Run workflow** and start the run. Pushing code
never compiles firmware; it only runs QC.

Every build clones the `kernel-7.4` branch of `MinimaxFlora/openwrt`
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
6. Updates and installs all feeds.
7. Prepares and asserts the config (`scripts/prepare-config.sh`).
8. Downloads package sources and deletes truncated files under `dl/`.
9. Compiles with `make -j$(nproc)`, retrying as `make -j1 V=s` on failure
   so the real error is visible in the log.
10. Organizes firmware into `upload/`, uploads the artifact, deletes the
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
