#!/usr/bin/env bash
set -euo pipefail

sudo podman run --rm --network=host \
  -v /home/yxl/distro-work/ustc.repo:/tmp/ustc.repo:ro \
  -v /home/yxl/distro-work/vala-panel2-src/vala-panel2-0.5.1:/src:ro \
  -v /home/yxl/distro-work/vala-panel2-out:/out:rw \
  -v /home/yxl/distro-work/fedora-cache:/var/cache/libdnf5:rw \
  registry.fedoraproject.org/fedora:45 bash -c '
set -euo pipefail
rm -f /etc/yum.repos.d/*.repo
cp /tmp/ustc.repo /etc/yum.repos.d/ustc.repo

dnf5 -y --setopt=keepcache=True --setopt=install_weak_deps=False --cacheonly install \
  cmake make gcc vala gtk3-devel libwnck3-devel harfbuzz-devel gettext glib2-devel pkgconf-pkg-config \
  || dnf5 -y --setopt=keepcache=True --setopt=install_weak_deps=False install \
  cmake make gcc vala gtk3-devel libwnck3-devel harfbuzz-devel gettext glib2-devel pkgconf-pkg-config

rm -rf /tmp/vp2 && cp -r /src /tmp/vp2 && mkdir -p /tmp/vp2/build && cd /tmp/vp2/build
cmake -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
  -DCMAKE_INSTALL_PREFIX=/usr \
  -DCMAKE_INSTALL_LIBDIR=lib64 \
  -DCMAKE_C_FLAGS="-Wno-incompatible-pointer-types -Wno-implicit-function-declaration -Wno-int-conversion -O2" \
  ..
make -j$(nproc)
rm -rf /out/install-root
make install DESTDIR=/out/install-root
echo "=== BUILT FILES ==="
find /out/install-root -type f | sort
'
