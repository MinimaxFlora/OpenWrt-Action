#!/usr/bin/env bash
set -uo pipefail

version="${1:?usage: kmod-published.sh <kernel-version>}"

# The version reaches a URL path, so reject anything outside the vermagic shape.
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+~[0-9a-f]+-r[0-9]+$ ]]; then
    echo "error: unexpected kernel version: $version" >&2
    exit 1
fi
: "${GH_TOKEN:?GH_TOKEN is required}"
# The feed site lives in openwrt_core, not in this repository.
kmod_repo="${KMOD_REPO:-MinimaxFlora/openwrt_core}"

# The openwrt_core kmod branch is authoritative; Pages can lag behind it.
output="$(gh api --silent \
    "repos/$kmod_repo/contents/$version/packages.adb?ref=kmod" 2>&1)"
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

echo "kmod $version already published: $published"
if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
    echo "published=$published" >>"$GITHUB_OUTPUT"
fi
