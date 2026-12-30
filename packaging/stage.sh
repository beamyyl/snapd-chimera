echo ">> staging into $build/destdir"
pkgdir="$build/destdir"

install -Dm644 data/completion/bash/snap "$pkgdir/usr/share/bash-completion/completions/snap"
install -Dm644 data/completion/bash/complete.sh "$pkgdir/usr/lib/snapd/complete.sh"
install -Dm644 data/completion/bash/etelpmoc.sh "$pkgdir/usr/lib/snapd/etelpmoc.sh"
install -Dm644 data/completion/zsh/_snap "$pkgdir/usr/share/zsh/site-functions/_snap"

gmake -C data/ install \
    DBUSSERVICESDIR=/usr/share/dbus-1/services \
    BINDIR=/usr/bin \
    SYSTEMDSYSTEMUNITDIR=/usr/lib/systemd/system \
    USE_CANONICAL_SNAP_MOUNT_DIR=false \
    USE_ALT_SNAP_MOUNT_DIR=true \
    DESTDIR="$pkgdir"

gmake -C cmd install DESTDIR="$pkgdir/"

gmake -f packaging/snapd.mk \
    SNAPD_DEFINES_DIR="$build" \
    DESTDIR="$pkgdir" \
    install

install -m 644 -D "data/info" "$pkgdir/usr/lib/snapd/info"
install -m 644 -D "NEWS.md" "$pkgdir/usr/share/doc/snapd/NEWS.md"

rm -rf "$pkgdir/var/cache/snapd"
rm -rf "$pkgdir/var/lib/snapd/snap/README"
rm -rf "$pkgdir/var/lib/snapd/state.json"
rm -rf "$pkgdir/var/lib/snapd/system-key"
rm -f "$pkgdir/usr/lib/snapd/snapd.core-fixup.sh"
rm -f "$pkgdir/usr/bin/ubuntu-core-launcher"
rm -f "$pkgdir/usr/lib/snapd/system-shutdown"
rm -f "$pkgdir/usr/lib/systemd/system/snapd.failure.service"
rm -f "$pkgdir/usr/lib/systemd/system/snapd.aa-prompt-listener.service"
rm -f "$pkgdir/usr/lib/systemd/user/snapd.aa-prompt-ui.service"
rm -f "$pkgdir/usr/share/dbus-1/services/io.snapcraft.Prompt.service"
rm -f "$pkgdir/usr/lib/systemd/system/snapd.gpio-chardev-setup.target"

# --- non-systemd support -------------------------------------------------
install -Dm755 "$here/compat/snapd-compat" "$pkgdir/usr/lib/snapd/compat/snapd-compat"
install -Dm755 "$here/compat/snapd-run" "$pkgdir/usr/lib/snapd/compat/snapd-run"
for t in systemctl systemd-run systemd-mount systemd-detect-virt journalctl; do
    ln -s snapd-compat "$pkgdir/usr/lib/snapd/compat/$t"
done
install -Dm644 "$here/services/snapd.dinit" "$pkgdir/usr/lib/dinit.d/snapd"
install -Dm644 "$here/services/snapd-mounts.dinit" "$pkgdir/usr/lib/dinit.d/snapd-mounts"
install -Dm644 "$here/services/snapd-services.dinit" "$pkgdir/usr/lib/dinit.d/snapd-services"
install -Dm644 "$here/services/snapd-themes.dinit" "$pkgdir/usr/lib/dinit.d/snapd-themes"
install -Dm755 "$here/compat/snapd-theme-sync" "$pkgdir/usr/lib/snapd/compat/snapd-theme-sync"
install -Dm755 "$here/compat/snap-cursor-path" "$pkgdir/usr/lib/snapd/snap-cursor-path"

# per-user instance (dinit --user): started for every user at login
install -Dm644 "$here/services/snapd.session-agent.user.dinit" "$pkgdir/usr/lib/dinit.d/user/snapd.session-agent"
install -Dm644 "$here/services/snapd-user-services.user.dinit" "$pkgdir/usr/lib/dinit.d/user/snapd-user-services"
install -dm755 "$pkgdir/usr/lib/dinit.d/user/boot.d"
ln -s ../snapd.session-agent "$pkgdir/usr/lib/dinit.d/user/boot.d/snapd.session-agent"
ln -s ../snapd-user-services "$pkgdir/usr/lib/dinit.d/user/boot.d/snapd-user-services"

install -dm755 "$pkgdir/etc/systemd/system" "$pkgdir/etc/systemd/user"
ln -s /var/lib/snapd/snap "$pkgdir/snap"

install -d "$pkgdir/var/log/dinit"
# Let apk traverse this directory. The install hook sets its final permissions.
chmod 755 "$pkgdir/var/lib/snapd/void"
