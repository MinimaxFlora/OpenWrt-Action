#!/usr/bin/env bash
set -euo pipefail

source_dir="${1:?usage: toolchain-restore.sh <openwrt-source-dir> <toolchain-tar>}"
archive="${2:?usage: toolchain-restore.sh <openwrt-source-dir> <toolchain-tar>}"

if [[ ! -f "$archive" ]]; then
    echo "error: toolchain archive not found: $archive" >&2
    echo "Run the Build toolchain workflow first, then retry the firmware build." >&2
    exit 1
fi

tar -I zstd -xf "$archive" -C "$source_dir"

# Fresh timestamps stop make from rebuilding the restored toolchain.
find "$source_dir/staging_dir" "$source_dir/tmp" -exec touch {} + 2>/dev/null || true
echo "toolchain restored into $source_dir"
