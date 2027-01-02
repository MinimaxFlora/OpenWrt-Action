#!/usr/bin/env bash
# Fixed vermagic (sbwml method): md5 of the kernel version string alone,
# so kmod dependencies survive config changes within one kernel version.
set -euo pipefail

source_dir="${1:?usage: fix-vermagic.sh <openwrt-source-dir>}"
defaults="$source_dir/include/kernel-defaults.mk"
# shellcheck disable=SC2016 # make variables must stay literal
fixed='echo "$(LINUX_VERSION)" | $(MKHASH) md5 > $(LINUX_DIR)/.vermagic'

if [[ ! -f "$defaults" ]]; then
    echo "error: $defaults missing" >&2
    exit 1
fi

# shellcheck disable=SC2016 # make variables must stay literal
sed -i 's#^\tgrep .*\.vermagic$#\techo "$(LINUX_VERSION)" | $(MKHASH) md5 > $(LINUX_DIR)/.vermagic#' \
    "$defaults"

# Fail loud if upstream changed the line instead of silently keeping
# the config-derived vermagic.
if ! grep -Fq "$fixed" "$defaults"; then
    echo "error: vermagic line not fixed in $defaults" >&2
    exit 1
fi
echo "vermagic fixed to kernel version hash in $defaults"
