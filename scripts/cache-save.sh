#!/usr/bin/env bash
set -euo pipefail

source_dir="${1:?usage: cache-save.sh <openwrt-source-dir> <image> [marker-file]}"
image="${2:?usage: cache-save.sh <openwrt-source-dir> <image> [marker-file]}"
marker="${3:-}"

for dir in build_dir staging_dir dl; do
    if [[ ! -d "$source_dir/$dir" ]]; then
        echo "error: $source_dir/$dir missing; compile tools and toolchain first" >&2
        exit 1
    fi
done

# Stamp detection from smallprogram: unchanged base skips the re-upload.
if [[ -n "$marker" && -f "$marker" ]]; then
    ignore='staging_dir/host/stamp/\.tools_compile_|staging_dir/target-[^/]+/stamp/\.target_prereq$|staging_dir/host/stamp/\.(zstd|flock|libdeflate|pkgconf|xz|tar|patch|m4)_'
    changed="$(
        find "$source_dir/build_dir" "$source_dir/staging_dir" -type f \
            -newer "$marker" -path '*/stamp/*' 2>/dev/null |
            grep -Evc "$ignore" || true
    )"
    echo "changed base stamps: $changed"
    if [[ "$changed" -eq 0 ]]; then
        echo "base cache unchanged; skipping save"
        exit 0
    fi
fi

# Old kernel/toolchain dirs would bloat every layer without being reused.
# Keep only the newest of each versioned dir; older ones are never reused.
prune_old() {
    local parent="$1" pattern="$2"
    find "$parent" -maxdepth 1 -type d -name "$pattern" \
        -printf '%T@ %p\n' 2>/dev/null | sort -rn | tail -n +2 |
        cut -d' ' -f2- | xargs -r rm -rf
}
for linux_dir in "$source_dir"/build_dir/target-*/linux-*/; do
    [[ -d "$linux_dir" ]] && prune_old "$linux_dir" 'linux-*'
done
prune_old "$source_dir/build_dir" 'toolchain-*'
prune_old "$source_dir/staging_dir" 'toolchain-*'
prune_old "$source_dir/staging_dir" 'target-*'

# Backdated dl files stop make from rebuilding over fresh tarball mtimes.
find "$source_dir/dl" -type f -exec touch -t 200001010000 {} +

work_dir="$(mktemp -d)"
trap 'rm -rf "$work_dir"' EXIT

# 5 GB chunks keep each GHCR layer under the registry blob limit.
# go-mod-cache belongs to the actions/cache dl entry; packing a stale
# copy here would overwrite it when the firmware build restores GHCR.
tar -I "zstd -T0 -10" --exclude=dl/go-mod-cache -cf - -C "$source_dir" build_dir staging_dir dl |
    split -a 3 -d -b 5000M - "$work_dir/op_cache_raw_"

# One chunk per layer so unchanged chunks dedupe across pushes.
{
    echo "FROM scratch"
    count=1
    for chunk in "$work_dir"/op_cache_raw_*; do
        mkdir -p "$work_dir/layer$count"
        mv "$chunk" "$work_dir/layer$count/"
        echo "COPY layer$count /"
        count=$((count + 1))
    done
} >"$work_dir/Dockerfile"

docker build --provenance=false --sbom=false -t "$image" "$work_dir"
docker push "$image"
docker rmi "$image" -f >/dev/null || true
echo "cache saved to $image"
