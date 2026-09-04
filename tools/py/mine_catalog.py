#!/usr/bin/env python3
"""Mine a tile catalog for a DithArt tileset from the pack's own metadata.

Sources, in order of authority:
  1. godot_template/godot_minimal_3x3_autotile{,_template}.png - the artist's
     canonical blob-47 mapping. The template paints each slot's 3x3 solid mask
     in pink; the sibling PNG holds the tile drawn in that slot. Matching the
     slot pixels against the 32px sheet gives (8-neighbour key -> tile).
  2. Tiled/example.tmx - the artist's hand-made example map. Every wall cell's
     8-neighbour pattern is tallied per tile, which yields decorated alternates
     for the canonical keys plus extra keys the template does not cover.
     Floors, doors and shadows are mined from their own layers.

Output: a JSON catalog (see README in the file header of tile_catalog.gd).
Keys are 8-char bit strings in the order NW N NE W E SW S SE, '1' = solid.
Tiles are [col, row] atlas coordinates (identical for the 32px and 64px sheets).

Usage: mine_catalog.py <tileset_dir> <out.json> [--sheet-res res://...64x64.png]
"""
import json
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path

import numpy as np
from PIL import Image

TILE = 32
COLUMNS = 8
NEIGHBOURS = [(-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (0, 1), (1, 1)]


def gid_to_tile(gid):
    return [(gid - 1) % COLUMNS, (gid - 1) // COLUMNS]


def load_rgba(path):
    return np.array(Image.open(path).convert("RGBA"))


def slice_tiles(img):
    rows, cols = img.shape[0] // TILE, img.shape[1] // TILE
    return {(c, r): img[r * TILE:(r + 1) * TILE, c * TILE:(c + 1) * TILE] for r in range(rows) for c in range(cols)}


def is_pink(px):
    r, g, b, a = (int(v) for v in px)
    return a > 0 and r > 180 and g < 140 and b < 160


def mine_template(tdir):
    """Return {key: [col,row]} from the canonical blob-47 template."""
    mask_img = load_rgba(tdir / "godot_minimal_3x3_autotile_template.png")
    tile_img = load_rgba(tdir / "godot_minimal_3x3_autotile.png")
    sheet = slice_tiles(load_rgba(tdir.parent / "scifi_tileset_01.png"))
    result, scores = {}, {}
    for (c, r), slot in slice_tiles(tile_img).items():
        if slot[..., 3].max() == 0:
            continue  # the empty slot
        mask = mask_img[r * TILE:(r + 1) * TILE, c * TILE:(c + 1) * TILE]
        bits = []
        for sy in range(3):
            for sx in range(3):
                px = mask[int((sy + 0.5) * TILE / 3), int((sx + 0.5) * TILE / 3)]
                bits.append("1" if is_pink(px) else "0")
        if bits[4] != "1":
            continue  # centre must be solid for a wall tile
        key = "".join(bits[:4] + bits[5:])
        best = min(((((slot.astype(int) - t.astype(int)) ** 2).mean(), k) for k, t in sheet.items()))
        result[key] = list(best[1])
        scores[key] = round(float(best[0]), 2)
    return result, scores


def parse_tmx(path):
    text = path.read_text()
    m = re.search(r'<map[^>]*\swidth="(\d+)"[^>]*\sheight="(\d+)"', text)
    w, h = int(m.group(1)), int(m.group(2))
    layers = {}
    for name, body in re.findall(r'<layer[^>]*name="([^"]+)"[^>]*>.*?<data[^>]*>(.*?)</data>', text, re.S):
        gids = [int(v) & 0x0FFFFFFF for v in body.replace("\n", "").split(",") if v.strip()]
        layers[name] = gids
    return w, h, layers


def key_at(solid, w, h, x, y):
    bits = []
    for dx, dy in NEIGHBOURS:
        nx, ny = x + dx, y + dy
        bits.append("1" if 0 <= nx < w and 0 <= ny < h and solid[ny * w + nx] else "0")
    return "".join(bits)


def mine_tmx(path):
    w, h, L = parse_tmx(path)
    walls = [g if 0 < g < 193 else 0 for g in L["walls"]]
    solid = [1 if g else 0 for g in walls]
    key_gid = defaultdict(Counter)
    gid_key = defaultdict(Counter)
    for y in range(h):
        for x in range(w):
            g = walls[y * w + x]
            if not g:
                continue
            k = key_at(solid, w, h, x, y)
            key_gid[k][g] += 1
            gid_key[g][k] += 1
    # floors: base layer under non-wall cells
    floors = Counter(g for g, s in zip(L["base"], solid) if g and not s and g < 193)
    # shadows: keyed by the floor cell's wall-neighbour pattern
    shadows = defaultdict(Counter)
    for y in range(h):
        for x in range(w):
            g = L["shadows"][y * w + x]
            if g and not solid[y * w + x]:
                shadows[key_at(solid, w, h, x, y)][g] += 1
    doors = Counter(g for g in L["doors"] if g)
    return key_gid, gid_key, floors, shadows, doors


def main():
    args = sys.argv[1:]
    if len(args) < 2:
        sys.exit(__doc__)
    tdir = Path(args[0])
    out = Path(args[1])
    sheet_res = "res://LevelArt/DithArt/SciFiTileset/texture/upscaled/scifi_tileset_01_64x64.png"
    if "--sheet-res" in args:
        sheet_res = args[args.index("--sheet-res") + 1]

    template, scores = mine_template(tdir / "texture" / "godot_template")
    key_gid, gid_key, floor_counts, shadows, doors = mine_tmx(tdir / "Tiled" / "example.tmx")

    walls = {}
    for key, tile in sorted(template.items()):
        walls[key] = [{"tile": tile, "gid": tile[1] * COLUMNS + tile[0] + 1, "w": 1.0, "src": "template"}]
    conflicts = []
    # A tile the template assigns to one key is never offered as an alternate for
    # another key: the artist's example uses a few thin-wall pieces decoratively
    # in contexts where, without the overlay layers, they read as glitches.
    tile_to_template_key = {tuple(t): k for k, t in template.items()}
    for key, gids in sorted(key_gid.items()):
        entries = walls.setdefault(key, [])
        present = {tuple(e["tile"]) for e in entries}
        top = max(gids.values())
        for gid, n in gids.most_common():
            tile = gid_to_tile(gid)
            if tuple(tile) in present:
                continue
            if tuple(tile) in tile_to_template_key and tile_to_template_key[tuple(tile)] != key:
                continue
            w = 1.0 if not entries else max(0.05, min(1.0, round(n / top, 3)))
            entries.append({"tile": tile, "gid": gid, "w": w, "src": f"tmx:{n}"})
            present.add(tuple(tile))
    walls = {k: v for k, v in walls.items() if v}  # keys whose only candidates were rejected
    # gids whose dominant tmx key disagrees with the template key for that tile
    for gid, keys in gid_key.items():
        dom, n = keys.most_common(1)[0]
        tk = tile_to_template_key.get(tuple(gid_to_tile(gid)))
        if tk and tk != dom:
            conflicts.append({"gid": gid, "tile": gid_to_tile(gid), "template_key": tk, "tmx_key": dom, "tmx_count": n})

    # Floor groups are hand-classified from the sheet (rows 12-18). The tmx only
    # informs weights: tiles the artist used often get higher weight.
    FLOOR_GROUPS = {
        "plain":  [([0, 14], 1.0), ([1, 14], 0.25), ([4, 14], 0.1), ([5, 14], 0.1), ([7, 14], 0.05), ([2, 14], 0.05)],
        "light":  [([0, 15], 1.0), ([1, 15], 0.5)],
        "hazard": [([3, 14], 1.0)],
        "vent":   [([1, 16], 1.0), ([2, 16], 1.0)],
        "grate":  [([5, 17], 1.0), ([6, 17], 1.0), ([7, 17], 1.0)],
        "glow":   [([0, 18], 1.0), ([1, 18], 1.0), ([2, 18], 1.0), ([3, 18], 0.5)],
        "diamond": [([0, 16], 1.0)],
    }
    floors = {}
    for group, entries in FLOOR_GROUPS.items():
        floors[group] = [{"tile": t, "gid": t[1] * COLUMNS + t[0] + 1, "w": w} for t, w in entries]
    # 2x2 plates (dark cols 0-1, light cols 2-3 of rows 12-13) for a later multi-tile pass
    plates = {"dark": [[0, 12], [1, 12], [0, 13], [1, 13]], "light": [[2, 12], [3, 12], [2, 13], [3, 13]]}
    grouped = {tuple(e["tile"]) for es in floors.values() for e in es}
    unassigned = [{"tile": gid_to_tile(g), "gid": g, "count": n} for g, n in floor_counts.most_common()
                  if tuple(gid_to_tile(g)) not in grouped]

    door_tiles = sorted(doors)
    door_entry = {}
    if {37, 38, 39, 45, 46, 47} <= set(door_tiles):
        door_entry = {
            "h1": {"top": gid_to_tile(38), "bottom": gid_to_tile(46)},
            "h3": {"top": [gid_to_tile(g) for g in (37, 38, 39)], "bottom": [gid_to_tile(g) for g in (45, 46, 47)]},
        }

    catalog = {
        "sheet": sheet_res,
        "tile_size": 64, "columns": COLUMNS, "rows": 24,
        "key_order": "NW N NE W E SW S SE",
        "walls": walls,
        "wall_fallback": [0, 0],
        "debug_fallback": [3, 14],
        "floors": floors,
        "doors": door_entry,
        "plates_2x2": plates,
        # Style rules, evaluated before pattern lookup. Downward-facing hull walls
        # (void below, anything but void above) show the face strip, as in test.tscn.
        "rules": [
            # A downward corridor leaving a room through its (face-strip) bottom wall:
            # the face row ends with the same caps the artist uses at doorway gaps.
            # Alternative look: door-post pillar heads, tile (2,0); give it its own key if wanted.
            {"name": "bottom_gap_right_cap", "N": "floor", "S": "wall", "W": "wall", "E": "floor", "use": "11010000"},
            {"name": "bottom_gap_left_cap", "N": "floor", "S": "wall", "E": "wall", "W": "floor", "use": "01101000"},
            {"name": "hull_face", "S": "void", "N": "notvoid", "use": "11111000"},
        ],
        "shadows": {k: [{"tile": gid_to_tile(g), "gid": g, "w": round(n / max(c.values()), 3)} for g, n in c.most_common()] for k, c in sorted(shadows.items())},
        "_unassigned_floor": unassigned,
        "_conflicts": conflicts,
        "_template_match_mse": scores,
    }
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(catalog, indent=1))
    print(f"template keys: {len(template)}  tmx keys: {len(key_gid)}  total wall keys: {len(walls)}")
    print(f"wall tiles referenced: {len({tuple(e['tile']) for es in walls.values() for e in es})}")
    print(f"floors plain: {len(floors['plain'])}  unassigned: {len(unassigned)}  shadows keys: {len(shadows)}  doors: {door_tiles}")
    print(f"conflicts: {len(conflicts)}")
    for c in conflicts:
        print("  ", c)
    print("wrote", out)


if __name__ == "__main__":
    main()
