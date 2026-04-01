#!/usr/bin/env python3
"""
Downloads all unit icons from Roblox thumbnails API.
Images are saved to images/<unit_id>.png
"""

import json
import os
import sys
import urllib.request
import time

IMAGES_DIR = "images"
UNITS_FILE = "units.json"
BATCH_SIZE = 100  # Roblox API supports up to 100 IDs per request
THUMBNAIL_SIZE = "420x420"

def main():
    os.makedirs(IMAGES_DIR, exist_ok=True)

    with open(UNITS_FILE, "r") as f:
        units = json.load(f)

    print(f"Found {len(units)} units in {UNITS_FILE}")

    # Build mapping: asset_id -> unit_id
    asset_to_unit = {}
    to_download = []
    skipped = 0

    for unit in units:
        unit_id = unit["ID"]
        icon = unit["Icon"]
        output = os.path.join(IMAGES_DIR, f"{unit_id}.png")

        if os.path.exists(output):
            skipped += 1
            continue

        asset_to_unit[icon] = unit_id
        to_download.append(icon)

    print(f"Skipping {skipped} already downloaded, {len(to_download)} to fetch")

    if not to_download:
        print("Nothing to download!")
        return

    downloaded = 0
    failed = 0

    # Process in batches
    for i in range(0, len(to_download), BATCH_SIZE):
        batch = to_download[i : i + BATCH_SIZE]
        ids_param = ",".join(batch)
        api_url = (
            f"https://thumbnails.roblox.com/v1/assets"
            f"?assetIds={ids_param}"
            f"&returnPolicy=PlaceHolder"
            f"&size={THUMBNAIL_SIZE}"
            f"&format=Png"
            f"&isCircular=false"
        )

        try:
            req = urllib.request.Request(api_url)
            with urllib.request.urlopen(req) as resp:
                data = json.loads(resp.read().decode())
        except Exception as e:
            print(f"  ✗ Batch API request failed: {e}")
            failed += len(batch)
            continue

        for item in data.get("data", []):
            target_id = str(item["targetId"])
            state = item.get("state")
            image_url = item.get("imageUrl")
            unit_id = asset_to_unit.get(target_id, target_id)
            output = os.path.join(IMAGES_DIR, f"{unit_id}.png")

            if state != "Completed" or not image_url:
                print(f"  ✗ {unit_id} - state: {state}")
                failed += 1
                continue

            try:
                urllib.request.urlretrieve(image_url, output)
                downloaded += 1
                print(f"  ✓ {unit_id}")
            except Exception as e:
                print(f"  ✗ {unit_id} - {e}")
                failed += 1

        # Small delay between batches to be respectful
        if i + BATCH_SIZE < len(to_download):
            time.sleep(0.5)

    total = len([f for f in os.listdir(IMAGES_DIR) if f.endswith(".png")])
    print(f"\nDone! {total} images in {IMAGES_DIR}/ ({downloaded} new, {skipped} skipped, {failed} failed)")

if __name__ == "__main__":
    main()
