#!/usr/bin/env bash
set -euo pipefail

source_dir="${1:?usage: debug-resolve.sh <openwrt-source-dir> <package> <mode>}"
package="${2:?usage: debug-resolve.sh <openwrt-source-dir> <package> <mode>}"
mode="${3:?usage: debug-resolve.sh <openwrt-source-dir> <package> <mode>}"

# Inputs reach make, so allow only path-safe package characters.
if [[ ! "$package" =~ ^[A-Za-z0-9_+./-]+$ || "$package" == *".."* ]]; then
    echo "error: invalid package name: $package" >&2
    exit 1
fi
if [[ "$mode" != "compile" && "$mode" != "host-compile" ]]; then
    echo "error: invalid mode: $mode" >&2
    exit 1
fi

# Accept a pasted make target by stripping its trailing action.
package="${package%/host/compile}"
package="${package%/host/clean}"
package="${package%/compile}"
package="${package%/host-compile}"
package="${package%/clean}"
package="${package%/host-clean}"
package="${package%/}"

# Feed clones live at feeds/<feed>/<category>/<pkg>, but make targets use the
# feeds-install symlink at package/feeds/<feed>/<pkg>; accept both pasted forms.
if [[ "$package" =~ ^feeds/([^/]+)/([^/]+)$ ]]; then
    package="package/feeds/${BASH_REMATCH[1]}/${BASH_REMATCH[2]}"
elif [[ "$package" =~ ^feeds/([^/]+)/[^/]+/([^/]+)$ ]]; then
    package="package/feeds/${BASH_REMATCH[1]}/${BASH_REMATCH[2]}"
fi

candidates=()
if [[ "$package" == */* ]]; then
    candidates=("$package")
else
    # Feed symlinks are the canonical make path for feed packages.
    while IFS= read -r dir; do
        candidates+=("${dir#"$source_dir"/}")
    done < <(find "$source_dir/package" -maxdepth 3 \
        \( -type d -o -type l \) -name "$package" 2>/dev/null | sort)
fi

matches=()
for candidate in "${candidates[@]}"; do
    if [[ -f "$source_dir/$candidate/Makefile" ]]; then
        matches+=("$candidate")
    fi
done

if [[ "${#matches[@]}" -eq 0 ]]; then
    echo "error: package not found: $package" >&2
    exit 1
fi
if [[ "${#matches[@]}" -gt 1 ]]; then
    # Guessing between same-named packages would debug the wrong code.
    echo "error: package name is ambiguous, use a path:" >&2
    printf '  %s\n' "${matches[@]}" >&2
    exit 1
fi

# OpenWrt host targets are <package>/host/<action>, not <package>/host-<action>.
if [[ "$mode" == "host-compile" ]]; then
    echo "${matches[0]}/host/compile"
else
    echo "${matches[0]}/compile"
fi
