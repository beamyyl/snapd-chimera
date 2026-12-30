"""Resolve a stable snapd release and verify the vendor archive has a digest."""
import json
import re
import sys
import urllib.error
import urllib.request

version = sys.argv[1] if len(sys.argv) > 1 else None
pattern = r"[0-9]+(?:\.[0-9]+)+"
if version is not None and not re.fullmatch(pattern, version):
    sys.exit("Expected a numeric snapd version such as 2.78")

endpoint = "latest" if version is None else f"tags/{version}"
url = f"https://api.github.com/repos/snapcore/snapd/releases/{endpoint}"
try:
    with urllib.request.urlopen(url, timeout=30) as response:
        release = json.load(response)
except (OSError, ValueError, urllib.error.URLError) as exc:
    sys.exit(f"Cannot read snapd release metadata from {url}: {exc}")

tag = release["tag_name"]
if (release["draft"] or release["prerelease"] or not re.fullmatch(pattern, tag)
        or (version is not None and version != tag)):
    sys.exit(f"Unexpected snapd release: {tag}")

for asset in release["assets"]:
    if asset["name"] == f"snapd_{tag}.vendor.tar.xz":
        digest = asset.get("digest") or ""
        if re.fullmatch(r"sha256:[0-9a-f]{64}", digest):
            print(tag, digest.removeprefix("sha256:"))
            break
else:
    sys.exit(f"No SHA-256 digest for the snapd {tag} vendor archive")
