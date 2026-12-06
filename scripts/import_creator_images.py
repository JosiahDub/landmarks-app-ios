#!/usr/bin/env python3
"""
Converts creator portrait PNGs in creator-images/ into optimized JPEG image sets
inside RiversideLandmarks/Assets.xcassets/CreatorPortraits/ so they can be hosted
cleanly in Git and bundled directly into the iOS app.
"""
import json
import os
import subprocess

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE_DIR = os.path.join(REPO_ROOT, "creator-images")
DEST_GROUP = os.path.join(REPO_ROOT, "RiversideLandmarks", "Assets.xcassets", "CreatorPortraits")

os.makedirs(DEST_GROUP, exist_ok=True)
with open(os.path.join(DEST_GROUP, "Contents.json"), "w", encoding="utf-8") as f:
    json.dump({"info": {"author": "xcode", "version": 1}}, f, indent=2)
    f.write("\n")

imported = []
total_bytes = 0

for filename in sorted(os.listdir(SOURCE_DIR)):
    lower = filename.lower()
    if not (lower.endswith(".png") or lower.endswith(".jpg") or lower.endswith(".jpeg")):
        continue
    if not lower.startswith("creator_"):
        continue

    asset_name = os.path.splitext(filename)[0]
    src_path = os.path.join(SOURCE_DIR, filename)
    imageset_dir = os.path.join(DEST_GROUP, f"{asset_name}.imageset")
    os.makedirs(imageset_dir, exist_ok=True)

    out_filename = f"{asset_name}.jpg"
    out_path = os.path.join(imageset_dir, out_filename)

    # Convert to high-quality 88% JPEG preserving crisp 1206x928 retina resolution
    subprocess.check_call(
        [
            "/usr/bin/sips",
            "-s", "format", "jpeg",
            "-s", "formatOptions", "88",
            src_path,
            "--out", out_path,
        ],
        stdout=subprocess.DEVNULL,
    )

    contents = {
        "images": [
            {
                "filename": out_filename,
                "idiom": "universal",
            }
        ],
        "info": {
            "author": "xcode",
            "version": 1,
        },
    }
    with open(os.path.join(imageset_dir, "Contents.json"), "w", encoding="utf-8") as f:
        json.dump(contents, f, indent=2)
        f.write("\n")

    size = os.path.getsize(out_path)
    total_bytes += size
    imported.append((asset_name, size))

print(f"Imported {len(imported)} creator portraits into Assets.xcassets/CreatorPortraits/ (total {total_bytes / (1024 * 1024):.2f} MB):")
for name, size in imported:
    print(f"  {name}: {size / 1024:.0f} KB")
