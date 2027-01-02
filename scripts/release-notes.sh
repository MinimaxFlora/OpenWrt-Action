#!/usr/bin/env bash
set -euo pipefail

output_file="${1:-release-notes.md}"
source_ref="${SOURCE_REF:-zerowrt-25.12}"
source_sha="${SOURCE_SHA:-unknown}"
kernel_version="${KERNEL_VERSION:-unknown}"
firmware_date="${FIRMWARE_DATE:-unknown}"
upload_dir="${UPLOAD_DIR:-upload}"
release_title="${RELEASE_TITLE:-x86_64}"
config_path="${CONFIG_PATH:-config/x86_64.config}"
flashing_note="${FLASHING_NOTE:-UEFI 启动请用 \`combined-efi\` 镜像，传统 BIOS 启动请用普通 \`combined\` 镜像。}"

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
    echo "# ✨ $release_title"
    echo
    echo "手动编译固件，构建日期 ${firmware_date}，内核版本 ${kernel_version}。"
    echo
    echo "### 📦 固件信息"
    echo
    echo "- 源码仓库：[zerowrt/zerowrt](https://github.com/zerowrt/zerowrt)"
    echo "- 源码分支：\`${source_ref}\`"
    echo "- 源码提交：\`${source_sha}\`"
    echo "- 内核版本：\`${kernel_version}\`"
    echo "- 构建日期：${firmware_date}"
    echo
    echo "### ⚙️ 编译配置"
    echo
    echo "- \`CONFIG_ALL_KMODS=y\`：全部内核模块编译为可安装包"
    echo "- \`CONFIG_ALL_NONSHARED=y\`：全部非共享包一并编译"
    echo "- 基础配置为本仓库的 \`${config_path}\`，本次编译的完整 \`.config\` 已作为附件一并发布，可据此复现与核查。"
    echo
    echo "### 📁 文件列表"
    echo
    echo "| 文件 | 大小 |"
    echo "| --- | --- |"
    if [[ -d "$upload_dir" ]]; then
        while IFS= read -r file; do
            size="$(stat -c %s "$file")"
            echo "| \`$(basename "$file")\` | $(human_size "$size") |"
        done < <(find "$upload_dir" -maxdepth 1 -type f | LC_ALL=C sort)
    fi
    echo
    echo "### ✅ 校验方法"
    echo
    echo "把固件与 \`sha256sums\` 下载到同一目录，执行："
    echo
    echo '```sh'
    echo "sha256sum -c *sha256sums"
    echo '```'
    echo
    echo "### ⚠️ 刷机说明"
    echo
    echo "$flashing_note 刷机前请先备份配置，刷机风险自负。"
} >"$output_file"

echo "release notes written to $output_file"
