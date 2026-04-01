# GTDCDN - Garden TD Unit Image CDN

Static image repository for all Garden TD units, sourced from Roblox assets.

## Structure

```
images/
  unit_tomato_plant.png
  unit_pineapple.png
  ...
units.json          # Unit metadata (ID, name, icon asset ID, rarity)
download.sh         # Script to fetch/refresh all images from Roblox
```

## Usage

Access unit images by their unit ID:

```
https://<your-cdn-domain>/images/<unit_id>.png
```

Example:
```
https://<your-cdn-domain>/images/unit_tomato_plant.png
```

## Downloading Images

Requires `jq` and `curl`.

```bash
chmod +x download.sh
./download.sh
```

The script downloads all unit icons from Roblox's asset delivery API concurrently (10 at a time). Already-downloaded images are skipped.

## Hosting

Serve as a static site via GitHub Pages, Cloudflare Pages, Netlify, or any static file host. Point the root of this repo as the site root.
