# Level pipeline

Levels are authored as **shape files** (`levels/<name>.level`): an ASCII grid of
floor cells plus entity markers and a few config lines. A headless build step
derives the walls, picks DithArt tiles from the full sheet with seeded variety,
and writes a normal `levels/<name>.tscn` that can be opened and edited.
Nothing is generated at runtime.

```
G=~/bin/Godot_v4.6.1-stable_linux.x86_64

# 1. (once per tileset) catalog + TileSet + contact sheet
python3 tools/py/mine_catalog.py LevelArt/DithArt/SciFiTileset tiles/catalogs/scifi_01.json
$G --headless --path . --script res://tools/make_tileset.gd
$G --headless --path . --script res://tools/make_contact_sheet.gd     # -> tiles/scifi_01_contact.tscn

# 2. build a level (add --debug to print the classified grid and unmatched patterns)
$G --headless --path . --script res://tools/build_level.gd -- res://levels/tutorial.level res://levels/tutorial.tscn

# 3. checks
$G --headless --path . --script res://tools/verify_scene.gd -- res://levels/tutorial.tscn
python3 tools/py/render_preview.py levels/tutorial.tscn LevelArt/DithArt/SciFiTileset/texture/upscaled/scifi_tileset_01_64x64.png /tmp/preview.png --scale 0.5
$G --path . --script res://tools/screenshot_scene.gd -- res://levels/tutorial.tscn /tmp/view.png   # needs a display
```

## Level file

```
[meta]      name, seed, wall_top (2), wall_bottom (1), wall_left (1), wall_right (1),
            wall_thickness (sets all four), void_is_solid (true), camera_zoom, catalog, tileset
[rooms]     Name = x y w h [nofill] [camera=center|follow|lockv]
            Rooms fill their rectangle with floor unless `nofill`; spawn markers and
            triggers inside the rectangle belong to the room. `camera=` is stored as
            metadata on the Room node for the camera controller (default center).
[grid]      one char per 64px tile, row 0 at the top; lines starting with "# " are comments
  .  floor        ' ' void     #  forced wall
  P  player       E  exit      D  door (walkable)    c  door-lock computer
  h  heart        g  grenade   t  spawn trigger      1-9 spawn marker (digit = wave)
  H  hazard floor V  vent      G  grate floor
[end]
[entities]  overflow lines: "<char> <name> <x> <y> [k=v]" or "exit_width Exit 2"
```

Walls are never drawn by hand: every non-floor cell within the per-side band of
a floor cell (`wall_top` rows above it, `wall_bottom` below, `wall_left`,
`wall_right`) becomes wall, everything else is void. The defaults match
`test.tscn`: a two-row top wall (plain fill over the face strip) and single
rows/columns elsewhere. Each wall cell is classified by its 8-neighbour solid
pattern (`NW N NE W E SW S SE`); catalog style rules run first (the `hull_face`
rule puts the face strip on any downward-facing hull wall), then exact key,
then blob-47 canonical reduction, then fallback. One of the weighted
candidates is picked with an RNG seeded from `seed` and the cell, so editing
one cell never reshuffles the rest.

Fullscreen room convention: 28x13 interior. With walls that is 30x16 tiles,
which fits 1920x1080 at zoom 1. Corridors and hallways are 3 wide.

## Camera

The builder adds a `LevelCamera` (Camera2D with `scenes/level_camera.gd`) at the
level root, not on the player. Rooms (`scenes/room.gd`, group `rooms`) tell the
camera when the player enters or leaves through the `level_camera` group, and
the camera lerps toward the target given by the current room's `camera`
metadata:

- `center` (default): the room's centre.
- `follow`: the player. Also used outside every room, e.g. in corridors.
- `lockv`: vertical position locked to the room centre, follows horizontally
  (long horizontal halls, wide rooms). `lockh` is the transpose.

The followed axis is clamped so the view never leaves the room. Motion is a
critically damped glide with a speed cap, tuned on the camera node:

- `smooth_time` (0.9 s): how gently it eases in and out.
- `max_speed` (640 screen px/s): cruise speed of long transitions, about a third
  of a screen per second.
- `keep_in_view` (0.8): the player is never allowed outside this central
  fraction of the view, so a slow glide can never lose them at a doorway.

`shake(duration, magnitude)` is available for hits. A companion NPC is
intentionally ignored by the camera. `tools/camera_trace.gd` logs camera speed
and player offset headlessly while the player walks a path, for tuning without a
display:

```
$G --headless --path . --script res://tools/camera_trace.gd -- res://levels/tutorial.tscn 3200,2272 4736,2272 --walk 300 --seconds 7
```

## Catalog (`tiles/catalogs/scifi_01.json`)

Drafted by `mine_catalog.py` from the artist's own metadata: the pack's 3x3
autotile template gives the canonical 47 wall roles (pixel-matched to the
sheet), and the Tiled example map supplies decorated alternates, door pieces
and shadow tiles. Floor groups are hand-classified in the miner. Wall-role
tiles get collision in the generated TileSet; floors do not. Open
`tiles/scifi_01_contact.tscn` in the editor to see every key with its
candidates in context.

## Shooting core test

`tests/shooting_test.tscn` places words at known positions (speed 0) with a wall;
`tools/test_shooting.gd` drives the Player's Shooter directly and checks the
typing rules end to end (multi-target fire, disambiguation, misfire, arrival
timing, wall block, regrow, ESC, steal, real key input, contact damage):

```
$G --headless --path . --script res://tools/test_shooting.gd
```

Caveat for every `--script` tool: the script is compiled before autoload
globals exist, so a tool script must not name game classes or autoloads
(`Word`, `Shooter`, `GameState`) at compile time; fetch `GameState` with
`root.get_node("GameState")` and use `load(...)` for game scripts. Game scripts
themselves compile later, when the scene instantiates, and are fine.

Generated levels get a root script (`scenes/level.gd`), `Words` and
`Projectiles` containers, a `WordSpawner`, and the `HUD`; until encounter config
exists, each room spawns its Wave1 markers when the player first enters.

## Reference levels

`levels/reference/` holds shape files kept only for comparison, such as the
prototype tutorial decoded at its original scale. They are not built.

## Converting prototype levels

`tools/py/convert_proto_level.py <Godot3 level.tscn> <out.level> --room-scene <Room.tscn>`
decodes the Godot 3 TileMaps, flood-fills the playable floor from the player,
and emits a draft with rooms, spawn markers, pickups and prompt comments. It is
a draft: expect to fill wall pockets, widen 1-cell corridors and add hallway
rooms by hand (see the header of `levels/tutorial.level` for what was changed).
