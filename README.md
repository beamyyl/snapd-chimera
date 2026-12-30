# snapd-chimera

Build and install snapd 2.78 on Chimera Linux with musl and dinit. Tested on x86_64.

**Snaps have partial confinement.** This build disables AppArmor support. Only
install snaps you trust. Run `snap debug confinement` to check your system.

## Install

From the repository directory, run as a normal user.

```sh
./install.sh
```

The installer uses `doas` for system changes. For graphical authentication,
run `ADMIN=pkexec ./install.sh`. It installs build dependencies, builds a
local APK and enables `snapd` and `snapd-services` at boot. User services
start at login. To enable optional GTK and cursor theme syncing, run
`doas dinitctl enable snapd-themes`.

## Try it

```sh
snap version
doas snap install hello-world
snap run hello-world
```

Log out and back in to refresh your PATH and desktop app menu.

## Build without installing

With the dependencies listed in [install.sh](install.sh) installed, run
`./build.sh`. It verifies the upstream archive against a pinned SHA-256
checksum, applies the patches and runs snapd's static binary and trusted
account key checks.

The output is `build/snapd-dinit-2.78-r0.apk`. The package keeps the
`snapd-dinit` name for compatibility with existing installs. It's unsigned,
so the installer uses `--allow-untrusted` for the local APK.

## Uninstall

Remove unwanted snaps first with `doas snap remove <name>`. If you enabled
theme syncing, run `doas dinitctl disable snapd-themes`. Then run the
following commands. They leave snap data on disk.

```sh
dinitctl --user stop snapd-user-services
dinitctl --user stop snapd.session-agent
doas dinitctl disable snapd-services
doas dinitctl disable snapd
doas apk del snapd-dinit
```

## Credits

The dinit services, compatibility tools and first four patches come from
[beamyyl/snapdinit](https://github.com/beamyyl/snapdinit/tree/d106574941c03c6a14d08dd5270d0c54c8dcedba).
The build downloads the vendored source release from
[snapcore/snapd](https://github.com/snapcore/snapd/releases/tag/2.78).
