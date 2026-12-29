#!/usr/bin/env bash
set -euo pipefail

# The two qualcommax variants share one release tag, so publishing must
# append and clobber only same-named assets; deleting the release would
# drop the other variant's firmware and break its OTA links.
tag="${1:?usage: release-publish.sh <tag> <upload-dir> <notes-file>}"
upload_dir="${2:?usage: release-publish.sh <tag> <upload-dir> <notes-file>}"
notes_file="${3:?usage: release-publish.sh <tag> <upload-dir> <notes-file>}"
: "${GH_TOKEN:?GH_TOKEN is required}"
: "${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is required}"

if [[ "$tag" != "qualcommax_ipq60xx" ]]; then
    echo "error: append publish is only for the shared qualcommax tag, got: $tag" >&2
    exit 1
fi
if [[ ! -d "$upload_dir" || ! -f "$upload_dir/sha256sums" ]]; then
    echo "error: $upload_dir must contain firmware and sha256sums" >&2
    exit 1
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# Merge checksums by filename so the other variant's entries survive
# while this variant's same-named entries are refreshed.
if gh release view "$tag" --repo "$GITHUB_REPOSITORY" \
    --json tagName >/dev/null 2>&1; then
    gh release download "$tag" --repo "$GITHUB_REPOSITORY" \
        --pattern sha256sums --dir "$work" 2>/dev/null || true
    if [[ -f "$work/sha256sums" ]]; then
        awk 'NR == FNR { seen[$2] = 1; print; next } !($2 in seen)' \
            "$upload_dir/sha256sums" "$work/sha256sums" \
            >"$work/merged-sha256sums"
        LC_ALL=C sort -k2 "$work/merged-sha256sums" \
            >"$upload_dir/sha256sums"
    fi
    gh release upload "$tag" "$upload_dir"/* \
        --repo "$GITHUB_REPOSITORY" --clobber
    gh release edit "$tag" --repo "$GITHUB_REPOSITORY" \
        --title "$tag" --notes-file "$notes_file"
else
    gh release create "$tag" "$upload_dir"/* \
        --repo "$GITHUB_REPOSITORY" \
        --title "$tag" --notes-file "$notes_file"
fi
echo "published $upload_dir to the shared $tag release"
