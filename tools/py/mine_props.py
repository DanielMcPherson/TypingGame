#!/usr/bin/env python3
"""Mine the DithArt object/item packs into a prop catalog for the level builder.

Scans LevelArt/DithArt/Scifi_Objects/images, images2 and SciFiItems/images and
writes props/catalogs/scifi_props.json: one entry per prop id with its kind
(solid blocks movement, decal is drawn on the floor, wall is drawn on a wall
cell), size in cells, footprint, variants (each a list of animation frames) and
optional run pieces for multi-piece furniture (desks: L/middle/R).

Ids are derived from the file names: numeric prefix dropped, `white_`/`dark_`
palette moved to a suffix (`keyboard_white`), trailing `_NN`, `_L/_R/_N/_S/_E/_W`,
`_open`, colour words and `_H` become variants, `frNN`/`frameNN` become frames.
SciFiItems get an `item_` prefix. OVERRIDES fixes the few files the rules get
wrong. Never hand-edit the JSON; fix the rules and rerun.

Usage: mine_props.py [--sheet out.png]   (run from the project root)
"""
import json
import os
import re
import sys
from collections import OrderedDict

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SOURCES = [
    ("LevelArt/DithArt/Scifi_Objects/images", ""),
    ("LevelArt/DithArt/Scifi_Objects/images2", ""),
    ("LevelArt/DithArt/SciFiItems/images", "item_"),
]
OUT = "props/catalogs/scifi_props.json"
CELL_PX = 32
SKIP = re.compile(r"^(floor|wall)|_example$|^heart$|^\+$|^grenade")
DECAL_WORDS = re.compile(r"blood|stain|damage|debris|^tray|keyboard|^item_")
WALL_WORDS = re.compile(r"_on_wall")
COLOURS = ["blue", "red", "orange", "yellow", "pink", "green", "purple"]
ORIENT = re.compile(r"_(L|R|N|S|E|W|NS|WE|H)$")
# id -> dict of fields to force (footprint, kind, fps, anchor)
OVERRIDES = {
    "generator_blue": {"fps": 8},
    "generator_orange": {"fps": 8},
    "computer_white": {"fps": 4},
    "computer_dark": {"fps": 4},
    "tankbase_white": {"fps": 2},
    "tankbase_dark": {"fps": 2},
    "lab_equipment_anim": {"fps": 3},
    "first_aid_box_small": {"kind": "decal"},
    "first_aid_box_big": {"kind": "solid"},
    "plant_white_h": {"kind": "solid"},
    "plant_dark_h": {"kind": "solid"},
    "tray_counter_white": {"kind": "solid"},
    "tray_counter_dark": {"kind": "solid"},
}
# Props that read as pickups (health, ammo): never used by kits, hand placement only.
PICKUP_LIKE = {"medical_box", "first_aid_box_small", "first_aid_box_big", "weaponbox_with_energycells",
               "item_medbox", "item_first_aid_box", "item_bullets", "item_energy_cell", "item_pill",
               "item_heart", "item_medicine", "item_grenade", "item_mine"}
# Image sets that describe the same prop but read as height variants: drop.
DROP_IDS = {"floor_dark", "wall_dark", "wall_white", "floor01"}


def classify(stem, prefix, folder_tag=""):
    """Return (id, variant, frame or None) for a file stem."""
    s = re.sub(r"^\d+_", "", stem)
    if SKIP.search(s) and not prefix:
        return None
    if prefix == "item_" and re.match(r"^(floor|wall)\d", s):
        return None
    if prefix == "item_" and s in ("heart", "+", "grenade_01", "grenade_02", "grenade_03", "grenade_04"):
        return None
    frame = None
    m = re.search(r"_(?:fr|frame)(\d+)$", s)
    if m:
        frame = int(m.group(1))
        s = s[: m.start()]
    m = re.match(r"^(white_blue|dark_orange|red_purple)_gun_(\d+)$", s)
    if m:
        return ("item_gun", f"{m.group(1)}_{m.group(2)}", None, "")
    palette = ""
    m = re.match(r"^(white|dark)_(.*)$", s)
    if m:
        palette, s = m.group(1), m.group(2)
    # Desks: run pieces.
    m = re.match(r"^desk_(L|middle|R|simple)$", s)
    if m:
        return (f"desk_{palette}", {"L": "start", "middle": "mid", "R": "end", "simple": "single"}[m.group(1)], None, "run_h")
    m = re.match(r"^desk_vertical_(up|middle|down)$", s)
    if m:
        return (f"desk_{palette}_v", {"up": "start", "middle": "mid", "down": "end"}[m.group(1)], None, "run_v")
    # Tanks: creature tops and animated bases.
    m = re.match(r"^liquidtank_top_(\d+)$", s)
    if m:
        return ("tank", m.group(1), None, "")
    m = re.match(r"^liquidtank_(green|red)(_empty)?$", s)
    if m:
        var = m.group(1) + ("_empty" if m.group(2) else "")
        return (f"tankbase_{palette}", var, frame, "")
    # Computers on desks (images: computer_left/right_NN; images2: computer_NN frNN).
    m = re.match(r"^computer_(left|right)_(\d+)$", s)
    if m:
        return (f"deskmonitor_{palette}", f"{m.group(1)}{m.group(2)}", None, "")
    m = re.match(r"^computer_(\d+)$", s)
    if m:
        return (f"computer_{palette}", m.group(1), frame, "")
    m = re.match(r"^lab_equipment_(\d+)$", s)
    if m and frame is not None:
        return ("lab_equipment_anim", m.group(1), frame, "")
    # Plants: plant_in_pot_<palette>_<axis>_[L|R_]NN.
    m = re.match(r"^plant_in_pot_(white|dark)_(vertical|horizontal)_(?:(L|R)_)?(\d+)$", s)
    if m:
        axis = "v" if m.group(2) == "vertical" else "h"
        return (f"plant_{m.group(1)}_{axis}", (m.group(3) or "") + m.group(4), None, "")
    # Lobby furniture: <kind>_<palette>[_orientation][_NN].
    m = re.match(r"^(lobby_table|lobby_chair|sofa)_(white|dark)(?:_(.*))?$", s)
    if m:
        return (f"{m.group(1)}_{m.group(2)}", m.group(3) or "default", None, "")
    m = re.match(r"^tray_return_counter_(white|dark)$", s)
    if m:
        return (f"tray_counter_{m.group(1)}", "default", None, "")
    m = re.match(r"^cabinet_(\d+)(_open)?$", s)
    if m:
        return ("cabinet", m.group(1) + ("_open" if m.group(2) else ""), None, "")
    m = re.match(r"^lab_equipment_(\d+)$", s)
    if m and prefix == "" and folder_tag == "images2":
        return ("lab_equipment2", m.group(1), None, "")
    if s == "keyboard":
        return (f"keyboard_{palette}", "01", None, "")
    m = re.match(r"^keyboard_(\d+)$", s)
    if m:
        return (f"keyboard_{palette}", m.group(1), None, "")
    if s == "debris" and palette:
        return (f"{palette}_debris", "default", None, "")
    m = re.match(r"^debris_(\d+)$", s)
    if m and palette:
        return (f"{palette}_debris", m.group(1), None, "")
    # Items: guns, pills, syringes.
    m = re.match(r"^(white_blue|dark_orange|red_purple)_gun_(\d+)$", s)
    if m:
        return ("item_gun", f"{m.group(1)}_{m.group(2)}", None, "")
    m = re.match(r"^pill_(\d+)(?:_(horizontal|small))?$", s)
    if m:
        return ("item_pill", m.group(1) + ("_" + m.group(2)[0] if m.group(2) else ""), None, "")
    m = re.match(r"^hypodermic_needle_(\w+)$", s)
    if m:
        return ("item_syringe", m.group(1), None, "")
    if s == "riffle":
        s = "rifle"
    s = s.replace("circuit-board", "circuit_board")
    # Generic: trailing number, orientation or colour becomes the variant.
    var = "default"
    m = re.search(r"_(\d+)$", s)
    if m:
        var, s = m.group(1), s[: m.start()]
    m = ORIENT.search(s)
    if m:
        var = m.group(1) + ("" if var == "default" else "_" + var)
        s = s[: m.start()]
    m = re.search(r"_(" + "|".join(COLOURS) + r")$", s)
    if m and prefix:
        var = m.group(1) + ("" if var == "default" else "_" + var)
        s = s[: m.start()]
    m = re.search(r"_open$", s)
    if m:
        var = "open_" + var
        s = s[: m.start()]
    if s == "barrels":
        s = "barrel_pair"
    if s.endswith("_barrels"):
        s = s.replace("_barrels", "_barrel_pair")
    s = re.sub(r"_(big|small)$", lambda mm: mm.group(0), s)
    if palette:
        s = f"{s}_{palette}"
    return (prefix + s, var, frame, "")


def kind_for(pid, size):
    if WALL_WORDS.search(pid):
        return "wall"
    if DECAL_WORDS.search(pid):
        return "decal"
    return "solid"


def opaque_hull(paths):
    """Convex hull (source px, image coordinates) and bounding box of the opaque pixels
    across all frames of a prop, so its collider can match what is drawn. Alpha > 40
    counts as opaque; the hull runs along pixel edges."""
    pts = set()
    bbox = None
    for path in paths:
        im = Image.open(os.path.join(ROOT, path[len("res://"):])).convert("RGBA")
        a = im.split()[3].point(lambda v: 255 if v > 40 else 0)
        bb = a.getbbox()
        if bb is None:
            continue
        bbox = bb if bbox is None else (min(bbox[0], bb[0]), min(bbox[1], bb[1]), max(bbox[2], bb[2]), max(bbox[3], bb[3]))
        w, h = a.size
        px = a.load()
        for y in range(h):
            row = [x for x in range(w) if px[x, y]]
            if row:
                for x in (row[0], row[-1] + 1):
                    pts.add((x, y))
                    pts.add((x, y + 1))
    if not pts:
        return None, None
    pts = sorted(pts)

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lower = []
    for q in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], q) <= 0:
            lower.pop()
        lower.append(q)
    upper = []
    for q in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], q) <= 0:
            upper.pop()
        upper.append(q)
    hull = lower[:-1] + upper[:-1]
    return [list(q) for q in hull], list(bbox)


def main():
    args = sys.argv[1:]
    sheet_out = args[args.index("--sheet") + 1] if "--sheet" in args else None
    props = OrderedDict()
    for folder, prefix in SOURCES:
        full = os.path.join(ROOT, folder)
        for fn in sorted(os.listdir(full)):
            if not fn.endswith(".png"):
                continue
            stem = fn[:-4]
            res = classify(stem, prefix, os.path.basename(folder))
            if res is None:
                continue
            pid, var, frame, run = res
            if pid in DROP_IDS:
                continue
            path = f"res://{folder}/{fn}"
            w, h = Image.open(os.path.join(full, fn)).size
            size = [max(1, w // CELL_PX), max(1, h // CELL_PX)]
            p = props.setdefault(pid, {"kind": None, "size": size, "footprint": list(size), "variants": OrderedDict(), "fps": 6})
            if size != p["size"]:
                p["size"] = [max(p["size"][0], size[0]), max(p["size"][1], size[1])]
                p["footprint"] = list(p["size"])
            if run:
                p["run"] = {"axis": run[-1]} if "run" not in p else p["run"]
                p["run"][var] = path
                continue
            frames = p["variants"].setdefault(var, [])
            if frame is None:
                frames.append(path)
            else:
                while len(frames) < frame:
                    frames.append(None)
                frames[frame - 1] = path
    for pid, p in props.items():
        for var, frames in list(p["variants"].items()):
            p["variants"][var] = [f for f in frames if f]
            if not p["variants"][var]:
                del p["variants"][var]
        if "run" in p:
            r = p["run"]
            if "single" not in r:
                r["single"] = r.get("mid", r.get("start"))
            if not p["variants"]:
                p["variants"]["default"] = [r["single"]]
        p["kind"] = kind_for(pid, p["size"])
        p["animated"] = any(len(fr) > 1 for fr in p["variants"].values())
        for k, v in OVERRIDES.get(pid, {}).items():
            p[k] = v
        if pid in PICKUP_LIKE:
            p["pickup_like"] = True
        if p["kind"] == "solid":
            frames = [f for fr in p["variants"].values() for f in fr]
            hull, bounds = opaque_hull(frames)
            if hull:
                p["hull"] = hull
                p["bounds"] = bounds
    out = {"cell_px": CELL_PX, "scale": 64 // CELL_PX, "props": props}
    os.makedirs(os.path.dirname(os.path.join(ROOT, OUT)), exist_ok=True)
    with open(os.path.join(ROOT, OUT), "w") as f:
        json.dump(out, f, indent=1)
    kinds = {}
    for p in props.values():
        kinds[p["kind"]] = kinds.get(p["kind"], 0) + 1
    print(f"{len(props)} props -> {OUT}  {kinds}")
    if sheet_out:
        render_sheet(props, sheet_out)


def render_sheet(props, out):
    font = ImageFont.truetype(os.path.join(ROOT, "assets/fonts/kenney_future_narrow.ttf"), 12)
    rows = []
    for pid, p in props.items():
        imgs = []
        for var, frames in p["variants"].items():
            imgs.append((var, frames[0]))
        if "run" in p:
            for k in ("start", "mid", "end"):
                if k in p["run"]:
                    imgs.append((k, p["run"][k]))
        rows.append((pid, p, imgs))
    row_h = 84
    S = Image.new("RGB", (1500, len(rows) * row_h + 10), (60, 64, 80))
    d = ImageDraw.Draw(S)
    for i, (pid, p, imgs) in enumerate(rows):
        y = 6 + i * row_h
        d.text((6, y), f"{pid}  [{p['kind']}{' anim' if p['animated'] else ''} {p['size'][0]}x{p['size'][1]}]", font=font, fill=(230, 230, 150))
        x = 6
        for var, path in imgs[:16]:
            im = Image.open(os.path.join(ROOT, path.replace("res://", ""))).convert("RGBA")
            s = min(2, 48 / max(im.size))
            im = im.resize((max(1, int(im.size[0] * s)), max(1, int(im.size[1] * s))), Image.NEAREST)
            S.paste(im, (x, y + 16), im)
            d.text((x, y + 68), var[:10], font=font, fill=(190, 190, 190))
            x += max(70, im.size[0] + 14)
    S.save(out)
    print(f"sheet -> {out}")


if __name__ == "__main__":
    main()
