#!/usr/bin/env python3
"""Generate the luci-app-ota update index, following MinimaxFlora/ZeroWrt.

Writes the schema 2 index luci-app-ota expects for the x86_64 release.
build_date comes from the image metadata embedded at build time
(/etc/ota/build.json, passed in here), never from the release time, so a
device running this release does not offer itself as an update.

Usage: ota-index.py <upload-dir> <release-base-url> <version> <build-date>
"""

import hashlib
import json
import sys
import time
from pathlib import Path

SERIES = "25.12"
# index key -> (image filename suffix, display label, variant)
DEVICES = {
    "x86_64+bios": ("x86-64-generic-squashfs-combined.img.gz", "x86-64 (BIOS)", "bios"),
    "x86_64+efi": ("x86-64-generic-squashfs-combined-efi.img.gz", "x86-64 (UEFI)", "efi"),
}


def sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def main():
    upload, base_url, version, build_date = sys.argv[1:5]
    upload = Path(upload)
    devices = {}
    for key, (suffix, label, variant) in DEVICES.items():
        matches = sorted(upload.glob(f"*{suffix}"))
        if len(matches) != 1:
            print(f"error: expected one *{suffix} in {upload}, got {len(matches)}", file=sys.stderr)
            return 1
        image = matches[0]
        devices[key] = {
            "version": version,
            "build_date": int(build_date),
            "url": f"{base_url.rstrip('/')}/{image.name}",
            "sha256": sha256(image),
            "size": image.stat().st_size,
            "file": image.name,
            "target": "x86/64",
            "device": key,
            "label": label,
            "variant": variant,
            "changelog": f"## ZeroWrt v{version}\n\nOpenWrt {version} firmware for {label}.",
        }
    index = {
        "schema": 2,
        "generated": int(time.time()),
        "dist": "ZeroWrt",
        "series": SERIES,
        "version": version,
        "devices": devices,
    }
    print(json.dumps(index, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
