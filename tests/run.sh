#!/usr/bin/env bash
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


build = load(".github/workflows/build-x86_64.yml")
assert set(triggers(build)) == {"workflow_call"}, triggers(build)
assert "env" not in build  # target facts live in build.sh
steps = build["jobs"]["build"]["steps"]
publish = [step for step in steps if step.get("uses", "").startswith("softprops/")]
assert len(publish) == 1
assert publish[0]["with"]["tag_name"] == "x86_64"
assert publish[0]["with"]["name"] == "x86_64"
assert "if" not in publish[0]
kmod_publish = [step for step in steps if step.get("name") == "Publish kmod archive"]
assert len(kmod_publish) == 1
assert kmod_publish[0]["run"] == 'bash scripts/kmod-publish.sh "$KMOD_TARGET"'
assert kmod_publish[0]["if"] == "steps.kmod.outputs.published != 'true'"
assert build["jobs"]["build"]["runs-on"] == "ubuntu-26.04"

mediatek = load(".github/workflows/build-mediatek.yml")
assert set(triggers(mediatek)) == {"workflow_call"}, triggers(mediatek)
assert "env" not in mediatek  # target facts live in build.sh
msteps = mediatek["jobs"]["build"]["steps"]
mpublish = [step for step in msteps if step.get("uses", "").startswith("softprops/")]
assert len(mpublish) == 1
assert mpublish[0]["with"]["tag_name"] == "mediatek_filogic"
assert "if" not in mpublish[0]
mkmod_publish = [step for step in msteps if step.get("name") == "Publish kmod archive"]
assert len(mkmod_publish) == 1
assert mkmod_publish[0]["run"] == 'bash scripts/kmod-publish.sh "$KMOD_TARGET"'
assert mkmod_publish[0]["if"] == "steps.kmod.outputs.published != 'true'"
for wf_steps in (steps, msteps):
    dispatch = [s for s in wf_steps if s.get("uses", "").startswith("peter-evans/")]
    assert len(dispatch) == 1
    assert dispatch[0]["continue-on-error"] is True
    assert dispatch[0]["with"]["repository"] == "MinimaxFlora/openwrt_core"
    assert dispatch[0]["with"]["event-type"] == "sync"

cleanup = load(".github/workflows/cleanup.yml")
assert set(triggers(cleanup)) == {"workflow_dispatch"}
cleanup_inputs = triggers(cleanup)["workflow_dispatch"]["inputs"]
assert cleanup_inputs["dry_run"]["default"] is False
assert cleanup_inputs["keep_runs_per_workflow"]["default"] == "10"
assert cleanup["permissions"] == {"contents": "write", "actions": "write"}
assert cleanup_inputs["keep_releases"]["default"] == "10"
assert cleanup_inputs["keep_run_days"]["default"] == "30"

uboot = load(".github/workflows/uboot.yml")
assert set(triggers(uboot)) == {"workflow_dispatch"}
assert not triggers(uboot)["workflow_dispatch"]
assert uboot["env"]["UBOOT_BRANCH"] == "master"
assert uboot["env"]["UBOOT_VERSION"] == "2025"
ujob = uboot["jobs"]["uboot"]
assert ujob["runs-on"] == "ubuntu-26.04"
usteps = {step.get("name"): step for step in ujob["steps"]}
assert usteps["Build FIP and BL2 for all models"]["continue-on-error"] is True
assert "MULTI_LAYOUT=1 FIXED_MTDPARTS=1" in usteps["Build FIP and BL2 for all models"]["run"]
assert "COPY_BL2=1 BUILD_LOG=1" in usteps["Build FIP and BL2 for all models"]["run"]
assert "FSTHEME=bootstrap" in usteps["Build FIP and BL2 for all models"]["run"]
upublish = [s for s in ujob["steps"] if s.get("uses", "").startswith("softprops/")]
assert len(upublish) == 1
assert upublish[0]["with"]["tag_name"] == "uboot"
assert upublish[0]["with"]["name"] == "uboot"

debug = load(".github/workflows/debug.yml")
assert set(triggers(debug)) == {"workflow_dispatch"}
debug_inputs = triggers(debug)["workflow_dispatch"]["inputs"]
assert debug_inputs["package"]["required"] is True
assert debug_inputs["mode"]["options"] == ["compile", "host-compile"]
assert debug_inputs["clean"]["default"] is True
debug_steps = {step.get("id"): step for step in debug["jobs"]["debug"]["steps"]}
assert debug_steps["clean"]["continue-on-error"] is True
assert debug_steps["compile"]["continue-on-error"] is True
pages = load(".github/workflows/pages.yml")
assert triggers(pages)["workflow_run"]["workflows"] == ["Build OpenWrt"]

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

check "workflow triggers, fixed ref, and fixed release" workflow_shape
check "build workflow has no push trigger" not_contains .github/workflows/build-x86_64.yml "push:"
check "build workflow has no pull request trigger" not_contains .github/workflows/build-x86_64.yml "pull_request"
check "build workflow has no schedule trigger" not_contains .github/workflows/build-x86_64.yml "schedule"
check "build workflow runs on ubuntu-26.04" contains .github/workflows/build-x86_64.yml "runs-on: ubuntu-26.04"
check "cleanup workflow has no schedule trigger" not_contains .github/workflows/cleanup.yml "schedule"
check "uboot workflow has no push trigger" not_contains .github/workflows/uboot.yml "push:"
check "uboot workflow has no schedule trigger" not_contains .github/workflows/uboot.yml "schedule"
check "cleanup never prunes uboot release" contains scripts/cleanup.sh '"uboot"'
check "compile step pins umask 022" contains build.sh "umask 022"
check "qc workflow never compiles with make" not_contains .github/workflows/qc.yml "make -j"
check "qc workflow never downloads firmware sources" not_contains .github/workflows/qc.yml "make download"
check "checkout action is v7" contains .github/workflows/build-x86_64.yml "actions/checkout@v7"
check "upload-artifact action is v7" contains .github/workflows/build-x86_64.yml "actions/upload-artifact@v7"
check "release action is v3" contains .github/workflows/build-x86_64.yml "softprops/action-gh-release@v3"
check "no sbwml actions reference remains" not_contains .github/workflows/build-x86_64.yml "sbwml/actions""@"
check "free-disk step runs before checkout" line_before .github/workflows/build-x86_64.yml "name: Free disk space" "actions/checkout@v7"
check "LLVM install runs after checkout" line_before .github/workflows/build-x86_64.yml "actions/checkout@v7" "name: Install LLVM"
check "free-disk uses own actions branch" contains .github/workflows/build-x86_64.yml "MinimaxFlora/actions@free-disk"
check "free-disk swap is 8 GB" contains .github/workflows/build-x86_64.yml 'swap-size-gb: "8"'
check "dependencies use own actions branch" contains .github/workflows/build-x86_64.yml "MinimaxFlora/actions@openwrt-build-setup"
check "LLVM uses own actions branch" contains .github/workflows/build-x86_64.yml "MinimaxFlora/actions@install-llvm"
check "dependencies install before LLVM" line_before .github/workflows/build-x86_64.yml "name: Install build dependencies" "name: Install LLVM"
check "all YAML and JSON files parse" yaml_parse_all

config_no_duplicates() {
    local dupes
    dupes="$(grep -E '^(# )?CONFIG_[A-Za-z0-9_-]+(=| is not set)' \
        config/x86_64.config |
        sed -E 's/^# //; s/(=.*| is not set)$//' | sort | uniq -d)"
    [[ -z "$dupes" ]]
}
check "config has no duplicate symbols" config_no_duplicates
check "config selects x86 target" contains config/x86_64.config "CONFIG_TARGET_x86=y"
check "config selects x86_64 target" contains config/x86_64.config "CONFIG_TARGET_x86_64=y"
check "config selects generic device" contains config/x86_64.config "CONFIG_TARGET_x86_64_DEVICE_generic=y"
check "config includes LuCI" contains config/x86_64.config "CONFIG_PACKAGE_luci=y"
check "config includes Simplified Chinese LuCI" contains config/x86_64.config "CONFIG_LUCI_LANG_zh_Hans=y"
check "config has no testing kernel switch" not_contains config/x86_64.config "CONFIG_TESTING_KERNEL"
check "config keeps kallsyms" contains config/x86_64.config "CONFIG_KERNEL_KALLSYMS=y"
check "config enables all kmods" contains config/x86_64.config "CONFIG_ALL_KMODS=y"
check "config enables all nonshared" contains config/x86_64.config "CONFIG_ALL_NONSHARED=y"
check "config target section is one line" contains config/x86_64.config "### Target ###"
check "config kernel section is one line" contains config/x86_64.config "### Kernel ###"
check "config applications section is one line" contains config/x86_64.config "### Applications ###"
check "config includes tcp-brutal" contains config/x86_64.config "CONFIG_PACKAGE_kmod-tcp-brutal=y"
check "config includes nft-fullcone" contains config/x86_64.config "CONFIG_PACKAGE_kmod-nft-fullcone=y"
check "config includes argon theme" contains config/x86_64.config "CONFIG_PACKAGE_luci-theme-argon=y"
check "build clones extra packages" contains build.sh "clone-extra-packages.sh"
check "build does not patch vermagic" not_contains build.sh "fix-vermagic.sh"
check "debug does not patch vermagic" not_contains .github/workflows/debug.yml "fix-vermagic.sh"
check "fix-vermagic script is gone" test ! -e scripts/fix-vermagic.sh
check "build defaults to zerowrt-25.12 source" contains build.sh "SOURCE_REF:-zerowrt-25.12"
check "debug defaults to zerowrt-25.12 source" contains .github/workflows/debug.yml "SOURCE_REF: zerowrt-25.12"
check "toolchain workflows are gone" test ! -e .github/workflows/toolchain.yml
check "x86 uses zerowrt_cache image" contains build.sh "ghcr.io/minimaxflora/x86_64:latest"
check "config includes BBRv3" contains config/x86_64.config "CONFIG_PACKAGE_kmod-tcp-bbr3=y"
check "config includes MT7927 firmware" contains config/x86_64.config "CONFIG_PACKAGE_kmod-mt7927-firmware=y"
check "config includes ngbe" contains config/x86_64.config "CONFIG_PACKAGE_kmod-ngbe=y"
check "config includes txgbe" contains config/x86_64.config "CONFIG_PACKAGE_kmod-txgbe=y"
check "config includes rtl8152 vendor" contains config/x86_64.config "CONFIG_PACKAGE_kmod-usb-net-rtl8152-vendor=y"
check "config includes mt7921u" contains config/x86_64.config "CONFIG_PACKAGE_kmod-mt7921u=y"
check "config has no BPF toolchain switch" not_contains config/x86_64.config "CONFIG_BPF_TOOLCHAIN_HOST"
check "config has no built-in BTF" not_contains config/x86_64.config "CONFIG_KERNEL_DEBUG_INFO_BTF"
check "config excludes sched-bpf" not_contains config/x86_64.config "CONFIG_PACKAGE_kmod-sched-bpf"
check "config includes coreutils" contains config/x86_64.config "CONFIG_PACKAGE_coreutils=y"
check "config coreutils section is one line" contains config/x86_64.config "### GNU Core Utilities ###"
check "config has no BPF section" not_contains config/x86_64.config "### BPF ###"
check "build entry offers arch choice" contains .github/workflows/build.yml "qualcommax_ipq60xx_6m"
check "build entry defaults to x86_64" contains .github/workflows/build.yml "default: x86_64"
check "debug uses zerowrt_cache image" contains .github/workflows/debug.yml "ghcr.io/minimaxflora/x86_64:latest"
check "build workflow calls build.sh x86_64" contains .github/workflows/build-x86_64.yml "bash build.sh x86_64"
check "mediatek workflow calls build.sh arch" contains .github/workflows/build-mediatek.yml "bash build.sh mediatek_filogic"
build_dispatch_x86() {
    # Capture first: grep -q closing the pipe early would SIGPIPE build.sh.
    local output
    output="$(BUILD_DRY_RUN=1 bash build.sh x86_64)" || return 1
    grep -qx "CONFIG_FILE=config/x86_64.config" <<<"$output" &&
        grep -qx "RELEASE_TAG=x86_64" <<<"$output"
}
check "build.sh dispatch x86_64 env" build_dispatch_x86
build_dispatch_mediatek() {
    local output
    output="$(BUILD_DRY_RUN=1 bash build.sh mediatek_filogic)" || return 1
    grep -qx "CONFIG_FILE=config/mediatek_filogic.config" <<<"$output" &&
        grep -qx "TARGET_BIN_DIR=mediatek/filogic" <<<"$output" &&
        grep -qx "CACHE_IMAGE=ghcr.io/minimaxflora/mediatek_filogic:latest" <<<"$output"
}
check "build.sh dispatch mediatek env" build_dispatch_mediatek
build_dispatch_qualcommax() {
    local output
    output="$(BUILD_DRY_RUN=1 bash build.sh qualcommax_ipq60xx_6m)" || return 1
    grep -qx "CONFIG_FILE=config/qualcommax_ipq60xx_6m.config" <<<"$output" &&
        grep -qx "TARGET_BIN_DIR=qualcommax/ipq60xx" <<<"$output" &&
        grep -qx "RELEASE_TAG=qualcommax_ipq60xx" <<<"$output" &&
        grep -qx "OTA_DEVICE=" <<<"$output" &&
        grep -qx "CACHE_IMAGE=ghcr.io/minimaxflora/qualcommax:latest" <<<"$output" &&
        grep -qx "KMOD_TARGET=qualcommax_ipq60xx_6m" <<<"$output" &&
        grep -qx "CONFIG_FILE=config/qualcommax_ipq60xx.config" <<<"$(BUILD_DRY_RUN=1 bash build.sh qualcommax_ipq60xx)" &&
        grep -qx "KMOD_TARGET=qualcommax_ipq60xx" <<<"$(BUILD_DRY_RUN=1 bash build.sh qualcommax_ipq60xx)" &&
        grep -qx "CACHE_IMAGE=ghcr.io/minimaxflora/qualcommax:latest" <<<"$(BUILD_DRY_RUN=1 bash build.sh qualcommax_ipq60xx)"
}
check "build.sh dispatch qualcommax env" build_dispatch_qualcommax
build_dispatch_invalid() {
    ! BUILD_DRY_RUN=1 bash build.sh bogus 2>/dev/null
}
check "build.sh rejects unknown target" build_dispatch_invalid
check "kmod workflow is merged away" test ! -e .github/workflows/kmod.yml
check "debug inputs reach shell through env" contains .github/workflows/debug.yml 'DEBUG_PACKAGE:'
check "debug host clean uses host/clean target" contains .github/workflows/debug.yml '/host/clean'
check "debug has no invalid host-clean target" not_contains .github/workflows/debug.yml 'host-clean'
check "debug builds kernel tree before package" line_before .github/workflows/debug.yml "target/linux/compile" "name: Compile package verbosely"
check "previous x86_64 release is removed before publish" line_before .github/workflows/build-x86_64.yml "gh release delete x86_64" "name: Publish release"
check "prepare-config has no switch env vars" not_contains scripts/prepare-config.sh "TESTING_KERNEL:-"
check "cleanup never prunes kmod releases" contains scripts/cleanup.sh 'startswith("kmod-")'

# Mediatek (Ruijie RG-X60 New) pipeline mirrors x86_64, kmod/OTA included.
mediatek_config_no_duplicates() {
    local dupes
    dupes="$(grep -E '^(# )?CONFIG_[A-Za-z0-9_-]+(=| is not set)' \
        config/mediatek_filogic.config |
        sed -E 's/^# //; s/(=.*| is not set)$//' | sort | uniq -d)"
    [[ -z "$dupes" ]]
}
check "mediatek config has no duplicate symbols" mediatek_config_no_duplicates
check "mediatek config selects filogic device" contains config/mediatek_filogic.config "CONFIG_TARGET_mediatek_filogic_DEVICE_ruijie_rg-x60-new=y"
check "mediatek config has no testing kernel switch" not_contains config/mediatek_filogic.config "CONFIG_TESTING_KERNEL"
check "mediatek config enables all kmods" contains config/mediatek_filogic.config "CONFIG_ALL_KMODS=y"
check "mediatek config has no grub" not_contains config/mediatek_filogic.config "CONFIG_GRUB"
check "mediatek config has no x86 partsize" not_contains config/mediatek_filogic.config "PARTSIZE"
check "mediatek build is manual only" not_contains .github/workflows/build-mediatek.yml "push:"
check "mediatek build uses zerowrt_cache image" contains build.sh "ghcr.io/minimaxflora/mediatek_filogic:latest"
check "mediatek build publishes its own tag" contains .github/workflows/build-mediatek.yml "tag_name: mediatek_filogic"
check "mediatek build collects kmods with its target prefix" contains .github/workflows/build-mediatek.yml "kmod-collect.sh openwrt kmod-feed mediatek/filogic mediatek_filogic"
check "mediatek build shares the kmod publish script" contains .github/workflows/build-mediatek.yml "kmod-publish.sh \"\$KMOD_TARGET\""
check "x86 build shares the kmod publish script" contains .github/workflows/build-x86_64.yml "kmod-publish.sh \"\$KMOD_TARGET\""
check "kmod publish never deletes the shared release" not_contains scripts/kmod-publish.sh "release delete"
check "kmod publish appends with clobber" contains scripts/kmod-publish.sh "release upload \"\$tag\" \"\$archive\" --repo \"\$GITHUB_REPOSITORY\" --clobber"
check "kmod publish recomputes sha256sums" contains scripts/kmod-publish.sh "sha256sums"
check "x86 workflow never deletes the kmod release" not_contains .github/workflows/build-x86_64.yml "gh release delete \"\$KMOD_TAG\""
check "mediatek workflow never deletes the kmod release" not_contains .github/workflows/build-mediatek.yml "gh release delete \"\$KMOD_TAG\""
check "mediatek build signs kmod with secret" contains .github/workflows/build-mediatek.yml "secrets.APK_PRIVATE_KEY"
check "mediatek build dispatches sync to openwrt_core" contains .github/workflows/build-mediatek.yml "repository: MinimaxFlora/openwrt_core"
check "mediatek build publishes OTA via shared script" contains .github/workflows/build-mediatek.yml "ota-publish.sh mediatek_filogic"
check "x86 build publishes OTA via shared script" contains .github/workflows/build-x86_64.yml "ota-publish.sh x86_64"
check "cache restore points at zerowrt_cache" contains scripts/cache-restore.sh "MinimaxFlora/zerowrt_cache"
check "cleanup never prunes mediatek release" contains scripts/cleanup.sh '"mediatek_filogic"'

# Qualcommax multi-device pipeline mirrors mediatek, kmod/OTA included.
qualcommax_config_no_duplicates() {
    local dupes
    dupes="$(grep -E '^(# )?CONFIG_[A-Za-z0-9_-]+(=| is not set)' \
        config/qualcommax_ipq60xx_6m.config |
        sed -E 's/^# //; s/(=.*| is not set)$//' | sort | uniq -d)"
    [[ -z "$dupes" ]]
}
check "qualcommax config has no duplicate symbols" qualcommax_config_no_duplicates
check "qualcommax config is multi profile" contains config/qualcommax_ipq60xx_6m.config "CONFIG_TARGET_MULTI_PROFILE=y"
check "qualcommax config per device rootfs" contains config/qualcommax_ipq60xx_6m.config "CONFIG_TARGET_PER_DEVICE_ROOTFS=y"
check "qualcommax config selects re-cs-02" contains config/qualcommax_ipq60xx_6m.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_jdcloud_re-cs-02=y"
check "qualcommax config selects re-cs-07" contains config/qualcommax_ipq60xx_6m.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_jdcloud_re-cs-07=y"
check "qualcommax config selects re-ss-01" contains config/qualcommax_ipq60xx_6m.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_jdcloud_re-ss-01=y"
check "qualcommax config selects nn6000 v1" contains config/qualcommax_ipq60xx_6m.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_link_nn6000-v1=y"
check "qualcommax config selects nn6000 v2" contains config/qualcommax_ipq60xx_6m.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_link_nn6000-v2=y"
check "qualcommax config stackprotector regular" contains config/qualcommax_ipq60xx_6m.config "CONFIG_KERNEL_CC_STACKPROTECTOR_REGULAR=y"
check "qualcommax config has no testing kernel switch" not_contains config/qualcommax_ipq60xx_6m.config "CONFIG_TESTING_KERNEL"
check "standard qualcommax config has no testing kernel switch" not_contains config/qualcommax_ipq60xx.config "CONFIG_TESTING_KERNEL"
check "qualcommax config enables all kmods" contains config/qualcommax_ipq60xx_6m.config "CONFIG_ALL_KMODS=y"
check "qualcommax config includes homeproxy" contains config/qualcommax_ipq60xx_6m.config "CONFIG_PACKAGE_luci-app-homeproxy=y"
check "qualcommax config includes kmod-tun" contains config/qualcommax_ipq60xx_6m.config "CONFIG_PACKAGE_kmod-tun=y"
check "qualcommax build is manual only" not_contains .github/workflows/build-qualcommax.yml "push:"
check "qualcommax build uses zerowrt_cache image" contains build.sh "ghcr.io/minimaxflora/qualcommax:latest"
check "qualcommax build appends to shared tag" contains .github/workflows/build-qualcommax.yml "release-publish.sh qualcommax_ipq60xx upload release-notes.md"
check "qualcommax build collects kmods per variant prefix" contains .github/workflows/build-qualcommax.yml "kmod-collect.sh openwrt kmod-feed qualcommax/ipq60xx \"\$ARCH\""
check "qualcommax workflow never deletes the kmod release" not_contains .github/workflows/build-qualcommax.yml "gh release delete \"\$KMOD_TAG\""
check "qualcommax build signs kmod with secret" contains .github/workflows/build-qualcommax.yml "secrets.APK_PRIVATE_KEY"
check "qualcommax build dispatches sync to openwrt_core" contains .github/workflows/build-qualcommax.yml "repository: MinimaxFlora/openwrt_core"
check "qualcommax build publishes OTA via shared script" contains .github/workflows/build-qualcommax.yml "ota-publish.sh \"\$ARCH\""
check "qualcommax toolchain workflow is gone" test ! -e .github/workflows/toolchain-qualcommax.yml
check "build entry offers standard qualcommax" contains .github/workflows/build.yml "arch: qualcommax_ipq60xx"
check "build has no toolchain mode" not_contains build.sh "cache-save.sh"
check "standard qualcommax config stackprotector strong" contains config/qualcommax_ipq60xx.config "CONFIG_KERNEL_CC_STACKPROTECTOR_STRONG=y"
check "standard qualcommax config no regular stackprotector" not_contains config/qualcommax_ipq60xx.config "STACKPROTECTOR_REGULAR"
check "standard qualcommax config selects 8devices_mango-dvk" contains config/qualcommax_ipq60xx.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_8devices_mango-dvk=y"
check "standard qualcommax config selects alfa-network_ap120c-ax" contains config/qualcommax_ipq60xx.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_alfa-network_ap120c-ax=y"
check "standard qualcommax config selects cambiumnetworks_xe3-4" contains config/qualcommax_ipq60xx.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_cambiumnetworks_xe3-4=y"
check "standard qualcommax config selects glinet_gl-ax1800" contains config/qualcommax_ipq60xx.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_glinet_gl-ax1800=y"
check "standard qualcommax config selects glinet_gl-axt1800" contains config/qualcommax_ipq60xx.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_glinet_gl-axt1800=y"
check "standard qualcommax config selects linksys_mr7350" contains config/qualcommax_ipq60xx.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_linksys_mr7350=y"
check "standard qualcommax config selects linksys_mr7500" contains config/qualcommax_ipq60xx.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_linksys_mr7500=y"
check "standard qualcommax config selects netgear_rbr350" contains config/qualcommax_ipq60xx.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_netgear_rbr350=y"
check "standard qualcommax config selects netgear_rbs350" contains config/qualcommax_ipq60xx.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_netgear_rbs350=y"
check "standard qualcommax config selects netgear_wax214" contains config/qualcommax_ipq60xx.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_netgear_wax214=y"
check "standard qualcommax config selects netgear_wax610" contains config/qualcommax_ipq60xx.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_netgear_wax610=y"
check "standard qualcommax config selects netgear_wax610y" contains config/qualcommax_ipq60xx.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_netgear_wax610y=y"
check "standard qualcommax config selects qihoo_360v6" contains config/qualcommax_ipq60xx.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_qihoo_360v6=y"
check "standard qualcommax config selects tplink_eap610-outdoor" contains config/qualcommax_ipq60xx.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_tplink_eap610-outdoor=y"
check "standard qualcommax config selects tplink_eap620-hd-v2" contains config/qualcommax_ipq60xx.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_tplink_eap620-hd-v2=y"
check "standard qualcommax config selects tplink_eap620-hd-v3" contains config/qualcommax_ipq60xx.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_tplink_eap620-hd-v3=y"
check "standard qualcommax config selects tplink_eap623-outdoor-hd-v1" contains config/qualcommax_ipq60xx.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_tplink_eap623-outdoor-hd-v1=y"
check "standard qualcommax config selects tplink_eap625-outdoor-hd-v1" contains config/qualcommax_ipq60xx.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_tplink_eap625-outdoor-hd-v1=y"
check "standard qualcommax config selects yuncore_fap650" contains config/qualcommax_ipq60xx.config "CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_yuncore_fap650=y"
check "standard qualcommax config excludes 6m devices" not_contains config/qualcommax_ipq60xx.config "DEVICE_jdcloud_"
check "standard qualcommax config excludes link 6m devices" not_contains config/qualcommax_ipq60xx.config "DEVICE_link_nn6000"
check "cleanup never prunes qualcommax release" contains scripts/cleanup.sh '"qualcommax_ipq60xx"'
check "99-custom maps qualcommax kmod feed" contains files/etc/uci-defaults/99-custom.sh "qualcommax/ipq60xx) kmod_target=qualcommax_ipq60xx"
check "99-custom prefers baked kmod target marker" contains files/etc/uci-defaults/99-custom.sh "/etc/zerowrt-kmod-target"
check "99-custom marker whitelist includes 6m" contains files/etc/uci-defaults/99-custom.sh "qualcommax_ipq60xx_6m | qualcommax_ipq60xx)"
check "build.sh bakes kmod target marker" contains build.sh "files/etc/zerowrt-kmod-target"

readmes=(README.md README_zh_TW.md README_en.md README_ja.md README_ko.md)
languages=("简体中文" "繁體中文" "English" "日本語" "한국어")
for readme in "${readmes[@]}"; do
    check "$readme exists" test -s "$readme"
    check "$readme references the shared banner" contains "$readme" "assets/banner.jpg"
    for language in "${languages[@]}"; do
        check "$readme language line includes $language" contains "$readme" "$language"
    done
    for alert in CAUTION WARNING IMPORTANT; do
        check "$readme has $alert alert" contains "$readme" "[!$alert]"
    done
done
check "banner image exists and is non-empty" test -s assets/banner.jpg

scripts_syntax() {
    local script
    for script in scripts/*.sh tests/*.sh scripts/kmod-sign; do
        bash -n "$script" || return 1
    done
    sh -n files/etc/uci-defaults/99-custom.sh
}
check "all shell scripts pass bash -n" scripts_syntax

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

# A fake defconfig mirrors the real one: 7.4 is the default kernel.
make_fake_source() {
    local dir="$1"
    mkdir -p "$dir"
    printf 'defconfig:\n\t@echo "CONFIG_LINUX_7_4=y" >> .config\n' >"$dir/Makefile"
}

prepare_config_ok() {
    local src="$tmp_dir/src-ok"
    make_fake_source "$src"
    bash scripts/prepare-config.sh "$src" >/dev/null &&
        ! grep -q "CONFIG_TESTING_KERNEL" "$src/.config" &&
        grep -qx "CONFIG_ALL_KMODS=y" "$src/.config" &&
        grep -qx "CONFIG_ALL_NONSHARED=y" "$src/.config" &&
        grep -qx "CONFIG_LINUX_7_4=y" "$src/.config"
}
check "prepare-config applies the fixed config" prepare_config_ok

prepare_missing_kernel_fails() {
    local src="$tmp_dir/src-nokernel"
    local bad_config="$tmp_dir/nokernel.config"
    mkdir -p "$src"
    printf 'defconfig:\n\t@true\n' >"$src/Makefile"
    printf 'CONFIG_TARGET_x86_64=y
' >"$bad_config"
    ! CONFIG_FILE="$bad_config" bash scripts/prepare-config.sh "$src" >/dev/null 2>&1
}
check "prepare-config fails without the 7.4 kernel" prepare_missing_kernel_fails

prepare_missing_target_fails() {
    local src="$tmp_dir/src-bad"
    local bad_config="$tmp_dir/bad.config"
    make_fake_source "$src"
    printf 'CONFIG_PACKAGE_luci=y\n' >"$bad_config"
    ! CONFIG_FILE="$bad_config" bash scripts/prepare-config.sh "$src" >/dev/null 2>&1
}
check "prepare-config fails without the x86_64 target" prepare_missing_target_fails

organize_fixture() {
    local src="$tmp_dir/fw-src"
    local out="$tmp_dir/upload"
    local bin="$src/bin/targets/x86/64"
    mkdir -p "$bin"
    echo "efi-image" >"$bin/zerowrt-x86-64-generic-squashfs-combined-efi.img.gz"
    echo "bios-image" >"$bin/zerowrt-x86-64-generic-squashfs-combined.img.gz"
    echo "kernel" >"$bin/zerowrt-x86-64-generic-kernel.bin"
    printf 'kernel - 7.4.0~abc1234-r1\nluci - 1.0\n' >"$bin/zerowrt-x86-64-generic.manifest"
    echo "stale" >"$bin/sha256sums"
    echo "buildinfo" >"$bin/config.buildinfo"
    echo "CONFIG_TARGET_x86_64=y" >"$src/.config"
    GITHUB_ENV="$tmp_dir/github-env" \
        bash scripts/organize-firmware.sh "$src" "$out" >/dev/null || return 1
    grep -qx "KERNEL_VERSION=7.4" "$tmp_dir/github-env" || return 1
    [[ -f "$out/zerowrt-x86-64-generic-squashfs-combined-efi.img.gz" ]] || return 1
    [[ -f "$out/zerowrt-x86-64-generic.config" ]] || return 1
    [[ -f "$out/zerowrt-x86-64-generic.manifest" ]] || return 1
    [[ -f "$out/sha256sums" ]] || return 1
    ! compgen -G "$out/openwrt-x86-64-*" >/dev/null || return 1
    (
        cd "$out" || exit 1
        sha256sum -c --quiet -- *sha256sums
    )
}
check "organize-firmware keeps default names and sums verify" organize_fixture

organize_missing_image_fails() {
    local src="$tmp_dir/fw-empty"
    mkdir -p "$src/bin/targets/x86/64"
    ! bash scripts/organize-firmware.sh "$src" "$tmp_dir/upload-empty" >/dev/null 2>&1
}
check "organize-firmware fails without images" organize_missing_image_fails

release_notes_fixture() {
    local out="$tmp_dir/notes.md"
    SOURCE_REF=zerowrt-25.12 SOURCE_SHA=0123456789abcdef KERNEL_VERSION=7.4 \
        FIRMWARE_DATE=2026.12.22-1030 UPLOAD_DIR="$tmp_dir/upload" \
        bash scripts/release-notes.sh "$out" >/dev/null &&
        grep -Fq "zerowrt-25.12" "$out" &&
        grep -Fq "0123456789abcdef" "$out" &&
        grep -Fq "7.4" "$out" &&
        grep -Fxq "# ✨ x86_64" "$out" &&
        grep -Fq "### 📦 固件信息" "$out" &&
        grep -Fq "### ⚙️ 编译配置" "$out" &&
        grep -Fq "### 📁 文件列表" "$out" &&
        grep -Fq "### ✅ 校验方法" "$out" &&
        grep -Fq "### ⚠️ 刷机说明" "$out" &&
        grep -Fq "手动编译固件" "$out" &&
        grep -Fq "CONFIG_ALL_KMODS=y" "$out" &&
        grep -Fq "combined-efi" "$out" &&
        grep -Fq "sha256sum -c" "$out"
}
check "release-notes records ref, sha, kernel, and files" release_notes_fixture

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
for tag in ("x86_64", "mediatek_filogic", "qualcommax_ipq60xx", "uboot", "kmod-snapshot"):
    releases.append({"tagName": tag, "createdAt": "2025-01-01T00:00:00Z"})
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
    ! grep -Fq "would delete release rel-03" <<<"$output" &&
        ! grep -Fq "would delete release x86_64" <<<"$output" &&
        ! grep -Fq "would delete release mediatek_filogic" <<<"$output" &&
        ! grep -Fq "would delete release uboot" <<<"$output" &&
        ! grep -Fq "would delete release kmod-snapshot" <<<"$output" &&
        grep -Fq "DRY RUN - nothing will be deleted" <<<"$output" &&
        grep -Fq "would delete 2 releases and 2 workflow runs" <<<"$output"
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
        ! GH_TOKEN=test-token GITHUB_REPOSITORY=MinimaxFlora/OpenWrt-Action \
            KEEP_RUNS_PER_WORKFLOW=abc bash scripts/cleanup.sh >/dev/null 2>&1 &&
        ! env -u GH_TOKEN GITHUB_REPOSITORY=MinimaxFlora/OpenWrt-Action \
            bash scripts/cleanup.sh >/dev/null 2>&1
}
check "cleanup rejects invalid input and missing token" cleanup_invalid_input_fails

cleanup_keep_runs_input() {
    local log="$tmp_dir/gh-keep-runs.log"
    : >"$log"
    PATH="$tmp_dir/fakebin:$PATH" GH_LOG="$log" \
        GH_FIXTURE_DIR="$tmp_dir/gh-fixture" GH_TOKEN=test-token \
        GITHUB_REPOSITORY=MinimaxFlora/OpenWrt-Action \
        KEEP_RELEASES=10 KEEP_RUN_DAYS=0 KEEP_RUNS_PER_WORKFLOW=0 \
        DRY_RUN=false bash scripts/cleanup.sh >/dev/null || return 1
    [[ "$(grep -c "DELETE" "$log")" -eq 12 ]]
}
check "cleanup keep_runs_per_workflow=0 deletes every old run" cleanup_keep_runs_input

cleanup_failure_continues() {
    local bin="$tmp_dir/fakebin-fail"
    mkdir -p "$bin"
    cat >"$bin/gh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
if [[ "${1:-} ${2:-}" == "release list" ]]; then
    cat "$GH_FIXTURE_DIR/releases.json"
elif [[ "${1:-} ${2:-}" == "release delete" ]]; then
    echo "$*" >>"$GH_LOG"
    [[ "${3:-}" != "rel-01" ]]
elif [[ "${1:-}" == "api" && "$*" == *"DELETE"* ]]; then
    echo "$*" >>"$GH_LOG"
elif [[ "${1:-}" == "api" ]]; then
    cat "$GH_FIXTURE_DIR/runs.tsv"
else
    exit 1
fi
EOF
    chmod +x "$bin/gh"
    local log="$tmp_dir/gh-fail.log"
    : >"$log"
    ! PATH="$bin:$PATH" GH_LOG="$log" \
        GH_FIXTURE_DIR="$tmp_dir/gh-fixture" GH_TOKEN=test-token \
        GITHUB_REPOSITORY=MinimaxFlora/OpenWrt-Action \
        KEEP_RELEASES=10 KEEP_RUN_DAYS=30 DRY_RUN=false \
        bash scripts/cleanup.sh >/dev/null 2>&1 || return 1
    [[ "$(grep -c "release delete" "$log")" -eq 2 ]] &&
        [[ "$(grep -c "DELETE" "$log")" -eq 2 ]]
}
check "cleanup continues past one failed deletion" cleanup_failure_continues

uboot_rename_fixture() {
    local src="$tmp_dir/uboot-out" dst="$tmp_dir/uboot-upload"
    local md5=0123456789abcdef0123456789abcdef
    mkdir -p "$src"
    : >"$src/fip-mt7981_comfast_cf-wr632ax_2025-Yuzhii-dhcpd-fixed-parts-multi-layout_md5-$md5.bin"
    : >"$src/fip-mt7986_ruijie_rg-x60-new_SP2-Yuzhii-dhcpd-fixed-parts-multi-layout_md5-$md5""_20261030-121357.bin"
    : >"$src/bl2-mt7981_comfast_cf-wr632ax_2025_md5-$md5.img"
    : >"$src/bl2-mt7986_ruijie_rg-x60-new_2025-nonmbm_md5-$md5""_20261030-121357.img"
    : >"$src/build-comfast_cf-wr632ax-2025-default.log"
    bash scripts/uboot-rename.sh "$src" "$dst" >/dev/null || return 1
    [[ -f "$dst/fip-mt7981_comfast_cf-wr632ax_dhcpd-fixed-parts-multi-layout.bin" ]] &&
        [[ -f "$dst/fip-mt7986_ruijie_rg-x60-new_dhcpd-fixed-parts-multi-layout.bin" ]] &&
        [[ -f "$dst/bl2-mt7981_comfast_cf-wr632ax.img" ]] &&
        [[ -f "$dst/bl2-mt7986_ruijie_rg-x60-new-nonmbm.img" ]] &&
        [[ "$(find "$dst" -type f | wc -l)" -eq 4 ]]
}
check "uboot-rename strips version author md5 timestamp" uboot_rename_fixture

uboot_rename_rejects_unknown() {
    local src="$tmp_dir/uboot-bad"
    mkdir -p "$src"
    : >"$src/fip-mt7981_board_2025-someone-else.bin"
    ! bash scripts/uboot-rename.sh "$src" "$tmp_dir/uboot-bad-out" >/dev/null 2>&1 &&
        ! bash scripts/uboot-rename.sh "$tmp_dir/no-such-dir" "$tmp_dir/x" >/dev/null 2>&1
}
check "uboot-rename rejects unrecognized names" uboot_rename_rejects_unknown

# AGENTS.md is whitelisted because it records the shared banner provenance.
no_foreign_branding() {
    # OTA dist metadata names the firmware ZeroWrt, like the reference repo.
    ! grep -rIn --exclude-dir=.git --exclude=run.sh --exclude=AGENTS.md \
        --exclude=ota-index.py --exclude=build-x86_64.yml --exclude=build-mediatek.yml --exclude=build.sh \
        "ZeroWrt" . >/dev/null 2>&1
}
check "no foreign project branding remains" no_foreign_branding

kmod_collect_fixture() {
    local src="$tmp_dir/kmod-src"
    local out="$tmp_dir/kmod-feed"
    local bin="$src/bin/targets/x86/64"
    mkdir -p "$bin/packages"
    printf 'kernel - 7.4~e280e3a6bd67c0301e839f6972c44dc1-r1\n' >"$bin/fw.manifest"
    echo apk >"$bin/packages/kmod-foo-7.4.apk"
    echo stale >"$bin/packages/Packages"
    GITHUB_ENV="$tmp_dir/kmod-env" \
        bash scripts/kmod-collect.sh "$src" "$out" >/dev/null || return 1
    grep -qx "KMOD_VERSION=7.4~e280e3a6bd67c0301e839f6972c44dc1-r1" \
        "$tmp_dir/kmod-env" || return 1
    grep -qx "KMOD_TAG=kmod-snapshot" \
        "$tmp_dir/kmod-env" || return 1
    grep -qx "KMOD_TARGET=x86_64" \
        "$tmp_dir/kmod-env" || return 1
    grep -qx "KMOD_ARCHIVE=x86_64-7.4-e280e3a6bd67c0301e839f6972c44dc1-r1.tar.gz" \
        "$tmp_dir/kmod-env" || return 1
    ! grep -q "KMOD_ARCHIVE=.*~" "$tmp_dir/kmod-env" || return 1
    test -f "$out/7.4~e280e3a6bd67c0301e839f6972c44dc1-r1/kmod-foo-7.4.apk" || return 1
    ! test -e "$out/7.4~e280e3a6bd67c0301e839f6972c44dc1-r1/Packages"
}
check "kmod-collect names folder by kernel vermagic" kmod_collect_fixture
check "kmod archive name has no tilde version" not_contains .github/workflows/build-x86_64.yml "x86_64-\$KMOD_VERSION"
check "kmod release files use the dash archive name" not_contains .github/workflows/build-x86_64.yml "x86_64-\${{ env.KMOD_VERSION }}"

kmod_collect_mediatek_fixture() {
    local src="$tmp_dir/kmod-src-mediatek"
    local out="$tmp_dir/kmod-feed-mediatek"
    local bin="$src/bin/targets/mediatek/filogic"
    mkdir -p "$bin/packages"
    printf 'kernel - 7.4~0123456789abcdef0123456789abcdef-r1\n' >"$bin/fw.manifest"
    echo apk >"$bin/packages/kmod-foo-7.4.apk"
    GITHUB_ENV="$tmp_dir/kmod-env-mediatek" \
        bash scripts/kmod-collect.sh "$src" "$out" \
        mediatek/filogic mediatek_filogic >/dev/null || return 1
    # Both targets share the one kmod-snapshot tag; only the prefix differs.
    grep -qx "KMOD_TAG=kmod-snapshot" "$tmp_dir/kmod-env-mediatek" || return 1
    grep -qx "KMOD_TARGET=mediatek_filogic" "$tmp_dir/kmod-env-mediatek" || return 1
    grep -qx "KMOD_ARCHIVE=mediatek_filogic-7.4-0123456789abcdef0123456789abcdef-r1.tar.gz" \
        "$tmp_dir/kmod-env-mediatek" || return 1
    test -f "$out/7.4~0123456789abcdef0123456789abcdef-r1/kmod-foo-7.4.apk"
}
check "kmod-collect mediatek uses its bin dir and prefix, shared tag" kmod_collect_mediatek_fixture

kmod_collect_6m_fixture() {
    local src="$tmp_dir/kmod-src-6m"
    local out="$tmp_dir/kmod-feed-6m"
    local bin="$src/bin/targets/qualcommax/ipq60xx"
    mkdir -p "$bin/packages"
    printf 'kernel - 7.4~49a8137046ea585514da374edc475322-r1\n' >"$bin/fw.manifest"
    echo apk >"$bin/packages/kmod-foo-7.4.apk"
    GITHUB_ENV="$tmp_dir/kmod-env-6m" \
        bash scripts/kmod-collect.sh "$src" "$out" \
        qualcommax/ipq60xx qualcommax_ipq60xx_6m >/dev/null || return 1
    grep -qx "KMOD_TARGET=qualcommax_ipq60xx_6m" "$tmp_dir/kmod-env-6m" || return 1
    grep -qx "KMOD_ARCHIVE=qualcommax_ipq60xx_6m-7.4-49a8137046ea585514da374edc475322-r1.tar.gz" \
        "$tmp_dir/kmod-env-6m" || return 1
    test -f "$out/7.4~49a8137046ea585514da374edc475322-r1/kmod-foo-7.4.apk"
}
check "kmod-collect accepts 6m as its own target" kmod_collect_6m_fixture

ota_index_fixture() {
    local x86_upload="$tmp_dir/ota-x86-upload"
    local mediatek_upload="$tmp_dir/ota-mediatek-upload"
    mkdir -p "$x86_upload" "$mediatek_upload"
    echo bios >"$x86_upload/zerowrt-x86-64-generic-squashfs-combined.img.gz"
    echo efi >"$x86_upload/zerowrt-x86-64-generic-squashfs-combined-efi.img.gz"
    echo sysupgrade >"$mediatek_upload/zerowrt-mediatek-filogic-ruijie_rg-x60-new-squashfs-sysupgrade.bin"
    # Default target stays x86_64 with its two unchanged entries.
    python3 scripts/ota-index.py "$x86_upload" \
        "https://example.test/releases/download/x86_64" 25.12.7 1700000000 \
        >"$tmp_dir/ota-x86.json" || return 1
    # Mediatek merges into the x86 index without dropping its entries.
    python3 scripts/ota-index.py "$mediatek_upload" \
        "https://example.test/releases/download/mediatek_filogic" 25.12.7 1700000100 \
        --target mediatek_filogic --merge "$tmp_dir/ota-x86.json" \
        >"$tmp_dir/ota-merged.json" || return 1
    # A later x86 build replaces only its own entries, keeping mediatek.
    echo bios2 >"$x86_upload/zerowrt-x86-64-generic-squashfs-combined.img.gz"
    python3 scripts/ota-index.py "$x86_upload" \
        "https://example.test/releases/download/x86_64" 25.12.8 1700000200 \
        --target x86_64 --merge "$tmp_dir/ota-merged.json" \
        >"$tmp_dir/ota-remerged.json" || return 1
    local qualcommax_upload="$tmp_dir/ota-qualcommax-upload"
    mkdir -p "$qualcommax_upload"
    for device in jdcloud_re-cs-02 jdcloud_re-cs-07 jdcloud_re-ss-01 link_nn6000-v1 link_nn6000-v2; do
        echo sysupgrade >"$qualcommax_upload/zerowrt-qualcommax-ipq60xx-$device-squashfs-sysupgrade.bin"
    done
    python3 scripts/ota-index.py "$qualcommax_upload" \
        "https://example.test/releases/download/qualcommax_ipq60xx" 25.12.7 1700000300 \
        --target qualcommax_ipq60xx_6m --merge "$tmp_dir/ota-remerged.json" \
        >"$tmp_dir/ota-qualcommax.json" || return 1
    local standard_upload="$tmp_dir/ota-standard-upload"
    mkdir -p "$standard_upload"
    for device in 8devices_mango-dvk alfa-network_ap120c-ax cambiumnetworks_xe3-4 glinet_gl-ax1800 glinet_gl-axt1800 linksys_mr7350 linksys_mr7500 netgear_rbr350 netgear_rbs350 netgear_wax214 netgear_wax610 netgear_wax610y qihoo_360v6 tplink_eap610-outdoor tplink_eap620-hd-v2 tplink_eap620-hd-v3 tplink_eap623-outdoor-hd-v1 tplink_eap625-outdoor-hd-v1 yuncore_fap650; do
        echo sysupgrade >"$standard_upload/zerowrt-qualcommax-ipq60xx-$device-squashfs-sysupgrade.bin"
    done
    python3 scripts/ota-index.py "$standard_upload" \
        "https://example.test/releases/download/qualcommax_ipq60xx" 25.12.7 1700000400 \
        --target qualcommax_ipq60xx --merge "$tmp_dir/ota-qualcommax.json" \
        >"$tmp_dir/ota-standard.json" || return 1
    python3 - "$tmp_dir/ota-x86.json" "$tmp_dir/ota-merged.json" \
        "$tmp_dir/ota-remerged.json" "$tmp_dir/ota-qualcommax.json" \
        "$tmp_dir/ota-standard.json" <<'PYEOF'
import hashlib
import json
import sys

x86, merged, remerged, qualcommax, standard = (json.load(open(path)) for path in sys.argv[1:6])
assert set(x86["devices"]) == {"x86_64+bios", "x86_64+efi"}
bios = x86["devices"]["x86_64+bios"]
assert bios["target"] == "x86/64" and bios["label"] == "x86-64 (BIOS)"
assert bios["variant"] == "bios" and bios["build_date"] == 1700000000
assert bios["url"].endswith("/x86_64/zerowrt-x86-64-generic-squashfs-combined.img.gz")
assert x86["devices"]["x86_64+efi"]["variant"] == "efi"
assert set(merged["devices"]) == {"x86_64+bios", "x86_64+efi", "ruijie_rg-x60-new"}
assert merged["devices"]["x86_64+bios"] == bios  # other target untouched
ruijie = merged["devices"]["ruijie_rg-x60-new"]
assert ruijie["target"] == "mediatek/filogic"
assert ruijie["label"] == "Ruijie RG-X60 New"
assert ruijie["file"].endswith("-sysupgrade.bin")
assert ruijie["url"].endswith("/mediatek_filogic/" + ruijie["file"])
assert ruijie["sha256"] == hashlib.sha256(b"sysupgrade\n").hexdigest()
assert set(remerged["devices"]) == set(merged["devices"])
assert remerged["devices"]["ruijie_rg-x60-new"] == ruijie
assert remerged["devices"]["x86_64+bios"]["version"] == "25.12.8"
assert remerged["devices"]["x86_64+bios"]["sha256"] != bios["sha256"]
assert set(qualcommax["devices"]) == set(merged["devices"]) | {"jdcloud_re-cs-02", "jdcloud_re-cs-07", "jdcloud_re-ss-01", "link_nn6000-v1", "link_nn6000-v2"}
jdcloud = qualcommax["devices"]["jdcloud_re-ss-01"]
assert jdcloud["target"] == "qualcommax/ipq60xx"
assert jdcloud["label"] == "JDCloud RE-SS-01"
assert jdcloud["url"].endswith("/qualcommax_ipq60xx/" + jdcloud["file"])
assert qualcommax["devices"]["ruijie_rg-x60-new"] == ruijie
standard_devices = {'linksys_mr7500', 'netgear_wax610', 'tplink_eap620-hd-v2', 'netgear_rbs350', 'netgear_wax610y', 'tplink_eap610-outdoor', 'tplink_eap623-outdoor-hd-v1', 'netgear_rbr350', 'glinet_gl-ax1800', 'glinet_gl-axt1800', 'linksys_mr7350', 'cambiumnetworks_xe3-4', 'alfa-network_ap120c-ax', 'tplink_eap620-hd-v3', '8devices_mango-dvk', 'netgear_wax214', 'tplink_eap625-outdoor-hd-v1', 'qihoo_360v6', 'yuncore_fap650'}
assert set(standard["devices"]) == set(qualcommax["devices"]) | standard_devices
assert standard["devices"]["jdcloud_re-ss-01"] == jdcloud  # 6m entries kept
assert standard["devices"]["glinet_gl-ax1800"]["label"] == "GL.iNet GL-AX1800"
assert standard["devices"]["glinet_gl-ax1800"]["url"].endswith("/qualcommax_ipq60xx/" + standard["devices"]["glinet_gl-ax1800"]["file"])
PYEOF
}
check "ota-index mediatek entry merges without dropping x86 entries" ota_index_fixture

ota_publish_fixture() {
    local remote="$tmp_dir/ota-remote.git"
    local seed="$tmp_dir/ota-seed"
    local upload="$tmp_dir/ota-publish-upload"
    git init -q --bare "$remote" || return 1
    git init -q -b api "$seed" || return 1
    git -C "$seed" config user.name test
    git -C "$seed" config user.email test@example.com
    # Seed the api branch with an existing x86-only index.
    python3 scripts/ota-index.py "$tmp_dir/ota-x86-upload" \
        "https://example.test/releases/download/x86_64" 25.12.7 1700000000 \
        >"$seed/openwrt-25.12.json" || return 1
    git -C "$seed" add -A
    git -C "$seed" commit -q -m seed || return 1
    git -C "$seed" push -q "$remote" api || return 1
    mkdir -p "$upload"
    echo sysupgrade >"$upload/zerowrt-mediatek-filogic-ruijie_rg-x60-new-squashfs-sysupgrade.bin"
    OTA_REMOTE_URL="$remote" OTA_SITE_DIR="$tmp_dir/ota-site" \
        UPLOAD_DIR="$upload" OTA_VERSION=25.12.7 OTA_BUILD_DATE=1700000100 \
        GITHUB_REPOSITORY=MinimaxFlora/OpenWrt-Action \
        bash scripts/ota-publish.sh mediatek_filogic >/dev/null || return 1
    git --git-dir="$remote" show api:openwrt-25.12.json \
        >"$tmp_dir/ota-published.json" || return 1
    git --git-dir="$remote" show api:CNAME | grep -qx "api.tatalvpai.vip" || return 1
    python3 - "$tmp_dir/ota-published.json" <<'PYEOF'
import json
import sys

index = json.load(open(sys.argv[1]))
assert set(index["devices"]) == {"x86_64+bios", "x86_64+efi", "ruijie_rg-x60-new"}
assert index["devices"]["ruijie_rg-x60-new"]["target"] == "mediatek/filogic"
PYEOF
}
check "ota-publish merges into the existing api branch" ota_publish_fixture

check "build restores GHCR cache" contains build.sh "cache-restore.sh"
check "cache save script is gone" test ! -e scripts/cache-save.sh
check "truncated cleanup never recurses into go-mod-cache" contains build.sh "find dl -maxdepth 1 -type f -size -1024c -delete"
check "build keeps the go module cache" not_contains .github/workflows/build-x86_64.yml "rm -rf dl/go-mod-cache"
check "build has no actions cache" not_contains .github/workflows/build-x86_64.yml "actions/cache"
check "debug has no actions cache" not_contains .github/workflows/debug.yml "actions/cache"
check "debug clones blobless single-branch" contains .github/workflows/debug.yml "git clone --single-branch --filter=blob:none"
check "debug unshallows feeds blobless" contains .github/workflows/debug.yml "fetch --unshallow --filter=blob:none"
check "debug clone-extra uses x86_64 target" contains .github/workflows/debug.yml "clone-extra-packages.sh openwrt x86_64"
check "debug restores mtimes before cache" line_before .github/workflows/debug.yml "restore-mtime.py openwrt" "cache-restore.sh"
check "debug skips free-disk expansion" not_contains .github/workflows/debug.yml "Free disk space"
check "debug skips docker data root move" not_contains .github/workflows/debug.yml "docker-setup.sh"
check "prepare config does not enable ccache" not_contains scripts/prepare-config.sh "CONFIG_CCACHE"
check "build signs kmod with secret" contains .github/workflows/build-x86_64.yml "secrets.APK_PRIVATE_KEY"
check "build leaves host CXX to packages" not_contains .github/workflows/build-x86_64.yml "export CXX="
check "debug leaves host CXX to packages" not_contains .github/workflows/debug.yml "export CXX="
check "kmod release notes point at the target feed folder" contains scripts/kmod-publish.sh "kmod.tatalvpai.vip/\$target/\$version/packages.adb"
check "build does not publish kmod pages" not_contains .github/workflows/build-x86_64.yml "Publish kmod feed to Pages"
check "ota publish clones the api branch" contains scripts/ota-publish.sh "--branch api"
check "ota publish merges the existing index" contains scripts/ota-publish.sh "--merge"
check "api pages domain is fixed" contains scripts/ota-publish.sh "api.tatalvpai.vip"
check "pages workflow deploys the api branch" contains .github/workflows/pages.yml "ref: api"
pages_index_fixture() {
    local site="$tmp_dir/pages-site"
    mkdir -p "$site"
    echo '{}' >"$site/openwrt-25.12.json"
    echo css >"$site/browse.css"
    echo js >"$site/browse.js"
    : >"$site/.nojekyll"
    echo api.tatalvpai.vip >"$site/CNAME"
    echo ico >"$site/favicon.ico"
    python3 .github/pages/make_index.py "$site" api.tatalvpai.vip api \
        >/dev/null || return 1
    grep -Fq 'href="openwrt-25.12.json"' "$site/index.html" || return 1
    ! grep -Fq 'href="browse.css"' "$site/index.html" || return 1
    ! grep -Fq 'href="browse.js"' "$site/index.html" || return 1
    ! grep -Fq 'href=".nojekyll"' "$site/index.html" || return 1
    ! grep -Fq 'href="CNAME"' "$site/index.html" || return 1
    ! grep -Fq 'href="favicon.ico"' "$site/index.html" || return 1
    grep -Fq '<style>' "$site/index.html" || return 1
    grep -Fq '<script>' "$site/index.html" || return 1
    grep -Fq 'href="/favicon.ico"' "$site/index.html"
}
check "pages index hides listing assets but inlines css and js" pages_index_fixture
check "api site does not copy listing css" not_contains scripts/ota-publish.sh "pages/browse.css"
check "api site does not copy listing js" not_contains scripts/ota-publish.sh "pages/browse.js"
check "api site drops stale listing assets" contains scripts/ota-publish.sh "rm -f \"\$site/browse.css\" \"\$site/browse.js\""
check "kmod published check targets openwrt_core" contains scripts/kmod-published.sh "MinimaxFlora/openwrt_core"
check "build dispatches sync to openwrt_core" contains .github/workflows/build-x86_64.yml "repository: MinimaxFlora/openwrt_core"
check "dispatch event type is sync" contains .github/workflows/build-x86_64.yml "event-type: sync"
check "dispatch uses the workflow token secret" contains .github/workflows/build-x86_64.yml "secrets.WORKFLOW_TOKEN"
check "firmware overlay presets kmod feed" contains files/etc/uci-defaults/99-custom.sh "kmod.tatalvpai.vip"
check "first boot maps x86 target to kmod folder" contains files/etc/uci-defaults/99-custom.sh "x86/64) kmod_target=x86_64"
check "first boot maps mediatek target to kmod folder" contains files/etc/uci-defaults/99-custom.sh "mediatek/filogic) kmod_target=mediatek_filogic"
check "first boot kmod feed uses target prefix" contains files/etc/uci-defaults/99-custom.sh "kmod.tatalvpai.vip/\$kmod_target/"
check "first boot ota url has no x86 guard" not_contains files/etc/uci-defaults/99-custom.sh "x86_64-only"
check "first boot enables flow offloading" contains files/etc/uci-defaults/99-custom.sh "firewall.@defaults[0].flow_offloading='1'"
check "mediatek first boot enables hardware offloading" contains files/etc/uci-defaults/99-custom.sh "firewall.@defaults[0].flow_offloading_hw='1'"
check "first boot distinguishes target" contains files/etc/uci-defaults/99-custom.sh "mediatek/* | qualcommax/*)"
check "first boot drops shortcut_fe check" not_contains files/etc/uci-defaults/99-custom.sh "shortcut_fe"
check "first boot defaults argon to light mode" contains files/etc/uci-defaults/99-custom.sh "argon.@global[0].mode='light'"
check "first boot only sets argon light mode" not_contains files/etc/uci-defaults/99-custom.sh "luci.main.mediaurlbase"
check "first boot drops brutal theme default" not_contains files/etc/uci-defaults/99-custom.sh "brutal"
check "first boot presets nikki routing" contains files/etc/uci-defaults/99-custom.sh "nikki.mixin.geoip_format='dat'"
check "clone script swaps in sbwml nginx" contains scripts/clone-extra-packages.sh "sbwml/feeds_packages_net_nginx"
check "config selects luci-nginx" contains config/x86_64.config "CONFIG_PACKAGE_luci-nginx=y"
check "config selects nginx zstd module" contains config/x86_64.config "CONFIG_PACKAGE_nginx-mod-zstd=y"
check "first boot configures nginx" contains files/etc/uci-defaults/99-custom.sh "nginx._lan.server_name='_lan'"
check "first boot presets ota index" contains files/etc/uci-defaults/99-custom.sh "https://api.tatalvpai.vip/openwrt-25.12.json"
check "ota index follows ZeroWrt schema" contains scripts/ota-index.py '"dist": "ZeroWrt"'
check "sysctl raises tcp syn backlog" contains files/etc/sysctl.d/10-default.conf "net.ipv4.tcp_max_syn_backlog=8192"
check "sysctl lowers vm swappiness" contains files/etc/sysctl.d/15-vm-swappiness.conf "vm.swappiness=5"
check "sysctl raises udp buffers" contains files/etc/sysctl.d/16-udp-buffer-size.conf "net.core.rmem_max=7500000"
check "root bashrc presets aliases" contains files/root/.bashrc "alias ll="
check "root bash profile sources bashrc" contains files/root/.bash_profile ".bashrc"
check "root bash profile clears login prompt" contains files/root/.bash_profile "cat /etc/banner"
check "clone script switches root to bash" contains scripts/clone-extra-packages.sh "s#/bin/ash#/bin/bash#g"
check "clone script moves ttyd menu to system" contains scripts/clone-extra-packages.sh "luci-app-ttyd/root/usr/share/luci/menu.d/luci-app-ttyd.json"
check "clone script silences ttyd logs" contains scripts/clone-extra-packages.sh "feeds/packages/utils/ttyd/files/ttyd.init"
check "prepare-config does not duplicate diffconfig symbols" not_contains scripts/prepare-config.sh "CONFIG_DEVEL=y"
check "config selects quickfile" contains config/x86_64.config "CONFIG_PACKAGE_luci-app-quickfile=y"
check "feed key has a single source" contains build.sh "cp .github/keys/key-build.pem"

kmod_published_fixture() {
    local bin="$tmp_dir/fakebin2"
    mkdir -p "$bin"
    cat >"$bin/gh" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$FAKE_GH_ARGS"
if [[ "$FAKE_GH_RESULT" == "ok" ]]; then
    exit 0
elif [[ "$FAKE_GH_RESULT" == "missing" ]]; then
    echo "gh: Not Found (HTTP 404)" >&2
    exit 1
else
    echo "gh: Bad credentials (HTTP 401)" >&2
    exit 1
fi
EOF
    chmod +x "$bin/gh"
    local out="$tmp_dir/kmod-published-out"
    local args="$tmp_dir/kmod-published-args"
    : >"$out"
    : >"$args"
    PATH="$bin:$PATH" FAKE_GH_RESULT=ok FAKE_GH_ARGS="$args" GH_TOKEN=test-token \
        GITHUB_REPOSITORY=MinimaxFlora/OpenWrt-Action GITHUB_OUTPUT="$out" \
        bash scripts/kmod-published.sh mediatek_filogic "7.4~abc123-r1" >/dev/null || return 1
    grep -qx "published=true" "$out" || return 1
    # The check path carries the target prefix, so the same vermagic
    # published for x86_64 cannot mask a missing mediatek folder.
    grep -Fq "contents/mediatek_filogic/7.4~abc123-r1/packages.adb?ref=kmod" "$args" || return 1
    : >"$out"
    : >"$args"
    PATH="$bin:$PATH" FAKE_GH_RESULT=missing FAKE_GH_ARGS="$args" GH_TOKEN=test-token \
        GITHUB_REPOSITORY=MinimaxFlora/OpenWrt-Action GITHUB_OUTPUT="$out" \
        bash scripts/kmod-published.sh x86_64 "7.4~abc123-r1" >/dev/null || return 1
    grep -qx "published=false" "$out" || return 1
    grep -Fq "contents/x86_64/7.4~abc123-r1/packages.adb?ref=kmod" "$args" || return 1
    ! PATH="$bin:$PATH" FAKE_GH_RESULT=auth FAKE_GH_ARGS="$args" GH_TOKEN=test-token \
        GITHUB_REPOSITORY=MinimaxFlora/OpenWrt-Action \
        bash scripts/kmod-published.sh x86_64 "7.4~abc123-r1" >/dev/null 2>&1 || return 1
    ! PATH="$bin:$PATH" FAKE_GH_RESULT=ok FAKE_GH_ARGS="$args" GH_TOKEN=test-token \
        GITHUB_REPOSITORY=MinimaxFlora/OpenWrt-Action \
        bash scripts/kmod-published.sh x86_64 "../evil" >/dev/null 2>&1 || return 1
    ! PATH="$bin:$PATH" FAKE_GH_RESULT=ok FAKE_GH_ARGS="$args" GH_TOKEN=test-token \
        GITHUB_REPOSITORY=MinimaxFlora/OpenWrt-Action \
        bash scripts/kmod-published.sh "../evil" "7.4~abc123-r1" >/dev/null 2>&1
}
check "kmod-published checks the target-prefixed folder" kmod_published_fixture

# Fake gh release store: one shared kmod-snapshot directory of assets.
kmod_publish_fixture() {
    local bin="$tmp_dir/fakebin3"
    local store="$tmp_dir/kmod-release-store"
    local log="$tmp_dir/kmod-publish-log"
    local work="$tmp_dir/kmod-publish-work"
    mkdir -p "$bin" "$work"
    : >"$log"
    cat >"$bin/gh" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$FAKE_GH_LOG"
[[ "$1" == "release" ]] || exit 99
cmd="$2"
shift 2
tag="$1"
shift
dir=""
notes=""
files=()
while [[ $# -gt 0 ]]; do
    case "$1" in
    --repo | --title | --json)
        shift 2
        ;;
    --dir)
        dir="$2"
        shift 2
        ;;
    --notes)
        notes="$2"
        shift 2
        ;;
    --clobber)
        shift
        ;;
    *)
        files+=("$1")
        shift
        ;;
    esac
done
release_dir="$FAKE_RELEASE_STORE/$tag"
case "$cmd" in
view)
    if [[ -d "$release_dir" ]]; then
        echo "{\"tagName\":\"$tag\"}"
    else
        echo "release not found" >&2
        exit 1
    fi
    ;;
create)
    if [[ -d "$release_dir" ]]; then
        echo "a release with the same tag name already exists" >&2
        exit 1
    fi
    mkdir -p "$release_dir"
    if [[ -n "${FAKE_CREATE_RACE:-}" && ! -e "$FAKE_RELEASE_STORE/.raced" ]]; then
        # The other target won the create race with its own archive.
        touch "$FAKE_RELEASE_STORE/.raced"
        echo race >"$release_dir/x86_64-7.4-11111111111111111111111111111111-r1.tar.gz"
        echo "a release with the same tag name already exists" >&2
        exit 1
    fi
    for f in "${files[@]}"; do cp "$f" "$release_dir/"; done
    printf '%s' "$notes" >"$release_dir/.notes"
    ;;
upload)
    [[ -d "$release_dir" ]] || exit 1
    for f in "${files[@]}"; do cp "$f" "$release_dir/"; done
    ;;
download)
    [[ -d "$release_dir" ]] || exit 1
    mkdir -p "$dir"
    for f in "$release_dir"/*; do cp "$f" "$dir/"; done
    ;;
edit)
    [[ -d "$release_dir" ]] || exit 1
    printf '%s' "$notes" >"$release_dir/.notes"
    ;;
*)
    echo "unexpected gh release command: $cmd" >&2
    exit 99
    ;;
esac
EOF
    chmod +x "$bin/gh"
    local x86_old="x86_64-7.4-aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa-r1.tar.gz"
    local x86_new="x86_64-7.4-cccccccccccccccccccccccccccccccc-r1.tar.gz"
    local mtk="mediatek_filogic-7.4-bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb-r1.tar.gz"
    echo x86-old >"$work/$x86_old"
    echo x86-new >"$work/$x86_new"
    echo mtk-v1 >"$work/$mtk"
    publish() {
        PATH="$bin:$PATH" FAKE_GH_LOG="$log" FAKE_RELEASE_STORE="$store" \
            GH_TOKEN=test-token \
            GITHUB_REPOSITORY=MinimaxFlora/OpenWrt-Action \
            KMOD_TAG=kmod-snapshot KMOD_ARCHIVE="$work/$2" \
            KMOD_VERSION="$3" SOURCE_SHA=deadbeef \
            bash scripts/kmod-publish.sh "$1" >/dev/null
    }
    sums_ok() {
        (cd "$store/kmod-snapshot" && sha256sum -c --quiet sha256sums)
    }
    # First publish creates the shared release.
    publish x86_64 "$x86_old" "7.4~aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa-r1" || return 1
    test -f "$store/kmod-snapshot/$x86_old" || return 1
    sums_ok || return 1
    grep -Fq "kmod.tatalvpai.vip/x86_64/7.4~aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa-r1/packages.adb" \
        "$store/kmod-snapshot/.notes" || return 1
    # Mediatek appends to the tag x86_64 already created; it must not
    # be blocked, and the x86_64 archive must survive.
    publish mediatek_filogic "$mtk" "7.4~bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb-r1" || return 1
    test -f "$store/kmod-snapshot/$x86_old" || return 1
    test -f "$store/kmod-snapshot/$mtk" || return 1
    grep -qx ".*  $x86_old" "$store/kmod-snapshot/sha256sums" || return 1
    grep -qx ".*  $mtk" "$store/kmod-snapshot/sha256sums" || return 1
    sums_ok || return 1
    grep -Fq "kmod.tatalvpai.vip/mediatek_filogic/7.4~bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb-r1/packages.adb" \
        "$store/kmod-snapshot/.notes" || return 1
    # A new kernel only adds its archive; old vermagic assets stay.
    publish x86_64 "$x86_new" "7.4~cccccccccccccccccccccccccccccccc-r1" || return 1
    test -f "$store/kmod-snapshot/$x86_old" || return 1
    test -f "$store/kmod-snapshot/$x86_new" || return 1
    test -f "$store/kmod-snapshot/$mtk" || return 1
    [[ "$(wc -l <"$store/kmod-snapshot/sha256sums")" -eq 3 ]] || return 1
    sums_ok || return 1
    # Republishing the same name replaces only that asset.
    echo mtk-v2 >"$work/$mtk"
    publish mediatek_filogic "$mtk" "7.4~bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb-r1" || return 1
    grep -qx "mtk-v2" "$store/kmod-snapshot/$mtk" || return 1
    grep -qx "x86-old" "$store/kmod-snapshot/$x86_old" || return 1
    sums_ok || return 1
    # Nothing was ever deleted, and appends used --clobber.
    ! grep -q "release delete" "$log" || return 1
    grep -q "release upload kmod-snapshot .* --clobber" "$log" || return 1
    # A create race against the other target falls back to appending.
    local race_store="$tmp_dir/kmod-release-race"
    PATH="$bin:$PATH" FAKE_GH_LOG="$log" FAKE_RELEASE_STORE="$race_store" \
        FAKE_CREATE_RACE=1 GH_TOKEN=test-token \
        GITHUB_REPOSITORY=MinimaxFlora/OpenWrt-Action \
        KMOD_TAG=kmod-snapshot KMOD_ARCHIVE="$work/$mtk" \
        KMOD_VERSION="7.4~bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb-r1" \
        bash scripts/kmod-publish.sh mediatek_filogic >/dev/null || return 1
    test -f "$race_store/kmod-snapshot/$mtk" || return 1
    test -f "$race_store/kmod-snapshot/x86_64-7.4-11111111111111111111111111111111-r1.tar.gz" || return 1
    (cd "$race_store/kmod-snapshot" && sha256sum -c --quiet sha256sums)
}
check "kmod-publish appends to the shared release, never deletes" kmod_publish_fixture

no_independent_kmod_tag() {
    ! grep -rIn --exclude-dir=.git --exclude=run.sh "kmod-mediatek" . >/dev/null 2>&1
}
check "no independent mediatek kmod tag remains" no_independent_kmod_tag

debug_resolve_fixture() {
    local src="$tmp_dir/debug-src"
    mkdir -p "$src/package/feeds/packages/gn" \
        "$src/package/feeds/luci/luci-app-homeproxy" \
        "$src/package/nikki/luci-app-nikki" \
        "$src/package/feeds/packages/quickfile"
    touch "$src/package/feeds/packages/gn/Makefile" \
        "$src/package/feeds/luci/luci-app-homeproxy/Makefile" \
        "$src/package/nikki/luci-app-nikki/Makefile" \
        "$src/package/feeds/packages/quickfile/Makefile"
    [[ "$(bash scripts/debug-resolve.sh "$src" gn host-compile)" == "package/feeds/packages/gn/host/compile" ]] || return 1
    [[ "$(bash scripts/debug-resolve.sh "$src" luci-app-homeproxy compile)" == "package/feeds/luci/luci-app-homeproxy/compile" ]] || return 1
    [[ "$(bash scripts/debug-resolve.sh "$src" package/feeds/packages/gn/host/compile host-compile)" == "package/feeds/packages/gn/host/compile" ]] || return 1
    [[ "$(bash scripts/debug-resolve.sh "$src" package/feeds/packages/gn/host/clean host-compile)" == "package/feeds/packages/gn/host/compile" ]] || return 1
    [[ "$(bash scripts/debug-resolve.sh "$src" quickfile compile)" == "package/feeds/packages/quickfile/compile" ]] || return 1
    [[ "$(bash scripts/debug-resolve.sh "$src" feeds/packages/quickfile compile)" == "package/feeds/packages/quickfile/compile" ]] || return 1
    [[ "$(bash scripts/debug-resolve.sh "$src" feeds/packages/net/quickfile compile)" == "package/feeds/packages/quickfile/compile" ]] || return 1
    [[ "$(bash scripts/debug-resolve.sh "$src" package/feeds/packages/quickfile/compile compile)" == "package/feeds/packages/quickfile/compile" ]] || return 1
    ! bash scripts/debug-resolve.sh "$src" missing-pkg compile >/dev/null 2>&1 || return 1
    ! bash scripts/debug-resolve.sh "$src" 'gn;rm' compile >/dev/null 2>&1
}
check "debug-resolve maps names and paths to make targets" debug_resolve_fixture
check "build restores mtimes after extra packages" \
    line_before build.sh "clone-extra-packages.sh" "restore-mtime.py"
check "build restores mtimes before cache restore" \
    line_before build.sh "restore-mtime.py" "cache-restore.sh"

restore_mtime_fixture() {
    local src="$tmp_dir/mtime-src"
    local main_ts=1700000000 feed_ts=1700001000
    local nginx_ts=1700002000 nikki_ts=1700003000
    commit_at() {
        local dir="$1" ts="$2"
        shift 2
        git -C "$dir" init -q
        git -C "$dir" add "$@"
        GIT_AUTHOR_DATE="@$ts +0000" GIT_COMMITTER_DATE="@$ts +0000" \
            git -C "$dir" -c user.name=test -c user.email=test@test \
            commit -qm init
    }
    mtime_of() {
        python3 -c 'import os,sys; print(int(os.lstat(sys.argv[1]).st_mtime))' "$1"
    }
    mkdir -p "$src/tools/foo" "$src/package/base-files/files/etc" \
        "$src/feeds/packages/net/nginx" "$src/feeds/packages/net/uwsgi" \
        "$src/package/nikki" "$src/package/feeds/packages" "$src/build_dir"
    echo tool >"$src/tools/foo/Makefile"
    echo root >"$src/package/base-files/files/etc/passwd"
    echo old >"$src/feeds/packages/net/nginx/Makefile"
    echo gone >"$src/feeds/packages/net/nginx/old-only"
    echo uwsgi >"$src/feeds/packages/net/uwsgi/Makefile"
    echo nikki >"$src/package/nikki/Makefile"
    echo junk >"$src/build_dir/junk"
    commit_at "$src/feeds/packages" "$feed_ts" -A
    # The nginx swap: outer feed still tracks paths the nested repo owns.
    rm -rf "$src/feeds/packages/net/nginx"
    mkdir -p "$src/feeds/packages/net/nginx"
    echo new >"$src/feeds/packages/net/nginx/Makefile"
    commit_at "$src/feeds/packages/net/nginx" "$nginx_ts" -A
    commit_at "$src/package/nikki" "$nikki_ts" -A
    commit_at "$src" "$main_ts" tools
    commit_at "$src" "$((main_ts + 500))" package/base-files
    # Post-clone edits and checkout times must not survive the restore.
    echo edited >>"$src/package/base-files/files/etc/passwd"
    touch "$src/tools/foo/Makefile"
    touch -d @1600000000 "$src/build_dir/junk"
    ln -s ../../../feeds/packages/net/nginx \
        "$src/package/feeds/packages/nginx"
    python3 scripts/restore-mtime.py "$src" >/dev/null || return 1
    [[ "$(mtime_of "$src/tools/foo/Makefile")" == "$main_ts" ]] || return 1
    [[ "$(mtime_of "$src/tools")" == "$main_ts" ]] || return 1
    [[ "$(mtime_of "$src/package/base-files/files/etc/passwd")" == "$((main_ts + 500))" ]] || return 1
    [[ "$(mtime_of "$src/feeds/packages/net/uwsgi/Makefile")" == "$feed_ts" ]] || return 1
    [[ "$(mtime_of "$src/feeds/packages/net/nginx/Makefile")" == "$nginx_ts" ]] || return 1
    [[ ! -e "$src/feeds/packages/net/nginx/old-only" ]] || return 1
    [[ "$(mtime_of "$src/package/nikki/Makefile")" == "$nikki_ts" ]] || return 1
    [[ "$(mtime_of "$src/package/feeds/packages/nginx")" == "$nginx_ts" ]] || return 1
    [[ "$(mtime_of "$src/build_dir/junk")" == "1600000000" ]] || return 1
    # A second checkout at a different wall-clock time hashes identically.
    local hash1 hash2
    hash1="$(cd "$src" && find tools -printf '%p %T@\n' | LC_ALL=C sort | sha256sum)"
    find "$src/tools" -exec touch {} +
    python3 scripts/restore-mtime.py "$src" >/dev/null || return 1
    hash2="$(cd "$src" && find tools -printf '%p %T@\n' | LC_ALL=C sort | sha256sum)"
    [[ "$hash1" == "$hash2" ]]
}
check "restore-mtime restores per-file commit times" restore_mtime_fixture

# Both qualcommax variants share one tag: publishing appends, clobbers
# only same-named assets, and merges sha256sums entries.
release_publish_fixture() {
    local root bin store upload log
    root="$(mktemp -d)"
    bin="$root/bin"
    store="$root/store"
    upload="$root/upload"
    log="$root/gh.log"
    mkdir -p "$bin" "$store" "$upload"
    echo "other variant firmware" >"$store/other-sysupgrade.bin"
    (cd "$store" && sha256sum other-sysupgrade.bin >sha256sums)
    echo "this variant firmware" >"$upload/this-sysupgrade.bin"
    (cd "$upload" && sha256sum this-sysupgrade.bin >sha256sums)
    echo notes >"$root/notes.md"
    cat >"$bin/gh" <<'MOCK'
#!/usr/bin/env bash
echo "$*" >>"$GH_LOG"
if [[ "$1 $2" == "release view" ]]; then
    echo '{"tagName":"qualcommax_ipq60xx"}'
elif [[ "$1 $2" == "release download" ]]; then
    while [[ $# -gt 0 ]]; do
        if [[ "$1" == "--dir" ]]; then dir="$2"; fi
        shift
    done
    cp "$GH_STORE/sha256sums" "$dir/sha256sums"
elif [[ "$1 $2" == "release upload" ]]; then
    shift 3
    for f in "$@"; do
        [[ "$f" == --* || "$f" == "$GH_REPO" ]] && continue
        cp "$f" "$GH_STORE/"
    done
elif [[ "$1 $2" == "release edit" ]]; then
    :
else
    echo "unexpected gh call: $*" >&2
    exit 1
fi
MOCK
    chmod +x "$bin/gh"
    GH_LOG="$log" GH_STORE="$store" GH_REPO="o/r" GH_TOKEN=t \
        GITHUB_REPOSITORY=o/r PATH="$bin:$PATH" \
        bash scripts/release-publish.sh qualcommax_ipq60xx \
        "$upload" "$root/notes.md" >/dev/null || return 1
    [[ -f "$store/other-sysupgrade.bin" ]] || return 1
    [[ -f "$store/this-sysupgrade.bin" ]] || return 1
    grep -q 'other-sysupgrade.bin' "$store/sha256sums" || return 1
    grep -q 'this-sysupgrade.bin' "$store/sha256sums" || return 1
    ! grep -q 'release delete' "$log" || return 1
    grep -q -- '--clobber' "$log" || return 1
    rm -rf "$root"
}
check "qualcommax release publish appends and merges checksums" release_publish_fixture
check "qualcommax workflow never deletes shared release" not_contains .github/workflows/build-qualcommax.yml "gh release delete"

echo
echo "$pass passed, $fail failed"
[[ "$fail" -eq 0 ]]
