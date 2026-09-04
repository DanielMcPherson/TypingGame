#!/usr/bin/env python3
"""One-off converter: Godot 3 prototype level scene -> draft .level shape file.

The prototype paints floor everywhere on a 64px TileMap and draws thin walls on
a 32px TileMap (scale 0.5). This script recovers the playable floor region by
flood-filling from the player over 64px cells that contain no wall subcell, then
writes the shape grid plus room rectangles and entity markers.

The output is a DRAFT. Expect to hand-fix diagonal gaps, one-cell partitions,
room rectangles and any entity that landed on a wall.

Usage: convert_proto_level.py <Tutorial.tscn> <out.level> [--room-scene Room.tscn]
"""
import re
import sys
from collections import deque
from pathlib import Path

CELL = 64
WALL_THICKNESS = 2


def parse_scene(text):
    """Return (nodes in order, sub_resources) with parent chains resolved to paths."""
    shapes = {}
    for m in re.finditer(r'\[sub_resource type="RectangleShape2D" id=(\d+)\]\s*extents = Vector2\( ([\d.\-]+), ([\d.\-]+) \)', text):
        shapes[m.group(1)] = (float(m.group(2)), float(m.group(3)))
    nodes = {}
    order = []
    for m in re.finditer(r'\[node name="([^"]+)"([^\]]*)\](.*?)(?=\n\[node|\n\[connection|\Z)', text, re.S):
        name, attrs, body = m.groups()
        pm = re.search(r'parent="([^"]*)"', attrs)
        parent = pm.group(1) if pm else None
        path = name if parent in (None, ".") else parent + "/" + name
        pos = re.search(r'^position = Vector2\( ([\d.\-]+), ([\d.\-]+) \)', body, re.M)
        sh = re.search(r'shape = SubResource\( (\d+) \)', body)
        ty = re.search(r'type="(\w+)"', attrs)
        inst = re.search(r'instance=ExtResource\( (\d+) \)', attrs)
        txt = re.search(r'^text = "([^"]*)"', body, re.M)
        nodes[path] = dict(
            name=name, parent=parent if parent != "." else "", path=path,
            type=ty.group(1) if ty else None, instance=inst.group(1) if inst else None,
            pos=(float(pos.group(1)), float(pos.group(2))) if pos else (0.0, 0.0),
            extents=shapes.get(sh.group(1)) if sh else None, text=txt.group(1) if txt else None,
            body=body,
        )
        order.append(path)
    return nodes, order


def decode_tile_data(body):
    m = re.search(r"tile_data = PoolIntArray\((.*?)\)", body, re.S)
    v = [int(t) for t in m.group(1).split(",")]
    cells = set()
    for i in range(0, len(v), 3):
        idx = v[i]
        x = idx & 0xFFFF
        if x >= 0x8000:
            x -= 0x10000
        cells.add((x, idx >> 16))
    return cells


def gpos(nodes, path):
    n = nodes[path]
    x, y = n["pos"]
    if n["parent"]:
        if n["parent"] in nodes:
            px, py = gpos(nodes, n["parent"])
            return x + px, y + py
    return x, y


def main():
    args = sys.argv[1:]
    if len(args) < 2:
        sys.exit(__doc__)
    src = Path(args[0])
    out = Path(args[1])
    room_scene = Path(args[args.index("--room-scene") + 1]) if "--room-scene" in args else None

    text = src.read_text()
    nodes, order = parse_scene(text)

    # Merge default children of instanced Room.tscn (e.g. Room3's default spawn markers).
    if room_scene:
        rnodes, rorder = parse_scene(room_scene.read_text())
        for path in list(order):
            n = nodes[path]
            if n["instance"] and re.search(r'path="res://Scenes/Room.tscn" type="PackedScene" id=%s\]' % n["instance"], text):
                for rp in rorder:
                    rn = rnodes[rp]
                    if rp == "Room" or not rn["parent"] and rp == rorder[0]:
                        continue
                    sub = rp  # paths inside Room.tscn are relative to its root
                    full = path + "/" + sub
                    if full not in nodes:
                        nn = dict(rn)
                        nn["path"] = full
                        nn["parent"] = path if not rn["parent"] else path + "/" + rn["parent"]
                        nodes[full] = nn
                        order.append(full)
                    else:
                        # override keeps its own position; fill missing extents from default
                        if nodes[full]["extents"] is None:
                            nodes[full]["extents"] = rn["extents"]
                if nodes[path]["extents"] is None:
                    nodes[path]["extents"] = rnodes.get("CollisionShape2D", {}).get("extents")

    floors = decode_tile_data(nodes["Floors"]["body"])
    walls32 = decode_tile_data(nodes["Walls"]["body"])
    wall64 = {(x // 2, y // 2) for x, y in walls32}
    floor64 = floors - wall64

    px, py = gpos(nodes, "Player")
    start = (int(px // CELL), int(py // CELL))

    # The level ends at the Exit area; its cells are floor but the fill must not
    # expand past them (the prototype's exit corridor is open-ended).
    barrier = set()
    for path in order:
        n = nodes[path]
        if n["name"] == "Exit" and n["type"] == "Area2D":
            shape_path = path + "/CollisionShape2D"
            ext = nodes[shape_path]["extents"] if shape_path in nodes else None
            if ext:
                sx, sy = gpos(nodes, shape_path)
                for yy in range(int((sy - ext[1]) // CELL), int((sy + ext[1] - 1) // CELL) + 1):
                    for xx in range(int((sx - ext[0]) // CELL), int((sx + ext[0] - 1) // CELL) + 1):
                        barrier.add((xx, yy))

    seen = set()
    q = deque([start])
    while q:
        c = q.popleft()
        if c in seen or c not in floor64:
            continue
        seen.add(c)
        if c in barrier:
            continue
        x, y = c
        q.extend([(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)])
    if not seen:
        sys.exit("flood fill found no floor at player cell %s" % (start,))

    min_x = min(c[0] for c in seen) - WALL_THICKNESS
    min_y = min(c[1] for c in seen) - WALL_THICKNESS
    max_x = max(c[0] for c in seen) + WALL_THICKNESS
    max_y = max(c[1] for c in seen) + WALL_THICKNESS
    W, H = max_x - min_x + 1, max_y - min_y + 1
    grid = [[" "] * W for _ in range(H)]
    for x, y in seen:
        grid[y - min_y][x - min_x] = "."

    def to_cell(gx, gy):
        return int(gx // CELL) - min_x, int(gy // CELL) - min_y

    PRECEDENCE = "PEDc123456789hgt"
    overflow = []
    warnings = []

    def place(ch, gx, gy, label):
        cx, cy = to_cell(gx, gy)
        if not (0 <= cx < W and 0 <= cy < H) or grid[cy][cx] == " ":
            warnings.append(f"{label} ({ch}) at cell {cx},{cy} is not on floor; written to [entities]")
            overflow.append(f"{ch} {label} {cx} {cy}  # off-floor")
            return
        cur = grid[cy][cx]
        if cur == ".":
            grid[cy][cx] = ch
        elif PRECEDENCE.index(ch) < PRECEDENCE.index(cur):
            overflow.append(f"{cur} {label}_displaced {cx} {cy}")
            grid[cy][cx] = ch
        else:
            overflow.append(f"{ch} {label} {cx} {cy}")

    rooms = []
    comments = []
    for path in order:
        n = nodes[path]
        name = n["name"]
        gx, gy = gpos(nodes, path)
        if path == "Player":
            place("P", gx, gy, "Player")
        elif n["type"] == "Area2D" and n["parent"] == "Rooms" or (n["instance"] and n["parent"] == "Rooms"):
            shape_path = path + "/CollisionShape2D"
            ext = nodes[shape_path]["extents"] if shape_path in nodes and nodes[shape_path]["extents"] else n["extents"]
            if ext:
                sx, sy = gpos(nodes, shape_path) if shape_path in nodes else (gx, gy)
                x0, y0 = to_cell(sx - ext[0] + 1, sy - ext[1] + 1)
                x1, y1 = to_cell(sx + ext[0] - 1, sy + ext[1] - 1)
                if name == "Exit":
                    place("E", gx, gy, "Exit")
                    comments.append(f"exit_width Exit {max(1, x1 - x0 + 1)}")
                else:
                    # Snap the rect to the floor cells it actually contains.
                    inside = [(cx, cy) for cy in range(y0, y1 + 1) for cx in range(x0, x1 + 1)
                              if 0 <= cx < W and 0 <= cy < H and grid[cy][cx] != " "]
                    if inside:
                        # Keep only rows/cols that are mostly floor, so a rect that
                        # overlaps a corridor mouth does not stretch into the corridor.
                        from collections import Counter
                        rows, cols = Counter(c[1] for c in inside), Counter(c[0] for c in inside)
                        keep_r = [r for r, n in rows.items() if n >= 0.5 * max(rows.values())]
                        keep_c = [c for c, n in cols.items() if n >= 0.5 * max(cols.values())]
                        x0, x1, y0, y1 = min(keep_c), max(keep_c), min(keep_r), max(keep_r)
                    rooms.append((name, x0, y0, x1 - x0 + 1, y1 - y0 + 1))
        elif n["type"] == "Node2D" and n["parent"] == "Rooms":
            pass  # Hallway container; its children are handled below
        elif n["type"] == "Position2D" and "SpawnLocations" in path or (n["type"] == "Position2D" and "Wave" in path):
            if "Camera" in path:
                continue
            wave = "2" if re.search(r"Second|2nd|Wave2", path.rsplit("/", 1)[0]) else "1"
            place(wave, gx, gy, path.replace("Rooms/", ""))
        elif name in ("SpawnTrigger", "RemoveArrow") and n["type"] == "Area2D":
            place("t", gx, gy, path.replace("Rooms/", ""))
        elif name.startswith("Heart"):
            place("h", gx, gy, path.replace("Rooms/", ""))
        elif name.startswith("Grenade"):
            place("g", gx, gy, path.replace("Rooms/", ""))
        elif name == "DoorLock":
            place("c", gx, gy, "DoorLock")
        elif name.startswith("Arrow"):
            cx, cy = to_cell(gx, gy)
            comments.append(f"# arrow {path.replace('Rooms/', '')} {cx} {cy}")
        elif path.startswith("Prompts/") and n["type"] == "Label":
            comments.append(f"# prompt {path.split('/')[1]} text=\"{n['text']}\"")

    # sanity: rooms containing void, thin partitions
    for name, x, y, w, h in rooms:
        void = sum(1 for yy in range(y, y + h) for xx in range(x, x + w) if not (0 <= xx < W and 0 <= yy < H) or grid[yy][xx] == " ")
        if void:
            warnings.append(f"room {name} rect {x} {y} {w} {h} covers {void} non-floor cells; snap it to the floor")
    thin = 0
    for yy in range(H):
        for xx in range(W):
            if grid[yy][xx] != " ":
                continue
            if 0 < xx < W - 1 and grid[yy][xx - 1] != " " and grid[yy][xx + 1] != " ":
                thin += 1
            elif 0 < yy < H - 1 and grid[yy - 1][xx] != " " and grid[yy + 1][xx] != " ":
                thin += 1
    if thin:
        warnings.append(f"{thin} one-cell partitions between floor regions; walls need 2 cells, widen them")

    lines = [f"# {out.stem}: machine draft converted from {src.name}. Hand-fix before use.",
             f"# origin offset applied: prototype cell ({min_x},{min_y}) -> grid (0,0)",
             "[meta]", f"name = {out.stem.capitalize()}", "seed = 20260904",
             f"wall_thickness = {WALL_THICKNESS}  # uniform; the new style uses wall_top=2 and 1 elsewhere",
             "void_is_solid = true", "camera_zoom = 1.0",
             "catalog = res://tiles/catalogs/scifi_01.json", "tileset = res://tiles/scifi_01_tileset.tres",
             "", "[rooms]", "# name = x y w h"]
    lines += [f"{n} = {x} {y} {w} {h} nofill" for n, x, y, w, h in rooms]
    lines += ["", "[grid]",
              "# '.' floor  ' ' void  P player  E exit  D door  c doorlock computer",
              "# h heart  g grenade  t spawn trigger  1-9 spawn marker (digit = wave)",
              "# H hazard floor  V vent floor  G grate floor  '#' forced wall"]
    lines += ["".join(row).rstrip() for row in grid]
    lines += ["[end]", "", "[entities]", "# type name x y [key=value]"]
    lines += overflow + comments
    out.write_text("\n".join(lines) + "\n")
    print(f"floor cells: {len(seen)}  grid {W}x{H}  rooms: {len(rooms)}  overflow: {len(overflow)}")
    for w in warnings:
        print("WARN", w)
    print("wrote", out)


if __name__ == "__main__":
    main()
