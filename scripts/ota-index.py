#!/usr/bin/env python3
"""Generate the luci-app-ota update index, following MinimaxFlora/ZeroWrt.

Writes the schema 2 index luci-app-ota expects for one target's release.
build_date comes from the image metadata embedded at build time
(/etc/ota/build.json, passed in here), never from the release time, so a
device running this release does not offer itself as an update.

With --merge, device entries from an existing index that this target does
not own are kept, so the target builds sharing one index
never overwrite each other's entries.

Usage: ota-index.py <upload-dir> <release-base-url> <version> <build-date>
       [--target x86_64|mediatek_filogic|qualcommax_ipq60xx] [--merge <existing-index.json>]
"""

import argparse
import hashlib
import json
import sys
import time
from pathlib import Path

SERIES = "25.12"
# target -> (DISTRIB_TARGET, {index key: (image suffix, label, variant)})
TARGETS = {
    "x86_64": (
        "x86/64",
        {
            "x86_64+bios": ("x86-64-generic-squashfs-combined.img.gz", "x86-64 (BIOS)", "bios"),
            "x86_64+efi": ("x86-64-generic-squashfs-combined-efi.img.gz", "x86-64 (UEFI)", "efi"),
        },
    ),
    "mediatek_filogic": (
        "mediatek/filogic",
        {
            "ruijie_rg-x60-new": ("sysupgrade.bin", "Ruijie RG-X60 New", "sysupgrade"),
        },
    ),
    "qualcommax_ipq60xx": (
        "qualcommax/ipq60xx",
        {
            "jdcloud_re-ss-01": ("sysupgrade.bin", "JDCloud RE-SS-01", "sysupgrade"),
        },
    ),
}


def sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("upload")
    parser.add_argument("base_url")
    parser.add_argument("version")
    parser.add_argument("build_date")
    parser.add_argument("--target", choices=sorted(TARGETS), default="x86_64")
    parser.add_argument("--merge", metavar="EXISTING_INDEX")
    args = parser.parse_args()

    upload = Path(args.upload)
    distrib_target, specs = TARGETS[args.target]
    devices = {}
    if args.merge:
        # A missing or broken existing index must fail loudly instead of
        # silently dropping the other target's entries from the feed.
        try:
            existing = json.loads(Path(args.merge).read_text(encoding="utf-8"))
            devices = {
                key: entry
                for key, entry in existing["devices"].items()
                if key not in specs
            }
        except (OSError, ValueError, KeyError, AttributeError) as error:
            print(f"error: cannot merge existing index {args.merge}: {error}", file=sys.stderr)
            return 1
    for key, (suffix, label, variant) in specs.items():
        matches = sorted(upload.glob(f"*{suffix}"))
        if len(matches) != 1:
            print(f"error: expected one *{suffix} in {upload}, got {len(matches)}", file=sys.stderr)
            return 1
        image = matches[0]
        devices[key] = {
            "version": args.version,
            "build_date": int(args.build_date),
            "url": f"{args.base_url.rstrip('/')}/{image.name}",
            "sha256": sha256(image),
            "size": image.stat().st_size,
            "file": image.name,
            "target": distrib_target,
            "device": key,
            "label": label,
            "variant": variant,
            "changelog": f"## ZeroWrt v{args.version}\n\nOpenWrt {args.version} firmware for {label}.",
        }
    index = {
        "schema": 2,
        "generated": int(time.time()),
        "dist": "ZeroWrt",
        "series": SERIES,
        "version": args.version,
        "devices": devices,
    }
    print(json.dumps(index, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
