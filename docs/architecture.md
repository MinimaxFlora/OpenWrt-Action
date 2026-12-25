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

### Caches: three separate caches, do not merge or confuse them

There are three caches with different contents, owners, and lifetimes.
The two `actions/cache@v6` steps look alike because they use the same
action; they are not duplicates, and merging them back into one entry
recreates the go-mod-cache poisoning described below. Only the GHCR
chunk/layer method is adapted from smallprogram/OpenWrtAction; the
ccache/`dl/` split is a local fix, not copied from there.

| Cache | Stored where | Path restored | Contents | Written by |
| --- | --- | --- | --- | --- |
| ccache | GitHub Actions cache | `openwrt/.ccache` | Compiler cache only | `build.yml` / `debug.yml` post-job save |
| download (`dl/`) | GitHub Actions cache | `openwrt/dl` | Source tarballs plus `dl/go-mod-cache` (Go module cache) | `build.yml` / `debug.yml` post-job save |
| toolchain | GHCR image `ghcr.io/minimaxflora/openwrt-base-cache-x86_64:latest` | `build_dir/`, `staging_dir/`, `dl/` (excluding `dl/go-mod-cache`) | Prebuilt tools/toolchain so firmware builds skip that phase | Manual `toolchain.yml` only, via `scripts/cache-save.sh` |

Restore order in `build.yml` and `debug.yml` is fixed: clone source,
restore ccache, restore `dl/`, feeds, `clone-extra-packages.sh`, then
restore the GHCR toolchain image. The GHCR archive is extracted over
`dl/` last, which is exactly why `cache-save.sh` excludes
`dl/go-mod-cache`: the Actions `dl/` entry owns the Go module cache,
and a stale GHCR copy must never overwrite it. Do not reorder these
steps or drop the exclusion without re-deriving this ownership.

Key anatomy (identical in `build.yml` and `debug.yml`; keep them in
sync or the two workflows stop sharing entries):

```text
ccache: x86-64-ccache-<SOURCE_REF>-<hash of config/x86_64.config>
        restore prefix: x86-64-ccache-<SOURCE_REF>-
dl/:    x86-64-dl-v2-<SOURCE_REF>-<hash of config/x86_64.config>
        restore prefix: x86-64-dl-v2-<SOURCE_REF>-
```

There is deliberately no `<SOURCE_SHA>` in either key. The repository
cache limit is 10 GB total, and with the SHA in the key every source
push saved a brand-new multi-GB entry: three combined v1 entries
reached 12.3 GB and GitHub started evicting. ccache is
content-addressed and `dl/` tarballs are versioned by filename, so a
stable key can only miss newly added files (they download/compile
normally), never restore wrong ones. The config hash stays, so a
package-set change still refreshes both entries via the restore
prefix. Do not re-add the SHA, a run id, or a date to these keys.

An exact key hit restores the same config and skips the post-job save. A restore-prefix hit (branch or config moved) warms the
build from the newest entry in that namespace, and the post-job save
then stores a fresh exact-key entry. The restore prefix must be a
prefix of its own key namespace; a prefix from another namespace
(such as the old combined `x86-64-<SOURCE_REF>-`) warms nothing.

Why `dl-v2`: ccache and `dl/` used to be one combined entry. The
download step then ran a recursive
`find dl -type f -size -1024c -delete` meant to drop truncated
tarballs, but `dl/go-mod-cache` legitimately holds thousands of small
`.mod`/`.info`/`.ziphash`/source files, so every build deleted part
of the Go module cache, the post-job save stored the corrupted cache,
and the restore prefix brought it back next run. Go packages
(docker-compose, yq, mosdns) then failed with missing module
packages in full builds while `debug.yml` passed, because debug has
no download-cleanup step. Deleting all of `dl/go-mod-cache` each
build only hid this by re-downloading modules every time; it is not
the fix and must not come back. The fix is three parts together:
cleanup limited to `find dl -maxdepth 1 -type f -size -1024c -delete`
(top-level tarballs only, never recurse), the `dl-v2` namespace so
poisoned v1 entries are never restored again (the first v2 build is
cold and re-downloads; that is expected), and ccache split into its
own entry so abandoning `dl/` does not discard the compiler cache.
If a cache is ever poisoned again, bump its namespace version the
same way instead of reusing the old keys.

The toolchain cache is independent of both Actions entries:
`toolchain.yml` restores no cache at all (neither Actions cache nor
the old GHCR image), so a manual run recompiles tools/toolchain from
scratch and republishes a fresh GHCR image; restoring the old image
would make the run a near no-op and keep republishing the stale
`dl/` it exists to replace. Rerunning `toolchain.yml` therefore does
not clean the Actions ccache/`dl/` entries, and bumping `dl-v2` does
not rebuild the toolchain. Rerun the toolchain workflow when the
source toolchain, gcc version, or config changes, or when a clean
GHCR cache is wanted; `build.yml`/`debug.yml` fail fast if the image
is missing instead of silently compiling the toolchain.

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
