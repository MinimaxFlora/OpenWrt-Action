#!/usr/bin/env bash
set -euo pipefail

kmod_dir="${1:?usage: kmod-sign.sh <kmod-dir> <apk-binary> <private-key>}"
apk_bin="${2:?usage: kmod-sign.sh <kmod-dir> <apk-binary> <private-key>}"
private_key="${3:?usage: kmod-sign.sh <kmod-dir> <apk-binary> <private-key>}"

if [[ ! -x "$apk_bin" ]]; then
    echo "error: apk binary not executable: $apk_bin" >&2
    exit 1
fi
if [[ ! -f "$private_key" ]]; then
    echo "error: private key not found: $private_key" >&2
    exit 1
fi

cd "$kmod_dir"
shopt -s nullglob
apks=(*.apk)
if [[ ${#apks[@]} -eq 0 ]]; then
    echo "error: no apk files in $kmod_dir" >&2
    exit 1
fi
rm -f packages.adb index.json

# Per-package signatures plus a signed index mirror the helloworld feed.
for file in "${apks[@]}"; do
    "$apk_bin" adbsign --allow-untrusted --sign-key "$private_key" "$file"
done
"$apk_bin" mkndx --allow-untrusted --sign-key "$private_key" \
    -d "kmod $(basename "$kmod_dir")" -o packages.adb "${apks[@]}"

{
    printf '{\n  "version": 2,\n  "architecture": "x86_64",\n  "packages": {\n'
    "$apk_bin" adbdump packages.adb | awk '
        /^  - name: / { name = $3; next }
        name != "" && /^    version: / {
            printf "%s    \"%s\": \"%s\"", (n++ ? ",\n" : ""), name, $2
            name = ""
        }
        END { printf "\n" }
    '
    printf '  }\n}\n'
} >index.json

echo "signed ${#apks[@]} apk files in $kmod_dir"
