#!/usr/bin/env bash
# Third-party packages stay out of the zerowrt feeds, so clone them at build time.
set -euo pipefail

openwrt_dir="${1:-openwrt}"

git clone --depth 1 --branch master \
    https://github.com/jerrykuku/luci-theme-argon.git \
    "$openwrt_dir/package/luci-theme-argon"
git clone --depth 1 --branch master \
    https://github.com/jerrykuku/luci-app-argon-config.git \
    "$openwrt_dir/package/luci-app-argon-config"
