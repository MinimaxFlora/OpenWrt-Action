# Configuration

## Diffconfig

`config/x86_64.config` is a diffconfig: only values that differ from the
source defaults are listed, and `make defconfig` expands it into the full
`.config`. Keep it minimal; a full `.config` copied from a build would pin
hundreds of defaults and break silently when the source moves.

Current contents select the target, kernel options, network and display drivers, and the LuCI web interface:

```text
### Target ###
CONFIG_TARGET_x86=y
CONFIG_TARGET_x86_64=y
CONFIG_TARGET_x86_64_DEVICE_generic=y
CONFIG_GRUB_TIMEOUT="3"

### Kernel ###
CONFIG_TESTING_KERNEL=y
CONFIG_ALL_KMODS=y
CONFIG_ALL_NONSHARED=y
CONFIG_KERNEL_BUILD_DOMAIN="tatalvpai.vip"
CONFIG_KERNEL_BUILD_USER="admin"
CONFIG_KERNEL_MEMCG_V1=y
CONFIG_KERNEL_MPTCP=y
CONFIG_KERNEL_MPTCP_IPV6=y
CONFIG_PACKAGE_bind-host=y
CONFIG_PACKAGE_block-mount=y
CONFIG_PACKAGE_coremark=y
CONFIG_TARGET_KERNEL_PARTSIZE=32
CONFIG_TARGET_ROOTFS_PARTSIZE=944
CONFIG_KERNEL_KALLSYMS=y
CONFIG_KERNEL_PERF_EVENTS=y
CONFIG_PACKAGE_perf=y

### Kernel driver ###
CONFIG_PACKAGE_kmod-i40e=y
CONFIG_PACKAGE_kmod-igb=y
CONFIG_PACKAGE_kmod-igc=y
CONFIG_PACKAGE_kmod-ixgbe=y
CONFIG_PACKAGE_kmod-mlx4-core=y
CONFIG_PACKAGE_kmod-mlx5-core=y
CONFIG_PACKAGE_kmod-mt76x2=y
CONFIG_PACKAGE_kmod-mt7921e=y
CONFIG_PACKAGE_kmod-mt7921u=y
CONFIG_PACKAGE_kmod-mt7922-firmware=y
CONFIG_PACKAGE_kmod-mt7925-firmware=y
CONFIG_PACKAGE_kmod-nvme=y
CONFIG_PACKAGE_kmod-r8101=y
CONFIG_PACKAGE_kmod-r8125=y
CONFIG_PACKAGE_kmod-r8126=y
CONFIG_PACKAGE_kmod-r8127=y
CONFIG_PACKAGE_kmod-r8168=y
# CONFIG_PACKAGE_kmod-r8169 is not set

### Display & Extra Drivers ###
CONFIG_PACKAGE_i915-firmware-huc=y
CONFIG_PACKAGE_kmod-drm-i915=y
CONFIG_PACKAGE_kmod-sound-hda-codec-realtek=y
CONFIG_PACKAGE_kmod-sound-hda-intel=y

### Packages ###
CONFIG_PACKAGE_luci=y
CONFIG_LUCI_LANG_zh_Hans=y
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
