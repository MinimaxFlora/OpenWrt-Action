# AGENTS.md

Read [`docs/ai-quickstart.md`](docs/ai-quickstart.md) first. It is the map for
this repository; this file only pins the hard rules. Before changing
workflows, caches, config, feeds, or release publishing, also read
[`docs/pitfalls.md`](docs/pitfalls.md) and do not repeat the traps
recorded there; treat its hypothesis/unresolved entries as unproven.

## Hard rules

- Firmware builds are manual only. Never add `push`, `pull_request`, or
  `schedule` triggers to `.github/workflows/build.yml` or
  `.github/workflows/build-mediatek.yml`, and never trigger a build
  without the maintainer explicitly asking for one. Pushing code must
  not compile firmware; only the QC workflow runs on push.
- Tools and toolchain are prebuilt by the manual `toolchain.yml`
  entry workflow (device choice, default x86_64) into the GHCR image
  `ghcr.io/minimaxflora/openwrt-base-cache-x86_64:latest` (zstd chunks
  as image layers, adapted from smallprogram/OpenWrtAction); `build.yml`
  and `debug.yml` restore it and fail fast if it is missing. Rerun the
  toolchain workflow when toolchain/gcc/config change. Mediatek mirrors
  this with the reusable `toolchain-mediatek.yml`/`build-mediatek.yml`
  workflows behind the same device-choice entry, and the
  `openwrt-base-cache-mediatek_filogic` image; its cache must be built
  before the first mediatek firmware build.
- `build.yml` also publishes signed kernel modules per exact kernel
  version (`7.4~<vermagic>-r1` folders) to the fixed `kmod-snapshot`
  release, but only when that vermagic folder is not yet on the
  `kmod` branch of `MinimaxFlora/openwrt_core`; after publishing, the
  build sends that repository a `repository_dispatch` `sync` event
  (secret `WORKFLOW_TOKEN`, a PAT scoped to `openwrt_core`) so it
  syncs the release archive into the kmod.tatalvpai.vip Pages feed
  immediately, with its hourly poll as fallback. This
  repository must not publish a kmod Pages branch. Its own Pages site
  is only the OTA API (`api` branch, api.tatalvpai.vip). Old kernel
  folders are never deleted, and cleanup never prunes `x86_64` or
  `kmod-*` releases. Signing uses the `APK_PRIVATE_KEY` secret; the
  public key is `.github/keys/key-build.pem`.
- GHCR is the only cache (details in `docs/architecture.md`
  "Cache"): never add `actions/cache` steps back. The old ccache and
  `dl/` entries blew the 10 GB repository cache limit (12.3 GB) and
  a restored `dl/` carried a go-mod-cache corrupted by a recursive
  small-file cleanup; never delete recursively under `dl/`
  (truncated-tarball cleanup is `-maxdepth 1` top-level only) and
  never `rm -rf dl/go-mod-cache` as a workaround. `CONFIG_CCACHE`
  stays off. `toolchain.yml` restores no cache at all, so rerunning
  it rebuilds the GHCR image from scratch.
- The manual `debug.yml` workflow verbose-builds one input package
  (`compile` or `host-compile`) in the same environment, but without
  the free-disk expansion or docker data-root move; do not add them
  back. Its inputs reach shell only through `env:`, and
  `scripts/debug-resolve.sh` accepts a bare name (`quickfile`), the
  feed-clone path (`feeds/packages/net/quickfile`), or the make path
  (`package/feeds/packages/quickfile`).
- The build entry takes one device choice input (`x86_64` default or
  `Ruijie X60 New`); builds always clone the `kernel-7.4` branch
  of zerowrt/zerowrt and always publish their fixed release (tag and
  name: `x86_64`, `mediatek_filogic`), replacing the previous one.
  `config/x86_64.config` and `config/mediatek_filogic.config` are the
  diffconfig sources, including `CONFIG_TESTING_KERNEL=y`,
  `CONFIG_ALL_KMODS=y`, and `CONFIG_ALL_NONSHARED=y`. Kmod feed and OTA
  index publishing remain x86_64-only until the maintainer decides
  otherwise; the mediatek build must not reuse the `kmod-snapshot`
  release, whose single archive openwrt_core syncs.
- The inlined free-disk step in the reusable build workflows runs before
  `actions/checkout` and before the inlined LLVM install step: it mounts
  the merged volume on the workspace and clears `/opt`, and repository
  files do not exist on the runner yet, so it cannot move into `scripts/`.
  The upstream openwrt-build-setup action hardcodes noble apt sources that
  break the ubuntu-26.04 runner; dependencies live in
  `scripts/install-dependencies.sh`.
- Third-party packages (Nikki) stay out of the zerowrt feeds;
  all build workflows clone it into `openwrt/package/nikki`
  via `scripts/clone-extra-packages.sh` after feeds install.
- Comments are English only, one concise line explaining why, not what.
  Preserve copyright, license, and security headers.
- All five READMEs (`README.md`, `README_zh.md`, `README_zh_TW.md`,
  `README_ja.md`, `README_ko.md`) change together, with the same section
  order and fully translated text. There is one shared banner,
  `assets/banner.jpg` (copied from the maintainer's ZeroWrt assets); do not
  generate per-language banners.
- Batch changes locally, verify, then push once. No empty commits.
- Cleanup workflow inputs always reach shell through `env:`, never
  interpolated directly into `run:` scripts.

## Verify

```sh
bash tests/run.sh
shellcheck build.sh scripts/*.sh tests/*.sh scripts/kmod-sign \
    files/etc/uci-defaults/99-custom.sh
shfmt -i 4 -d build.sh scripts tests files/etc/uci-defaults/99-custom.sh
actionlint
yamllint .github/ .yamllint.yml
```
