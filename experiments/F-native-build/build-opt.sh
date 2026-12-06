#!/bin/bash
# A second QEMU build with asserts off and -O3, to compare against the normal one.
export PATH=/d/msys64/clang64/bin:/d/msys64/usr/bin:$PATH MSYSTEM=CLANG64
cd /d/github/vphone-windows/_work/qemu-vphone || exit 1
mkdir -p build-opt && cd build-opt || exit 1
if [ ! -f build.ninja ]; then
  ../configure --target-list=aarch64-softmmu \
    "--extra-cflags=-ID:/github/vphone-windows/_work/prefix/include -O3 -DNDEBUG -DG_DISABLE_ASSERT" \
    --extra-ldflags=-LD:/github/vphone-windows/_work/prefix/lib \
    --enable-lzfse --enable-slirp --enable-zstd --enable-nettle --enable-gnutls --enable-sdl \
    --disable-gtk --disable-werror --disable-qom-cast-debug || exit 2
  meson setup --reconfigure -Dpvg=enabled \
    -Dpkg_config_path=D:/github/vphone-windows/_work/vp/dist/lib/pkgconfig . .. || exit 3
fi
ninja qemu-system-aarch64.exe || exit 4
ls -la qemu-system-aarch64.exe
echo BUILD-OPT-DONE
