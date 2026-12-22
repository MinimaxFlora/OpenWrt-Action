# Configuration

## Diffconfig

`config/x86_64.config` is a diffconfig: only values that differ from the
source defaults are listed, and `make defconfig` expands it into the full
`.config`. Keep it minimal; a full `.config` copied from a build would pin
hundreds of defaults and break silently when the source moves.

Current contents select the target and the web interface:

```text
### Target ###
CONFIG_TARGET_x86=y
CONFIG_TARGET_x86_64=y
CONFIG_TARGET_x86_64_DEVICE_generic=y
CONFIG_TARGET_ROOTFS_PARTSIZE=512

### Kernel ###
CONFIG_TESTING_KERNEL=y
CONFIG_ALL_KMODS=y
CONFIG_ALL_NONSHARED=y

### Packages ###
CONFIG_PACKAGE_luci=y
CONFIG_PACKAGE_luci-i18n-base-zh-cn=y
```

Section comments use the one-line `### Title ###` form.

## Build overlay

`scripts/prepare-config.sh` copies the diffconfig to `openwrt/.config`,
appends build options, then runs `make defconfig`:

| Appended symbol | Source | Why |
| --- | --- | --- |
| `CONFIG_DEVEL=y` | always | Enables developer options the switches depend on. |
| `CONFIG_CCACHE=y` | always | Reuses the cached compiler output. |
| `CONFIG_BPF_TOOLCHAIN_HOST=y` | always | Uses host LLVM instead of compiling LLVM from source. |
The fixed switches live in the diffconfig itself:
`CONFIG_TESTING_KERNEL=y` selects kernel 7.4 instead of the default 6.18,
`CONFIG_ALL_KMODS=y` builds every kernel module as a package, and
`CONFIG_ALL_NONSHARED=y` builds every non-shared package.

## Changing packages

Add one line per package, then let QC and the next manual build verify it:

```text
CONFIG_PACKAGE_<name>=y
```

For HTTPS LuCI, add `CONFIG_PACKAGE_luci-ssl=y` and accept the extra TLS
library size. All kernel modules and non-shared packages are already
built as installable packages, so only list packages that belong in the
image.

## Assertions

After `defconfig`, `prepare-config.sh` fails the build unless
`CONFIG_TARGET_x86_64=y` and `CONFIG_LINUX_7_4=y` are present. The
workflow repeats the check as its
own step so the gate is visible in the run log. A failure prints the
relevant config lines; see [`troubleshooting.md`](troubleshooting.md).
