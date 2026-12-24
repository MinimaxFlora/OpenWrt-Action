#!/usr/bin/env bash
# Nikki stays out of the zerowrt feeds, so clone it at build time.
set -euo pipefail

openwrt_dir="${1:-openwrt}"

git clone --depth 1 --branch main \
    https://github.com/nikkinikki-org/OpenWrt-nikki.git \
    "$openwrt_dir/package/nikki"
