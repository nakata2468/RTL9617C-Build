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

# ---------------------------------------------------------
# 注入 USB3 SS 链路 U1/U2 省电禁用补丁（保持 5000 Mbps，不降速、不降级 WFO）
# 实测：插盘后约 2.7~3.0s RPQ producer(0x121C) 静默冻结，而 0xC000/0x1208/cfg1
# 与拔盘时逐位一致，RXQ 仍正常推进；推测与 SS 链路进入 U1/U2 省电态引起的
# 共享时钟/电源域扰动相关。仅禁 U1/U2，放开 SusPHY 省电与硬盘停转能力。
# ---------------------------------------------------------
DTS_PATCH="${GITHUB_WORKSPACE}/patches/rtl9617c-usb3-ss-link-stabilize.patch"
DTS_ROOT=""
for cand in \
  "${GITHUB_WORKSPACE}/openwrt" \
  "." \
  "openwrt"; do
  if [ -f "$cand/target/linux/taurus/dts/rtl9617c-pt1570-h10.dtsi" ]; then
    DTS_ROOT="$cand"
    break
  fi
done
if [ -z "$DTS_ROOT" ]; then
  echo "::error::未找到板级 DTS target/linux/taurus/dts/rtl9617c-pt1570-h10.dtsi"
  exit 1
fi
DTS_FILE="$DTS_ROOT/target/linux/taurus/dts/rtl9617c-pt1570-h10.dtsi"
if grep -q "snps,dis-u1-entry-quirk" "$DTS_FILE"; then
  echo "✅ USB3 SS 链路 U1/U2 省电禁用补丁已应用"
else
  (cd "$DTS_ROOT" && git apply "$DTS_PATCH") || {
    echo "::error::USB3 SS 链路 U1/U2 省电禁用补丁应用失败（请检查 DTS 基线）"
    exit 1
  }
  echo "✅ 已注入 USB3 SS 链路 U1/U2 省电禁用补丁（保留 SusPHY 省电，保持 5000 Mbps）"
fi
