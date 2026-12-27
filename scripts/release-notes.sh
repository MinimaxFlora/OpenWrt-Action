#!/usr/bin/env bash
set -euo pipefail

output_file="${1:-release-notes.md}"
source_ref="${SOURCE_REF:-kernel-7.4}"
source_sha="${SOURCE_SHA:-unknown}"
kernel_version="${KERNEL_VERSION:-unknown}"
firmware_date="${FIRMWARE_DATE:-unknown}"
upload_dir="${UPLOAD_DIR:-upload}"
release_title="${RELEASE_TITLE:-x86_64}"
config_path="${CONFIG_PATH:-config/x86_64.config}"
flashing_note="${FLASHING_NOTE:-Use the \`combined-efi\` image for UEFI boot and the plain \`combined\` image for legacy BIOS boot.}"

human_size() {
    local bytes="$1"
    awk -v b="$bytes" 'BEGIN {
        split("B KB MB GB", unit, " ");
        i = 1;
        while (b >= 1024 && i < 4) { b /= 1024; i++ }
        printf (i == 1 ? "%d %s" : "%.1f %s", b, unit[i]);
    }'
}

{
    echo "# $release_title"
    echo
    echo "Manual GitHub Actions build of $release_title firmware (${firmware_date}, kernel ${kernel_version})."
    echo
    echo "## Source"
    echo
    echo "- Repository: [zerowrt/zerowrt](https://github.com/zerowrt/zerowrt)"
    echo "- Ref: \`${source_ref}\`"
    echo "- Commit: \`${source_sha}\`"
    echo "- Kernel: \`${kernel_version}\`"
    echo
    echo "## Configuration"
    echo
    echo "- \`CONFIG_TESTING_KERNEL=y\` (kernel 7.4)"
    echo "- \`CONFIG_ALL_KMODS=y\`"
    echo "- \`CONFIG_ALL_NONSHARED=y\`"
    echo
    echo "The base diffconfig is \`$config_path\` in this repository;"
    echo "the expanded \`.config\` used for this build is attached below."
    echo
    echo "## Files"
    echo
    echo "| File | Size |"
    echo "| --- | --- |"
    if [[ -d "$upload_dir" ]]; then
        while IFS= read -r file; do
            size="$(stat -c %s "$file")"
            echo "| \`$(basename "$file")\` | $(human_size "$size") |"
        done < <(find "$upload_dir" -maxdepth 1 -type f | LC_ALL=C sort)
    fi
    echo
    echo "## Verify"
    echo
    echo "Download the firmware and the \`sha256sums\` file into one directory, then run:"
    echo
    echo '```sh'
    echo "sha256sum -c *sha256sums"
    echo '```'
    echo
    echo "## Flashing"
    echo
    echo "$flashing_note Back up your configuration first; flashing"
    echo "is at your own risk."
} >"$output_file"

echo "release notes written to $output_file"
