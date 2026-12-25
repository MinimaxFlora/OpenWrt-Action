#!/bin/sh
# First-boot defaults adapted from sbwml/default-settings; runs once.

distfeeds=/etc/apk/repositories.d/distfeeds.list

# kmod feed: the folder name is the exact kernel version.
sed -i '/targets/d' "$distfeeds"
echo "https://kmod.tatalvpai.vip/$(grep kernel /etc/apk/world | awk -F= '{print $2}')/packages.adb" >>"$distfeeds"

# extra packages
if [ -f "$distfeeds" ]; then
    echo "https://opkg.tatalvpai.vip/openwrt-25.12/$(cat /etc/apk/arch)/packages.adb" >>"$distfeeds"
    echo "https://package.tatalvpai.vip/openwrt-25.12/$(cat /etc/apk/arch)/packages.adb" >>"$distfeeds"
fi

# firewall software offloading
uci set firewall.@defaults[0].flow_offloading='1'
uci commit firewall

# argon light mode
uci set argon.@global[0].mode='light'
uci commit argon

# nikki routing
uci set nikki.mixin.geoip_format='dat'
uci set nikki.mixin.geodata_loader='standard'
uci set nikki.mixin.geosite_url='https://testingcf.jsdelivr.net/gh/Loyalsoldier/v2ray-rules-dat@release/geosite.dat'
uci set nikki.mixin.geoip_dat_url='https://testingcf.jsdelivr.net/gh/Loyalsoldier/v2ray-rules-dat@release/geoip.dat'
uci set nikki.mixin.geox_auto_update='1'
uci set nikki.mixin.geox_update_interval='24'
uci set nikki.mixin.api_secret='1234567890'
uci set nikki.@authentication[0].username='zerowrt'
uci set nikki.@authentication[0].password='1234567890'
uci set nikki.mixin.tun_device='zerowrt'
uci commit nikki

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

# nginx
uci set nginx.global.uci_enable='true'
uci del nginx._lan
uci del nginx._redirect2ssl
uci add nginx server
uci rename nginx.@server[0]='_lan'
uci set nginx._lan.server_name='_lan'
uci add_list nginx._lan.listen='80 default_server'
uci add_list nginx._lan.listen='[::]:80 default_server'
#uci add_list nginx._lan.include='restrict_locally'
uci add_list nginx._lan.include='conf.d/*.locations'
uci set nginx._lan.access_log='off; # logd openwrt'
uci commit nginx
service nginx restart

# ota index: never clobber a user-configured api_url on upgrade.
[ -n "$(uci -q get ota.config.api_url)" ] ||
    uci -q set ota.config.api_url='https://api.tatalvpai.vip/openwrt-25.12.json'
uci -q commit ota

exit 0
