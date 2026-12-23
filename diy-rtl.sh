#!/bin/bash
#
# https://github.com/P3TERX/Actions-OpenWrt
# File name: diy-rtl.sh (workflow 中 DIY_P1_SH 实际执行的脚本)
# Description: OpenWrt DIY script part 1 (Before Update feeds)
#
# Copyright (c) 2019-2024 P3TERX <https://p3terx.com>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.

set -e

# Uncomment a feed source
#sed -i 's/^#\(.*helloworld\)/\1/' feeds.conf.default

# Add a feed source
echo 'src-git helloworld https://github.com/fw876/helloworld' >>feeds.conf.default
#echo 'src-git passwall https://github.com/xiaorouji/openwrt-passwall' >>feeds.conf.default

# Add Vantage 全套（anothaDev 官方仓库根目录含 6 个子包目录，不能直接 clone 到 package/ 下，
# 否则 Makefile 深两层、OpenWrt 的 package 扫描找不到；需稀疏克隆后把 6 个包拷进 package/custom）
VANTAGE_PKGS="luci-theme-vantage luci-app-vantage luci-app-vantage-aps luci-app-vantage-traffic luci-app-vantage-tailscale luci-app-vantage-updater"
VT_TMP="$(mktemp -d)/vantage"
git clone --depth 1 --filter=blob:none --sparse -b main https://github.com/anothaDev/luci-theme-vantage.git "$VT_TMP"
git -C "$VT_TMP" sparse-checkout set $VANTAGE_PKGS
mkdir -p package/custom
for p in $VANTAGE_PKGS; do
  [ -f "$VT_TMP/$p/Makefile" ] || { echo "::error::Vantage 源码结构变化，缺少 $p/Makefile"; exit 1; }
  rm -rf "package/custom/$p"
  cp -r "$VT_TMP/$p" "package/custom/$p"
done
rm -rf "$VT_TMP"

# Add luci-app-openclash（对齐 Actions-OpenWrt-RTL9617C；依赖 Ruby，已在 RTL9617c.config 启用）
git clone --depth=1 https://github.com/vernesong/OpenClash package/custom/OpenClash
if [ ! -d package/custom/OpenClash/luci-app-openclash ]; then
  echo "::error::OpenClash 源码结构变化：找不到 luci-app-openclash 目录"
  exit 1
fi
rm -rf package/custom/luci-app-openclash
mv package/custom/OpenClash/luci-app-openclash package/custom/luci-app-openclash
rm -rf package/custom/OpenClash

for d in package/custom/luci-theme-vantage package/custom/luci-app-vantage package/custom/luci-app-openclash; do
  if [ ! -f "$d/Makefile" ]; then
    echo "::error::第三方源码缺失 Makefile: $d"
    exit 1
  fi
done
echo "✅ diy-rtl.sh: helloworld feed + Vantage 全套 + OpenClash 已就绪"
