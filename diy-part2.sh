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

# Limit the USB3 controller to high-speed (USB2 480 Mbps) on PT1570-H10.
# Disables the SuperSpeed link, avoiding the USB3 <-> rtw89_8192xbe PE1 TX
# completion stall; same DWC3 property is already used by r10-4ge on this SoC.
USB3_DTS="target/linux/taurus/dts/rtl9617c-pt1570-h10.dtsi"
if [ ! -f "$USB3_DTS" ]; then
    echo "::error::Missing $USB3_DTS"
    exit 1
fi
if grep -q 'snps,parkmode-disable-ss-quirk;' "$USB3_DTS"; then
    sed -i 's/snps,parkmode-disable-ss-quirk;/maximum-speed = "high-speed";/' "$USB3_DTS"
elif ! grep -q 'maximum-speed = "high-speed";' "$USB3_DTS"; then
    echo "::error::USB3 DTS marker not found in $USB3_DTS"
    exit 1
fi
grep -q 'maximum-speed = "high-speed";' "$USB3_DTS" || { echo "::error::USB3 high-speed patch failed"; exit 1; }
echo "USB3 limited to high-speed in $USB3_DTS"
