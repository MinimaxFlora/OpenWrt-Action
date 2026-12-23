#!/usr/bin/env bash
set -euo pipefail

source_dir="${1:?usage: toolchain-pack.sh <openwrt-source-dir> <output-tar>}"
output="${2:?usage: toolchain-pack.sh <openwrt-source-dir> <output-tar>}"

# Mirrors sbwml: build_dir stamps plus staging_dir let make skip the toolchain.
for dir in build_dir staging_dir dl tmp; do
    if [[ ! -d "$source_dir/$dir" ]]; then
        echo "error: $source_dir/$dir missing; compile the toolchain first" >&2
        exit 1
    fi
done

mkdir -p "$(dirname "$output")"
output_abs="$(cd "$(dirname "$output")" && pwd)/$(basename "$output")"

# zstd -19 keeps the release asset small; threads keep packing fast.
tar -I "zstd -19 -T$(nproc)" -cf "$output_abs" \
    -C "$source_dir" build_dir staging_dir dl tmp
ls -lh "$output_abs"
