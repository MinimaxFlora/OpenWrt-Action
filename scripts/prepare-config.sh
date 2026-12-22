#!/usr/bin/env bash
# Switches are injected here so config/x86_64.config stays the single
# diffconfig source for every manual build combination.
set -euo pipefail

source_dir="${1:?usage: prepare-config.sh <openwrt-source-dir>}"
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
config_file="${CONFIG_FILE:-${script_dir}/../config/x86_64.config}"
testing_kernel="${TESTING_KERNEL:-true}"
all_kmods="${ALL_KMODS:-false}"
all_nonshared="${ALL_NONSHARED:-false}"

if [[ ! -d "$source_dir" ]]; then
    echo "error: source directory not found: $source_dir" >&2
    exit 1
fi
if [[ ! -f "$config_file" ]]; then
    echo "error: config file not found: $config_file" >&2
    exit 1
fi

# Explicit values fail fast instead of silently building the wrong kernel.
for pair in "TESTING_KERNEL=$testing_kernel" "ALL_KMODS=$all_kmods" "ALL_NONSHARED=$all_nonshared"; do
    case "${pair#*=}" in
    true | false) ;;
    *)
        echo "error: ${pair%%=*} must be true or false, got: ${pair#*=}" >&2
        exit 1
        ;;
    esac
done

cp "$config_file" "$source_dir/.config"

# Host LLVM avoids compiling LLVM from source during the firmware build.
{
    echo "CONFIG_DEVEL=y"
    echo "CONFIG_CCACHE=y"
    echo "CONFIG_BPF_TOOLCHAIN_HOST=y"
} >>"$source_dir/.config"

# Writing the disabled form too keeps defconfig from reviving defaults.
append_switch() {
    local symbol="$1"
    local value="$2"
    if [[ "$value" == "true" ]]; then
        echo "${symbol}=y" >>"$source_dir/.config"
    else
        echo "# ${symbol} is not set" >>"$source_dir/.config"
    fi
}

append_switch "CONFIG_TESTING_KERNEL" "$testing_kernel"
append_switch "CONFIG_ALL_KMODS" "$all_kmods"
append_switch "CONFIG_ALL_NONSHARED" "$all_nonshared"

# defconfig expands the diffconfig and resolves the kernel patch version.
make -C "$source_dir" defconfig

# Assertions catch a silently dropped target before a multi-hour compile.
if ! grep -qx "CONFIG_TARGET_x86_64=y" "$source_dir/.config"; then
    echo "error: CONFIG_TARGET_x86_64=y missing after defconfig" >&2
    grep -E "^#? ?CONFIG_TARGET_x86" "$source_dir/.config" >&2 || true
    exit 1
fi
if [[ "$testing_kernel" == "true" ]] && ! grep -qx "CONFIG_LINUX_7_4=y" "$source_dir/.config"; then
    echo "error: CONFIG_LINUX_7_4=y missing after defconfig with testing kernel on" >&2
    grep -E "^#? ?CONFIG_(LINUX|TESTING_KERNEL)" "$source_dir/.config" >&2 || true
    exit 1
fi

echo "config prepared: testing_kernel=$testing_kernel all_kmods=$all_kmods all_nonshared=$all_nonshared"
