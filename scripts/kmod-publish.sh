#!/usr/bin/env bash
set -euo pipefail

# Both targets share one accumulating kmod-snapshot release; asset names
# carry the target prefix, so a publish only adds or replaces its own
# target+vermagic archive and never deletes the other target's or an
# old kernel's assets.
target="${1:?usage: kmod-publish.sh <x86_64|mediatek_filogic|qualcommax_ipq60xx_6m|qualcommax_ipq60xx>}"
archive="${KMOD_ARCHIVE:?KMOD_ARCHIVE is required}"
version="${KMOD_VERSION:?KMOD_VERSION is required}"
tag="${KMOD_TAG:-kmod-snapshot}"
: "${GH_TOKEN:?GH_TOKEN is required}"
: "${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is required}"

case "$target" in
x86_64 | mediatek_filogic | qualcommax_ipq60xx_6m | qualcommax_ipq60xx) ;;
*)
    echo "error: unexpected kmod target: $target" >&2
    exit 1
    ;;
esac
if [[ "$tag" != "kmod-snapshot" ]]; then
    echo "error: kmod tag must be the shared kmod-snapshot, got: $tag" >&2
    exit 1
fi
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+~[0-9a-f]+-r[0-9]+$ ]]; then
    echo "error: unexpected kernel version: $version" >&2
    exit 1
fi
# The archive name is the asset identity in the shared release, so it
# must belong to this target and this exact kernel version.
expected_archive="${target}-${version//\~/-}.tar.gz"
if [[ "$(basename "$archive")" != "$expected_archive" || ! -f "$archive" ]]; then
    echo "error: expected archive $expected_archive, got: $archive" >&2
    exit 1
fi

notes="Signed kernel modules accumulated by target and exact kernel version.
New kernels only add archives; old archives and vermagic folders are never deleted.
Latest publish: $target kernel $version
Source commit: ${SOURCE_SHA:-unknown}
Feed: https://kmod.tatalvpai.vip/$target/$version/packages.adb (synced by MinimaxFlora/openwrt_core from this release)
Feed layout: https://kmod.tatalvpai.vip/<x86_64|mediatek_filogic|qualcommax_ipq60xx_6m|qualcommax_ipq60xx>/<kernel-version>/packages.adb"

created=false
if output="$(gh release view "$tag" --repo "$GITHUB_REPOSITORY" \
    --json tagName 2>&1)"; then
    # The other target may have created the shared release first; that
    # must not block this target, so append instead of creating.
    gh release upload "$tag" "$archive" --repo "$GITHUB_REPOSITORY" --clobber
elif grep -qiE 'not found|404' <<<"$output"; then
    if gh release create "$tag" "$archive" --repo "$GITHUB_REPOSITORY" \
        --title "$tag" --notes "$notes"; then
        created=true
    elif gh release view "$tag" --repo "$GITHUB_REPOSITORY" \
        --json tagName >/dev/null 2>&1; then
        # Lost a create race against the other target; append to the
        # release it just created instead of failing the publish.
        gh release upload "$tag" "$archive" --repo "$GITHUB_REPOSITORY" --clobber
    else
        echo "error: creating the $tag release failed" >&2
        exit 1
    fi
else
    echo "error: checking the $tag release failed: $output" >&2
    exit 1
fi

# sha256sums covers every asset in the shared release, both targets
# and old kernels included, so recompute it from the published assets
# after this upload rather than from the local archive alone.
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
gh release download "$tag" --repo "$GITHUB_REPOSITORY" --dir "$work"
rm -f "$work/sha256sums"
mapfile -t assets < <(cd "$work" &&
    find . -maxdepth 1 -type f -printf '%f\n' | LC_ALL=C sort)
if [[ "${#assets[@]}" -eq 0 ]]; then
    echo "error: no assets found in the $tag release" >&2
    exit 1
fi
(cd "$work" && sha256sum -- "${assets[@]}" >sha256sums)
if ! grep -q "  $expected_archive\$" "$work/sha256sums"; then
    echo "error: $expected_archive missing from the $tag release" >&2
    exit 1
fi
gh release upload "$tag" "$work/sha256sums" --repo "$GITHUB_REPOSITORY" --clobber

# Keep the shared release body pointing at the latest publish; asset
# history itself is never rewritten.
if [[ "$created" != "true" ]]; then
    gh release edit "$tag" --repo "$GITHUB_REPOSITORY" \
        --title "$tag" --notes "$notes"
fi
echo "published $expected_archive to the shared $tag release"
