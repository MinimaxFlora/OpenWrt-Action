# Troubleshooting

| Symptom | Cause | Fix |
| --- | --- | --- |
| Build dies with `No space left on device` | `free-disk` was moved after checkout, or the all-packages build outgrew the merged volume. | Keep the inlined free-disk step first, before checkout and the LLVM install step, and check the disk usage printed by the free-disk step. |
| `CONFIG_LINUX_7_4=y` missing after `defconfig` | `CONFIG_TESTING_KERNEL=y` was removed from `config/x86_64.config`, or the `kernel-7.4` branch lost `KERNEL_TESTING_PATCHVER:=7.4` for x86. | Restore the switch in the config and check the source branch. |
| `CONFIG_TARGET_x86_64=y` missing after `defconfig` | The diffconfig target lines were edited or the source renamed the target. | Restore the three `CONFIG_TARGET_x86*` lines in `config/x86_64.config` and confirm the source still defines the x86_64 generic device. |
| Feeds update or install fails | A feed repository is unreachable or its ref moved. | Re-run the workflow; if it persists, check the feed URLs in the source `feeds.conf.default` at the recorded commit. |
| Go package fails with missing module package in full build but passes in debug | `dl/go-mod-cache` was corrupted by a recursive small-file cleanup, or the GHCR image carries a stale one; debug has no download-cleanup step. | Check the cleanup is still `find dl -maxdepth 1 ...`; rerun **Build toolchain x86_64** to republish a clean GHCR cache. Never `rm -rf dl/go-mod-cache` as the fix, and do not re-add `actions/cache`. See `architecture.md` "Cache". |
| Build fails fast with "No cache image" | The GHCR toolchain cache was never published or was deleted. | Run **Build toolchain x86_64** once, then start the firmware build. |
| Compile fails in parallel, retry log shows the real error | Parallel make interleaves output; the `make -j1 V=s` retry isolates the failing package. | Fix the package named in the single-thread log. If it is a source bug, report it against `zerowrt/zerowrt` with the recorded commit. |
| Release step fails | The previous `x86_64` release deletion or the publish call failed. | Check the step log; re-running replaces the release. Do not edit the published release by hand. |
| `apt-get install` cannot find a package | A package name changed between Ubuntu releases, or noble sources crept back in. | Fix the name in `scripts/install-dependencies.sh` against the `ubuntu-26.04` archive. Never reintroduce the upstream openwrt-build-setup action; it hardcodes noble sources. |
| Cleanup deletes nothing | `dry_run` defaults to `true`. | Read the dry-run log, then re-run with `dry_run` off to delete for real. |
| Downloaded firmware fails `sha256sum -c` | Files from two different releases were mixed in one directory, or the download truncated. | Download the image and its `sha256sums` from the same release into a clean directory and verify again. |
