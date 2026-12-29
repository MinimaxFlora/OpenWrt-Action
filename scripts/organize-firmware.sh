#!/usr/bin/env bash
set -euo pipefail

source_dir="${1:?usage: organize-firmware.sh <openwrt-source-dir> <output-dir>}"
output_dir="${2:?usage: organize-firmware.sh <openwrt-source-dir> <output-dir>}"
target_bin_dir="${TARGET_BIN_DIR:-x86/64}"
bin_dir="$source_dir/bin/targets/$target_bin_dir"

if [[ ! -d "$bin_dir" ]]; then
    echo "error: firmware output directory not found: $bin_dir" >&2
    exit 1
fi

shopt -s nullglob
# Router targets ship a sysupgrade tar instead of a combined disk image.
if [[ "$target_bin_dir" == "x86/64" ]]; then
    image_pattern="*combined*.img.gz"
else
    image_pattern="*sysupgrade.bin"
fi
# The pattern must stay unquoted so the shell expands the glob.
# shellcheck disable=SC2206
images=("$bin_dir"/$image_pattern)
manifests=("$bin_dir"/*.manifest)
if [[ ${#images[@]} -eq 0 ]]; then
    echo "error: no firmware image ($image_pattern) found in $bin_dir" >&2
    exit 1
fi
if [[ ${#manifests[@]} -eq 0 ]]; then
    echo "error: no manifest found in $bin_dir" >&2
    exit 1
fi

# The manifest is the ground truth for the kernel that actually built.
kernel_raw="$(grep -oP '^kernel - \K[^ ]+' "${manifests[0]}" | head -n 1 || true)"
kernel_version="$(printf '%s' "$kernel_raw" | grep -oP '^[0-9]+\.[0-9]+' || true)"
if [[ -z "$kernel_version" ]]; then
    echo "error: could not extract kernel version from ${manifests[0]}" >&2
    exit 1
fi

# Shanghai time matches the maintainer timezone used in release notes.
firmware_date="$(TZ=Asia/Shanghai date +%Y.%m.%d-%H%M)"
# Default build names stay untouched so assets match upstream conventions.
manifest_name="$(basename "${manifests[0]}")"
# Multi-device builds ship one manifest per device; the shared expanded
# config is named after the target instead of one arbitrary device.
if [[ ${#manifests[@]} -gt 1 ]]; then
    config_name="zerowrt-${target_bin_dir//\//-}.config"
else
    config_name="${manifest_name%.manifest}.config"
fi

mkdir -p "$output_dir"

for pattern in "$image_pattern" "*kernel.bin" "*.manifest" "config.buildinfo"; do
    for file in "$bin_dir"/$pattern; do
        [[ -e "$file" ]] || continue
        cp "$file" "$output_dir/$(basename "$file")"
    done
done

# The final expanded config makes any release reproducible and auditable.
if [[ -f "$source_dir/.config" ]]; then
    cp "$source_dir/.config" "$output_dir/$config_name"
fi

# Regenerating sums keeps `sha256sum -c` valid as shipped.
(
    cd "$output_dir"
    for file in *; do
        case "$file" in
        *sha256sums) ;;
        *) printf '%s\n' "$file" ;;
        esac
    done | LC_ALL=C sort | xargs -r sha256sum >sha256sums
)

# GITHUB_ENV is optional so the script stays runnable in local tests.
if [[ -n "${GITHUB_ENV:-}" ]]; then
    {
        echo "KERNEL_VERSION=$kernel_version"
        echo "FIRMWARE_DATE=$firmware_date"
    } >>"$GITHUB_ENV"
fi
echo "KERNEL_VERSION=$kernel_version"
echo "FIRMWARE_DATE=$firmware_date"
echo "firmware organized in $output_dir"
