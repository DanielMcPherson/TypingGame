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
[meta]      name, seed, wall_margin (16), void_is_solid (true), camera_zoom, start_health (100),
            catalog, tileset
[rooms]     A = Name [camera=center|follow|lockv|lockh] [zoom=1.5] [nofill]
            The letter A sits at the room's two opposite OUTER wall corners in the map
            and brackets the interior. Use `Name = x y w h [..]` instead for a room that
            opens straight into other floor (a hallway abutting a room), where a corner
            letter would land on floor. Rooms fill their interior with floor unless
            `nofill`; markers inside belong to the room; `camera=` is stored on the
            Room node for the camera controller.
[grid]      the map: one char per 64px tile, row 0 at the top; "# " lines are comments
  .  floor        ' ' wall     # + - |  also wall (the formatter draws a # outline)
  P  player       E  exit      D  door (walkable)    c  door-lock computer
  h  heart        g  grenade   t  spawn trigger      1-9 spawn group
  H  hazard floor V  vent      G  grate floor        A-Z room corners (not P E D H V G)
[end]
[entities]  overflow lines: "<char> <name> <x> <y> [k=v]" or "exit_width Exit 2"
[types]     level-local word types: name = key=value ...   (see words/types.cfg)
[prompts]   name = "text" show=<trigger> [hide=<trigger>] [arrow=x,y]
[spawns]    Room.N = type [key=value ...] trigger=<when>
[streams]   Room.N = type [every=s] [max=n] [total=n] [speed=mixed]
```

### Sketching a level

The map is the level. Draw rooms as boxes of `#` with a letter at two opposite
outer corners, corridors as runs of dots, and drop entity characters where they
go; name the lettered rooms in `[rooms]`. Or write rooms as rectangles and let
the formatter draw the map in canonical form. Rebuild after every edit:

```
$G --headless --path . --script res://tools/format_level.gd -- res://levels/x.level
```

### Prompts

Tutorial text at the bottom of the screen, shown and hidden by the same events
as spawns (`start`, `Room.tN`, `hit(group)`, `cleared(group)`, `pickup(name)`,
`panel(name)`, `opened(name)`, `enter(Room)`, `exit(Room)`). The most recently
shown prompt is displayed; `arrow=x,y` puts a blinking arrow over that cell while
the prompt is visible. Baked into the root's `prompts` metadata and run by
`ui/prompt_director.gd`.

### Encounters

Digits in the grid are spawn *groups* per room: `Room2.1` is every `1` marker
inside Room2; `t` markers become one-shot player triggers named `Room2.t1`,
`Room2.t2`, ... in grid order (the `--debug` build prints them). Adjacent `t`
cells form one trigger spanning them: draw `ttt` across a corridor so it cannot
be walked around. For spawns that must not be skippable, prefer `trigger=enter`
(the room area itself) over marker triggers. A spawn line
places one word per marker of the group when its trigger fires:

```
Room1.1   = grunt      length=medium speed=slow   trigger=start
Room2.1   = slow_long  count=1 word=father        trigger=Room2.t1
Room2.2   = fast_short                            trigger=hit(Room2.1)
Hallway.1 = grunt                                 trigger=Hallway.t1
Room3.1   = grunt                                 trigger=pickup(Grenade1)
Room4.2   = grunt                                 trigger=panel(Doorlock)
```

Triggers: `start`, `enter`, `exit` (this room), `Room.tN`, `hit(group)` (first
letter shot off any word of the group), `cleared(group)`, `pickup(name)`,
`panel(name)` (first keystroke at the panel), `opened(name)` (its door opened);
add `delay=2` to wait. `count=N` uses a random subset of the
markers; `word=` pins the text. Groups with markers but no line default to a
grunt per marker on `enter`. Streams spawn one word every `every` seconds at a
random marker of the group (not near the player) while the player is inside the
room, keeping at most `max` alive, up to `total`.

Types come from `words/types.cfg` (`kind`, `length`, `speed` bands or a number,
`behaviour` chase|guard|patrol, `radius` in tiles, `aggro` in px); any key can
be overridden inline. A patrol group's markers are its route. The builder bakes
the rules into each Room node's `spawns`/`streams` metadata (editable in the
inspector); `encounters/encounter_director.gd` runs them at play time. Other
systems raise events with
`get_tree().call_group("encounter_director", "fire_event", "pickup:Grenade1")`.

Pickups: `h` (heart, +25 health) and `g` (grenade, +1) markers become
`pickups/Pickup.tscn` instances under `Pickups/`, named per containing room
(`Room3_Grenade1`, `Hallway_Heart1`; `Grenade1` outside every room), numbered in
grid order; the `--debug` build lists them. Touching one applies it and raises
`pickup:<name>`. Enter throws a grenade
(destroys every word within `grenade_radius` of the player, 448 px, 1 s
cooldown) with the prototype's flash burst; the explosion sound is the dying
words' death clips, as in the prototype. Pickup sprites, sounds and the laser
bullet are the prototype's (`assets/gfx`, `assets/sfx`). Player damage flashes
the prototype's red overlay (HUD), plays the zap sound, shakes the camera and
shows the prototype's electricity bolts (`fx/electricity.gd`) on the player and on
the touching word; a word that self-destructs plays the electric explosion
(`fx/electric_explosion.gd`). Word death plays one of the prototype's five clips,
gain-levelled to equal loudness. Prototype music is not brought over.
`screenshot_scene.gd --grenade` / `--hurt` capture those effects.

Doors and panels: each straight run of `D` cells becomes one `doors/Door.tscn`
(DithArt orange slabs in a dark frame; the halves slide apart into the walls,
blocking words and bullets while closed; door cells get hazard-stripe floor). A
`c` marker becomes `doors/AccessPanel.tscn`: a DithArt console unit on the wall
above a lit floor plate, linked to the nearest door, with the prototype's glass
panel UI (C64 font code and input, checkmarks, red "Input Incorrect!" bar) and
the console's own tiny display echoing code and input. Standing on the plate
switches the player to the typing pose and routes letters to the panel: the
code is a medium word, a mistake resets after a moment, success opens the door. Events:
`panel:<name>` on the first keystroke, `opened:<name>` when the door opens.
`screenshot_scene.gd --unlock` captures the door opening.

Exit airlock: an `E` marker lying between two `D` runs makes the builder emit an
`Airlock` area (doors/airlock.gd) over the chamber between the doors. The door
nearer the player start is the near door (what the panel unlocks); once the player
is inside, the near door seals (words caught inside die), the far door opens, and
`GameFlow.level_complete()` shows `ui/LevelComplete.tscn` (Score, Damage = health
lost, Accuracy, Words Typed, Letters Typed; Try Again / Next Level / Quit).
`autoload/game_flow.gd` holds the level list and scene transitions; player death
shows the same screen as GAME OVER. `ui/MainMenu.tscn` is the project's main
scene. `screenshot_scene.gd --airlock` captures the exit sequence.

`tools/test_encounters.gd` walks the tutorial's triggers and the range's guards
and stream headlessly. After adding a script with `class_name`, run
`$G --headless --path . --import` once so `--script` tools see the new class.

Walls are never drawn by hand. The sets are used the way the artist's examples
use them (`LevelArt/DithArt/SciFiTileset/examples/`): everything that is not
floor is wall mass, rooms and corridors are carved out of it, and only
downward-facing wall edges show the detailed face strip. The builder fills the
floor's bounding box plus `wall_margin` tiles (16, about half a screen) with
wall, so the player never sees past the mass. Each wall cell is classified by
its 8-neighbour solid pattern (`NW N NE W E SW S SE`): catalog rules (none by
default), then exact key, then blob-47 canonical reduction, then fallback. One
of the weighted candidates is picked with an RNG seeded from `seed` and the
cell, so editing one cell never reshuffles the rest. Two floors stacked
vertically need two wall tiles between them (edge + face); side by side, one.

Fullscreen room convention: 28x13 interior, which with one wall tile each side
fits 1920x1080 at zoom 1. Corridors and hallways are 3 wide.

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
