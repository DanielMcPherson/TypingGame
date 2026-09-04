# CLAUDE.md

## Game

An action typing game in Godot 4.6.1 (GDScript). Full design in **Typing_Game_GDD.md** — read relevant sections before implementing any feature.

## Reference Projects (read-only, do not modify)

- `/home/mcphersond/godot/TypingGamePrototype/` — Godot 3 prototype of this game. Reference for original mechanic implementations and to catch anything missing from the GDD. Do not replicate its architecture.
- `/home/mcphersond/godot/TypingGame2024/` — Godot 4 prototype of improved enemy and NPC movement only.


## Level pipeline

Levels are text shape files in `levels/*.level`, built into `.tscn` by headless
scripts in `tools/`. Read `tools/README.md` before touching levels, tiles, or
the catalog. Never hand-edit generated `levels/*.tscn` tile layers; edit the
`.level` file and rebuild.
