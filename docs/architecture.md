# Architecture

## Build chain

```text
workflow_dispatch (manual only)
        |
        v
free-disk (inlined)            merged volume on workspace, swap 8 GB
        |
        v
actions/checkout@v7            this repository
        |
        v
install LLVM (inlined)         clang into /opt/clang
        |
        v
scripts/install-dependencies.sh  runner-native apt packages
        |
        v
git clone zerowrt/zerowrt   depth 1, kernel-7.4, record SOURCE_SHA
        |
        v
actions/cache@v6               openwrt/.ccache + openwrt/dl
        |
        v
feeds update -a && feeds install -a
        |
        v
scripts/clone-extra-packages.sh  Nikki clone, sbwml nginx swap, bash root shell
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
release-notes.sh + delete old x86_64 release + publish x86_64 release
        |
        v
OTA index -> api branch (api.tatalvpai.vip)
kmod-snapshot -> repository_dispatch (sync) -> openwrt_core
```

## Design decisions

### Manual builds only

A full build takes hours, so `build.yml` accepts only `workflow_dispatch`.
Pushes run the fast QC workflow. The build takes no inputs: the source
branch, kernel, and release are fixed, so starting it is the only choice.

### Own dependency script

The upstream openwrt-build-setup action hardcodes noble (24.04) apt
sources,
which break the `ubuntu-26.04` runner. `scripts/install-dependencies.sh`
keeps its package set, adapted to 26.04 names (`libncurses-dev` instead of
`libncurses5-dev`, plus `libbpf-dev` for the host BPF toolchain), and
installs from the runner-native sources. The optional `docker-init` link is
best-effort so it cannot fail the build.

### Step order

The inlined free-disk step mounts its merged volume on the workspace and
clears `/opt`, so it must run before checkout (which populates the
workspace) and before the LLVM install step (which installs into
`/opt/clang`). It lives in `build.yml` rather than `scripts/` because
repository files do not exist on the runner before checkout. Both steps
are adapted from sbwml/actions (MIT, Copyright (c) 2024 Bard); the LLVM
tarball still comes from the sbwml/openwrt-llvm-toolchain releases.

### Cache key

ccache and `dl/` are separate cache entries. The `dl/` key is
`x86-64-dl-v2-kernel-7.4-<source_sha>-<hash of config/x86_64.config>`
with a `x86-64-dl-v2-kernel-7.4-` restore prefix; v2 exists because v1
entries hold a `go-mod-cache` corrupted by a recursive
truncated-download cleanup that deleted its small files, and they must
never be restored again. Exact hits reuse the same source and config;
prefix hits still warm ccache and `dl/` after the branch moves. The
toolchain workflow restores no cache at all, so rerunning it rebuilds
and republishes the GHCR cache from scratch.

### Config

`config/x86_64.config` is a minimal diffconfig and holds the fixed
switches (`CONFIG_TESTING_KERNEL=y`, `CONFIG_ALL_KMODS=y`,
`CONFIG_ALL_NONSHARED=y`, `CONFIG_DEVEL=y`,
`CONFIG_BPF_TOOLCHAIN_HOST=y`). `prepare-config.sh` appends only
`CONFIG_CCACHE=y`, runs `make defconfig`, then asserts
`CONFIG_TARGET_x86_64=y` and `CONFIG_LINUX_7_4=y`. Failing here costs
seconds instead of hours.

### Release naming

The release tag and name are fixed as `x86_64`; each build deletes the
previous release and its tag before publishing, so assets never
accumulate. Firmware files keep their default build names
(`zerowrt-x86-64-generic-*.img.gz`) with no date or kernel prefix.

### One build for firmware and kmod

Firmware and kmod come from the same compile, so `build.yml` collects
the kmod feed after organizing firmware and checks the `kmod` branch
of `MinimaxFlora/openwrt_core` for the exact vermagic folder. A new
vermagic (or the first run, with no folder yet) signs and publishes
the fixed `kmod-snapshot` release before the firmware release, then
sends a `repository_dispatch` event (`event-type: sync`, like sbwml)
to `MinimaxFlora/openwrt_core` so its sync workflow runs immediately.
Cross-repository dispatch cannot use `GITHUB_TOKEN`; it needs the
`WORKFLOW_TOKEN` secret, a fine-grained PAT limited to `openwrt_core`
with Contents read/write. The dispatch step is `continue-on-error`
and `openwrt_core` also polls hourly, so a missing or expired token
only delays the feed instead of blocking the firmware release.
`openwrt_core` downloads that archive and serves the accumulating
feed at kmod.tatalvpai.vip, keeping one Pages site per repository.
This repository's Pages site is only the OTA API on the `api` branch
(api.tatalvpai.vip). An unchanged vermagic skips signing and
publishing entirely. The trade-off: adding a kmod package without a
kernel change does not republish; delete the folder from the
`openwrt_core` `kmod` branch to force it.

### Debug workflow

`debug.yml` repeats the build environment, then verbose-builds one
input package (`compile` or `host-compile`, cleaned first by default)
so the exact error line appears in minutes instead of after a full
parallel build and its single-thread retry. Clean and compile failures
do not fail the workflow: the outcome is written to the run summary and
the verbose log is still uploaded as the `debug-log` artifact.

### Cleanup without third-party actions

Retention is enforced by `scripts/cleanup.sh` with the `gh` CLI, so no
third-party deletion action receives write access. It is manual only,
defaults to dry-run, and never deletes the fixed `x86_64` or `kmod-*` releases.
