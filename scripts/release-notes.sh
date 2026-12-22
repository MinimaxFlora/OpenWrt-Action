#!/usr/bin/env bash
# Release notes record the exact inputs so a firmware stays traceable.
set -euo pipefail

output_file="${1:-release-notes.md}"
source_ref="${SOURCE_REF:-kernel-7.4}"
source_sha="${SOURCE_SHA:-unknown}"
kernel_version="${KERNEL_VERSION:-unknown}"
firmware_date="${FIRMWARE_DATE:-unknown}"
testing_kernel="${TESTING_KERNEL:-true}"
all_kmods="${ALL_KMODS:-false}"
all_nonshared="${ALL_NONSHARED:-false}"
upload_dir="${UPLOAD_DIR:-upload}"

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
    echo "# OpenWrt x86_64 ${firmware_date} (kernel ${kernel_version})"
    echo
    echo "Manual GitHub Actions build of x86_64 firmware."
    echo
    echo "## Source"
    echo
    echo "- Repository: [MinimaxFlora/openwrt](https://github.com/MinimaxFlora/openwrt)"
    echo "- Ref: \`${source_ref}\`"
    echo "- Commit: \`${source_sha}\`"
    echo "- Kernel: \`${kernel_version}\`"
    echo
    echo "## Configuration"
    echo
    echo "| Switch | Value |"
    echo "| --- | --- |"
    echo "| \`testing_kernel\` | \`${testing_kernel}\` |"
    echo "| \`all_kmods\` | \`${all_kmods}\` |"
    echo "| \`all_nonshared\` | \`${all_nonshared}\` |"
    echo
    echo "The base diffconfig is \`config/x86_64.config\` in this repository;"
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
    echo "Use the \`combined-efi\` image for UEFI boot and the plain \`combined\`"
    echo "image for legacy BIOS boot. Back up your configuration first; flashing"
    echo "is at your own risk."
} >"$output_file"

echo "release notes written to $output_file"
