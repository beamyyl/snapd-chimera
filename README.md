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
local APK and enables `snapd`, `snapd-services` and `snapd-themes` at boot.
User services start at login. GTK and cursor themes sync at installation
and at boot. To opt out, run `doas dinitctl disable snapd-themes`.
Updates preserve that choice.

## NVIDIA graphics on x86_64

Use the default `./install.sh` for Intel and AMD. On a machine with the
NVIDIA driver loaded, opt in to matching 64-bit graphics libraries for glibc
snaps.

```sh
./install.sh --nvidia
```

The installer reads the running driver version from `/sys/module/nvidia/version`.
It reuses matching libraries or downloads NVIDIA's Linux x86_64 no-compat32
archive. It also accepts the exact archive from `~/Downloads`. It verifies
SHA-256 before extraction, using a pinned checksum for 620.85.02 and NVIDIA's
published checksum for other releases. Other versions require the same archive
layout. Downloads and extraction run as your normal user.

The libraries stay in `/usr/lib/snapd/nvidia-glibc/<version>`, separate from
the host driver and the snapd APK. The build always includes NVIDIA mounting
support. Only a matching loaded driver selects the extra libraries. After
a driver change, load the new kernel module and rerun `./install.sh --nvidia`.
For a driver-only refresh on an existing patched installation, run
`python3 packaging/nvidia.py` from this repository. This also repairs the
missing NVIDIA GBM link on earlier installs where Chromium used llvmpipe
and WebGL failed. Close Chromium completely, run
`doas /usr/lib/snapd/snap-discard-ns chromium` if its old namespace remains,
then reopen it and check `chrome://gpu` for hardware-accelerated WebGL.

GNOME 42 snaps such as Brave can miss the NVIDIA GBM directory even
when the driver is mounted. The patched launcher supplies it to confined
GNOME 42 OpenGL apps when the matching backend exists and no custom
`GBM_BACKENDS_PATH` is set. To upgrade an older build at the same snapd
version, run `FORCE=1 ./update.sh 2.78` after pulling the patch. Fully quit
and reopen Brave, then check WebGL and WebGL2 in `brave://gpu`.

If a snap still uses software rendering, close all its processes and Snap
shells before refreshing its mount namespace. For example, run
`doas /usr/lib/snapd/snap-discard-ns firefox` and reopen Firefox.
The optional libraries remain on disk after uninstalling snapd.

## Try it

```sh
snap version
doas snap install hello-world
snap run hello-world
```

Log out and back in to refresh your PATH and desktop app menu.

## Update

Run as a normal user with the build dependencies from `install.sh` installed.

```sh
./update.sh              # Update to the latest stable snapd release
./update.sh 2.78         # Select a specific release, including a downgrade
DRY_RUN=1 ./update.sh    # Verify the archive and test patches without installing
FORCE=1 ./update.sh      # Rebuild even if the version matches
```

The updater checks GitHub Releases and compares the requested version with
the installed APK. It keeps the pinned checksum for 2.78 and requires a
SHA-256 digest from GitHub for other releases. If verification, patching or
building fails, the installed package stays in place. A successful update
restarts the daemon and session agent if they were running. Use
`ADMIN=pkexec ./update.sh` for graphical authentication.

Run `git pull --ff-only` first to pick up changes to this repository's patches
and scripts. The updater only checks for new upstream snapd releases.

## Build without installing

With the dependencies listed in [install.sh](install.sh) installed, run
`./build.sh`. It verifies the upstream archive against a pinned SHA-256
checksum, applies the patches and runs snapd's static binary and trusted
account key checks.

The output is `build/snapd-dinit-2.78-r0.apk`. The package keeps the
`snapd-dinit` name for compatibility with existing installs. It's unsigned,
so the installer uses `--allow-untrusted` for the local APK.

## Snapshots

Snapd uses Chimera's `gtar` package for saving and restoring snapshots,
including automatic backups during `snap remove`. The system `tar` remains
bsdtar. To apply this change to an existing 2.78 build, pull the latest
patches and run `FORCE=1 ./update.sh 2.78`. Check backups with `snap saved`
and `doas snap check-snapshot <set-id>`.

## Uninstall

Remove unwanted snaps first with `doas snap remove <name>`. Then run
the following commands. Skip the `snapd-themes` line if you already disabled
it. These commands leave snap data on disk.

```sh
dinitctl --user stop snapd-user-services
dinitctl --user stop snapd.session-agent
doas dinitctl disable snapd-themes
doas dinitctl disable snapd-services
doas dinitctl disable snapd
doas apk del snapd-dinit
```

## Credits

The dinit services, compatibility tools and first four patches come from
[beamyyl/snapdinit](https://github.com/beamyyl/snapdinit/tree/d106574941c03c6a14d08dd5270d0c54c8dcedba).
The build downloads the vendored source release from
[snapcore/snapd](https://github.com/snapcore/snapd/releases/tag/2.78).
