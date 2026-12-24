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
# ---------------------------------------------------------
# 修复 apk update 报错：注释掉官方 snapshots 上不存在的 feed 源（幂等）
# 上游 98-rtl9617c-apk-distfeeds 只注释 rtl9617c / video 两路 packages.adb，
# 但默认生成的 distfeeds.list 还含 targets/taurus/generic/packages.adb 以及
# rtl9617c_toys / fttr / fttr_core 等源（实测 404），会导致 apk update 报
# "wget exited with error 8"。这里补齐全部注释规则，与 files/ 内的 ZJU 镜像
# distfeeds.list 兼容（那 5 路通用源不会被误注释）。
# ---------------------------------------------------------
TARGET_DIR="target/linux/rtl9617c"
if [ -d "target/linux/taurus" ]; then
  TARGET_DIR="target/linux/taurus"
fi
DISTFEEDS_UCI="${TARGET_DIR}/base-files/etc/uci-defaults/98-rtl9617c-apk-distfeeds"
if [ -f "$DISTFEEDS_UCI" ]; then
  python3 - "$DISTFEEDS_UCI" <<'PY'
import sys
p = sys.argv[1]
content = r"""#!/bin/sh

distfeeds="/etc/apk/repositories.d/distfeeds.list"

if [ -f "$distfeeds" ]; then
	sed -i \
		-e 's|^\(http://.*/targets/rtl9617c/.*packages\.adb\)$|# \1|' \
		-e 's|^\(https://.*/targets/rtl9617c/.*packages\.adb\)$|# \1|' \
		-e 's|^\(http://.*/targets/taurus/.*packages\.adb\)$|# \1|' \
		-e 's|^\(https://.*/targets/taurus/.*packages\.adb\)$|# \1|' \
		-e 's|^\(http://.*/packages/[^/]*/rtl9617c/packages\.adb\)$|# \1|' \
		-e 's|^\(https://.*/packages/[^/]*/rtl9617c/packages\.adb\)$|# \1|' \
		-e 's|^\(http://.*/packages/[^/]*/rtl9617c_toys/packages\.adb\)$|# \1|' \
		-e 's|^\(https://.*/packages/[^/]*/rtl9617c_toys/packages\.adb\)$|# \1|' \
		-e 's|^\(http://.*/packages/[^/]*/video/packages\.adb\)$|# \1|' \
		-e 's|^\(https://.*/packages/[^/]*/video/packages\.adb\)$|# \1|' \
		-e 's|^\(http://.*/packages/[^/]*/fttr/packages\.adb\)$|# \1|' \
		-e 's|^\(https://.*/packages/[^/]*/fttr/packages\.adb\)$|# \1|' \
		-e 's|^\(http://.*/packages/[^/]*/fttr_core/packages\.adb\)$|# \1|' \
		-e 's|^\(https://.*/packages/[^/]*/fttr_core/packages\.adb\)$|# \1|' \
		"$distfeeds"
fi

exit 0
"""
open(p, "w", encoding="utf-8", newline="\n").write(content)
PY
echo "OK: uci-defaults 已补齐 404 源注释规则"
else
  echo "::warning::未找到 $DISTFEEDS_UCI，跳过 apk 源修复"
fi

echo "✅ diy-rtl.sh: helloworld feed + Vantage 全套 + OpenClash + apk 源修复已就绪"
