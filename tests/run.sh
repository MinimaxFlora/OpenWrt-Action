#!/usr/bin/env bash
# Synthetic fixtures keep these tests fast and independent of a real build.
set -uo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root" || exit 1

pass=0
fail=0

check() {
    local name="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        echo "ok - $name"
        pass=$((pass + 1))
    else
        echo "FAIL - $name"
        fail=$((fail + 1))
    fi
}

contains() {
    grep -Fq -- "$2" "$1"
}

not_contains() {
    ! grep -Fq -- "$2" "$1"
}

line_before() {
    local file="$1"
    local first
    local second
    first="$(grep -n -F -- "$2" "$file" | head -n 1 | cut -d: -f1)"
    second="$(grep -n -F -- "$3" "$file" | head -n 1 | cut -d: -f1)"
    [[ -n "$first" && -n "$second" && "$first" -lt "$second" ]]
}

# Workflow shape is parsed, not just grepped, so defaults are really checked.
workflow_shape() {
    python3 - <<'PY'
import sys

try:
    import yaml
except ImportError:
    print("PyYAML is required; QC installs it before running tests")
    sys.exit(1)


def load(path):
    with open(path, encoding="utf-8") as handle:
        return yaml.safe_load(handle)


def triggers(data):
    # YAML 1.1 parsers read the bare key `on` as boolean True.
    return data.get("on", data.get(True))


build = load(".github/workflows/build.yml")
assert set(triggers(build)) == {"workflow_dispatch"}, triggers(build)
inputs = triggers(build)["workflow_dispatch"]["inputs"]
assert set(inputs) == {
    "source_ref",
    "testing_kernel",
    "all_kmods",
    "all_nonshared",
    "publish_release",
}
assert inputs["source_ref"]["default"] == "kernel-7.4"
assert inputs["testing_kernel"]["default"] is True
assert inputs["all_kmods"]["default"] is False
assert inputs["all_nonshared"]["default"] is False
assert inputs["publish_release"]["default"] is True
assert build["jobs"]["build"]["runs-on"] == "ubuntu-26.04"

cleanup = load(".github/workflows/cleanup.yml")
assert set(triggers(cleanup)) == {"workflow_dispatch"}
cleanup_inputs = triggers(cleanup)["workflow_dispatch"]["inputs"]
assert cleanup_inputs["dry_run"]["default"] is True
assert cleanup_inputs["keep_releases"]["default"] == "10"
assert cleanup_inputs["keep_run_days"]["default"] == "30"

qc = load(".github/workflows/qc.yml")
assert "push" in triggers(qc)
assert triggers(qc)["push"]["branches"] == ["main"]
PY
}

yaml_parse_all() {
    python3 - <<'PY'
import glob
import json
import sys

try:
    import yaml
except ImportError:
    print("PyYAML is required; QC installs it before running tests")
    sys.exit(1)

for path in sorted(glob.glob(".github/**/*.yml", recursive=True)):
    with open(path, encoding="utf-8") as handle:
        yaml.safe_load(handle)
with open(".yamllint.yml", encoding="utf-8") as handle:
    yaml.safe_load(handle)
for path in (".vscode/extensions.json", ".vscode/settings.json"):
    with open(path, encoding="utf-8") as handle:
        json.load(handle)
PY
}

check "workflow triggers and input defaults" workflow_shape
check "build workflow has no push trigger" not_contains .github/workflows/build.yml "push:"
check "build workflow has no pull request trigger" not_contains .github/workflows/build.yml "pull_request"
check "build workflow has no schedule trigger" not_contains .github/workflows/build.yml "schedule"
check "build workflow runs on ubuntu-26.04" contains .github/workflows/build.yml "runs-on: ubuntu-26.04"
check "cleanup workflow has no schedule trigger" not_contains .github/workflows/cleanup.yml "schedule"
check "qc workflow never compiles with make" not_contains .github/workflows/qc.yml "make -j"
check "qc workflow never downloads firmware sources" not_contains .github/workflows/qc.yml "make download"
check "checkout action is v7" contains .github/workflows/build.yml "actions/checkout@v7"
check "upload-artifact action is v7" contains .github/workflows/build.yml "actions/upload-artifact@v7"
check "cache action is v6" contains .github/workflows/build.yml "actions/cache@v6"
check "release action is v3" contains .github/workflows/build.yml "softprops/action-gh-release@v3"
check "free-disk action is referenced" contains .github/workflows/build.yml "sbwml/actions@free-disk"
check "install-llvm action is referenced" contains .github/workflows/build.yml "sbwml/actions@install-llvm"
check "free-disk runs before checkout" line_before .github/workflows/build.yml "sbwml/actions@free-disk" "actions/checkout@v7"
check "install-llvm runs after checkout" line_before .github/workflows/build.yml "actions/checkout@v7" "sbwml/actions@install-llvm"
check "build never uses the noble-based setup action" not_contains .github/workflows/build.yml "openwrt-build-setup"
check "all YAML and JSON files parse" yaml_parse_all

check "config selects x86 target" contains config/x86_64.config "CONFIG_TARGET_x86=y"
check "config selects x86_64 target" contains config/x86_64.config "CONFIG_TARGET_x86_64=y"
check "config selects generic device" contains config/x86_64.config "CONFIG_TARGET_x86_64_DEVICE_generic=y"
check "config includes LuCI" contains config/x86_64.config "CONFIG_PACKAGE_luci=y"
check "config includes Simplified Chinese LuCI" contains config/x86_64.config "CONFIG_PACKAGE_luci-i18n-base-zh-cn=y"
check "config does not hardcode testing kernel" not_contains config/x86_64.config "CONFIG_TESTING_KERNEL=y"
check "config does not hardcode all kmods" not_contains config/x86_64.config "CONFIG_ALL_KMODS=y"
check "config does not hardcode all nonshared" not_contains config/x86_64.config "CONFIG_ALL_NONSHARED=y"

readmes=(README.md README_zh.md README_zh_TW.md README_ja.md README_ko.md)
languages=("简体中文" "繁體中文" "English" "日本語" "한국어")
for readme in "${readmes[@]}"; do
    check "$readme exists" test -s "$readme"
    check "$readme references the shared banner" contains "$readme" "assets/banner.jpg"
    for language in "${languages[@]}"; do
        check "$readme language line includes $language" contains "$readme" "$language"
    done
done
check "banner image exists and is non-empty" test -s assets/banner.jpg

scripts_syntax() {
    local script
    for script in scripts/*.sh tests/*.sh; do
        bash -n "$script" || return 1
    done
}
check "all shell scripts pass bash -n" scripts_syntax

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

# A fake defconfig mirrors the real one deriving the kernel symbol.
make_fake_source() {
    local dir="$1"
    mkdir -p "$dir"
    printf 'defconfig:\n\t@if grep -qx "CONFIG_TESTING_KERNEL=y" .config; then echo "CONFIG_LINUX_7_4=y" >> .config; fi\n' >"$dir/Makefile"
}

prepare_testing_on() {
    local src="$tmp_dir/src-on"
    make_fake_source "$src"
    TESTING_KERNEL=true ALL_KMODS=true ALL_NONSHARED=false \
        bash scripts/prepare-config.sh "$src" >/dev/null &&
        grep -qx "CONFIG_TESTING_KERNEL=y" "$src/.config" &&
        grep -qx "CONFIG_ALL_KMODS=y" "$src/.config" &&
        grep -qx "# CONFIG_ALL_NONSHARED is not set" "$src/.config" &&
        grep -qx "CONFIG_LINUX_7_4=y" "$src/.config" &&
        grep -qx "CONFIG_BPF_TOOLCHAIN_HOST=y" "$src/.config"
}
check "prepare-config injects enabled switches" prepare_testing_on

prepare_testing_off() {
    local src="$tmp_dir/src-off"
    make_fake_source "$src"
    TESTING_KERNEL=false ALL_KMODS=false ALL_NONSHARED=false \
        bash scripts/prepare-config.sh "$src" >/dev/null &&
        grep -qx "# CONFIG_TESTING_KERNEL is not set" "$src/.config" &&
        ! grep -qx "CONFIG_LINUX_7_4=y" "$src/.config"
}
check "prepare-config writes disabled switches explicitly" prepare_testing_off

prepare_missing_target_fails() {
    local src="$tmp_dir/src-bad"
    local bad_config="$tmp_dir/bad.config"
    make_fake_source "$src"
    printf 'CONFIG_PACKAGE_luci=y\n' >"$bad_config"
    ! CONFIG_FILE="$bad_config" TESTING_KERNEL=false \
        bash scripts/prepare-config.sh "$src" >/dev/null 2>&1
}
check "prepare-config fails without the x86_64 target" prepare_missing_target_fails

prepare_invalid_switch_fails() {
    local src="$tmp_dir/src-invalid"
    make_fake_source "$src"
    ! TESTING_KERNEL=maybe bash scripts/prepare-config.sh "$src" >/dev/null 2>&1
}
check "prepare-config rejects invalid switch values" prepare_invalid_switch_fails

organize_fixture() {
    local src="$tmp_dir/fw-src"
    local out="$tmp_dir/upload"
    local bin="$src/bin/targets/x86/64"
    mkdir -p "$bin"
    echo "efi-image" >"$bin/openwrt-x86-64-generic-squashfs-combined-efi.img.gz"
    echo "bios-image" >"$bin/openwrt-x86-64-generic-squashfs-combined.img.gz"
    echo "kernel" >"$bin/openwrt-x86-64-generic-kernel.bin"
    printf 'kernel - 7.4.0~abc1234-r1\nluci - 1.0\n' >"$bin/openwrt-x86-64-generic.manifest"
    echo "stale" >"$bin/sha256sums"
    echo "buildinfo" >"$bin/config.buildinfo"
    echo "CONFIG_TARGET_x86_64=y" >"$src/.config"
    GITHUB_ENV="$tmp_dir/github-env" \
        bash scripts/organize-firmware.sh "$src" "$out" >/dev/null || return 1
    grep -qx "KERNEL_VERSION=7.4" "$tmp_dir/github-env" || return 1
    compgen -G "$out/openwrt-x86-64-*-kernel-7.4-*combined-efi.img.gz" >/dev/null || return 1
    compgen -G "$out/openwrt-x86-64-*-kernel-7.4.config" >/dev/null || return 1
    compgen -G "$out/openwrt-x86-64-*-kernel-7.4-*manifest" >/dev/null || return 1
    (
        cd "$out" || exit 1
        # The glob expands to the single regenerated sums file.
        sha256sum -c --quiet -- *sha256sums
    )
}
check "organize-firmware prefixes files and sums verify" organize_fixture

organize_missing_image_fails() {
    local src="$tmp_dir/fw-empty"
    mkdir -p "$src/bin/targets/x86/64"
    ! bash scripts/organize-firmware.sh "$src" "$tmp_dir/upload-empty" >/dev/null 2>&1
}
check "organize-firmware fails without images" organize_missing_image_fails

release_notes_fixture() {
    local out="$tmp_dir/notes.md"
    SOURCE_REF=kernel-7.4 SOURCE_SHA=0123456789abcdef KERNEL_VERSION=7.4 \
        FIRMWARE_DATE=2026.12.22-1030 TESTING_KERNEL=true ALL_KMODS=false \
        ALL_NONSHARED=true UPLOAD_DIR="$tmp_dir/upload" \
        bash scripts/release-notes.sh "$out" >/dev/null &&
        grep -Fq "kernel-7.4" "$out" &&
        grep -Fq "0123456789abcdef" "$out" &&
        grep -Fq "7.4" "$out" &&
        grep -Fq "testing_kernel" "$out" &&
        grep -Fq "combined-efi" "$out" &&
        grep -Fq "sha256sum -c" "$out"
}
check "release-notes records ref, sha, kernel, and files" release_notes_fixture

# A fake gh proves dry-run deletes nothing and real mode deletes the excess.
make_fake_gh() {
    local bin="$tmp_dir/fakebin"
    mkdir -p "$bin" "$tmp_dir/gh-fixture"
    python3 - "$tmp_dir/gh-fixture/releases.json" <<'PY'
import json
import sys

releases = [
    {"tagName": f"rel-{i:02d}", "createdAt": f"2026-01-{i:02d}T00:00:00Z"}
    for i in range(1, 13)
]
with open(sys.argv[1], "w", encoding="utf-8") as handle:
    json.dump(releases, handle)
PY
    : >"$tmp_dir/gh-fixture/runs.tsv"
    local i
    for i in $(seq 1 12); do
        printf '10%s\t42\t2020-01-%02dT00:00:00Z\n' "$i" "$i" >>"$tmp_dir/gh-fixture/runs.tsv"
    done
    cat >"$bin/gh" <<'EOF'
#!/usr/bin/env bash
# Fake gh: fixture reads are served, deletions are only logged.
set -euo pipefail
if [[ "${1:-} ${2:-}" == "release list" ]]; then
    cat "$GH_FIXTURE_DIR/releases.json"
elif [[ "${1:-} ${2:-}" == "release delete" ]]; then
    echo "$*" >>"$GH_LOG"
elif [[ "${1:-}" == "api" && "$*" == *"DELETE"* ]]; then
    echo "$*" >>"$GH_LOG"
elif [[ "${1:-}" == "api" ]]; then
    cat "$GH_FIXTURE_DIR/runs.tsv"
else
    echo "unexpected fake gh call: $*" >&2
    exit 1
fi
EOF
    chmod +x "$bin/gh"
}

cleanup_dry_run() {
    make_fake_gh
    local log="$tmp_dir/gh-dry.log"
    local output
    : >"$log"
    output="$(
        PATH="$tmp_dir/fakebin:$PATH" GH_LOG="$log" \
            GH_FIXTURE_DIR="$tmp_dir/gh-fixture" GH_TOKEN=test-token \
            GITHUB_REPOSITORY=MinimaxFlora/OpenWrt-Action \
            KEEP_RELEASES=10 KEEP_RUN_DAYS=30 DRY_RUN=true \
            bash scripts/cleanup.sh
    )" || return 1
    [[ ! -s "$log" ]] || return 1
    grep -Fq "[dry-run] would delete release rel-01" <<<"$output" || return 1
    grep -Fq "[dry-run] would delete release rel-02" <<<"$output" || return 1
    grep -Fq "[dry-run] would delete workflow run 101" <<<"$output" || return 1
    ! grep -Fq "would delete release rel-03" <<<"$output"
}
check "cleanup dry-run deletes nothing" cleanup_dry_run

cleanup_real_run() {
    local log="$tmp_dir/gh-real.log"
    : >"$log"
    PATH="$tmp_dir/fakebin:$PATH" GH_LOG="$log" \
        GH_FIXTURE_DIR="$tmp_dir/gh-fixture" GH_TOKEN=test-token \
        GITHUB_REPOSITORY=MinimaxFlora/OpenWrt-Action \
        KEEP_RELEASES=10 KEEP_RUN_DAYS=30 DRY_RUN=false \
        bash scripts/cleanup.sh >/dev/null || return 1
    [[ "$(grep -c "release delete" "$log")" -eq 2 ]] || return 1
    [[ "$(grep -c "DELETE" "$log")" -eq 2 ]]
}
check "cleanup deletes only the excess" cleanup_real_run

cleanup_invalid_input_fails() {
    ! GH_TOKEN=test-token GITHUB_REPOSITORY=MinimaxFlora/OpenWrt-Action \
        KEEP_RELEASES=abc bash scripts/cleanup.sh >/dev/null 2>&1 &&
        ! GH_TOKEN=test-token GITHUB_REPOSITORY=MinimaxFlora/OpenWrt-Action \
            KEEP_RUN_DAYS=-1 bash scripts/cleanup.sh >/dev/null 2>&1 &&
        ! env -u GH_TOKEN GITHUB_REPOSITORY=MinimaxFlora/OpenWrt-Action \
            bash scripts/cleanup.sh >/dev/null 2>&1
}
check "cleanup rejects invalid input and missing token" cleanup_invalid_input_fails

# AGENTS.md is whitelisted because it records the shared banner provenance.
no_foreign_branding() {
    ! grep -rIn --exclude-dir=.git --exclude=run.sh --exclude=AGENTS.md \
        "ZeroWrt" . >/dev/null 2>&1
}
check "no foreign project branding remains" no_foreign_branding

echo
echo "$pass passed, $fail failed"
[[ "$fail" -eq 0 ]]
