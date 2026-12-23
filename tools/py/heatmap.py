#!/usr/bin/env python3
"""Draw where the automated players walk, stall, get hurt, die and leave words alive,
over each level's map, one panel per playing style.

First play the levels with heat logging (tools/py/playtest.py --heat), then draw:

  python3 tools/py/playtest.py --godot $G --heat --wpm 50,70 --accuracy 0.95 \
      --seeds 1,2,3,4,5 --out /tmp/heat
  python3 tools/py/heatmap.py /tmp/heat [--out /tmp/heat/maps] [--levels level9,level11]

It writes <level>.png (one panel per style, stacked) and summary.md into --out.
Each panel shows, over the level map:
  - yellow haze: where the player spent its time (brighter = longer, summed over runs)
  - red blobs: where it took damage (bigger = more)
  - white X on red: where a run died
  - cyan rings: where it stood still for 3 seconds or more (bigger = longer)
  - magenta dots: where words that were still alive at the end were first seen
  - green lines: the whole path of every pacifist or lazy run that finished the level,
    which should never happen
The panel title gives the style and how its runs ended.
"""
import argparse, collections, glob, importlib.util, json, math, os, sys, tempfile
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
STYLES = ["pacifist", "lazy", "normal", "aggressive"]
MUST_FAIL = ("pacifist", "lazy")
SCALE = 2  # the map renderer draws 9 px a cell; heat maps are drawn at twice that


def load_maps():
    spec = importlib.util.spec_from_file_location("level_maps", os.path.join(ROOT, "tools", "py", "level_maps.py"))
    lm = importlib.util.module_from_spec(spec)
    argv = sys.argv
    sys.argv = ["level_maps.py"]
    spec.loader.exec_module(lm)
    sys.argv = argv
    return lm


def base_map(lm, level, tmp):
    lm.OUT = os.path.join(tmp, "%s.png")
    lm.draw(level, level)
    im = Image.open(lm.OUT % level).convert("RGB")
    im = im.resize((im.width * SCALE, im.height * SCALE), Image.NEAREST)
    # Dim the map (its own enemy and pickup markers included) so the heat stands out.
    return Image.blend(im, Image.new("RGB", im.size, (13, 17, 23)), 0.5)


def to_px(lm, x, y):
    # A cell (x, y) of the level is drawn at ((x + pad) * C, (y + pad) * C) by level_maps.
    pad = 2
    return ((x + pad) * lm.C * SCALE, (y + pad) * lm.C * SCALE)


def panel(lm, level, style, runs, font, small, tmp):
    im = base_map(lm, level, tmp)
    W, H = im.size
    cpx = lm.C * SCALE
    # Time spent: half-second trail samples counted per cell, drawn as a blurred haze.
    cells = collections.Counter()
    for r in runs:
        for x, y in r["heat"]["trail"]:
            cells[(int(x), int(y))] += 1
    a = Image.new("L", (W, H), 0)
    ad = ImageDraw.Draw(a)
    top = max(cells.values()) if cells else 1
    for (x, y), n in cells.items():
        px, py = to_px(lm, x, y)
        ad.rectangle([px, py, px + cpx - 1, py + cpx - 1], fill=int(60 + 195 * math.sqrt(n / top)))
    a = a.filter(ImageFilter.GaussianBlur(cpx * 0.6)).point(lambda v: int(v * 0.7))
    haze = Image.new("RGB", (W, H), (255, 210, 40))
    im = Image.composite(haze, im, a)
    d = ImageDraw.Draw(im, "RGBA")
    # Damage.
    hurt = collections.Counter()
    for r in runs:
        for x, y, amt in r["heat"]["hits"]:
            hurt[(round(x), round(y))] += amt
    if hurt:
        top = max(hurt.values())
        for (x, y), amt in hurt.items():
            px, py = to_px(lm, x, y)
            rad = cpx * (0.35 + 1.1 * math.sqrt(amt / top))
            d.ellipse([px - rad, py - rad, px + rad, py + rad], fill=(235, 40, 40, 150))
    # Stalls.
    for r in runs:
        for x, y, secs in r["heat"]["stalls"]:
            px, py = to_px(lm, x, y)
            rad = cpx * min(3.0, 0.5 + secs / 10.0)
            d.ellipse([px - rad, py - rad, px + rad, py + rad], outline=(60, 230, 255, 220), width=2)
    # Words left alive, where first seen.
    for r in runs:
        for x, y, _w in r["heat"]["skipped"]:
            px, py = to_px(lm, x, y)
            d.ellipse([px - 3, py - 3, px + 3, py + 3], fill=(255, 60, 230, 200))
    # Finished runs of players who should never finish: their whole path.
    if style in MUST_FAIL:
        for r in runs:
            if r["outcome"] == "complete":
                pts = [to_px(lm, x, y) for x, y in r["heat"]["trail"]]
                if len(pts) > 1:
                    d.line(pts, fill=(60, 230, 110, 230), width=3)
    # Deaths: where the trail ended.
    for r in runs:
        if r["outcome"] == "died" and r["heat"]["trail"]:
            x, y = r["heat"]["trail"][-1]
            px, py = to_px(lm, x, y)
            s = cpx * 0.8
            d.ellipse([px - s * 1.2, py - s * 1.2, px + s * 1.2, py + s * 1.2], fill=(200, 20, 20, 230))
            d.line([px - s, py - s, px + s, py + s], fill=(255, 255, 255, 255), width=3)
            d.line([px - s, py + s, px + s, py - s], fill=(255, 255, 255, 255), width=3)
    # Title bar.
    n = len(runs)
    oc = collections.Counter(r["outcome"] for r in runs)
    dmg = sorted(r["damage"] for r in runs)
    med = dmg[len(dmg) // 2] if dmg else 0
    title = f"{style}: finished {oc['complete']}/{n}, died {oc['died']}, ran out of time {oc['timeout']}, median damage {med:.0f}"
    warn = style in MUST_FAIL and oc["complete"] > 0
    bar = Image.new("RGB", (W, 44), (70, 18, 18) if warn else (22, 28, 38))
    bd = ImageDraw.Draw(bar)
    bd.text((12, 22), title + ("   SHOULD NEVER FINISH" if warn else ""), font=font, fill=(255, 230, 230) if warn else (230, 235, 240), anchor="lm")
    out = Image.new("RGB", (W, H + 44), (13, 17, 23))
    out.paste(bar, (0, 0))
    out.paste(im, (0, 44))
    return out, {"style": style, "runs": n, "complete": oc["complete"], "died": oc["died"], "timeout": oc["timeout"], "median_damage": med,
                 "worst_damage_cells": [list(k) for k, _ in hurt.most_common(3)]}


def legend(width, font):
    items = [((255, 210, 40), "time spent"), ((235, 40, 40), "damage taken"), ((200, 20, 20), "died (X)"),
             ((60, 230, 255), "stood still 3 s or more"), ((255, 60, 230), "word left alive (first seen)"),
             ((60, 230, 110), "path of a pacifist or lazy run that finished")]
    im = Image.new("RGB", (width, 40), (13, 17, 23))
    d = ImageDraw.Draw(im)
    x = 12
    for col, label in items:
        d.ellipse([x, 12, x + 16, 28], fill=col)
        d.text((x + 22, 20), label, font=font, fill=(220, 225, 232), anchor="lm")
        x += 30 + int(d.textlength(label, font=font)) + 18
    return im


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("runs", help="the --out folder of tools/py/playtest.py --heat (its all.json)")
    ap.add_argument("--out", default=None)
    ap.add_argument("--levels", default="")
    a = ap.parse_args()
    out = a.out or os.path.join(a.runs, "maps")
    os.makedirs(out, exist_ok=True)
    rows = json.load(open(os.path.join(a.runs, "all.json")))
    rows = [r for r in rows if r.get("heat")]
    if not rows:
        sys.exit("no heat records: run tools/py/playtest.py with --heat")
    levels = sorted({r["level"] for r in rows}, key=lambda n: int(n[5:]) if n[5:].isdigit() else 99)
    if a.levels:
        levels = [l for l in levels if l in a.levels.split(",")]
    lm = load_maps()
    font_path = os.path.join(ROOT, "assets", "fonts", "chakra_petch_semibold.ttf")
    font = ImageFont.truetype(font_path, 20)
    small = ImageFont.truetype(font_path, 15)
    summary = ["# Heat map summary", "", "| level | style | finished | died | out of time | median damage |", "|---|---|---|---|---|---|"]
    with tempfile.TemporaryDirectory() as tmp:
        for lv in levels:
            panels = []
            for st in STYLES:
                rs = [r for r in rows if r["level"] == lv and r["style"] == st]
                if rs:
                    p, s = panel(lm, lv, st, rs, font, small, tmp)
                    panels.append(p)
                    flag = " **should never finish**" if st in MUST_FAIL and s["complete"] else ""
                    summary.append(f"| {lv} | {st} | {s['complete']}/{s['runs']}{flag} | {s['died']} | {s['timeout']} | {s['median_damage']:.0f} |")
            if not panels:
                continue
            w = max(p.width for p in panels)
            head = Image.new("RGB", (w, 56), (13, 17, 23))
            ImageDraw.Draw(head).text((12, 28), lv.replace("level", "Level "), font=ImageFont.truetype(font_path, 30), fill=(255, 191, 77), anchor="lm")
            leg = legend(w, small)
            sheet = Image.new("RGB", (w, 56 + 40 + sum(p.height + 8 for p in panels)), (13, 17, 23))
            sheet.paste(head, (0, 0))
            sheet.paste(leg, (0, 56))
            y = 96
            for p in panels:
                sheet.paste(p, (0, y))
                y += p.height + 8
            sheet.save(os.path.join(out, f"{lv}.png"), optimize=True)
            print("wrote", os.path.join(out, f"{lv}.png"))
    open(os.path.join(out, "summary.md"), "w").write("\n".join(summary) + "\n")
    print("wrote", os.path.join(out, "summary.md"))


if __name__ == "__main__":
    main()
