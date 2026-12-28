#!/usr/bin/env bash
# Upstream names embed version, author, md5, and a timestamp; the fixed
# uboot release keeps only SoC, board, and feature suffixes so asset
# names stay stable across rebuilds.
set -euo pipefail

src_dir="${1:-}"
dst_dir="${2:-}"
if [[ -z "$src_dir" || -z "$dst_dir" || ! -d "$src_dir" ]]; then
    echo "usage: uboot-rename.sh <upstream-output-dir> <upload-dir>" >&2
    exit 1
fi
mkdir -p "$dst_dir"

# fip-mt7981_<board>_2025-Yuzhii-dhcpd-fixed-parts-multi-layout_md5-<hex>[_<ts>].bin
#   -> fip-mt7981_<board>_dhcpd-fixed-parts-multi-layout.bin
# bl2-mt7981_<board>_2025[-<variant>]_md5-<hex>[_<ts>].img
#   -> bl2-mt7981_<board>[-<variant>].img
fip_re='^fip-(mt798[0-9]+)_(.+)_(2025|SP1|SP2)-Yuzhii-dhcpd((-[a-z0-9]+)*)_md5-[0-9a-f]{32}(_[0-9]{8}-[0-9]{6})?\.(bin|img)$'
bl2_re='^bl2-(mt798[0-9]+)_(.+)_(2025|SP1|SP2)((-[a-z0-9]+)*)_md5-[0-9a-f]{32}(_[0-9]{8}-[0-9]{6})?\.(bin|img)$'

declare -A seen=()
count=0
shopt -s nullglob
for path in "$src_dir"/*; do
    [[ -f "$path" ]] || continue
    name="$(basename "$path")"
    case "$name" in
    fip-*.bin | fip-*.img)
        if [[ ! "$name" =~ $fip_re ]]; then
            echo "error: unrecognized FIP image name: $name" >&2
            exit 1
        fi
        new_name="fip-${BASH_REMATCH[1]}_${BASH_REMATCH[2]}_dhcpd${BASH_REMATCH[4]}.${BASH_REMATCH[7]}"
        ;;
    bl2-*.bin | bl2-*.img)
        if [[ ! "$name" =~ $bl2_re ]]; then
            echo "error: unrecognized BL2 image name: $name" >&2
            exit 1
        fi
        new_name="bl2-${BASH_REMATCH[1]}_${BASH_REMATCH[2]}${BASH_REMATCH[4]}.${BASH_REMATCH[7]}"
        ;;
    *)
        # Build logs and model lists are packaged by the workflow.
        continue
        ;;
    esac
    if [[ -n "${seen[$new_name]:-}" ]]; then
        echo "error: $name and ${seen[$new_name]} both rename to $new_name" >&2
        exit 1
    fi
    seen["$new_name"]="$name"
    cp -f "$path" "$dst_dir/$new_name"
    echo "$name -> $new_name"
    count=$((count + 1))
done

if [[ "$count" -eq 0 ]]; then
    echo "error: no FIP or BL2 images found in $src_dir" >&2
    exit 1
fi
echo "renamed $count uboot images into $dst_dir"
