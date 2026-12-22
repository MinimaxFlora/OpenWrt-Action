# Build

## Trigger

Builds are manual only. In GitHub, open **Actions → Build OpenWrt x86_64 →
Run workflow**, adjust the inputs, and start the run. Pushing code never
compiles firmware; it only runs QC.

## Inputs

| Input | Type | Default | Effect |
| --- | --- | --- | --- |
| `source_ref` | string | `kernel-7.4` | Branch, tag, or ref of `MinimaxFlora/openwrt` cloned with `--depth 1`. |
| `testing_kernel` | boolean | `true` | Injects `CONFIG_TESTING_KERNEL=y` for kernel 7.4; off builds the default 6.18 kernel. |
| `all_kmods` | boolean | `false` | Injects `CONFIG_ALL_KMODS=y`. |
| `all_nonshared` | boolean | `false` | Injects `CONFIG_ALL_NONSHARED=y`. |
| `publish_release` | boolean | `true` | Publishes a release after the artifact upload. |

The job runs on `ubuntu-26.04` with a 350-minute timeout. Builds for the
same `source_ref` queue instead of cancelling each other.

## What the run does

1. Frees disk space and adds swap (`sbwml/actions@free-disk`, before
   checkout).
2. Checks out this repository and installs LLVM
   (`sbwml/actions@install-llvm`).
3. Installs build dependencies with `scripts/install-dependencies.sh`.
4. Clones the source and records `SOURCE_SHA`.
5. Restores `openwrt/.ccache` and `openwrt/dl` from cache.
6. Updates and installs all feeds.
7. Prepares and asserts the config (`scripts/prepare-config.sh`).
8. Downloads package sources and deletes truncated files under `dl/`.
9. Compiles with `make -j$(nproc)`, retrying as `make -j1 V=s` on failure
   so the real error is visible in the log.
10. Organizes firmware into `upload/`, uploads the artifact, and optionally
    publishes the release.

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
