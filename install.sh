#!/bin/sh
# Build unprivileged and use doas (or pkexec) for system changes.
set -eu
usage() { echo "Usage: ./install.sh [--nvidia]"; }
[ "$#" -le 1 ] || { usage >&2; exit 2; }
case "${1-}" in
    '') ;;
    --nvidia)
        if [ "$(uname -m)" != x86_64 ] || [ ! -r /sys/module/nvidia/version ]; then
            echo "--nvidia requires x86_64 and a loaded NVIDIA driver." >&2
            exit 1
        fi ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
esac
[ "$(id -u)" != 0 ] || { echo "Run as a normal user" >&2; exit 1; }
grep -Eqx 'ID=(chimera|"chimera")' /etc/os-release || { echo "Expected Chimera Linux" >&2; exit 1; }
here=$(cd "$(dirname "$0")" && pwd)
admin=${ADMIN:-doas}
echo "This Chimera build has partial confinement without AppArmor. Only use trusted snaps."
"$admin" /usr/bin/apk add base-devel git curl go gmake gsed autoconf automake \
    autoconf-archive gm4 libtool pkgconf linux-headers musl-devel-static \
    llvm-runtimes-devel-static libatomic-chimera-devel-static libcap-devel \
    libcap-devel-static libseccomp-devel udev-devel xfsprogs-devel python-docutils \
    fakeroot file squashfs-tools libcap-progs findutils gtar
if [ "${1-}" = --nvidia ]; then
    python3 "$here/packaging/nvidia.py"
fi
DRY_RUN=0 "$here/build.sh"
"$admin" "$here/packaging/activate" "$here/build/snapd-dinit-2.78-r0.apk"
if dinitctl --user list >/dev/null 2>&1; then
    dinitctl --user start snapd.session-agent
    dinitctl --user start snapd-user-services
fi
snap version
echo "Log out and back in for app menus and PATH. Use snap run <name> immediately."
