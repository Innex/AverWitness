#!/usr/bin/env python3
"""Download the CC0 assets used by the prologue into res://assets/.

Sources: Poly Haven (https://polyhaven.com, CC0) and game-icons.net
(https://game-icons.net, CC BY 3.0, see assets/CREDITS.md). Re-running skips
files that already exist. Usage:  python3 tools/fetch_assets.py
"""
import json
import os
import subprocess
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
RES = "1k"

HDRIS = [
    "belfast_sunset_puresky",          # dock at dusk
    "kloppenheim_07_puresky",          # overcast crossing
    "kloofendal_misty_morning_puresky",# Tutorial Island morning
    "industrial_sunset_puresky",       # the dream (sky only, no skyline)
]

TEXTURES = [
    "coast_sand_01", "forrest_ground_01", "brown_mud_leaves_01", "cobblestone_floor_04",
    "mossy_rock", "wooden_planks", "dark_wooden_planks", "worn_mossy_plasterwall",
    "thatch_roof_angled", "hessian_230", "bark_brown_02", "coast_sand_rocks_02",
]

MODELS = [
    "dutch_ship_medium", "ship_pinnace", "modular_wooden_pier", "wooden_lantern_01",
    "wooden_crate_01", "wooden_crate_02", "wooden_barrels_01", "wooden_bucket_01",
    "cannon_01", "boulder_01", "rock_moss_set_01", "tree_stump_01", "dead_tree_trunk",
    "fern_02", "grass_medium_01", "stone_fire_pit",
]

# UI icons from game-icons.net: name -> author/icon (white on transparent).
ICONS = {
    "potion": "delapouite/health-potion",
    "relic": "lorc/gem-pendant",
    "essence": "lorc/aura",
    "attack_light": "lorc/broadsword",
    "attack_heavy": "lorc/sword-wound",
    "roll": "lorc/dodging",
    "health": "lorc/heart-organ",
    "interact": "lorc/hand",
    "compass": "lorc/compass",
    "death": "lorc/skull-crossed-bones",
    "echo": "lorc/third-eye",
    "plague": "delapouite/plague-doctor-profile",
}

# Texture maps we use, mapped to the file name we store.
MAPS = {"Diffuse": "albedo", "nor_gl": "normal", "Rough": "rough"}


def curl_json(url):
    out = subprocess.run(["curl", "-sfL", "--max-time", "60", url], capture_output=True, check=True)
    return json.loads(out.stdout)


def download(url, dest):
    if os.path.exists(dest) and os.path.getsize(dest) > 0:
        return
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    subprocess.run(["curl", "-sfL", "--retry", "3", "--max-time", "300", "-o", dest, url], check=True)
    print("  ", os.path.relpath(dest, ROOT))


def fetch_hdri(name):
    files = curl_json(f"https://api.polyhaven.com/files/{name}")
    download(files["hdri"][RES]["hdr"]["url"], os.path.join(ROOT, "hdri", f"{name}.hdr"))


def fetch_texture(name):
    files = curl_json(f"https://api.polyhaven.com/files/{name}")
    for key, short in MAPS.items():
        if key not in files:
            continue
        entry = files[key][RES]
        f = entry.get("jpg") or entry.get("png")
        ext = "jpg" if "jpg" in entry else "png"
        download(f["url"], os.path.join(ROOT, "textures", name, f"{short}.{ext}"))


def fetch_model(name):
    files = curl_json(f"https://api.polyhaven.com/files/{name}")
    g = files["gltf"][RES]["gltf"]
    base = os.path.join(ROOT, "models", name)
    download(g["url"], os.path.join(base, f"{name}.gltf"))
    for rel, inc in g.get("include", {}).items():
        download(inc["url"], os.path.join(base, rel))


def fetch_icon(name):
    download(f"https://game-icons.net/icons/ffffff/transparent/1x1/{ICONS[name]}.svg",
             os.path.join(ROOT, "icons", f"{name}.svg"))


def main():
    for label, items, fn in (("HDRIs", HDRIS, fetch_hdri), ("Textures", TEXTURES, fetch_texture),
                             ("Models", MODELS, fetch_model), ("Icons", list(ICONS), fetch_icon)):
        print(label)
        for n in items:
            try:
                fn(n)
            except Exception as e:  # keep going; report at the end
                print(f"  !! {n}: {e}", file=sys.stderr)


if __name__ == "__main__":
    main()
