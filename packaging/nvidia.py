"""Prepare the matching x86_64 NVIDIA userspace libraries for glibc snaps."""
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

DEST = Path("/usr/lib/snapd/nvidia-glibc")
PINNED = {"620.85.02": "71fb23fadfbfd219d6eab943fe1f8576605278ab88256bb4e4fdb2d34ef4a81e"}
# The Mesa snap supplies the Wayland plugin. GBM also needs the allocator link.
ALIASES = {"EGL_nvidia": ".0", "GLX_nvidia": ".0", "GLESv2_nvidia": ".2",
           "GLESv1_CM_nvidia": ".1", "nvidia-allocator": ".1", "nvidia-gpucomp": ""}
LIBS = [*ALIASES, "nvidia-glcore", "nvidia-eglcore", "nvidia-glsi",
        "nvidia-tls", "nvidia-glvkspirv"]
CURL = ["curl", "-q", "-fsSL", "--proto", "=https", "--proto-redir", "=https",
        "--retry", "2"]


def fetch(version, work):
    name = f"NVIDIA-Linux-x86_64-{version}-no-compat32.run"
    url = f"https://download.nvidia.com/XFree86/Linux-x86_64/{version}/{name}"
    expected = PINNED.get(version)
    if not expected:
        data = subprocess.check_output([*CURL, url + ".sha256sum"], text=True)
        fields = data.split()
        if (len(fields) != 2 or fields[1].lstrip("*") != name
                or not re.fullmatch(r"[a-fA-F0-9]{64}", fields[0])):
            sys.exit("Unexpected NVIDIA checksum file. Stopping.")
        expected = fields[0].lower()
    archive = work / name
    cached = Path.home() / "Downloads" / name
    if cached.is_file():
        shutil.copyfile(cached, archive)
    else:
        print("Downloading", url, flush=True)
        subprocess.run([*CURL, url, "-o", archive], check=True)
    with archive.open("rb") as stream:
        sha = hashlib.sha256()
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            sha.update(block)
    if sha.hexdigest() != expected:
        sys.exit("NVIDIA checksum mismatch. Stopping before extraction.")
    src = work / "driver"
    subprocess.run(["sh", archive, "--extract-only", "--target", src], cwd=work, check=True)
    out = work / version
    out.mkdir()
    for lib in LIBS:
        filename = f"lib{lib}.so.{version}"
        if (src / filename).is_symlink() or not (src / filename).is_file():
            sys.exit(f"Missing regular file {filename} in NVIDIA archive.")
        shutil.copyfile(src / filename, out / filename)
        if lib in ALIASES:
            (out / f"lib{lib}.so{ALIASES[lib]}").symlink_to(filename)
    return out


def validate(out, version):
    for lib in LIBS:
        path = out / f"lib{lib}.so.{version}"
        with path.open("rb") as stream:
            header = stream.read(20)
        if header[:6] != b"\x7fELF\x02\x01" or header[18:20] != b"\x3e\x00":
            sys.exit(f"Expected an x86_64 library at {path}")
        if lib in ALIASES and not (out / f"lib{lib}.so{ALIASES[lib]}").samefile(path):
            sys.exit(f"Incorrect NVIDIA alias for {path}")
    # Fresh installations may have no runtime snaps yet.
    for base, gnome, mesa in [("core26", "gnome-core26", "mesa-2604/current/mesa-2604"),
                             ("core24", "gnome-46-2404", "mesa-2404/current")]:
        libdir = "usr/lib/x86_64-linux-gnu"
        core = Path("/snap") / base / "current" / libdir
        loader = core / "ld-linux-x86-64.so.2"
        paths = [out, core, Path("/snap") / gnome / "current" / libdir, Path("/snap") / mesa / libdir]
        if loader.exists() and all(p.is_dir() for p in paths):
            for name in ("libEGL_nvidia.so.0", "libGLX_nvidia.so.0"):
                subprocess.run([loader, "--library-path", os.pathsep.join(map(str, paths)),
                                "--list", out / name], stdout=subprocess.DEVNULL, check=True)
            print(base, "graphics dependency check passed")


def main():
    if os.geteuid() == 0:
        sys.exit("Run as a normal user.")
    version = Path("/sys/module/nvidia/version").read_text().strip()
    if os.uname().machine != "x86_64" or not re.fullmatch(r"[0-9]+(?:\.[0-9]+){1,3}", version):
        sys.exit("Expected a loaded NVIDIA driver on x86_64.")
    admin = os.environ.get("ADMIN") or "doas"
    installer = Path(__file__).with_name("install-nvidia")
    backend = DEST / version / "gbm/nvidia-drm_gbm.so"
    if (DEST / version).exists():
        validate(DEST / version, version)
        if not backend.exists() and not backend.is_symlink():
            subprocess.run([admin, installer, "--repair-gbm", version], check=True)
        if not backend.is_symlink() or os.readlink(backend) != "../libnvidia-allocator.so.1":
            sys.exit(f"Unexpected NVIDIA GBM backend at {backend}. Leaving it unchanged.")
        print(f"Reusing NVIDIA {version} graphics libraries.")
        return
    os.umask(0o022)
    with tempfile.TemporaryDirectory() as tmp:
        libs = fetch(version, Path(tmp))
        validate(libs, version)
        subprocess.run([admin, installer, libs], check=True)
    validate(DEST / version, version)


if __name__ == "__main__":
    try:
        main()
    except (OSError, subprocess.CalledProcessError) as error:
        sys.exit(str(error))
