#!/usr/bin/env python3
"""Render a PNG preview of a built level scene by compositing its TileMapLayers.

Reads the .tscn text, decodes each TileMapLayer's tile_map_data (Godot 4 packed
cells: 2-byte header, then 12 bytes per cell: x, y, source, atlas_x, atlas_y,
alternative as int16), and pastes the corresponding 64px tiles from the sheet.
Layers are drawn in file order. Marker2D nodes are drawn as small crosses.

Usage: render_preview.py <scene.tscn> <sheet.png> <out.png> [--scale 0.5]
"""
import base64
import re
import struct
import sys

from PIL import Image, ImageDraw

TILE = 64


def decode_cells(b64):
    raw = base64.b64decode(b64)
    cells = []
    for i in range(2, len(raw) - 11, 12):
        x, y, src, ax, ay, alt = struct.unpack_from("<hhhhhh", raw, i)
        cells.append((x, y, src, ax, ay, alt))
    return cells


def main():
    args = sys.argv[1:]
    if len(args) < 3:
        sys.exit(__doc__)
    scene, sheet_path, out = args[:3]
    scale = float(args[args.index("--scale") + 1]) if "--scale" in args else 1.0
    text = open(scene).read()
    sheet = Image.open(sheet_path).convert("RGBA")
    layers = []
    for m in re.finditer(r'\[node name="([^"]+)" type="TileMapLayer"[^\]]*\](.*?)(?=\n\[node|\Z)', text, re.S):
        d = re.search(r'tile_map_data = PackedByteArray\("([^"]*)"\)', m.group(2))
        if d:
            layers.append((m.group(1), decode_cells(d.group(1))))
    if not layers:
        sys.exit("no TileMapLayer data found")
    allc = [c for _, cells in layers for c in cells]
    min_x, max_x = min(c[0] for c in allc), max(c[0] for c in allc)
    min_y, max_y = min(c[1] for c in allc), max(c[1] for c in allc)
    W, H = (max_x - min_x + 1) * TILE, (max_y - min_y + 1) * TILE
    img = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    for name, cells in layers:
        for x, y, src, ax, ay, alt in cells:
            tile = sheet.crop((ax * TILE, ay * TILE, (ax + 1) * TILE, (ay + 1) * TILE))
            img.alpha_composite(tile, ((x - min_x) * TILE, (y - min_y) * TILE))
    # props: the Props node carries metadata/preview = [[path, x, y, flip], ...]
    root_dir = re.sub(r"/levels/.*$", "", scene) if "/levels/" in scene else "."
    pm = re.search(r'\[node name="Props"[^\]]*\](.*?)(?=\n\[node|\Z)', text, re.S)
    if pm:
        pv = re.search(r'metadata/preview = (\[.*?\])\n', pm.group(1), re.S)
        if pv:
            n = 0
            for path, px, py, flip in re.findall(r'\["([^"]+)", ([-\d.]+), ([-\d.]+), (true|false)\]', pv.group(1)):
                fp = path.replace("res://", root_dir + "/")
                try:
                    sp = Image.open(fp).convert("RGBA")
                except OSError:
                    continue
                sp = sp.resize((sp.size[0] * 2, sp.size[1] * 2), Image.NEAREST)
                if flip == "true":
                    sp = sp.transpose(Image.FLIP_LEFT_RIGHT)
                cx, cy = float(px) - min_x * TILE, float(py) - min_y * TILE
                img.alpha_composite(sp, (int(cx - sp.size[0] / 2), int(cy - sp.size[1] / 2)))
                n += 1
            print(f"{n} props drawn")
    # markers: any node with a position that is a Marker2D or the Player
    draw = ImageDraw.Draw(img)
    for m in re.finditer(r'\[node name="([^"]+)"([^\]]*)\](.*?)(?=\n\[node|\Z)', text, re.S):
        name, attrs, body = m.groups()
        if 'type="Marker2D"' not in attrs and name != "Player":
            continue
        pos = re.search(r'position = Vector2\(([-\d.]+), ([-\d.]+)\)', body)
        if not pos:
            continue
        px, py = float(pos.group(1)), float(pos.group(2))
        parent = re.search(r'parent="([^"]+)"', attrs)
        if parent and parent.group(1).startswith("Rooms/"):
            room = parent.group(1).split("/")[1]
            rm = re.search(r'\[node name="%s"[^\]]*parent="Rooms"[^\]]*\](.*?)(?=\n\[node|\Z)' % re.escape(room), text, re.S)
            rp = re.search(r'position = Vector2\(([-\d.]+), ([-\d.]+)\)', rm.group(1)) if rm else None
            if rp:
                px += float(rp.group(1)); py += float(rp.group(2))
        cx, cy = px - min_x * TILE, py - min_y * TILE
        color = (255, 80, 80, 255) if name == "Player" else (80, 255, 120, 255)
        draw.line([(cx - 10, cy), (cx + 10, cy)], fill=color, width=3)
        draw.line([(cx, cy - 10), (cx, cy + 10)], fill=color, width=3)
        draw.text((cx + 8, cy - 18), name, fill=color)
    if scale != 1.0:
        img = img.resize((int(W * scale), int(H * scale)), Image.LANCZOS)
    img.save(out)
    print(f"{len(layers)} layers, {len(allc)} cells, {W}x{H} -> {out} (scale {scale})")


if __name__ == "__main__":
    main()
