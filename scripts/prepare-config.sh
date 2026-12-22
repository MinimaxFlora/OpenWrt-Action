#!/usr/bin/env bash
set -euo pipefail

source_dir="${1:?usage: prepare-config.sh <openwrt-source-dir>}"
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
config_file="${CONFIG_FILE:-${script_dir}/../config/x86_64.config}"

if [[ ! -d "$source_dir" ]]; then
    echo "error: source directory not found: $source_dir" >&2
    exit 1
fi
if [[ ! -f "$config_file" ]]; then
    echo "error: config file not found: $config_file" >&2
    exit 1
fi

cp "$config_file" "$source_dir/.config"

# Host LLVM avoids compiling LLVM from source during the firmware build.
{
    echo "CONFIG_DEVEL=y"
    echo "CONFIG_CCACHE=y"
    echo "CONFIG_BPF_TOOLCHAIN_HOST=y"
} >>"$source_dir/.config"

make -C "$source_dir" defconfig

# Assertions catch a silently dropped target before a multi-hour compile.
if ! grep -qx "CONFIG_TARGET_x86_64=y" "$source_dir/.config"; then
    echo "error: CONFIG_TARGET_x86_64=y missing after defconfig" >&2
    grep -E "^#? ?CONFIG_TARGET_x86" "$source_dir/.config" >&2 || true
    exit 1
fi
if ! grep -qx "CONFIG_LINUX_7_4=y" "$source_dir/.config"; then
    echo "error: CONFIG_LINUX_7_4=y missing after defconfig" >&2
    grep -E "^#? ?CONFIG_(LINUX|TESTING_KERNEL)" "$source_dir/.config" >&2 || true
    exit 1
fi

echo "config prepared from $config_file"
