#!/usr/bin/env python3
"""Level-start continuity (TODO 3): Level N+1 opens on a copy of Level N's last room.

The last room is the lettered room whose wall holds the near door of the exit airlock
(the `D`, `E`, `D` run). The copy keeps the room's shape, its two airlock doors and
three cells of hall beyond, with every entity cleared, the room's other openings walled
up and no `E`, so both doors are simply shut (no console opens them) and the player
starts in the hall.

  opening.py extract levels/level2.level [--letter A]
      prints the copy as grid rows, then the props lines and room options to paste.
  opening.py check
      for each consecutive pair in autoload/game_flow.gd LEVELS, checks that the next
      level holds a room of the same name whose walls, floor and doors match the
      previous level's last room (furniture, decals and entities are not compared).

Generators import `extract` and paste `Opening.rows` into their grid.
"""
import re
import sys
from pathlib import Path

ROOM_LETTERS = "ABCFIJKLMNOQRSTUWXYZ"
KEEP = set("#. DHVGv")          # shape characters; everything else is an entity
ROOT = Path(__file__).resolve().parents[2]


class Level:
    def __init__(self, path):
        self.path = Path(path)
        self.grid = []
        self.label_rooms = {}     # letter -> (name, options)
        self.props = []
        section = ""
        in_grid = False
        for raw in self.path.read_text().split("\n"):
            line = raw.rstrip("\r")
            if in_grid:
                if line.strip() == "[end]":
                    in_grid = False
                    continue
                if line.startswith("# "):
                    continue
                self.grid.append(line)
                continue
            s = line.strip()
            if not s or s.startswith("#"):
                continue
            if s.startswith("[") and s.endswith("]"):
                section = s[1:-1]
                in_grid = section == "grid"
                continue
            if section == "rooms":
                lhs, _, rhs = s.partition("=")
                lhs, rhs = lhs.strip(), rhs.strip()
                toks = rhs.split()
                if len(lhs) == 1 and lhs in ROOM_LETTERS and toks and not toks[0].lstrip("-").isdigit():
                    self.label_rooms[lhs] = (toks[0], " ".join(toks[1:]))
            elif section == "props":
                self.props.append(s)

    def at(self, x, y):
        if 0 <= y < len(self.grid) and 0 <= x < len(self.grid[y]):
            return self.grid[y][x]
        return " "

    def find(self, ch):
        return [(x, y) for y, row in enumerate(self.grid) for x, c in enumerate(row) if c == ch]

    def room_rect(self, letter):
        """Outer rect (walls included) as x0, y0, x1, y1."""
        cells = self.find(letter)
        if len(cells) != 2:
            return None
        (ax, ay), (bx, by) = cells
        return min(ax, bx), min(ay, by), max(ax, bx), max(ay, by)


class Opening:
    """The copy: rows of grid text and where things are inside it."""
    def __init__(self):
        self.rows = []            # list of strings, all the same width
        self.room_name = ""
        self.room_options = ""
        self.props = []           # "Room: ..." lines for the room
        self.direction = ""       # "right" or "down": which way the hall leaves the copy
        self.hall_start = (0, 0)  # first hall cell (centre lane) beyond the far door, in copy coords
        self.room_corners = []    # the two corner cells in copy coords (hold the letter)


def _airlock(lv):
    """Returns (near_door_cells, chamber_cells, far_door_cells, direction, room letter)."""
    exits = lv.find("E")
    if len(exits) != 1:
        raise SystemExit("%s: expected one E, found %d" % (lv.path, len(exits)))
    ex, ey = exits[0]
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        if lv.at(ex - 2 * dx, ey - 2 * dy) == "D" and lv.at(ex + 2 * dx, ey + 2 * dy) == "D":
            px, py = -dy, dx      # across the lane
            near = [(ex - 2 * dx + k * px, ey - 2 * dy + k * py) for k in (-1, 0, 1)]
            far = [(ex + 2 * dx + k * px, ey + 2 * dy + k * py) for k in (-1, 0, 1)]
            chamber = [(ex + j * dx + k * px, ey + j * dy + k * py) for j in (-1, 0, 1) for k in (-1, 0, 1)]
            # which room has the near door in its wall
            for letter in lv.label_rooms:
                r = lv.room_rect(letter)
                if not r:
                    continue
                x0, y0, x1, y1 = r
                nx, ny = near[1]
                on_wall = (x0 <= nx <= x1 and y0 <= ny <= y1) and (nx in (x0, x1) or ny in (y0, y1))
                if on_wall:
                    direction = {(1, 0): "right", (-1, 0): "left", (0, 1): "down", (0, -1): "up"}[(dx, dy)]
                    return near, chamber, far, direction, letter, (dx, dy), (px, py)
    raise SystemExit("%s: no lettered room holds the exit airlock's near door" % lv.path)


def extract(path, letter="A"):
    lv = Level(path)
    near, chamber, far, direction, src_letter, (dx, dy), (px, py) = _airlock(lv)
    if direction not in ("right", "down"):
        raise SystemExit("%s: airlock leaves %s; only right and down are supported" % (path, direction))
    x0, y0, x1, y1 = lv.room_rect(src_letter)
    hall = []
    for j in (1, 2, 3):
        for k in (-1, 0, 1):
            fx, fy = far[1]
            hall.append((fx + j * dx + k * px, fy + j * dy + k * py))
    cells = {}
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            c = lv.at(x, y)
            on_wall = x in (x0, x1) or y in (y0, y1)
            if (x, y) in near:
                c = "D"
            elif on_wall:
                c = "#"                       # the room's other openings are walled up
            elif c not in KEEP:
                c = "."                       # entities cleared
            elif c in " #":
                c = c                         # furniture-free wall pockets stay wall
            cells[(x, y)] = c
    for xy in chamber:
        cells[xy] = "."
    for xy in far:
        cells[xy] = "D"
    for xy in hall:
        cells[xy] = "."
    xs = [x for x, _ in cells]
    ys = [y for _, y in cells]
    ox, oy = min(xs), min(ys)
    w, h = max(xs) - ox + 1, max(ys) - oy + 1
    rows = [[" "] * w for _ in range(h)]
    for (x, y), c in cells.items():
        rows[y - oy][x - ox] = c
    op = Opening()
    op.rows = ["".join(r) for r in rows]
    name, options = lv.label_rooms[src_letter]
    op.room_name, op.room_options = name, options
    op.room_corners = [(x0 - ox, y0 - oy), (x1 - ox, y1 - oy)]
    for cx, cy in op.room_corners:
        op.rows[cy] = op.rows[cy][:cx] + letter + op.rows[cy][cx + 1:]
    op.props = [p for p in lv.props if p.split(":")[0].strip() == name]
    op.direction = direction
    fx, fy = far[1]
    op.hall_start = (fx + dx - ox, fy + dy - oy)
    return op


def _shape(lv, x0, y0, x1, y1):
    out = []
    for y in range(y0, y1 + 1):
        row = ""
        for x in range(x0, x1 + 1):
            c = lv.at(x, y)
            on_wall = x in (x0, x1) or y in (y0, y1)
            if c == "D":
                row += "D"
            elif on_wall:
                row += "#"
            elif c in " #":
                row += "#"
            else:
                row += "."
        out.append(row)
    return out


def check():
    flow = (ROOT / "autoload/game_flow.gd").read_text()
    block = flow[flow.index("const LEVELS"):]
    block = block[block.index("= [") + 3:]
    block = block[:block.index("\n]")]
    levels = re.findall(r'"res://levels/(\w+)\.tscn"', block)
    bad = 0
    for prev, nxt in zip(levels, levels[1:]):
        pp, np_ = ROOT / "levels" / (prev + ".level"), ROOT / "levels" / (nxt + ".level")
        if not pp.exists() or not np_.exists():
            continue
        if prev == "tutorial":
            continue                          # the tutorial is a simulation; Level 1 starts fresh
        op = extract(pp)
        lv = Level(np_)
        letter = next((l for l, (n, _) in lv.label_rooms.items() if n == op.room_name), None)
        if not letter or not lv.room_rect(letter):
            print("MISSING %s does not open on %s's last room %s" % (nxt, prev, op.room_name))
            bad += 1
            continue
        a = extract_shape_from_opening(op)
        x0, y0, x1, y1 = lv.room_rect(letter)
        b = _shape(lv, x0, y0, x1, y1)
        if a != b:
            print("DIFFERS %s's copy of %s/%s:" % (nxt, prev, op.room_name))
            for ra, rb in zip(a, b):
                if ra != rb:
                    print("   %s\n   %s" % (ra, rb))
            bad += 1
        else:
            print("ok      %s opens on %s/%s" % (nxt, prev, op.room_name))
    return bad


def extract_shape_from_opening(op):
    (cx0, cy0), (cx1, cy1) = op.room_corners
    rows = []
    for y in range(cy0, cy1 + 1):
        row = ""
        for x in range(cx0, cx1 + 1):
            c = op.rows[y][x]
            on_wall = x in (cx0, cx1) or y in (cy0, cy1)
            if c == "D":
                row += "D"
            elif on_wall or c in " #":
                row += "#"
            else:
                row += "."
        rows.append(row)
    return rows


if __name__ == "__main__":
    if len(sys.argv) >= 2 and sys.argv[1] == "check":
        sys.exit(1 if check() else 0)
    if len(sys.argv) >= 3 and sys.argv[1] == "extract":
        letter = sys.argv[sys.argv.index("--letter") + 1] if "--letter" in sys.argv else "A"
        op = extract(sys.argv[2], letter)
        print("\n".join(r.rstrip() for r in op.rows))
        print("# room: %s = %s %s" % (letter, op.room_name, op.room_options))
        print("# hall leaves %s from %s" % (op.direction, op.hall_start))
        for p in op.props:
            print(p)
        sys.exit(0)
    print(__doc__)
    sys.exit(2)
