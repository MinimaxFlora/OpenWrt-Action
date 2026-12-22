# Troubleshooting

| Symptom | Cause | Fix |
| --- | --- | --- |
| Build dies with `No space left on device` | `free-disk` was moved after checkout, or `all_kmods`/`all_nonshared` outgrew the merged volume. | Keep `sbwml/actions@free-disk` as the first step, before checkout and `install-llvm`. For all-packages builds, check the disk usage printed by the free-disk step. |
| `CONFIG_LINUX_7_4=y` missing after `defconfig` | `testing_kernel` was off, the source ref lacks `KERNEL_TESTING_PATCHVER:=7.4` for x86, or the switch was hardcoded and dropped. | Start the build with `testing_kernel` on and a ref that carries the 7.4 testing kernel (default `kernel-7.4`). Keep switches out of `config/x86_64.config`; `prepare-config.sh` injects them. |
| `CONFIG_TARGET_x86_64=y` missing after `defconfig` | The diffconfig target lines were edited or the source renamed the target. | Restore the three `CONFIG_TARGET_x86*` lines in `config/x86_64.config` and confirm the source still defines the x86_64 generic device. |
| Feeds update or install fails | A feed repository is unreachable or its ref moved. | Re-run the workflow; if it persists, check the feed URLs in the source `feeds.conf.default` at the exact `source_ref` commit. |
| ccache or `dl/` cache never hits | The source ref changed, so the exact key and restore prefix both miss. | Expected for a new ref: the first build warms the cache. Keep using the same `source_ref` for warm builds; config edits still restore via the prefix. |
| Compile fails in parallel, retry log shows the real error | Parallel make interleaves output; the `make -j1 V=s` retry isolates the failing package. | Fix the package named in the single-thread log. If it is a source bug, report it against `MinimaxFlora/openwrt` with the recorded commit. |
| Release step fails because the tag already exists | Two builds finished in the same minute with the same kernel version, producing the same tag. | Wait a minute and re-run, or delete the duplicate release first. Do not edit the published release by hand. |
| `apt-get install` cannot find a package | A package name changed between Ubuntu releases, or noble sources crept back in. | Fix the name in `scripts/install-dependencies.sh` against the `ubuntu-26.04` archive. Never reintroduce `sbwml/actions@openwrt-build-setup`; it hardcodes noble sources. |
| Cleanup deletes nothing | `dry_run` defaults to `true`. | Read the dry-run log, then re-run with `dry_run` off to delete for real. |
| Downloaded firmware fails `sha256sum -c` | Files from two different releases were mixed in one directory, or the download truncated. | Download the image and its `sha256sums` from the same release into a clean directory and verify again. |
