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

The four DithArt packs share one sheet layout (8 x 24 tiles: blob walls in rows
0-9, wall-face detail in 10-11, floors in 12-18, sign glyphs in 19-21, white
props in 22-23), so only the floor classification and the sign words differ per
pack. Those live in PACKS below; everything else is mined.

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

# Door pieces sit at the same atlas coordinates in every pack: the sliding slab
# (top row 4, bottom row 5) in columns 4-6. The example maps do not all use every
# piece, so they are taken from the sheet rather than from the doors layer.
DOOR_GIDS_H3 = ((37, 38, 39), (45, 46, 47))
DOOR_SLAB = [4, 4]     # the slab the Door scene repeats across its width
VENT_WALL = [1, 10]    # the four-dot hatch in the face strip, for `v` cells

# Per-pack hand classification. Floor groups name the tiles the builder asks for
# (`plain`, `hazard` for door thresholds, `vent`, `grate`, `glow` for panel plates;
# `light` and `diamond` are spare). Weights are how often a variant should turn up.
# `signs` are the floor-sign glyph tiles: two-tile words over one-tile digits.
# The digit rows (19-21, two styles of 0-9) are identical in all four packs.
DIGIT_TILES = {"0": [0, 19], "1": [1, 19], "2": [2, 19], "3": [3, 19], "4": [4, 19],
               "5": [5, 19], "6": [6, 19], "7": [7, 19], "8": [0, 20], "9": [1, 20]}

PACKS = {
    "SciFiTileset": {
        "note": "Station: grey steel corridors and lit plates. Levels 1-2.",
        "floors": {
            "plain":   [([0, 14], 1.0), ([1, 14], 0.25), ([4, 14], 0.1), ([5, 14], 0.1), ([7, 14], 0.05), ([2, 14], 0.05)],
            "light":   [([0, 15], 1.0), ([1, 15], 0.5)],
            "hazard":  [([3, 14], 1.0)],
            "vent":    [([1, 16], 1.0), ([2, 16], 1.0)],
            "grate":   [([5, 17], 1.0), ([6, 17], 1.0), ([7, 17], 1.0)],
            "glow":    [([0, 18], 1.0), ([1, 18], 1.0), ([2, 18], 1.0), ([3, 18], 0.5)],
            "diamond": [([0, 16], 1.0)],
        },
        "sign_words": {"AREA": [[6, 18], [7, 18]], "CARGO": [[4, 21], [5, 21]], "DECK": [[6, 21], [7, 21]]},
    },
    "SciFiTileset2": {
        "note": "Medbay/lab: white panelled walls, clean plates. Rows 4-5 doors are glass.",
        "floors": {
            # (2,14) is empty in this pack; (3,15) is a diagonal hatch, kept out of plain.
            "plain":   [([0, 14], 1.0), ([1, 14], 0.25), ([4, 14], 0.1), ([5, 14], 0.1), ([7, 14], 0.05)],
            "light":   [([0, 15], 1.0), ([1, 15], 0.5), ([2, 15], 0.3)],
            "hazard":  [([3, 14], 1.0)],
            "vent":    [([1, 16], 1.0)],
            "grate":   [([5, 17], 1.0), ([6, 17], 1.0), ([7, 17], 1.0)],
            "glow":    [([0, 18], 1.0), ([1, 18], 1.0), ([2, 18], 1.0), ([3, 18], 0.5)],
            "diamond": [([0, 16], 1.0)],
        },
        "sign_words": {"AREA": [[4, 18], [5, 18]], "CARGO": [[6, 18], [7, 18]],
                       "MED": [[4, 21], [5, 21]], "DECK": [[6, 21], [7, 21]]},
    },
    "AlienShipTileset": {
        "note": "Infested alien ship: grey hull with red lit trim. Sign glyphs are the alien alphabet.",
        "floors": {
            "plain":   [([0, 14], 1.0), ([1, 14], 0.25), ([2, 14], 0.15), ([4, 14], 0.1), ([7, 14], 0.05)],
            "light":   [([0, 15], 1.0), ([1, 15], 0.5)],
            "hazard":  [([3, 14], 1.0)],
            "vent":    [([1, 16], 1.0), ([1, 17], 1.0)],
            "grate":   [([5, 17], 1.0), ([6, 17], 1.0), ([7, 17], 1.0)],
            "glow":    [([0, 18], 1.0), ([1, 18], 1.0), ([2, 18], 1.0), ([3, 18], 0.5)],
            "diamond": [([0, 16], 1.0)],
        },
        "sign_words": {"AREA": [[4, 18], [5, 18]], "CARGO": [[6, 18], [7, 18]],
                       "MED": [[4, 21], [5, 21]], "DECK": [[6, 21], [7, 21]]},
    },
    "OrganicShipTileset": {
        "note": "Organic ship: dark flesh walls, amber glow. No yellow hazard stripes; "
                "(3,14) is the red hatch and stands in for them on door thresholds.",
        "floors": {
            "plain":   [([0, 14], 1.0), ([1, 14], 0.3), ([7, 14], 0.08), ([6, 14], 0.05), ([2, 14], 0.04)],
            "light":   [([0, 15], 1.0), ([1, 15], 0.5)],
            "hazard":  [([3, 14], 1.0)],
            "vent":    [([1, 16], 1.0), ([1, 17], 1.0), ([3, 16], 1.0)],
            "grate":   [([5, 17], 1.0), ([6, 17], 1.0), ([7, 17], 1.0)],
            "glow":    [([0, 18], 1.0), ([1, 18], 1.0), ([2, 18], 1.0), ([3, 18], 0.5)],
            "diamond": [([0, 16], 1.0), ([2, 16], 0.3)],
        },
        "sign_words": {"AREA": [[4, 18], [5, 18]], "CARGO": [[6, 18], [7, 18]],
                       "MED": [[4, 21], [5, 21]], "DECK": [[6, 21], [7, 21]]},
    },
}


def pack_spec(tdir):
    name = tdir.resolve().name
    if name not in PACKS:
        sys.exit("unknown pack %r: add its floor groups and sign words to PACKS in %s"
                 % (name, Path(__file__).name))
    return name, PACKS[name]


def sheet_paths(tdir):
    """(32px sheet, res:// path of the 64px sheet) taken from the pack's own .tsx."""
    tsx = next(iter(sorted((tdir / "Tiled").glob("*.tsx"))))
    src = re.search(r'<image source="([^"]+)"', tsx.read_text()).group(1)
    sheet = (tsx.parent / src).resolve()
    up = sheet.parent / "upscaled" / (sheet.stem + "_64x64.png")
    if not up.exists():
        sys.exit("missing upscaled sheet %s" % up)
    rel = up.relative_to(Path(__file__).resolve().parents[2])
    return sheet, "res://" + rel.as_posix()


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


WALL_ROWS = 12  # rows 0-11 hold wall mass and the face strips; 12+ are floors and glyphs


def mine_template(tpl_dir, sheet_png):
    """Return {key: [col,row]} from the canonical blob-47 template.

    The template paints each slot's 3x3 solid mask in pink, and the sibling PNG
    holds the tile drawn in that slot; the slot's art is matched back to the
    sheet by pixels. The match is forced to be one-to-one (each of the 47 roles
    gets its own tile) by assigning the globally cheapest pairs first: the packs
    whose template PNG is a different revision from their sheet have several
    slots that all match the same plain wall tile best, and without the
    one-to-one rule those roles collapse onto one tile and the walls glitch.
    Candidates are limited to the wall rows so a role can never take a floor.
    """
    mask_img = load_rgba(tpl_dir / "godot_minimal_3x3_autotile_template.png")
    tile_img = load_rgba(tpl_dir / "godot_minimal_3x3_autotile.png")
    sheet = {k: t.astype(int) for k, t in slice_tiles(load_rgba(sheet_png)).items()
             if k[1] < WALL_ROWS and t[..., 3].max() > 0}
    slots = {}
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
        slots["".join(bits[:4] + bits[5:])] = slot.astype(int)
    pairs = sorted((float(((slot - t) ** 2).mean()), key, tile)
                   for key, slot in slots.items() for tile, t in sheet.items())
    result, scores, taken = {}, {}, set()
    for mse, key, tile in pairs:
        if key in result or tile in taken:
            continue
        result[key] = list(tile)
        scores[key] = round(mse, 2)
        taken.add(tile)
    return result, scores


def foreign_firstgid(path, default):
    """The firstgid of the second tileset in the map, or `default` when the map
    uses only its own pack."""
    gids = [int(g) for g in re.findall(r'<tileset firstgid="(\d+)"', path.read_text())]
    later = [g for g in gids if g > 1]
    return min(later) if later else default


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


def mine_tmx(path, max_gid):
    """max_gid: the first gid of any *other* tileset in the map; tiles at or above
    it belong to a separate pack (the SciFi example map also draws items) and are
    ignored."""
    w, h, L = parse_tmx(path)
    walls = [g if 0 < g < max_gid else 0 for g in L["walls"]]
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
    floors = Counter(g for g, s in zip(L["base"], solid) if g and not s and g < max_gid)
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
    pack_name, spec = pack_spec(tdir)
    sheet_png, sheet_res = sheet_paths(tdir)
    if "--sheet-res" in args:
        sheet_res = args[args.index("--sheet-res") + 1]
    sheet_img = Image.open(sheet_png)
    rows = sheet_img.size[1] // TILE
    if sheet_img.size[0] // TILE != COLUMNS:
        sys.exit("%s is %d tiles wide; this miner assumes %d" % (sheet_png.name, sheet_img.size[0] // TILE, COLUMNS))
    tmx = next(iter(sorted((tdir / "Tiled").glob("*.tmx"))))

    template, scores = mine_template(tdir / "texture" / "godot_template", sheet_png)
    key_gid, gid_key, floor_counts, shadows, doors = mine_tmx(tmx, foreign_firstgid(tmx, COLUMNS * rows + 1))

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

    # Floor groups are hand-classified from the sheet (rows 12-18) in PACKS above.
    # The tmx only informs weights: tiles the artist used often get higher weight.
    opaque = {(c, r) for r in range(rows) for c in range(COLUMNS)
              if np.array(sheet_img.convert("RGBA"))[r * TILE:(r + 1) * TILE, c * TILE:(c + 1) * TILE, 3].max() > 0}
    missing = [(g, t) for g, es in spec["floors"].items() for t, _ in es if tuple(t) not in opaque]
    if missing:
        sys.exit("%s: floor tiles are blank on the sheet: %s" % (pack_name, missing))
    floors = {}
    for group, entries in spec["floors"].items():
        floors[group] = [{"tile": t, "gid": t[1] * COLUMNS + t[0] + 1, "w": w} for t, w in entries]
    # 2x2 plates (dark cols 0-1, light cols 2-3 of rows 12-13) for a later multi-tile pass
    plates = {"dark": [[0, 12], [1, 12], [0, 13], [1, 13]], "light": [[2, 12], [3, 12], [2, 13], [3, 13]]}
    grouped = {tuple(e["tile"]) for es in floors.values() for e in es}
    unassigned = [{"tile": gid_to_tile(g), "gid": g, "count": n} for g, n in floor_counts.most_common()
                  if tuple(gid_to_tile(g)) not in grouped]

    door_tiles = sorted(doors)
    door_entry = {}
    top, bottom = DOOR_GIDS_H3
    if all(tuple(gid_to_tile(g)) in opaque for g in top + bottom):
        door_entry = {
            "h1": {"top": gid_to_tile(top[1]), "bottom": gid_to_tile(bottom[1])},
            "h3": {"top": [gid_to_tile(g) for g in top], "bottom": [gid_to_tile(g) for g in bottom]},
            "slab": DOOR_SLAB,
        }

    catalog = {
        "pack": pack_name,
        "note": spec["note"],
        "sheet": sheet_res,
        "tile_size": 64, "columns": COLUMNS, "rows": rows,
        "key_order": "NW N NE W E SW S SE",
        "walls": walls,
        "wall_fallback": [0, 0],
        "debug_fallback": [3, 14],
        "floors": floors,
        "doors": door_entry,
        "signs": {"words": spec["sign_words"], "digits": DIGIT_TILES},
        "vent_wall": VENT_WALL if tuple(VENT_WALL) in opaque else None,
        "plates_2x2": plates,
        # Style rules, evaluated before pattern lookup. Downward-facing hull walls
        # (void below, anything but void above) show the face strip, as in test.tscn.
        # No style rules: the sets are used the artist's way (wall mass everywhere,
        # faces only on downward edges), which the template mapping already gives.
        "rules": [],
        "shadows": {k: [{"tile": gid_to_tile(g), "gid": g, "w": round(n / max(c.values()), 3)} for g, n in c.most_common()] for k, c in sorted(shadows.items())},
        "_unassigned_floor": unassigned,
        "_conflicts": conflicts,
        "_template_match_mse": scores,
    }
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(catalog, indent=1))
    print(f"{pack_name} -> sheet {sheet_res}")
    print(f"template keys: {len(template)}  tmx keys: {len(key_gid)}  total wall keys: {len(walls)}")
    print(f"wall tiles referenced: {len({tuple(e['tile']) for es in walls.values() for e in es})}")
    print(f"floors plain: {len(floors['plain'])}  unassigned: {len(unassigned)}  shadows keys: {len(shadows)}  doors in tmx: {door_tiles}")
    print(f"sign words: {sorted(spec['sign_words'])}")
    print(f"conflicts: {len(conflicts)}")
    for c in conflicts:
        print("  ", c)
    print("wrote", out)


if __name__ == "__main__":
    main()
