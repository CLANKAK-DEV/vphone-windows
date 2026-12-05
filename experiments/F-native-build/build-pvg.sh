#!/bin/bash
cd /d/github/vphone-windows/_work/qemu-vphone/build || exit 1
export PKG_CONFIG_PATH=/d/github/vphone-windows/_work/vp/dist/lib/pkgconfig:$PKG_CONFIG_PATH
meson setup --reconfigure -Dpvg=enabled -Dpkg_config_path=D:/github/vphone-windows/_work/vp/dist/lib/pkgconfig . .. > ../../build-pvg.log 2>&1 || { tail -20 ../../build-pvg.log; exit 1; }
ninja qemu-system-aarch64.exe >> ../../build-pvg.log 2>&1
echo "NINJA_EXIT=$?"
grep -E "error|undefined" ../../build-pvg.log | head -40 | cut -c1-240
tail -3 ../../build-pvg.log | cut -c1-240
