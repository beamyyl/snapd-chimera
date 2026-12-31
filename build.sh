#!/bin/sh
set -eu
[ "$(id -u)" != 0 ] || { echo "Build as a normal user" >&2; exit 1; }
here=$(cd "$(dirname "$0")" && pwd)
ver=${1-2.78}
case "$ver" in ''|*[!0-9.]*|.*|*.|*..*) echo "Invalid version" >&2; exit 1 ;; esac
if [ "$ver" = 2.78 ]; then
    digest=197d5e5870ae7f3681276cea37339d5ee528ddfaf47f53509f858fdad46e4aed
else
    digest=${2:?Missing release checksum}
fi
build=$here/build
mkdir -p "$build"
cd "$build"
archive=snapd_$ver.vendor.tar.xz
if [ ! -f "$archive" ]; then
    curl -fL "https://github.com/snapcore/snapd/releases/download/$ver/$archive" -o "$archive.part"
    mv "$archive.part" "$archive"
fi
[ "$(sha256sum < "$archive" | cut -d' ' -f1)" = "$digest" ] ||
    { echo "Checksum mismatch for $archive" >&2; exit 1; }
if [ "${DRY_RUN:-0}" = 1 ]; then
    archive=$build/$archive
    build=$(mktemp -d "$build/check.XXXXXXXX")
    trap 'rm -rf "$build"' EXIT
    cd "$build"
fi
srcdir=$build/snapd-$ver
rm -rf "$srcdir" "$build/destdir" "$build/_go_build"
tar xf "$archive"
cd "$srcdir"
# Keep git apply from treating this source tree as a subdirectory of this repository.
export GIT_CEILING_DIRECTORIES="$build"
for patch in "$here"/patches/*.patch; do
    git apply "$patch"
done
gsed -i '0,/^set -e/s||set -e\nPATH=/usr/lib/snapd/compat:$PATH|' cmd/snap-mgmt/snap-mgmt.sh.in
grep -q '^PATH=/usr/lib/snapd/compat' cmd/snap-mgmt/snap-mgmt.sh.in
if [ "${DRY_RUN:-0}" = 1 ]; then
    echo "Patches apply cleanly to snapd $ver. No build or installation performed."
    exit 0
fi
export CGO_ENABLED=1
unset GO111MODULE
cat >"$build/snapd.defines.mk" <<__DEFINES__
prefix = /usr
bindir = /usr/bin
sbindir = /usr/sbin
libexecdir = /usr/lib
mandir = /usr/share/man
datadir = /usr/share
localstatedir = /var
sharedstatedir = /var/lib
unitdir = /usr/lib/systemd/system
builddir = $build/_go_build
with_core_bits = 0
with_alt_snap_mount_dir = 1
with_apparmor = 0
with_testkeys = 0
with_vendor = 1
with_static_pie = 0
EXTRA_GO_BUILD_FLAGS = -trimpath
EXTRA_GO_LDFLAGS = -w -s
__DEFINES__

./mkversion.sh "${ver}-1"

gmake -f packaging/snapd.mk SNAPD_DEFINES_DIR="$build"

gmake -C data \
    BINDIR=/usr/bin \
    LIBEXECDIR=/usr/lib \
    SYSTEMDSYSTEMUNITDIR=/usr/lib/systemd/system \
    USE_CANONICAL_SNAP_MOUNT_DIR=false \
    USE_ALT_SNAP_MOUNT_DIR=true \
    SNAPD_ENVIRONMENT_FILE=/etc/default/snapd

cd cmd
autoreconf -i -f
./configure \
    --prefix=/usr \
    --sysconfdir=/etc \
    --localstatedir=/var \
    --libexecdir=/usr/lib/snapd \
    --with-snap-mount-dir=/var/lib/snapd/snap \
    --disable-apparmor --without-unit-tests \
    --enable-nvidia-biarch \
    --enable-merged-usr
gmake -j"$(nproc)"
cd "$srcdir"
gmake -f packaging/snapd.mk SNAPD_DEFINES_DIR="$build" check-static-binaries check-trusted-account-keys
. "$here/packaging/stage.sh"
fakeroot sh -ec '
    cd "$1"
    chown -Rh root:root .
    apk mkpkg -F . -I name:snapd-dinit -I version:"$2-r0" -I arch:"$(apk --print-arch)" \
        -I description:"Snap daemon and dinit integration for Chimera" -I license:GPL-3.0-only \
        -I depends:"dinit python bash squashfs-tools libcap libcap-progs libseccomp util-linux-mount udev udev-libs kmod findutils gtar" \
        -s post-install:"$3/packaging/post-install" -s post-upgrade:"$3/packaging/post-install" \
        -o "$4/snapd-dinit-$2-r0.apk"
' sh "$pkgdir" "$ver" "$here" "$build"
