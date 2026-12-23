#!/usr/bin/env bash
# Argon stays out of the zerowrt feeds; the theme now bundles its config page.
set -euo pipefail

openwrt_dir="${1:-openwrt}"

git clone --depth 1 --branch master \
    https://github.com/jerrykuku/luci-theme-argon.git \
    "$openwrt_dir/package/luci-theme-argon"
