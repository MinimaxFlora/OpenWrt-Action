#!/usr/bin/env bash
# Packages outside the zerowrt feeds are swapped in at build time so the
# feed repositories stay untouched; adapted from sbwml/r4s_build_script.
set -euo pipefail

openwrt_dir="${1:-openwrt}"
target="${2:-}"
mirror="https://init.cooluc.com"

# Nikki stays out of the zerowrt feeds, so clone it at build time.
# Blobless: restore-mtime.py needs history, not historical blobs.
git clone --single-branch --filter=blob:none --branch main \
    https://github.com/nikkinikki-org/OpenWrt-nikki.git \
    "$openwrt_dir/package/nikki"

if [ "$target" = "x86_64" ]; then
    # nginx: sbwml fork (newer, carries the zstd module upstream lacks).
    rm -rf "$openwrt_dir/feeds/packages/net/nginx"
    git clone --single-branch --filter=blob:none --branch openwrt-25.12 \
        https://github.com/sbwml/feeds_packages_net_nginx.git \
        "$openwrt_dir/feeds/packages/net/nginx"
    sed -i 's/procd_set_param stdout 1/procd_set_param stdout 0/g;s/procd_set_param stderr 1/procd_set_param stderr 0/g' \
        "$openwrt_dir/feeds/packages/net/nginx/files/nginx.init"

    # nginx ubus: LuCI fires many parallel requests, the default 2 is too few.
    sed -i 's/ubus_parallel_req 2/ubus_parallel_req 6/g' \
        "$openwrt_dir/feeds/packages/net/nginx/files-luci-support/60_nginx-luci-support"
    grep -q 'ubus_script_timeout' \
        "$openwrt_dir/feeds/packages/net/nginx/files-luci-support/60_nginx-luci-support" ||
        sed -i '/ubus_parallel_req/a\        ubus_script_timeout 300;' \
            "$openwrt_dir/feeds/packages/net/nginx/files-luci-support/60_nginx-luci-support"

    # nginx config from the sbwml mirror; fail loud instead of shipping empty files.
    curl -fsSL "$mirror/openwrt/nginx/luci.locations" \
        >"$openwrt_dir/feeds/packages/net/nginx/files-luci-support/luci.locations"
    curl -fsSL "$mirror/openwrt/nginx/uci.conf.template" \
        >"$openwrt_dir/feeds/packages/net/nginx-util/files/uci.conf.template"
    sed -i '/\/etc\/nginx\/uci.conf.template/d' \
        "$openwrt_dir/feeds/packages/net/nginx-util/Makefile"

    # LuCI collections serve through nginx, so uhttpd leaves the dependency
    # chain. Current luci-light lists one dependency per line; the sbwml
    # inline patterns (+uhttpd / +luci ) match nothing in this feed.
    sed -i 's/^\t+uhttpd \\$/\t+luci-nginx/' \
        "$openwrt_dir/feeds/luci/collections/luci-light/Makefile"
    sed -i '/^\t+uhttpd-mod-ubus$/d' \
        "$openwrt_dir/feeds/luci/collections/luci-light/Makefile"
    sed -i 's/+uhttpd +uhttpd-mod-ubus /+luci-nginx /g' \
        "$openwrt_dir/feeds/packages/net/wg-installer/Makefile"

fi

# uwsgi: longer timeouts and more workers for slow LuCI pages.
for ini in "$openwrt_dir"/feeds/packages/net/uwsgi/files-luci-support/luci-*.ini; do
    grep -q '^cgi-timeout' "$ini" || sed -i '$a cgi-timeout = 600' "$ini"
done
sed -i '/^limit-as/c\limit-as = 5000' \
    "$openwrt_dir/feeds/packages/net/uwsgi/files-luci-support/luci-webui.ini"
sed -i "s/procd_set_param stderr 1/procd_set_param stderr 0/g" \
    "$openwrt_dir/feeds/packages/net/uwsgi/files/uwsgi.init"
sed -i 's/^threads = 1/threads = 2/g' \
    "$openwrt_dir/feeds/packages/net/uwsgi/files-luci-support/luci-webui.ini"
sed -i 's/^processes = 3/processes = 4/g' \
    "$openwrt_dir/feeds/packages/net/uwsgi/files-luci-support/luci-webui.ini"
sed -i 's/^cheaper = 1/cheaper = 2/g' \
    "$openwrt_dir/feeds/packages/net/uwsgi/files-luci-support/luci-webui.ini"
sed -i 's/^cheaper-initial = 1/cheaper-initial = 2/g' \
    "$openwrt_dir/feeds/packages/net/uwsgi/files-luci-support/luci-webui.ini"

# rpcd: match the uwsgi timeout so slow calls are not cut at 30s.
sed -i 's/option timeout 30/option timeout 60/g' \
    "$openwrt_dir/package/system/rpcd/files/rpcd.config"
sed -i 's#20) \* 1000#60) * 1000#g' \
    "$openwrt_dir/feeds/luci/modules/luci-base/htdocs/luci-static/resources/rpc.js"

# bash: root logs in with bash, colored prompt and /opt paths for docker.
profile="$openwrt_dir/package/base-files/files/etc/profile"
passwd="$openwrt_dir/package/base-files/files/etc/passwd"
sed -i 's#\\u@\\h:\\w\\\$#\\[\\e[32;1m\\][\\u@\\h\\[\\e[0m\\] \\[\\033[01;34m\\]\\W\\[\\033[00m\\]\\[\\e[32;1m\\]]\\[\\e[0m\\]\\$#g' \
    "$profile"
grep -q '/opt/bin' "$profile" ||
    sed -ri 's/(export PATH=")[^"]*/\1%PATH%:\/opt\/bin:\/opt\/sbin:\/opt\/usr\/bin:\/opt\/usr\/sbin/' \
        "$profile"
grep -q '^export TERM=' "$profile" ||
    sed -i '/^export ENV=/i export TERM=xterm-color' "$profile"
grep -q '^export HISTCONTROL=' "$profile" ||
    sed -i '\#^export ENV=/etc/shinit#a export HISTCONTROL=ignoredups' "$profile"
sed -i 's#/bin/ash#/bin/bash#g' "$passwd"

# TTYD: terminal belongs under System, and its log noise stays out of syslog.
sed -i 's/services/system/g' \
    "$openwrt_dir/feeds/luci/applications/luci-app-ttyd/root/usr/share/luci/menu.d/luci-app-ttyd.json"
sed -i '3 a\\t\t"order": 50,' \
    "$openwrt_dir/feeds/luci/applications/luci-app-ttyd/root/usr/share/luci/menu.d/luci-app-ttyd.json"
sed -i 's/procd_set_param stdout 1/procd_set_param stdout 0/g' \
    "$openwrt_dir/feeds/packages/utils/ttyd/files/ttyd.init"
sed -i 's/procd_set_param stderr 1/procd_set_param stderr 0/g' \
    "$openwrt_dir/feeds/packages/utils/ttyd/files/ttyd.init"
