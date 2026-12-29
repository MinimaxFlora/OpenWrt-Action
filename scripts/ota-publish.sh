#!/usr/bin/env bash
# Publish one target's OTA entry to the shared api Pages branch.
# Usage: ota-publish.sh <x86_64|mediatek_filogic|qualcommax_ipq60xx_6m|qualcommax_ipq60xx>
# The target name doubles as its fixed release tag, except the two
# qualcommax variants share the qualcommax_ipq60xx release tag. OTA_VERSION and
# OTA_BUILD_DATE come from build.sh; GH_TOKEN and GITHUB_REPOSITORY from
# the workflow. OTA_REMOTE_URL/OTA_SITE_DIR/UPLOAD_DIR exist for tests.
set -euo pipefail

target="${1:?usage: ota-publish.sh <x86_64|mediatek_filogic|qualcommax_ipq60xx_6m|qualcommax_ipq60xx>}"
case "$target" in
x86_64 | mediatek_filogic) release_tag="$target" ;;
qualcommax_ipq60xx_6m | qualcommax_ipq60xx) release_tag="qualcommax_ipq60xx" ;;
*)
    echo "error: unknown OTA target: $target" >&2
    exit 1
    ;;
esac
: "${OTA_VERSION:?OTA_VERSION is required}"
: "${OTA_BUILD_DATE:?OTA_BUILD_DATE is required}"
: "${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is required}"
upload_dir="${UPLOAD_DIR:-upload}"
site="${OTA_SITE_DIR:-$PWD/pages-site}"
if [[ -n "${OTA_REMOTE_URL:-}" ]]; then
    remote_url="$OTA_REMOTE_URL"
else
    : "${GH_TOKEN:?GH_TOKEN is required}"
    remote_url="https://x-access-token:${GH_TOKEN}@github.com/${GITHUB_REPOSITORY}.git"
fi
release_base="https://github.com/${GITHUB_REPOSITORY}/releases/download/${release_tag}"

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# This repository serves only the OTA API site; kmod Pages live in openwrt_core.
if [[ ! -d "$site/.git" ]]; then
    if git clone -q --depth 1 --branch api "$remote_url" "$site" 2>/dev/null; then
        echo "cloned existing Pages branch"
    else
        mkdir -p "$site"
        git -C "$site" init -q -b api
        git -C "$site" remote add origin "$remote_url"
    fi
fi

# Regenerate against the freshest api branch each attempt so a concurrent
# build of the other target is merged in, never overwritten or rejected.
attempt=1
while true; do
    merge_args=()
    if [[ -f "$site/openwrt-25.12.json" ]]; then
        merge_args=(--merge "$site/openwrt-25.12.json")
    fi
    # Generate beside the site first: the merge input must survive generation.
    python3 "$repo_root/scripts/ota-index.py" "$upload_dir" "$release_base" \
        "$OTA_VERSION" "$OTA_BUILD_DATE" --target "$target" \
        "${merge_args[@]}" >"$site.tmp.json"
    mv "$site.tmp.json" "$site/openwrt-25.12.json"
    printf 'api.tatalvpai.vip\n' >"$site/CNAME"
    # Listing CSS/JS are inlined into index.html; drop stale copies.
    rm -f "$site/browse.css" "$site/browse.js"
    cp "$repo_root/.github/pages/favicon.ico" "$site/"
    touch -r "$site/openwrt-25.12.json" "$site/favicon.ico"
    : >"$site/.nojekyll"
    python3 "$repo_root/.github/pages/make_index.py" "$site" api.tatalvpai.vip api
    git -C "$site" config user.name "github-actions[bot]"
    git -C "$site" config user.email "41898282+github-actions[bot]@users.noreply.github.com"
    git -C "$site" add -A
    if git -C "$site" diff --cached --quiet; then
        echo "index unchanged"
        break
    fi
    git -C "$site" commit -q -m "ota: update index"
    if git -C "$site" push -q origin api 2>/dev/null; then
        break
    fi
    if [[ "$attempt" -ge 3 ]]; then
        echo "error: pushing the OTA index failed after $attempt attempts" >&2
        exit 1
    fi
    attempt=$((attempt + 1))
    echo "OTA push rejected; refetching api branch (attempt $attempt)"
    git -C "$site" fetch -q --depth 1 origin api
    git -C "$site" reset -q --hard FETCH_HEAD
done
echo "OTA index published for $target"
