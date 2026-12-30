#!/bin/bash
#
# https://github.com/P3TERX/Actions-OpenWrt
# File name: diy-part2.sh
# Description: OpenWrt DIY script part 2 (After Update feeds)
#
# Copyright (c) 2019-2024 P3TERX <https://p3terx.com>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#

# Modify default IP
#sed -i 's/192.168.1.1/192.168.50.5/g' package/base-files/files/bin/config_generate

# Modify default theme
#sed -i 's/luci-theme-bootstrap/luci-theme-argon/g' feeds/luci/collections/luci/Makefile

# Modify hostname
#sed -i 's/OpenWrt/P3TERX-Router/g' package/base-files/files/bin/config_generate

# ---------------------------------------------------------
# 注入 WFO TX 完成停滞检测修复（仅修改 feeds 中的 rtl9617c-wfo/kmod/wfo.c）
# 基线：crysister/rtl9617c-wfo@5c6f457 (r26)；不改 USB 速率与其他包。
# ---------------------------------------------------------
WFO_PATCH="${GITHUB_WORKSPACE}/patches/rtl9617c-wfo-tx-comp-stall.patch"
# workflow 在 "cd openwrt" 后执行本脚本，故优先使用 GITHUB_WORKSPACE 绝对路径；
# 兼容从仓库根目录或 openwrt 目录直接执行。
WFO_FEED_DIR=""
for cand in \
  "${GITHUB_WORKSPACE}/openwrt/feeds/rtl9617c/rtl9617c-wfo" \
  "feeds/rtl9617c/rtl9617c-wfo" \
  "openwrt/feeds/rtl9617c/rtl9617c-wfo"; do
  if [ -f "$cand/kmod/wfo.c" ]; then
    WFO_FEED_DIR="$cand"
    break
  fi
done
if [ -z "$WFO_FEED_DIR" ]; then
  echo "::error::未找到 WFO 源码 feeds/rtl9617c/rtl9617c-wfo/kmod/wfo.c，无法注入修复补丁"
  exit 1
fi
if grep -q "WFO_TX_COMP_STALL_STRIKES" "$WFO_FEED_DIR/kmod/wfo.c"; then
  echo "✅ WFO TX 完成停滞检测补丁已应用"
else
  (cd "$WFO_FEED_DIR" && git apply "$WFO_PATCH") || {
    echo "::error::WFO 补丁应用失败（上游 rtl9617c-wfo 可能已更新，请检查补丁基线）"
    exit 1
  }
  echo "✅ 已注入 WFO TX 完成停滞检测补丁"
fi
