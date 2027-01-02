#!/usr/bin/env bash
set -uo pipefail

target="${1:?usage: kmod-published.sh <x86_64|mediatek_filogic|qualcommax_ipq60xx_6m|qualcommax_ipq60xx> <kernel-version>}"
version="${2:?usage: kmod-published.sh <x86_64|mediatek_filogic|qualcommax_ipq60xx_6m|qualcommax_ipq60xx> <kernel-version>}"

# The target and version reach a URL path, so keep both to known shapes.
# The target prefix matters: the same vermagic under the other target
# must not make this target skip its own publish.
case "$target" in
x86_64 | mediatek_filogic | qualcommax_ipq60xx_6m | qualcommax_ipq60xx) ;;
*)
    echo "error: unexpected kmod target: $target" >&2
    exit 1
    ;;
esac
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+~[0-9a-f]+-r[0-9]+$ ]]; then
    echo "error: unexpected kernel version: $version" >&2
    exit 1
fi
: "${GH_TOKEN:?GH_TOKEN is required}"
# The feed site lives in openwrt_core, not in this repository.
kmod_repo="${KMOD_REPO:-MinimaxFlora/openwrt_core}"

# The openwrt_core kmod branch is authoritative; Pages can lag behind it.
output="$(gh api --silent \
    "repos/$kmod_repo/contents/$target/$version/packages.adb?ref=kmod" 2>&1)"
status=$?
if [[ "$status" -eq 0 ]]; then
    published=true
elif grep -q "404" <<<"$output"; then
    # A missing branch or folder is the first-publish case, not a failure.
    published=false
else
    echo "error: kmod branch check failed: $output" >&2
    exit 1
fi

echo "kmod $target/$version already published: $published"
if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
    echo "published=$published" >>"$GITHUB_OUTPUT"
fi
