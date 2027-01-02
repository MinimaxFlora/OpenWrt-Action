#!/usr/bin/env bash
set -euo pipefail

source_dir="${1:?usage: cache-restore.sh <openwrt-source-dir> <image> [--optional]}"
image="${2:?usage: cache-restore.sh <openwrt-source-dir> <image> [--optional]}"
optional="${3:-}"

# Adapted from smallprogram/OpenWrtAction: cache chunks ride GHCR image layers.
if ! docker pull "$image"; then
    if [[ "$optional" == "--optional" ]]; then
        echo "no cache image $image yet; continuing with a clean build"
        exit 0
    fi
    echo "::error::No cache image $image. Build it with the toolchain workflow in MinimaxFlora/zerowrt_cache first." >&2
    exit 1
fi

work_dir="$(mktemp -d)"
trap 'rm -rf "$work_dir"' EXIT
docker create --name cache_container "$image" /bin/true >/dev/null
docker export cache_container >"$work_dir/cache_exported.tar"
docker rm cache_container >/dev/null
docker rmi "$image" -f >/dev/null || true

tar -xf "$work_dir/cache_exported.tar" -C "$work_dir" --wildcards "op_cache_raw_*"
# Chunks are numbered so cat reassembles the zstd stream in order.
cat "$work_dir"/op_cache_raw_* | tar -I "zstd -T0" -xf - -C "$source_dir"

# Fresh timestamps stop make from rebuilding the restored toolchain.
find "$source_dir/staging_dir" "$source_dir/tmp" -exec touch {} + 2>/dev/null || true
echo "cache restored from $image into $source_dir"
