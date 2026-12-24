#!/bin/sh
# First-boot defaults adapted from sbwml/default-settings; runs once.

# apk mirror
distfeeds=/etc/apk/repositories.d/distfeeds.list
sed -i 's,downloads.openwrt.org,mirror.sjtu.edu.cn/openwrt,g' "$distfeeds"

# kmod feed: the folder name is the exact kernel version.
sed -i '/targets/d' "$distfeeds"
echo "https://kmod.tatalvpai.vip/$(grep kernel /etc/apk/world | awk -F= '{print $2}')/packages.adb" >> "$distfeeds"

# extra packages
if [ -f "$distfeeds" ]; then
    echo "https://opkg.tatalvpai.vip/openwrt-25.12/$(cat /etc/apk/arch)/packages.adb" >> "$distfeeds"
    echo "https://package.tatalvpai.vip/openwrt-25.12/$(cat /etc/apk/arch)/packages.adb" >> "$distfeeds"
fi

# theme
if [ -d "/www/luci-static/argon" ] && [ -z "$(uci -q get luci.main.pollinterval)" ]; then
    uci set luci.main.mediaurlbase='/luci-static/argon'
    uci set luci.main.pollinterval='3'
    uci commit luci
fi

# timezone
uci set system.@system[0].timezone='CST-8'
uci set system.@system[0].zonename='Asia/Shanghai'

# log level
uci set system.@system[0].conloglevel='1'
uci set system.@system[0].cronloglevel='9'
uci commit system

# zram
mem_total=$(grep MemTotal /proc/meminfo | awk '{print $2}')
zram_size=$(awk "BEGIN {print int($mem_total*0.25/1024)}")
uci set system.@system[0].zram_size_mb="$zram_size"
uci set system.@system[0].zram_comp_algo='lz4'
uci commit system

# docker mirror
if [ -f /etc/config/dockerd ] && [ "$(grep -c daocloud.io /etc/config/dockerd)" -eq '0' ]; then
    uci add_list dockerd.globals.registry_mirrors="https://docker.m.daocloud.io"
    uci commit dockerd
fi

# diagnostics
if [ "$(uci -q get luci.diag.ping)" != "www.qq.com" ]; then
    uci set luci.diag.dns='www.qq.com'
    uci set luci.diag.ping='www.qq.com'
    uci set luci.diag.route='www.qq.com'
    uci commit luci
fi

exit 0
