# Configuration

## Diffconfig

Each `config/<arch>.config` is a diffconfig: only values that differ from the
source defaults are listed, and `make defconfig` expands it into the full
`.config`. Keep it minimal; a full `.config` copied from a build would pin
hundreds of defaults and break silently when the source moves.

Section comments use the one-line `### Title ###` form.

## Build overlay

`scripts/prepare-config.sh` copies the diffconfig to `openwrt/.config`
and runs `make defconfig`. Nothing is appended: `CONFIG_CCACHE`
stays off (GHCR is the only cache, there is no ccache entry to
restore), so nothing is appended twice.
The fixed switches live in the diffconfig itself:
`CONFIG_ALL_KMODS=y` builds every kernel module as a package, and
`CONFIG_ALL_NONSHARED=y` builds every non-shared package. Kernel 7.4
is the default on the `zerowrt-25.12` source branch; do not re-add
`CONFIG_TESTING_KERNEL`, it is a dead switch there.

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

After `defconfig`, `prepare-config.sh` fails the build unless the
target symbol (from `build.sh`, default `CONFIG_TARGET_x86_64` for
`debug.yml`) and `CONFIG_LINUX_7_4=y` are present; `build.sh`
repeats both checks. A failure prints the relevant config lines;
see [`troubleshooting.md`](troubleshooting.md).
