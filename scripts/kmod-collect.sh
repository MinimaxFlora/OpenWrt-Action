#!/usr/bin/env bash
set -euo pipefail

# Optional target arguments default to x86_64; other targets pass
# their bin dir and prefix. All targets publish into the
# one shared kmod-snapshot release, told apart by the asset prefix.
source_dir="${1:?usage: kmod-collect.sh <openwrt-source-dir> <output-dir> [bin-dir] [target]}"
output_dir="${2:?usage: kmod-collect.sh <openwrt-source-dir> <output-dir> [bin-dir] [target]}"
target_bin_dir="${3:-x86/64}"
kmod_target="${4:-x86_64}"
kmod_tag="kmod-snapshot"

# These values reach paths and asset names, so keep them to safe shapes.
if [[ ! "$target_bin_dir" =~ ^[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)*$ ]] ||
    [[ "$target_bin_dir" == *".."* ]] ||
    [[ "$kmod_target" != "x86_64" && "$kmod_target" != "mediatek_filogic" &&
        "$kmod_target" != "qualcommax_ipq60xx_6m" &&
        "$kmod_target" != "qualcommax_ipq60xx" ]]; then
    echo "error: unsafe kmod target arguments" >&2
    exit 1
fi

bin_dir="$source_dir/bin/targets/$target_bin_dir"
packages_dir="$bin_dir/packages"

if [[ ! -d "$packages_dir" ]]; then
    echo "error: $packages_dir missing; compile the firmware first" >&2
    exit 1
fi

shopt -s nullglob
manifests=("$bin_dir"/*.manifest)
if [[ ${#manifests[@]} -eq 0 ]]; then
    echo "error: no manifest found in $bin_dir" >&2
    exit 1
fi

# The folder name is the exact kernel package version, vermagic included,
# because kmod apk files depend on that string and refuse any other kernel.
kmod_version="$(grep -oP '^kernel - \K[^ ]+' "${manifests[0]}" | head -n 1 || true)"
if [[ ! "$kmod_version" =~ ^[0-9]+\.[0-9]+~[0-9a-f]+-r[0-9]+$ ]]; then
    echo "error: unexpected kernel version in manifest: $kmod_version" >&2
    exit 1
fi

dest="$output_dir/$kmod_version"
mkdir -p "$dest"
cp -a "$packages_dir"/. "$dest"/
# Stale unsigned indexes must not shadow the signed packages.adb.
rm -f "$dest"/Packages* "$dest"/packages.adb "$dest"/index.json

count="$(find "$dest" -maxdepth 1 -name '*.apk' | wc -l)"
if [[ "$count" -eq 0 ]]; then
    echo "error: no apk files collected into $dest" >&2
    exit 1
fi

# One shared fixed tag accumulates every target and vermagic; the
# target prefix keeps asset names apart. Release asset names use a
# dash like sbwml; a tilde fails the upload.
kmod_archive="${kmod_target}-${kmod_version//\~/-}.tar.gz"
if [[ -n "${GITHUB_ENV:-}" ]]; then
    {
        echo "KMOD_VERSION=$kmod_version"
        echo "KMOD_TAG=$kmod_tag"
        echo "KMOD_TARGET=$kmod_target"
        echo "KMOD_ARCHIVE=$kmod_archive"
    } >>"$GITHUB_ENV"
fi
echo "KMOD_VERSION=$kmod_version"
echo "KMOD_TAG=$kmod_tag"
echo "KMOD_TARGET=$kmod_target"
echo "KMOD_ARCHIVE=$kmod_archive"
echo "collected $count apk files into $dest"
