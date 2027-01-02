# Pitfalls: known traps, root causes, and unverified hypotheses

This file records failures that actually happened in this pipeline and
the zerowrt feeds it builds, so the same mistake is not repeated and a
full three-hour build is not wasted rediscovering it. Read it before
changing workflows, caches, config, feeds, or release publishing.

Status labels matter:

- **Verified** means the root cause was reproduced or proven from logs.
- **Fixed, CI-unverified** means the fix is in code but no full build
  has proven it yet. Do not claim it works until a build passes.
- **Hypothesis / unresolved** means the cause is not proven. Do not
  present it as fact, and do not stack fixes on top of a guess.

## The meta-rule: local pass does not prove CI pass

Most wasted builds came from this single error. Local trees have warm
`dl/` tarballs, old stamps, already-installed feeds, GNU coreutils, and
a different umask. CI starts from a fresh clone on ubuntu-26.04 with
restored caches. Therefore:

- A package compiling locally proves almost nothing if its tarball was
  already in local `dl/` (see gn below).
- A config symbol written in `config/x86_64.config` proves nothing
  until `defconfig` output shows it survived (see dropped symbols).
- A script running locally proves nothing about file modes, symlinks,
  or `ln` flags on the runner (see ftp and umask below).
- Before pushing a fix for a CI failure, reproduce the failure mode:
  delete the local tarball, clean the package stamp, or run the
  `debug.yml` workflow for that one package. Debug first, full build
  second. A full build is the last verification step, not the first.

## Caches

### Recursive cleanup poisoned go-mod-cache (verified, fixed)

Symptom: Go packages (docker-compose, yq, mosdns) failed in full
builds with missing module packages such as
`internal/editiondefaults`, while the same package passed in
`debug.yml` and locally.

Root cause: the download step ran
`find dl -type f -size -1024c -delete` to drop truncated tarballs.
`dl/go-mod-cache` legitimately contains over a hundred thousand small
`.mod`, `.info`, `.ziphash`, `.lock`, and source files. Every build
deleted part of the module cache, the Actions cache post-job save
stored the corrupted tree, and the restore prefix brought it back on
the next run. The cache poisoned itself every cycle. `debug.yml`
passed because it has no download-cleanup step; that difference was
the diagnostic clue, not a coincidence.

Wrong fixes that were tried or proposed, do not repeat them:

- `rm -rf dl/go-mod-cache` before compiling. It hides the corruption
  by re-downloading modules every build, loses the cache benefit, and
  the corrupted tree can still be saved back. It is a workaround, not
  a fix.
- Rebuilding the GHCR toolchain cache alone, back when the poisoned
  go-mod-cache lived in a separate Actions `dl/` entry. Rebuilding
  one cache does not clean the other, and with the recursive delete
  still present a fresh cache is corrupted again on the next build.
- Blaming the Go version. See the Go section below.

Correct fix: cleanup is top-level only
(`find dl -maxdepth 1 -type f -size -1024c -delete`), and the
`actions/cache` ccache/`dl/` entries were removed entirely: GHCR is
now the only cache, packing `dl/` whole (go-mod-cache included), so
there is no restored entry left to poison itself cycle after cycle.
Do not re-add `actions/cache` steps, and do not merge a compiler or
download cache back in under a new name or namespace. Sources and
Go modules absent from the toolchain image's `dl/` download fresh
each build; that is the accepted trade-off.

### Actions cache removed: 10 GB limit and look-alike steps (verified)

`Restore ccache` and `Restore download cache` were both
`actions/cache@v6` steps caching different paths
(`openwrt/.ccache` versus `openwrt/dl`), which repeatedly confused
maintainer and agents alike, on top of the poisoning above. GitHub
also keeps at most 10 GB of Actions cache per repository and evicts
least-recently-used entries beyond that: the old combined entry was
about 4.1 GB with the source SHA in its key, so every source push
saved a brand-new entry, three reached 12.3 GB, and the UI warned
about eviction (2026-12-25). The entries were deleted by hand
(`gh cache delete`) and the steps removed from `build.yml` and
`debug.yml`; `CONFIG_CCACHE` stays off and the ccache apt package
is gone. Only the GHCR chunk/layer method (from
smallprogram/OpenWrtAction) remains. If a future change wants a
second cache, it needs the maintainer's explicit approval and a
size budget under the 10 GB limit, not a quiet re-add.

### Toolchain workflow restoring its own cache (verified, fixed)

`toolchain.yml` used to restore the old GHCR image before compiling.
Stamp detection then skipped most work and the save step could skip
publishing, so a manual "rebuild the cache" was a near no-op that
republished the stale `dl/` it was meant to replace. It now restores
no cache at all: a manual run recompiles tools/toolchain from
scratch and publishes a fresh image. Do not re-add a restore step to
"speed it up".

### Clone mtimes renamed every stamp (verified, fixed)

Symptom: the GHCR cache restored successfully, yet the firmware build
recompiled tools/toolchain anyway.

Root cause: OpenWrt prepared-stamp names embed a hash of
`find <dir> -type f -printf "%p%T@"` (`include/depends.mk`
`find_md5`), so the hash covers file mtimes, not just paths. A fresh
clone stamps every file with its checkout time, which differs on
every run, so every stamp name differs from the cached one and make
rebuilds. The `cache-restore.sh` touch of `staging_dir`/`tmp` cannot
help: it makes the restored stamps fresh, but under names the new
checkout never asks for.

First fix, superseded: pin every file to its repository's HEAD commit
time. Deterministic for one SHA, but any commit moved every file, so
a one-line kernel-config fix in zerowrt invalidated all tools stamps
and the firmware build recompiled tools despite the cache (verified
2026-12-29, qualcommax first build). Regaining hits meant rerunning
the 2.5-hour toolchain workflow after every source update, which
costs far more than the history download it avoided.

Current fix: per-file last-commit times, the smallprogram
Git Restore Mtime approach (their workflows clone the source
`--single-branch` with full history and run `git log --name-only`,
first sighting of a file wins). `scripts/restore-mtime.py` does the
same in `build.sh` after `clone-extra-packages.sh` (so its sed/curl
edits are covered; the edited files are tracked, so their commit
times stay deterministic) and before the cache restore, in both
firmware and toolchain modes. It discovers every git repository in
the tree (main source, `feeds/*`, `package/nikki`, and nested swaps
such as `feeds/packages/net/nginx`, innermost last so its times win
over paths the outer feed still tracks), streams `git log` newest
first until every tracked file has a time (committer time, so a
cherry-pick still moves the mtime), sets directory times to their
newest child, pins the generated `package/feeds` symlinks to their
target directory's time without following them, never recreates
tracked paths the nginx swap deleted, and leaves untracked files and
build outputs (`build_dir`, `staging_dir`, `dl`, `tmp`, `bin`)
untouched. The cache-restore touch stays: restored stamps must also
be newer than the source files.

History without the bulk: clones are blobless
(`--single-branch --filter=blob:none` for the source, Nikki, and the
nginx swap; the feeds script shallow-clones, so `build.sh` then
fetches `--unshallow --filter=blob:none` per feed). `git log
--name-only` reads only commit/tree objects, so historical blobs are
never downloaded. Measured locally 2026-12-29 (slow link, runner is
faster): zerowrt/packages shallow 92 MB, blobless 132 MB for 73,374
commits / 5,549 files, and the log scan fetched no blobs (pack object
count unchanged); restoring that feed took about 20 s wall under
local contention. Repository sizes via the GitHub API that day:
zerowrt 1.12 GB, luci 328 MB, packages 71 MB, the other feeds and
Nikki/nginx under 3 MB each, all-branches figures the single-branch
blobless clone only partly downloads. That is minutes of download
against a 2.5-hour toolchain rebuild per source update.

Consequences: stamp names change once when this lands, so rerun the
toolchain workflow once per target (x86_64, mediatek_filogic,
qualcommax_ipq60xx) to republish caches with per-file stamp names;
after that, a source or feed commit invalidates only the directories
it touched. Rerun the toolchain workflow still when the toolchain,
gcc version, or config changes. Verified locally with synthetic
two-clone fixtures (only the touched directory's stamp-input hash
moved; same SHA hashed identically) and on the real packages feed;
a full CI toolchain-plus-firmware cycle has not proven it yet.
`debug.yml` mirrors the same clone/unshallow/restore-mtime sequence
before its cache restore (x86_64 target, so the nginx swap applies);
a real debug run has not verified it yet.

### Release assets have a 2 GB limit; GHCR does not (verified)

The first toolchain-cache design packed `build_dir`/`staging_dir`/`dl`
into a release asset and failed twice over GitHub's 2 GB per-asset
limit (3.3 GB, then 2.2 GB). The reference project packed the same
directories into about 1.49 GB. The difference was not the packing
script: OpenWrt main builds a Rust toolchain by default
(rust, cbindgen, bindgen, corrosion, rustlib), which the reference
25.12 tree does not. Lesson: when a copied method produces a
different size or result, diff the whole chain (config, cleanup,
cache restore, artifact size, platform limits) before proposing
fixes. Two unverified fixes (split volumes, blame `dl/`) were
proposed before the Rust difference was found. The GHCR layer method
avoids the asset limit; do not move the cache back to releases.

## Go packages

### There is one Go version; 1.24 is the bootstrap (verified)

The packages feed contains `golang1.27` (the compiler packages use)
and `golang-bootstrap` 1.24, which exists only to compile Go 1.27
itself. Seeing both in a log does not mean two Go versions compete,
and deleting the bootstrap breaks building Go 1.27. Do not "unify"
by removing it.

What was changed: 71 packages depended on the dummy `golang/host`
package; they now depend explicitly on `golang1.27/host` so the real
host compiler is in the dependency chain. Whether the dummy-package
indirection actually caused the mosdns parallel failure is a
**hypothesis**: mosdns failed about five seconds into the parallel
phase while `golang/host` had just started, and passed in debug.
That timing is consistent with a dependency race but was never
reproduced in isolation. The verified mosdns-adjacent failures were
the go-mod-cache corruption above. If a Go package fails in parallel
again, read the single-thread retry log first and check cache
integrity before inventing a new race theory.

### Parallel failure output is not the error (verified)

Parallel `make` interleaves output and the first `ERROR:` line names
a package, not a cause. The workflow retries with `make -j1 V=s`;
the real error line is in that retry, or in a `debug.yml` run for
the named package. Never diagnose from the parallel log alone, and
never trigger another full build just to see the error again.

## Package source downloads

### gn: local tarball masked a dead mirror (verified, fixed)

Symptom: `gn [host]` failed about 11-14 seconds into every CI build;
local builds passed. Three wrong root causes were asserted in a row
(sbwml clang in `PATH` being picked as host compiler, `HOSTCXX`
pinning, `--no-last-commit-position` removing a header), each
"verified" locally and each still failing in CI, wasting about two
hours.

Real cause, proven by the debug workflow log: the gn package source
URL had been changed from `https://gn.googlesource.com/gn.git` to a
GitHub mirror that cannot serve the pinned commit tarball; CI got
HTTP 404 three times and the download target failed. Local builds
passed only because the tarball was already in local `dl/`.

Rules from this:

- Do not change a package `PKG_SOURCE_URL` away from upstream
  without testing a clean download: delete the tarball from `dl/`
  and run `make package/.../download V=s`, then check the hash.
- `src/out/last_commit_position.h` in the gn package is intentional:
  OpenWrt `Host/Prepare` copies `src/` into the build dir, and
  `--no-last-commit-position` preserves the pre-generated header
  instead of overwriting it with `0 (UNKNOWN)`. Removing the flag or
  the header breaks version reporting; immortalwrt ships it this way.
- When a reference repository builds the same package successfully,
  diff the package files first. Our gn differed from immortalwrt in
  exactly one line: the source URL. That diff was the answer.
- Environment theories (clang in `PATH`, gcc version) must be
  reproduced in a CI-like environment before being asserted. The
  sbwml clang in `/opt/clang` contains no `as`/`ld`/`ar`/`gcc`
  shadowing system tools, and `CXX` does propagate through OpenWrt
  sub-makes; both were checked only after the first fix failed.

### ftp: duplicate `ln -sf -sf` (verified, fixed)

`rules.mk` defines `LN:=ln -sf`. The ftp package wrote `$(LN) -sf`,
expanding to `ln -sf -sf`. Local GNU `ln` tolerates the duplicate
flag; the runner's `ln` rejects it with
`the argument '--force' cannot be used multiple times`, failing at
the packaging step after everything compiled. Rules: never add
flags that `$(LN)` already carries; grep the feed for `$(LN) -`
when importing packages; remember local coreutils behavior is not
runner coreutils behavior. The same import batch (nethogs, zip, and
other Utilities) was only defconfig-checked at import time, so any
of them could have hidden a similar failure. Imported packages need
a debug-workflow compile, not just defconfig.

## Config

### Written symbol is not an enabled symbol (verified, repeated)

`defconfig` silently drops symbols whose dependencies are unmet or
whose package does not exist in any feed. This has bitten repeatedly:
`luci-i18n-base-zh-cn` and `perf` were reported as in the firmware
while defconfig had dropped them; `luci-app-quickfile` was in config
while only its backend existed in the feed; `nginx-mod-zstd` does
not exist in the upstream nginx package at all (it exists only in
sbwml's nginx fork), so writing it into config produced nothing.
After adding any package, verify the symbol survives defconfig
(`grep CONFIG_PACKAGE_<name>=y .config` after `make defconfig`, or
check the built manifest), and verify the package exists in a feed
before adding the line. The manifest of a finished build is the
ground truth for what is in the firmware.

### Duplicate and dead config lines (verified, fixed)

Config accumulated duplicate symbols (`kmod-sched-core`,
`kmod-sched-bpf` twice) and `prepare-config.sh` appended
`CONFIG_DEVEL`/`CONFIG_BPF_TOOLCHAIN_HOST` that the diffconfig
already contained. defconfig deduplicates silently, so nothing
failed, but duplicates hide which line is authoritative. Keep one
line per symbol, append nothing in `prepare-config.sh` (the old
`CONFIG_CCACHE=y` append went away with `actions/cache`), and let
tests assert no duplicates return.

### Removing a package can remove its neighbours (verified)

When Argon theme and config app were merged upstream, deleting the
duplicate clone also deleted `CONFIG_PACKAGE_luci-app-argon-config=y`
from config, which was not part of the request. Only change the
named thing; deleting config lines, dependencies, or adjacent
packages needs explicit confirmation. The reverse also applies:
`-ppp`/`-ppp-mod-pppoe` removal entries in an imagebuilder-style
package list override positive selections and once produced firmware
without PPPoE. Negative selections win; check them before blaming
the package.

### Source branch switch: zerowrt-25.12, no testing-kernel switch (2027-01-02)

Builds now clone `zerowrt/zerowrt@zerowrt-25.12` (official v25.12.7
base, five zerowrt feeds on their `zerowrt-25.12` branches) instead
of the old `kernel-7.4` branch. On the new branch kernel 7.4 is the
default `KERNEL_PATCHVER` for x86/qualcommax/mediatek and there is
no `KERNEL_TESTING_PATCHVER`, so `CONFIG_TESTING_KERNEL` was removed
from all four configs and must not be re-added: it is a dead switch
there. On the old branch the opposite held (default 6.18, 7.4 only
via the testing switch), so never copy config lines between the two
branches without checking which default applies. Fixed vermagic is
already in the new tree's `include/kernel-defaults.mk`, so
`scripts/fix-vermagic.sh` and its call sites were deleted; do not
re-add the patch step. The x86 config also dropped its BPF section
(built-in BTF off): CO-RE users install the detached
`zerowrt/vmlinux-btf` apk themselves, which matches because the
fixed vermagic only changes with the kernel version. Toolchain
caches now come from `MinimaxFlora/zerowrt_cache` (plain arch-name
images `ghcr.io/minimaxflora/{x86_64,mediatek_filogic,qualcommax}`,
both qualcommax variants sharing one); this repository's own
toolchain workflows and `scripts/cache-save.sh` were deleted, and
the old `openwrt-base-cache-*` images are no longer used. The four
zerowrt_cache caches were built 2027-01-01 from this source line, so
they hit the new source toolchain directly; after later large
source changes some stamps may still miss and the affected arch
cache should be rebuilt in zerowrt_cache. CI-unverified until a
firmware build on the new source passes.

### 6m variant has its own kmod target (2027-01-02)

Fixed vermagic makes the qualcommax 6m and standard kernels report
the identical version string while their configs differ (6m closes
IO_URING/MPTCP/KALLSYMS/PERF_EVENTS for the 6 MiB FIT limit). Sharing
one kmod folder meant the first variant to publish made the second
skip publishing forever (`kmod-published.sh` sees the folder), and
users could install the other variant's modules. The 6m variant
therefore publishes as its own kmod target `qualcommax_ipq60xx_6m`
(asset prefix and feed folder), separate from `qualcommax_ipq60xx`.
`DISTRIB_TARGET` is `qualcommax/ipq60xx` for both, so first boot
cannot tell them apart from that alone: `build.sh` bakes
`/etc/zerowrt-kmod-target` with the arch name and 99-custom prefers
the marker (whitelisted), falling back to the old mapping when the
marker is absent. Do not merge the two folders back, and keep the
marker write in `build.sh` for every arch so the logic stays uniform.

## Release and tag naming

### `~` is illegal in git tags and release asset names (verified, fixed)

Kernel version folders are `7.4~<vermagic>-r1`; the tilde is part of
the exact kernel package version and apk dependency, so the folder
name inside the kmod archive and on the Pages feed must keep it.
But a release tag `kmod-7.4~<vermagic>-r1` is not a valid git ref,
and GitHub rejected finalizing the release with HTTP 422 after the
asset uploaded. The compile itself had succeeded; only publishing
failed. sbwml's convention is the answer: archive asset names
replace `~` with `-` and carry the target prefix
(`x86_64-7.4-<vermagic>-r1.tar.gz`,
`mediatek_filogic-7.4-<vermagic>-r1.tar.gz` / `qualcommax_ipq60xx_6m-7.4-<vermagic>-r1.tar.gz` / `qualcommax_ipq60xx-7.4-<vermagic>-r1.tar.gz`), and here all targets
share the one fixed `kmod-snapshot` tag, accumulating archives by
target and vermagic. Rules: never put `~` in a tag or asset name; never
rename the vermagic folder itself, or kmod apk dependencies stop
matching the kernel; build the asset name in one place
(`KMOD_ARCHIVE` from `scripts/kmod-collect.sh`) so the pack step and
the upload step cannot disagree.

### Firmware asset names stay default (maintainer rule)

Do not rename firmware images with dates or kernel prefixes. Default
build names (`zerowrt-x86-64-generic-*.img.gz`) plus default
`sha256sums`; dates belong in release notes. A renamed asset breaks
OTA matching and user expectations.

### Do not edit published releases (maintainer rule)

Fix the generating code so the next build publishes correctly.
Hand-editing a release hides the bug and the next build reintroduces
it. Cleanup never deletes the fixed `x86_64`, `mediatek_filogic`,
`uboot`, or `kmod-*` releases (including the shared `kmod-snapshot`).

### Cleanup dry-run default deleted nothing (verified, fixed)

Run 51505850093 (2026-12-24) succeeded yet deleted no runs: the log
shows `DRY_RUN: true` (the old default) with `keep_run_days=0`, so it
only printed nine `[dry-run] would delete` lines. Permissions were
already correct (`actions: write`); the trap was the default plus the
hidden keep-newest-10-per-workflow rule. Cleanup now deletes for real
by default (`dry_run` opt-in), exposes `keep_runs_per_workflow`, and
prints a summary count; do not restore the dry-run default. Kmod
publishing only adds an archive or replaces the same-named one; it
never deletes the shared release, the other targets' assets, or old
kernels' assets, and a new kernel only adds — old assets and old
vermagic folders stay forever.

## Pages, domains, and cross-repository sync

### One Pages site per repository, one custom domain (verified constraint)

The kmod feed (kmod.tatalvpai.vip) and the OTA index
(api.tatalvpai.vip) cannot both be Pages sites of this repository.
They are split: this repository serves only the OTA `api` branch
(one index shared by all targets; each build merges its own device
entries and must not drop the other targets');
`MinimaxFlora/openwrt_core` downloads the target-prefixed archives
from the one shared `kmod-snapshot` release and serves the
accumulating kmod feed under `x86_64/<kernel-version>/` and
`mediatek_filogic/<kernel-version>/`. A `CNAME` file in a branch
does not by itself bind the domain; the repository Pages settings
and Cloudflare DNS must both point at the right site, and until
that is done the feed URL returns 404 even though the branch
exists. Check the live URL and an actual `packages.adb` fetch, not
just branch existence.

### repository_dispatch needs a PAT (verified constraint)

Cross-repository dispatch cannot use `GITHUB_TOKEN`, which is scoped
to its own repository. The build sends `sync` to `openwrt_core`
with the `WORKFLOW_TOKEN` secret, a fine-grained PAT limited to that
repository with Contents read/write. If the secret is missing or
expired, the dispatch step fails; it is `continue-on-error` and
there is no hourly poll (removed by maintainer order), so the feed
stays stale until a manual sync run in openwrt_core, while the
firmware release is not blocked. Do not make dispatch a hard
failure, and do not re-add a schedule without the maintainer asking.

### Same vermagic means no kmod republish (by design)

Kmod publishing is skipped when the target's exact vermagic folder
(`x86_64/7.4~<vermagic>-r1` / `mediatek_filogic/7.4~<vermagic>-r1`)
already exists in `openwrt_core` — the target prefix matters, or the
same vermagic published for one target would mask the other's missing
folder. Adding a kmod package without a kernel change therefore does
not republish it. To force republication, delete that target's folder
from the `openwrt_core` `kmod` branch, then build. Old kernel
folders and old release assets are never deleted automatically;
routers on old kernels keep working.

## Firmware content traps

### Software flow offloading versus nlbwmon (unresolved)

nlbwmon showed no traffic on the maintainer's router even after
software flow offloading was turned off in LuCI. Known mechanism:
software flow offloading forwards established connections through
the flowtable fast path, bypassing conntrack byte accounting that
nlbwmon reads, so the two conflict when offloading is on. But the
maintainer disabled offloading and still saw no data, so that
mechanism does not explain the observed case. Package, kernel
config (`NF_CONNTRACK_EVENTS`, `NF_CT_NETLINK`), accounting sysctl,
service enablement, and local-network coverage were all checked in
code and looked correct; no QEMU reproduction was done. Status:
**unresolved**. Do not claim flow offloading is the cause, and do
not claim it is fixed. Next diagnostic is on-device:
`ps | grep nlbw`, `uci get firewall.@defaults[0].flow_offloading`,
and `nlbw -c csv` after generating traffic, plus a QEMU boot with
traffic through the LAN interface.

### apk feed URLs and signing keys must match (verified)

Three separate failures looked like "software sources do not update":

- A mirror rewrite pointed distfeeds at
  `mirror.sjtu.edu.cn/openwrt/snapshots/...`, but that mirror only
  carries releases; the snapshots path is 404. Only
  downloads.openwrt.org serves snapshots. The fix was pinning
  `VERSION_NUMBER=25.12.7` and `VERSION_REPO` to the sjtu releases
  path in the source, so distfeeds point at a path that exists.
  Verify any feed URL with a real HTTP request to the exact
  `packages.adb` path before shipping it.
- The firmware carried only the snapshots signing key, so the
  25.12.7 release feed failed with `UNTRUSTED signature`. Feed URL
  and verification key are a pair: the source now installs
  `openwrt-25.12.pem` via the openwrt-keyring package, like lede.
  Already-flashed firmware without that key needs it added manually
  or a reflash.
- The kmod feed folder did not exist because no kmod build had ever
  succeeded and the domain pointed at the wrong Pages site. A 404
  feed breaks `apk update` for every source, not just that one.

Signing itself was verified working with the maintainer's key pair;
do not debug signatures before checking that the URL exists and the
matching public key is in `/etc/apk/keys/`. Only the apk key signs
the kmod index (`packages.adb` via `mkndx --sign`); the opkg/usign
key is not used here, and sbwml's key2 pair must never be used.

### Overlay file modes and umask (verified, repeated)

Locally built firmware twice shipped broken because of file modes:
a shell umask of 0007 made rootfs directories 0770 so procd could
not exec ubusd as the ubus user and boot hung; reused package stamps
from that build later made web files 640 and LuCI returned 403. An
overlay directory with mode 2770 copied with `cp -a` made `/etc`
770 with the same hang. Rules: local builds use umask 022; overlay
directories are 755, scripts 755, keys 644, and the workflow forces
these modes; after changing modes, clean stamps that may reuse
poisoned packages; verify `/etc`, `/www`, and key modes in the
built rootfs, and boot the image in QEMU before delivering it.
"QEMU booted" alone is not enough: check that `apk update` can
reach feeds, key plugin pages open, and new features actually
appear in the UI. A stale local feed snapshot once shipped firmware
missing the fullcone switch that QEMU boot did not catch.

### First-boot script scope (maintainer corrections)

`99-custom.sh` does exactly what was specified and no more:
software flow offloading on, Argon light mode only, Nikki routing
preset, zram, docker mirror, diagnostics host, feed URLs. Past
overreach to avoid: adding SFE/shortcut-fe handling the hardware
does not have, zone ACCEPT rules, a brutal theme that is not in
the config, `mediaurlbase`/`pollinterval` settings, and redundant
`uci commit luci`. Pointing LuCI at a theme package that is not in
the firmware breaks the web UI. When the maintainer narrows the
script, remove the extra lines instead of leaving them commented.

### nginx replacing uhttpd (fixed, CI-unverified)

LuCI now runs on sbwml's nginx 1.30.9, swapped in by
`scripts/clone-extra-packages.sh` after feeds install; the zerowrt
feeds themselves are not modified for this. Traps: `nginx-mod-zstd`
exists only in that fork; adding `luci-nginx=y` alone leaves
uhttpd in the image competing for port 80, so the LuCI collection
dependencies are rewritten to drop uhttpd; sed patterns copied from
sbwml (`+uhttpd ` with trailing space) match nothing when the feed
lists one dependency per line, so patterns must be checked against
the actual feed files, not copied blindly; mirror-fetched config
files (`luci.locations`, `uci.conf.template`) must fail the build
when the fetch fails (`curl -fsSL`), never write an empty file
silently. None of this has passed a full build or a real-device
LuCI check yet.

### Bash root shell idempotence (verified, fixed)

sbwml's `sed 's#ash#bash#g'` on `/etc/passwd` turns `/bin/bash` into
`/bin/bbash` when run twice. The replacement here matches
`/bin/ash` exactly and was fixture-tested twice. Any sed applied to
a tree that may already be patched must be idempotent; test by
running it twice. Root shell changes also carry lockout risk if
the bash package breaks; failsafe mode does not use passwd.

### sysctl overlay: sbwml files verbatim (verified)

`files/etc/sysctl.d/` carries sbwml's `10-default.conf`,
`15-vm-swappiness.conf`, and `16-udp-buffer-size.conf` byte for
byte, header comments included, per the maintainer's decision.
Do not trim them to a delta file (an earlier `17-tcp-backlog.conf`
increment was rejected for differing from sbwml). The tradeoff is
known: overlaying `10-default.conf` shadows future base-files
changes to it, so re-diff it against sbwml and base-files when
syncing upstream.

## Workflow mechanics

### Step order is load-bearing (verified)

The inlined free-disk step mounts a merged volume on the workspace
and clears `/opt`; it must run before checkout and before the LLVM
install into `/opt/clang`. It cannot move into `scripts/` because
repository files do not exist before checkout. The same inlined
steps repeat in the build/toolchain workflows for that reason;
that duplication is intentional, not redundancy. `debug.yml`
intentionally has no free-disk step and no docker data-root move
(maintainer decision, 2026-12-25): one package only needs the
dependencies, LLVM, and the GHCR toolchain restore, so do not add
the expansion back. If a debug run ever dies with `No space left
on device`, report that evidence instead of silently re-adding it.

### Runner image and apt sources (verified)

The upstream openwrt-build-setup action hardcodes noble (24.04) apt
sources that break the ubuntu-26.04 runner. Dependencies live in
`scripts/install-dependencies.sh` with 26.04 package names. Do not
reintroduce the action, and check new package names against the
26.04 archive. Intermittent Microsoft apt 403s on ubuntu-26.04 are
known noise; retry rather than redesigning around them.

### Workflow files need workflow-scope credentials to push (verified)

The GitHub App and a plain `gh` login without `workflow` scope
cannot push changes under `.github/workflows/`; the push is
rejected with 403 and it looks like a permissions mystery. It is
not a repository-selection problem. Use a short-lived fine-grained
token scoped to the one repository, never paste tokens into chat,
and remind the maintainer to revoke them after use.

### Debug workflow limits (verified)

`debug.yml` builds one package verbosely in the build environment
and does not fail the run on package errors, so the log artifact is
always uploaded. In `compile` mode it builds the kernel tree first
(`make target/linux/compile`): kernel packages depend on
`linux-7.4/.config` (`include/kernel.mk`), which only the kernel
configure step creates — `target/linux/prepare` alone unpacks and
patches but writes no `.config`, so kmod debug runs failed in the
dependency chain (gpio-button-hotplug) whenever a kernel patch
change invalidated the cached build dir. With a valid cache the
step is a near no-op. Host tools need
`host-compile` mode, and the make targets are `.../host/compile`
and `.../host/clean`, not `host-compile`/`host-clean`. Feed packages
live in the feed clone at `feeds/<feed>/<category>/<pkg>` (e.g.
`feeds/packages/net/quickfile`) but their make target is the
feeds-install symlink `package/feeds/<feed>/<pkg>` (e.g.
`package/feeds/packages/quickfile/compile`); `scripts/debug-resolve.sh`
accepts the bare name and both pasted path forms, so trigger debug
with just `quickfile` instead of guessing a path. Inputs reach
shell only through `env:`. A debug pass plus a full-build failure
means the difference is environment: caches, download cleanup,
parallelism, or stamps. Diff those before touching package code.

### Manual-only gate (maintainer rule)

Pushing never compiles firmware; only QC runs. Builds start only
when the maintainer explicitly asks, and a conditional approval
covers that one run only. Before triggering, verify prerequisites:
feeds at the intended commits, GHCR cache present, secrets set
(`APK_PRIVATE_KEY`, `WORKFLOW_TOKEN`), and the fix already proven
by debug or clean-download tests. Triggering first and checking
later has repeatedly cost three-hour cycles.

## Feed and translation traps

### Import code only, adapt paths (maintainer rule)

Packages transplanted into zerowrt feeds carry code only: no
README, screenshots, tests, or docs from the upstream plugin repo.
Relative includes must match the feed layout (`../../luci.mk`), and
a package that exists in one feed does not make its LuCI frontend
exist in another (quickfile backend versus luci-app-quickfile).
Check both halves before adding config lines.

### Translations must be real in every language (maintainer rule)

New msgids need `#: file:line` source references and a real
translation in every language file; English fallback text in a
non-English `.po` is a defect, including for previously shipped
strings such as FullCone. Spot-check several languages for English
residue before pushing.

### Reference trees are specifications, not copy sources (maintainer rule)

sbwml targets 25.12/6.18; this pipeline builds main/7.4. Patches
and package definitions from sbwml must be adapted and verified
against the 7.4 tree, never copied on the assumption they apply.
The same applies to kernel patches: count and content differ
because 7.4 already merged parts upstream. When behaviour differs
from the reference, explain the mechanism from logs or diffs, not
from plausibility.

## Before every push and every build

1. State what changed, in which repository, and what was not touched.
2. Run `bash tests/run.sh` and the QC linters; a green QC run does
   not prove firmware compiles.
3. For package fixes: clean-download test or debug-workflow pass.
4. For config additions: symbol survives defconfig; package exists.
5. For cache changes: GHCR only, no `actions/cache` steps; no
   recursive deletes under `dl/`.
6. For release changes: no `~` in tags or asset names; default
   firmware names; cleanup still protects `x86_64`,
   `mediatek_filogic`, `uboot`, and `kmod-*`.
7. Push once, batched, no empty commits. Trigger a build only on
   the maintainer's explicit instruction, then watch it to the end:
   failure means read the retry log, fix the proven cause, and
   report honestly what is still unverified.
