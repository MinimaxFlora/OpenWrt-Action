# AGENTS.md

Read [`docs/ai-quickstart.md`](docs/ai-quickstart.md) first. It is the map for
this repository; this file only pins the hard rules. Before changing
workflows, caches, config, feeds, or release publishing, also read
[`docs/pitfalls.md`](docs/pitfalls.md) and do not repeat the traps
recorded there; treat its hypothesis/unresolved entries as unproven.

## Hard rules

- Firmware builds are manual only. Never add `push`, `pull_request`, or
  `schedule` triggers to `.github/workflows/build.yml`, and never trigger a
  build without the maintainer explicitly asking for one. Pushing code must
  not compile firmware; only the QC workflow runs on push.
- Tools and toolchain are prebuilt by the manual `toolchain.yml`
  workflow into the GHCR image
  `ghcr.io/minimaxflora/openwrt-base-cache-x86_64:latest` (zstd chunks
  as image layers, adapted from smallprogram/OpenWrtAction); `build.yml`
  and `debug.yml` restore it and fail fast if it is missing. Rerun the
  toolchain workflow when toolchain/gcc/config change.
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
- Three separate caches, never merge or confuse them (details in
  `docs/architecture.md` "Caches"): Actions ccache
  (`openwrt/.ccache`, key `x86-64-ccache-...`), Actions download cache
  (`openwrt/dl`, key `x86-64-dl-v2-...`, owns `dl/go-mod-cache`), and
  the GHCR toolchain image above (`build_dir`/`staging_dir`/`dl`
  excluding `dl/go-mod-cache`, restored after the Actions entries).
  The `dl-v2` namespace exists because v1 entries hold a go-mod-cache
  corrupted by a recursive small-file cleanup; never restore v1 keys,
  never delete recursively under `dl/` (truncated-tarball cleanup is
  `-maxdepth 1` top-level only), and never `rm -rf dl/go-mod-cache`
  as a workaround. `build.yml` and `debug.yml` cache keys/paths must
  stay identical. `toolchain.yml` restores no cache at all, so
  rerunning it rebuilds the GHCR image from scratch and does not
  clean the Actions entries.
- The manual `debug.yml` workflow verbose-builds one input package
  (`compile` or `host-compile`) in the same environment; its inputs
  reach shell only through `env:`.
- The build takes no inputs: it always clones the `kernel-7.4` branch of
  zerowrt/zerowrt and always publishes the `x86_64` release (tag and
  name), replacing the previous one. `config/x86_64.config` is the single
  source of truth for the firmware diffconfig, including
  `CONFIG_TESTING_KERNEL=y`, `CONFIG_ALL_KMODS=y`, and
  `CONFIG_ALL_NONSHARED=y`.
- The inlined free-disk step in `build.yml` runs before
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
shellcheck scripts/*.sh tests/*.sh scripts/kmod-sign \
    files/etc/uci-defaults/99-custom.sh
shfmt -i 4 -d scripts tests files/etc/uci-defaults/99-custom.sh
actionlint
yamllint .github/ .yamllint.yml
```
