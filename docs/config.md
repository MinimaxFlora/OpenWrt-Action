# Configuration

## Diffconfig

`config/x86_64.config` is a diffconfig: only values that differ from the
source defaults are listed, and `make defconfig` expands it into the full
`.config`. Keep it minimal; a full `.config` copied from a build would pin
hundreds of defaults and break silently when the source moves.

Current contents select the target and the web interface:

```text
CONFIG_TARGET_x86=y
CONFIG_TARGET_x86_64=y
CONFIG_TARGET_x86_64_DEVICE_generic=y
CONFIG_PACKAGE_luci=y
CONFIG_PACKAGE_luci-i18n-base-zh-cn=y
CONFIG_TARGET_ROOTFS_PARTSIZE=512
```

## Switch overlay

`scripts/prepare-config.sh` copies the diffconfig to `openwrt/.config`,
appends build options, then runs `make defconfig`:

| Appended symbol | Source | Why |
| --- | --- | --- |
| `CONFIG_DEVEL=y` | always | Enables developer options the switches depend on. |
| `CONFIG_CCACHE=y` | always | Reuses the cached compiler output. |
| `CONFIG_BPF_TOOLCHAIN_HOST=y` | always | Uses host LLVM instead of compiling LLVM from source. |
| `CONFIG_TESTING_KERNEL` | `testing_kernel` input | Selects kernel 7.4 instead of the default 6.18. |
| `CONFIG_ALL_KMODS` | `all_kmods` input | Builds every kernel module as a package. |
| `CONFIG_ALL_NONSHARED` | `all_nonshared` input | Builds every non-shared package. |

A switch that is off is written as `# CONFIG_... is not set`, so `defconfig`
cannot revive a source default. Never hardcode these three switches in
`config/x86_64.config`; the test suite rejects that.

## Changing packages

Add one line per package, then let QC and the next manual build verify it:

```text
CONFIG_PACKAGE_<name>=y
```

For HTTPS LuCI, add `CONFIG_PACKAGE_luci-ssl=y` and accept the extra TLS
library size. To produce installable packages for everything without
embedding them in the image, start a build with `all_kmods` and
`all_nonshared` instead of listing packages here.

## Assertions

After `defconfig`, `prepare-config.sh` fails the build unless
`CONFIG_TARGET_x86_64=y` is present, and unless `CONFIG_LINUX_7_4=y` is
present when `testing_kernel` is on. The workflow repeats the check as its
own step so the gate is visible in the run log. A failure prints the
relevant config lines; see [`troubleshooting.md`](troubleshooting.md).
