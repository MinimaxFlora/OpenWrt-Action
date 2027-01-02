#!/usr/bin/env bash
# Single build entry shared by local runs and the GitHub workflows.
# Usage: bash build.sh <x86_64|mediatek_filogic|qualcommax_ipq60xx_6m|qualcommax_ipq60xx>
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$repo_root"

usage() {
    echo "usage: bash build.sh <target>" >&2
    echo "targets: x86_64, mediatek_filogic, qualcommax_ipq60xx_6m, qualcommax_ipq60xx" >&2
    exit 1
}

target="${1:-}"
[[ $# -le 1 ]] || usage

# Target facts live here once; workflows and local runs share them.
case "$target" in
x86_64)
    export CONFIG_FILE="config/x86_64.config"
    export TARGET_SYMBOL="CONFIG_TARGET_x86_64"
    export TARGET_BIN_DIR="x86/64"
    export CACHE_IMAGE="ghcr.io/minimaxflora/x86_64:latest"
    export RELEASE_TAG="x86_64"
    export OTA_DEVICE="x86_64"
    ;;
mediatek_filogic)
    export CONFIG_FILE="config/mediatek_filogic.config"
    export TARGET_SYMBOL="CONFIG_TARGET_mediatek_filogic"
    export TARGET_BIN_DIR="mediatek/filogic"
    export CACHE_IMAGE="ghcr.io/minimaxflora/mediatek_filogic:latest"
    export RELEASE_TAG="mediatek_filogic"
    export OTA_DEVICE="ruijie_rg-x60-new"
    ;;
qualcommax_ipq60xx_6m | qualcommax_ipq60xx)
    export CONFIG_FILE="config/${target}.config"
    export TARGET_SYMBOL="CONFIG_TARGET_qualcommax_ipq60xx"
    export TARGET_BIN_DIR="qualcommax/ipq60xx"
    # Both variants share the zerowrt_cache qualcommax cache image:
    # same subtarget and toolchain, only the kernel config differs.
    export CACHE_IMAGE="ghcr.io/minimaxflora/qualcommax:latest"
    export RELEASE_TAG="qualcommax_ipq60xx"
    export OTA_DEVICE=""
    ;;
*)
    usage
    ;;
esac
# Kmod target equals the arch name: the 6m variant needs its own feed
# folder because fixed vermagic makes its kernel version string match
# the standard variant, but the kernel configs differ.
export KMOD_TARGET="$target"
export SOURCE_REF="${SOURCE_REF:-zerowrt-25.12}"
export BUILD_TARGET="$target"

# Dry-run lets tests verify dispatch without cloning or compiling.
if [[ "${BUILD_DRY_RUN:-}" == "1" ]]; then
    printf '%s=%s\n' \
        BUILD_TARGET "$BUILD_TARGET" \
        SOURCE_REF "$SOURCE_REF" \
        CONFIG_FILE "$CONFIG_FILE" \
        TARGET_SYMBOL "$TARGET_SYMBOL" \
        TARGET_BIN_DIR "$TARGET_BIN_DIR" \
        CACHE_IMAGE "$CACHE_IMAGE" \
        RELEASE_TAG "$RELEASE_TAG" \
        OTA_DEVICE "$OTA_DEVICE" \
        KMOD_TARGET "$KMOD_TARGET"
    exit 0
fi

source_dir="${SOURCE_DIR:-openwrt}"
upload_dir="${UPLOAD_DIR:-upload}"
jobs="$(nproc)"

# An existing tree is reused so local rebuilds stay incremental.
# Blobless single-branch: per-file mtimes need commit history, and
# historical blobs are the bulk a full clone would waste downloading.
if [[ ! -d "$source_dir/.git" ]]; then
    git clone --single-branch --filter=blob:none --branch "$SOURCE_REF" \
        https://github.com/zerowrt/zerowrt.git "$source_dir"
fi
source_sha="$(git -C "$source_dir" rev-parse HEAD)"
export SOURCE_SHA="$source_sha"
if [[ -n "${GITHUB_ENV:-}" ]]; then
    echo "SOURCE_SHA=$source_sha" >>"$GITHUB_ENV"
fi

(
    cd "$source_dir"
    ./scripts/feeds update -a
    ./scripts/feeds install -a
)
# The feeds script shallow-clones; unshallow blobless so per-file
# mtimes exist without downloading historical blobs.
for repo in "$source_dir" "$source_dir"/feeds/*; do
    if [[ -d "$repo/.git" ]] &&
        [[ "$(git -C "$repo" rev-parse --is-shallow-repository)" == "true" ]]; then
        git -C "$repo" fetch --unshallow --filter=blob:none origin \
            "$(git -C "$repo" rev-parse --abbrev-ref HEAD)"
    fi
done
bash scripts/clone-extra-packages.sh "$source_dir" "$target"
# Deterministic source mtimes keep restored stamp names valid; see pitfalls.
python3 scripts/restore-mtime.py "$source_dir"

# Local runs may skip the GHCR cache; CI must fail fast without it.
if [[ "${BUILD_SKIP_CACHE:-}" != "1" ]]; then
    bash scripts/cache-restore.sh "$source_dir" "$CACHE_IMAGE"
fi

# The overlay presets the feed signing key and first-boot defaults.
# Directory modes are forced: a 770 /etc breaks ubus and hangs boot.
mkdir -p "$source_dir/files"
cp -a files/. "$source_dir/files/"
# First boot reads this marker: DISTRIB_TARGET cannot tell the two
# qualcommax variants apart, so the build bakes the kmod folder name.
printf '%s\n' "$KMOD_TARGET" >"$source_dir/files/etc/zerowrt-kmod-target"
ota_version="$(grep -oP 'VERSION_NUMBER\),\K[0-9][^)]*' "$source_dir/include/version.mk" | head -n 1)"
ota_build_date="$(date +%s)"
export OTA_VERSION="$ota_version"
export OTA_BUILD_DATE="$ota_build_date"
if [[ -n "${GITHUB_ENV:-}" ]]; then
    {
        echo "OTA_VERSION=$ota_version"
        echo "OTA_BUILD_DATE=$ota_build_date"
    } >>"$GITHUB_ENV"
fi
mkdir -p "$source_dir/files/etc/ota" "$source_dir/files/etc/apk/keys"
# A baked device would outrank board.json in the OTA client, which is
# wrong for multi-device builds sharing one rootfs overlay.
if [[ -n "$OTA_DEVICE" ]]; then
    printf '{"dist": "ZeroWrt", "device": "%s", "version": "%s", "build_date": %s, "series": "25.12"}\n' \
        "$OTA_DEVICE" "$ota_version" "$ota_build_date" \
        >"$source_dir/files/etc/ota/build.json"
else
    printf '{"dist": "ZeroWrt", "version": "%s", "build_date": %s, "series": "25.12"}\n' \
        "$ota_version" "$ota_build_date" \
        >"$source_dir/files/etc/ota/build.json"
fi
cp .github/keys/key-build.pem "$source_dir/files/etc/apk/keys/"
find "$source_dir/files" -type d -exec chmod 755 {} +
chmod 644 "$source_dir/files/etc/apk/keys/key-build.pem" \
    "$source_dir/files/etc/zerowrt-kmod-target"
chmod 755 "$source_dir/files/etc/uci-defaults/99-custom.sh"

bash scripts/prepare-config.sh "$source_dir"
grep -qx "${TARGET_SYMBOL}=y" "$source_dir/.config"
grep -qx "CONFIG_LINUX_7_4=y" "$source_dir/.config"

(
    cd "$source_dir"
    make download -j"$jobs"
    # Tiny top-level files in dl are truncated tarballs; never recurse.
    find dl -maxdepth 1 -type f -size -1024c -delete
)

# A restrictive umask makes rootfs dirs 0770 and breaks ubusd startup.
(
    cd "$source_dir"
    umask 022
    make -j"$jobs" || make -j"$jobs" V=s || make -j1 V=s
)

bash scripts/organize-firmware.sh "$source_dir" "$upload_dir"
echo "firmware built for $target in $upload_dir"
