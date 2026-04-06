#!/usr/bin/env python3
"""
Downloads all product/gamepass icons from Roblox APIs.
Images are saved to images/<product_id>.png

For game passes: fetches icon directly from the game-passes thumbnail API.
For developer products: first resolves TargetId via the details API,
then fetches the icon from the developer-products/icons thumbnail API.
"""

import json
import os
import sys
import urllib.request
import time

IMAGES_DIR = "images"
PRODUCTS_FILE = "products.json"
BATCH_SIZE = 100
THUMBNAIL_SIZE = "150x150"


def fetch_json(url):
    req = urllib.request.Request(url, headers={"Accept": "application/json"})
    with urllib.request.urlopen(req) as resp:
        return json.loads(resp.read().decode())


def resolve_dev_product_target_ids(product_ids):
    """Fetch TargetId for each developer product via its details endpoint."""
    mapping = {}
    for pid in product_ids:
        url = f"https://apis.roblox.com/developer-products/v1/developer-products/{pid}/details"
        try:
            data = fetch_json(url)
            target_id = data.get("TargetId")
            if target_id:
                mapping[pid] = str(target_id)
            else:
                print(f"  ✗ No TargetId for product {pid}")
        except Exception as e:
            print(f"  ✗ Failed to get details for product {pid}: {e}")
        time.sleep(0.05)
    return mapping


def download_thumbnails(image_url_map, id_to_product_id):
    """Download images from resolved URLs."""
    downloaded = 0
    failed = 0
    for target_id, (image_url, product_id) in image_url_map.items():
        output = os.path.join(IMAGES_DIR, f"{product_id}.png")
        try:
            urllib.request.urlretrieve(image_url, output)
            downloaded += 1
            print(f"  ✓ {product_id}")
        except Exception as e:
            print(f"  ✗ {product_id} - {e}")
            failed += 1
    return downloaded, failed


def main():
    os.makedirs(IMAGES_DIR, exist_ok=True)

    with open(PRODUCTS_FILE, "r") as f:
        products = json.load(f)

    print(f"Found {len(products)} products in {PRODUCTS_FILE}")

    # Separate into game passes and developer products
    game_passes = []  # (id, pass_id)
    dev_products = []  # (id, product_id)
    skipped = 0

    for item in products:
        item_id = item["ID"]
        output = os.path.join(IMAGES_DIR, f"{item_id}.png")
        if os.path.exists(output):
            skipped += 1
            continue

        if "Pass" in item:
            game_passes.append((item_id, item["Pass"]))
        elif "Product" in item:
            dev_products.append((item_id, item["Product"]))

    print(f"Skipping {skipped} already downloaded")
    print(f"Game passes to fetch: {len(game_passes)}")
    print(f"Developer products to fetch: {len(dev_products)}")

    if not game_passes and not dev_products:
        print("Nothing to download!")
        return

    downloaded = 0
    failed = 0

    # --- Game Passes ---
    if game_passes:
        print(f"\n--- Game Passes ---")
        # Map: pass_id -> item_id
        pass_to_item = {pass_id: item_id for item_id, pass_id in game_passes}
        pass_ids = [pass_id for _, pass_id in game_passes]

        for i in range(0, len(pass_ids), BATCH_SIZE):
            batch = pass_ids[i : i + BATCH_SIZE]
            ids_param = ",".join(batch)
            api_url = (
                f"https://thumbnails.roblox.com/v1/game-passes"
                f"?gamePassIds={ids_param}"
                f"&size={THUMBNAIL_SIZE}"
                f"&format=Png"
                f"&isCircular=false"
            )

            try:
                data = fetch_json(api_url)
            except Exception as e:
                print(f"  ✗ Batch API request failed: {e}")
                failed += len(batch)
                continue

            for entry in data.get("data", []):
                target_id = str(entry["targetId"])
                state = entry.get("state")
                image_url = entry.get("imageUrl")
                item_id = pass_to_item.get(target_id, target_id)
                output = os.path.join(IMAGES_DIR, f"{item_id}.png")

                if state != "Completed" or not image_url:
                    print(f"  ✗ {item_id} - state: {state}")
                    failed += 1
                    continue

                try:
                    urllib.request.urlretrieve(image_url, output)
                    downloaded += 1
                    print(f"  ✓ {item_id}")
                except Exception as e:
                    print(f"  ✗ {item_id} - {e}")
                    failed += 1

            if i + BATCH_SIZE < len(pass_ids):
                time.sleep(0.5)

    # --- Developer Products ---
    if dev_products:
        print(f"\n--- Developer Products ---")
        # Map: product_id (from JSON) -> item_id
        prod_to_item = {prod_id: item_id for item_id, prod_id in dev_products}
        product_ids = [prod_id for _, prod_id in dev_products]

        print(f"Resolving TargetIds for {len(product_ids)} developer products...")
        # product_id -> target_id
        prod_to_target = resolve_dev_product_target_ids(product_ids)
        print(f"Resolved {len(prod_to_target)} TargetIds")

        # Build reverse map: target_id -> (product_id, item_id)
        target_to_info = {}
        for prod_id, target_id in prod_to_target.items():
            item_id = prod_to_item[prod_id]
            target_to_info[target_id] = (prod_id, item_id)

        target_ids = list(target_to_info.keys())

        for i in range(0, len(target_ids), BATCH_SIZE):
            batch = target_ids[i : i + BATCH_SIZE]
            ids_param = ",".join(batch)
            api_url = (
                f"https://thumbnails.roblox.com/v1/developer-products/icons"
                f"?developerProductIds={ids_param}"
                f"&size={THUMBNAIL_SIZE}"
                f"&format=Png"
                f"&isCircular=false"
            )

            try:
                data = fetch_json(api_url)
            except Exception as e:
                print(f"  ✗ Batch API request failed: {e}")
                failed += len(batch)
                continue

            for entry in data.get("data", []):
                target_id = str(entry["targetId"])
                state = entry.get("state")
                image_url = entry.get("imageUrl")
                prod_id, item_id = target_to_info.get(target_id, (target_id, target_id))
                output = os.path.join(IMAGES_DIR, f"{item_id}.png")

                if state != "Completed" or not image_url:
                    print(f"  ✗ {item_id} - state: {state}")
                    failed += 1
                    continue

                try:
                    urllib.request.urlretrieve(image_url, output)
                    downloaded += 1
                    print(f"  ✓ {item_id}")
                except Exception as e:
                    print(f"  ✗ {item_id} - {e}")
                    failed += 1

            if i + BATCH_SIZE < len(target_ids):
                time.sleep(0.5)

    total = len([f for f in os.listdir(IMAGES_DIR) if f.endswith(".png")])
    print(f"\nDone! {total} images in {IMAGES_DIR}/ ({downloaded} new, {skipped} skipped, {failed} failed)")


if __name__ == "__main__":
    main()
