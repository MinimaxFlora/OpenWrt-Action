# Architecture

## Build chain

```text
workflow_dispatch (manual only)
        |
        v
sbwml/actions@free-disk        merged volume on workspace, swap 8 GB
        |
        v
actions/checkout@v7            this repository
        |
        v
sbwml/actions@install-llvm     clang into /opt/clang
        |
        v
scripts/install-dependencies.sh  runner-native apt packages
        |
        v
git clone MinimaxFlora/openwrt   depth 1, $SOURCE_REF, record SOURCE_SHA
        |
        v
actions/cache@v6               openwrt/.ccache + openwrt/dl
        |
        v
feeds update -a && feeds install -a
        |
        v
scripts/prepare-config.sh      diffconfig + switches + defconfig + asserts
        |
        v
make download                  then delete truncated files in dl/
        |
        v
make -j$(nproc) || make -j1 V=s
        |
        v
scripts/organize-firmware.sh   prefixed files in upload/, fresh sha256sums
        |
        v
actions/upload-artifact@v7     14-day artifact
        |
        v
scripts/release-notes.sh + softprops/action-gh-release@v3   (optional)
```

## Design decisions

### Manual builds only

A full build takes hours, so `build.yml` accepts only `workflow_dispatch`.
Pushes run the fast QC workflow. This also keeps release creation a
deliberate act with chosen inputs.

### Own dependency script

`sbwml/actions@openwrt-build-setup` hardcodes noble (24.04) apt sources,
which break the `ubuntu-26.04` runner. `scripts/install-dependencies.sh`
keeps its package set, adapted to 26.04 names (`libncurses-dev` instead of
`libncurses5-dev`, plus `libbpf-dev` for the host BPF toolchain), and
installs from the runner-native sources. The optional `docker-init` link is
best-effort so it cannot fail the build.

### Step order

`free-disk` mounts its merged volume on the workspace and clears `/opt`, so
it must run before checkout (which populates the workspace) and before
`install-llvm` (which installs into `/opt/clang`).

### Cache key

The cache key is
`x86-64-<source_ref>-<source_sha>-<hash of config/x86_64.config>` with a
`x86-64-<source_ref>-` restore prefix. Exact hits reuse the same source and
config; prefix hits still warm ccache and `dl/` after source moves.

### Config injection

`config/x86_64.config` is a minimal diffconfig. `prepare-config.sh` appends
developer/ccache/host-BPF options and the three input switches (writing the
`# CONFIG_... is not set` form when off), runs `make defconfig`, then
asserts `CONFIG_TARGET_x86_64=y` and, for the testing kernel,
`CONFIG_LINUX_7_4=y`. Failing here costs seconds instead of hours.

### Release naming

Artifacts and releases are named `openwrt-x86-64-<date>-kernel-<version>`
and tagged `x86_64-<date>-kernel-<version>`, with Asia/Shanghai dates and
the kernel version read from the built manifest, so names describe what
actually built rather than what was requested.

### Cleanup without third-party actions

Retention is enforced by `scripts/cleanup.sh` with the `gh` CLI, so no
third-party deletion action receives write access. It is manual only and
defaults to dry-run.
