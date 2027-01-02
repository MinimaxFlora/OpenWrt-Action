#!/bin/sh
# First-boot defaults adapted from sbwml/default-settings; runs once.

distfeeds=/etc/apk/repositories.d/distfeeds.list
target=$(sed -n "s/^DISTRIB_TARGET='\(.*\)'/\1/p" /etc/openwrt_release)

# Signed kmods live under <target>/<kernel-version> on the feed site;
# map DISTRIB_TARGET to that prefix so each target gets its own folder.
# The build bakes the exact kmod folder (the 6m variant shares
# DISTRIB_TARGET with the standard one); old firmware falls back.
kmod_target=
if [ -f /etc/zerowrt-kmod-target ]; then
    case "$(cat /etc/zerowrt-kmod-target)" in
    x86_64 | mediatek_filogic | qualcommax_ipq60xx_6m | qualcommax_ipq60xx)
        kmod_target=$(cat /etc/zerowrt-kmod-target)
        ;;
    esac
fi
if [ -z "$kmod_target" ]; then
    case "$target" in
    x86/64) kmod_target=x86_64 ;;
    mediatek/filogic) kmod_target=mediatek_filogic ;;
    qualcommax/ipq60xx) kmod_target=qualcommax_ipq60xx ;;
    esac
fi
sed -i '/targets/d' "$distfeeds"
{
    [ -z "$kmod_target" ] ||
        echo "https://kmod.tatalvpai.vip/$kmod_target/$(grep '^kernel=' /etc/apk/world | awk -F= '{print $2}')/packages.adb"
    # extra packages
    echo "https://opkg.tatalvpai.vip/openwrt-25.12/$(cat /etc/apk/arch)/packages.adb"
    echo "https://package.tatalvpai.vip/openwrt-25.12/$(cat /etc/apk/arch)/packages.adb"
} >>"$distfeeds"

# Mediatek PPE/WED and Qualcommax PPE need hardware offloading; x86 has none.
uci set firewall.@defaults[0].flow_offloading='1'
case "$target" in
mediatek/* | qualcommax/*)
    uci set firewall.@defaults[0].flow_offloading_hw='1'
    ;;
esac
uci commit firewall

# argon light mode
if [ -f /etc/config/argon ]; then
    uci set argon.@global[0].mode='light'
    uci commit argon
fi

# nikki routing
if [ -f /etc/config/nikki ]; then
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
    # Drop nikki's init flag so its defaults script cannot randomize the secrets above.
    uci -q del nikki.config.init
    uci commit nikki
fi

# timezone
uci set system.@system[0].timezone='CST-8'
uci set system.@system[0].zonename='Asia/Shanghai'

# log level
uci set system.@system[0].conloglevel='1'
uci set system.@system[0].cronloglevel='9'

# zram
mem_total=$(grep MemTotal /proc/meminfo | awk '{print $2}')
zram_size=$(awk "BEGIN {print int($mem_total*0.25/1024)}")
uci set system.@system[0].zram_size_mb="$zram_size"
uci set system.@system[0].zram_comp_algo='lz4'
uci commit system

# docker mirror
if [ -f /etc/config/dockerd ] && ! grep -q daocloud.io /etc/config/dockerd; then
    uci add_list dockerd.globals.registry_mirrors="https://docker.m.daocloud.io"
    uci commit dockerd
fi

# diagnostics
if [ -f /etc/config/luci ] && [ "$(uci -q get luci.diag.ping)" != "www.qq.com" ]; then
    uci set luci.diag.dns='www.qq.com'
    uci set luci.diag.ping='www.qq.com'
    uci set luci.diag.route='www.qq.com'
    uci commit luci
fi

# uhttpd 60s default kills slow LuCI package installs; match nginx 300s.
if [ -f /etc/config/uhttpd ]; then
    uci set uhttpd.main.script_timeout='300'
    uci commit uhttpd
fi

# nginx (x86 only; mediatek/qualcommax serve LuCI via uhttpd)
if [ -f /etc/config/nginx ]; then
    uci set nginx.global.uci_enable='true'
    uci del nginx._lan
    uci del nginx._redirect2ssl
    uci add nginx server
    uci rename nginx.@server[0]='_lan'
    uci set nginx._lan.server_name='_lan'
    uci add_list nginx._lan.listen='80 default_server'
    uci add_list nginx._lan.listen='[::]:80 default_server'
    uci add_list nginx._lan.include='conf.d/*.locations'
    uci set nginx._lan.access_log='off; # logd openwrt'
    uci commit nginx
    service nginx restart
fi

# Both targets share one OTA index; never clobber a user-configured api_url.
if [ -f /etc/config/ota ]; then
    [ -n "$(uci -q get ota.config.api_url)" ] ||
        uci -q set ota.config.api_url='https://api.tatalvpai.vip/openwrt-25.12.json'
    uci -q commit ota
fi

# OpenSSH refuses root password login by default, unlike dropbear.
if [ -f /etc/ssh/sshd_config ] && ! grep -q '^PermitRootLogin' /etc/ssh/sshd_config; then
    echo 'PermitRootLogin yes' >>/etc/ssh/sshd_config
fi

exit 0
