#!/usr/bin/env python3
"""Play every level with several kinds of automated player and report how each does.

Runs tools/autoplay.gd once per (style, wpm, accuracy, seed), in parallel, each level
fresh (full health, nothing carried), one try per level, and prints a table per style:
for every level, how many runs finished and the median damage taken.

  python3 tools/py/playtest.py --godot ~/bin/Godot_v4.6.1-stable_linux.x86_64 \
      [--styles pacifist,lazy,normal,aggressive] [--wpm 35,50,70] [--accuracy 0.9,0.97] \
      [--levels 1-12] [--seeds 1,2] [--jobs 4] [--limit 600] [--out /tmp/playtest] [--check] [--heat]

Styles (tools/autoplay/bot.gd):
  pacifist    never types at a word; walks round them; types only door consoles
  lazy        walks round words; types one only when it is about to touch, or a letter
              fired at it
  normal      the original automated player: stands and types what is close
  aggressive  types every awake word on screen and holds its ground until it is clear

--check exits 1 if a pacifist or lazy run finished any level: a player who ignores the
enemies must never get through. Run it after changing a level.
--heat logs where each run went, for tools/py/heatmap.py.
"""
import argparse, json, os, statistics, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MUST_FAIL = ("pacifist", "lazy")


def run(godot, style, wpm, acc, seed, levels, limit, out, heat=False):
    path = os.path.join(out, f"{style}_{wpm}_{acc}_{seed}.json")
    cmd = [godot, "--headless", "--fixed-fps", "60", "--path", ROOT, "--script", "res://tools/autoplay.gd", "--",
           f"levels={levels}", "mode=fresh", "tries=1", f"limit={limit}", f"style={style}",
           f"wpm={wpm}", f"accuracy={acc}", f"seed={seed}", f"out={path}", "heat=" + ("1" if heat else "0")]
    subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3600)
    try:
        rows = json.load(open(path))
    except (OSError, ValueError):
        return []
    for r in rows:
        r["seed"] = seed
    return rows


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    ap.add_argument("--styles", default="pacifist,lazy,normal,aggressive")
    ap.add_argument("--wpm", default="35,50,70")
    ap.add_argument("--accuracy", default="0.9,0.97")
    ap.add_argument("--levels", default="1-12")
    ap.add_argument("--seeds", default="1,2")
    ap.add_argument("--jobs", type=int, default=os.cpu_count() or 2)
    ap.add_argument("--limit", type=int, default=600, help="most seconds of game time per level")
    ap.add_argument("--out", default="/tmp/playtest")
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--heat", action="store_true", help="log trails for tools/py/heatmap.py")
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    jobs = [(s, w, c, d) for s in a.styles.split(",") for w in a.wpm.split(",")
            for c in a.accuracy.split(",") for d in a.seeds.split(",")]
    with ThreadPoolExecutor(a.jobs) as ex:
        results = [r for rows in ex.map(lambda j: run(a.godot, *j, a.levels, a.limit, a.out, a.heat), jobs) for r in rows]
    json.dump(results, open(os.path.join(a.out, "all.json"), "w"), indent=1)

    levels = []
    for r in results:
        if r["level"] not in levels:
            levels.append(r["level"])
    levels.sort(key=lambda n: int(n.replace("level", "")) if n.startswith("level") and n[5:].isdigit() else 99)
    bad = []
    for style in a.styles.split(","):
        print(f"\n{style}: finished/runs and median damage, by speed and accuracy")
        cols = [(w, c) for w in a.wpm.split(",") for c in a.accuracy.split(",")]
        print("level    " + "".join(f"{w}wpm {int(float(c)*100)}%".rjust(16) for w, c in cols))
        for lv in levels:
            line = lv.ljust(9)
            for w, c in cols:
                rs = [r for r in results if r["style"] == style and r["level"] == lv
                      and abs(r["wpm"] - float(w)) < 1e-6 and abs(r["accuracy"] - float(c)) < 1e-6]
                done = [r for r in rs if r["outcome"] == "complete"]
                dmg = statistics.median([r["damage"] for r in rs]) if rs else 0
                line += f"{len(done)}/{len(rs)} {dmg:5.0f}".rjust(16)
                if style in MUST_FAIL and done:
                    bad += [(style, lv, w, c, r["seed"]) for r in done]
            print(line)
    if a.check:
        if bad:
            print("\nFAIL: a player who ignores the enemies got through:")
            for b in bad:
                print("  %s finished %s at %s wpm, %s accuracy (seed %s)" % b)
            sys.exit(1)
        print("\nok: no pacifist or lazy run finished a level")


if __name__ == "__main__":
    main()
