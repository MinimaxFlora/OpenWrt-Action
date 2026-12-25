# Configuration

## Diffconfig

`config/x86_64.config` is a diffconfig: only values that differ from the
source defaults are listed, and `make defconfig` expands it into the full
`.config`. Keep it minimal; a full `.config` copied from a build would pin
hundreds of defaults and break silently when the source moves.

Section comments use the one-line `### Title ###` form.

## Build overlay

`scripts/prepare-config.sh` copies the diffconfig to `openwrt/.config`
and runs `make defconfig`. Nothing is appended: `CONFIG_CCACHE`
stays off (GHCR is the only cache, there is no ccache entry to
restore), and `CONFIG_DEVEL=y` and `CONFIG_BPF_TOOLCHAIN_HOST=y` (host LLVM instead of
compiling LLVM from source) live in the diffconfig itself, so nothing is
appended twice.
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
