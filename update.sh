#!/bin/sh
set -eu
[ "$#" -le 1 ] || { echo "Usage: ./update.sh [version]" >&2; exit 1; }
[ "$(id -u)" != 0 ] || { echo "Run as a normal user" >&2; exit 1; }
grep -Eqx 'ID=(chimera|"chimera")' /etc/os-release || { echo "Expected Chimera Linux" >&2; exit 1; }
here=$(cd "$(dirname "$0")" && pwd)
release=$(python3 "$here/packaging/release.py" "$@")
ver=${release% *}
digest=${release#* }
installed=$(apk list --installed snapd-dinit)
installed=$(printf '%s\n' "$installed" | sed -n 's/^snapd-dinit-\([0-9.]*\)-r[0-9]* .*/\1/p')
echo "Requested snapd $ver, installed ${installed:-none}"

if [ "${DRY_RUN:-0}" = 1 ]; then
    exec "$here/build.sh" "$ver" "$digest"
fi
if [ -n "$installed" ]; then
    case "$(apk version -t "$installed" "$ver")" in
        '=') if [ "${FORCE:-0}" != 1 ]; then
                 echo "Already up to date. Use FORCE=1 to rebuild."
                 exit 0
             fi ;;
        '>') if [ "$#" = 0 ]; then
                 echo "Installed version is newer. Skipping automatic downgrade."
                 exit 0
             fi ;;
    esac
fi

echo "This build has partial confinement without AppArmor."
"$here/build.sh" "$ver" "$digest"
"${ADMIN:-doas}" "$here/packaging/activate" "$here/build/snapd-dinit-$ver-r0.apk" update
if dinitctl --user is-started snapd.session-agent >/dev/null 2>&1; then
    dinitctl --user reload snapd.session-agent
    dinitctl --user restart snapd.session-agent
fi
snap version
