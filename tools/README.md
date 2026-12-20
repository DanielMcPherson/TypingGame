# Level pipeline

Levels are authored as **shape files** (`levels/<name>.level`): an ASCII grid of
floor cells plus entity markers and a few config lines. A headless build step
derives the walls, picks DithArt tiles from the full sheet with seeded variety,
and writes a normal `levels/<name>.tscn` that can be opened and edited.
Nothing is generated at runtime.

```
G=~/bin/Godot_v4.6.1-stable_linux.x86_64

# 1. (once per tileset) catalog + TileSet + contact sheet. Four packs are set up;
#    scifi_01 is the default the tools fall back to when given no arguments.
for p in SciFiTileset:scifi_01 SciFiTileset2:scifi_02 \
         AlienShipTileset:alien_01 OrganicShipTileset:organic_01; do
  d=${p%%:*}; n=${p##*:}
  python3 tools/py/mine_catalog.py LevelArt/DithArt/$d tiles/catalogs/$n.json
  $G --headless --path . --script res://tools/make_tileset.gd -- \
      res://tiles/catalogs/$n.json res://tiles/${n}_tileset.tres
  $G --headless --path . --script res://tools/make_contact_sheet.gd -- \
      res://tiles/catalogs/$n.json res://tiles/${n}_tileset.tres res://tiles/${n}_contact.tscn
done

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
            music (track index, default 1), catalog, tileset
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
  h  heart        g  grenade   a  auto-aim ammo (shots=100)   f  flamethrower ammo (shots=50)
  r  rifle ammo (shots=20)     s  shield bubble      z  time freeze  t  spawn trigger      1-9 spawn group
  H  hazard floor V  vent      G  grate floor        A-Z room corners (not P E D H V G)
[end]
[entities]  overflow lines: "<char> <name> <x> <y> [k=v]" or "exit_width Exit 2"
[types]     level-local word types: name = key=value ...   (see words/types.cfg)
[prompts]   name = "text" show=<trigger> [hide=<trigger>] [arrow=x,y]
[spawns]    Room.N = type [key=value ...] trigger=<when>
[streams]   Room.N = type [every=s] [max=n] [total=n] [speed=mixed]
[props]     Room: prop x y [w=N|h=N] [var=NN] [name=Node] [flip]   |  prop x y ...  |  Room: nodecor x y w h
```
Room lines also take `decor=<kit> [density=0..1] [palette=dark|white] [sign="AREA 07"]`
(see Decoration below). `[meta]` may set `alarm = true` and `alarm_off = panel:Name`.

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

Words come from `words/words.json`, ordered by commonness: SCOWL size tier 10 (the
~4,000 most common English words, shuffled), then a few sci-fi words of our own, then
tier 20 (~7,000 more, shuffled); about 10,900 words, all lowercase letters only, no
proper names or abbreviations. SCOWL's licence permits commercial use as long as
`words/SCOWL_COPYRIGHT.txt` ships with the game (see CREDITS.md). Buckets are by length
(short < 5, medium 5-9, long 10+; about 1,240 / 7,640 / 2,030 words). `WordList.pick`
weights toward the front (half the picks come from the first third of the bucket, the
common tier; the rest from the whole bucket),
avoids the starting letters of the last 4 spawns unless that would leave under a third
of the bucket, and never repeats a text already alive. The prototype's 1,063-word list
had only 49 long words, and avoiding 15 recent starters left mostly the rare ones
(xenophobic, nanotechnology). Rebuild from a SCOWL tarball with the recipe in
`tools/py/build_words.py`.

Types come from `words/types.cfg` (`kind`, `length`, `speed` bands or a number,
`behaviour` chase|guard|patrol, `radius` in tiles, `aggro` in px, `loot` percent
chance that a word leaves a heart or a grenade where it dies, even odds, the
prototype's 1-3%); any key can be overridden inline (`Power.1 = slow_long loot=3`). A patrol group's markers are its route. The builder bakes
the rules into each Room node's `spawns`/`streams` metadata (editable in the
inspector); `encounters/encounter_director.gd` runs them at play time. Other
systems raise events with
`get_tree().call_group("encounter_director", "fire_event", "pickup:Grenade1")`.

Pickups: `h` (heart, +25 health), `g` (grenade, +1), `a` (auto-aim ammo, `shots=` on
its `[entities]` line, default 100 as in the prototype) `f` (flamethrower ammo,
default 50), `r` (rifle ammo, default 20) and `s` (shield bubble) markers become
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

Effects and music ported from the prototype: word spawn scale-in and explode
animation (`words/word.gd`), impact smoke with the hit sound at every bullet
landing and wall hit (`fx/impact_smoke.gd`), muzzle flash on the player,
`autoload/music.gd` with the prototype tracks (temporary; levels pick one with
`music = N`, menus play 0). Words use Chakra Petch SemiBold (Google Fonts,
OFL; `assets/fonts/chakra_petch_*.ttf`), a legible angular sci-fi face; the
Medium weight is included for UI use. Russo One (`assets/fonts/russo_one.ttf`,
OFL) is reserved for the mini boss words when they are implemented. The door-lock
readout uses Share Tech Mono (terminal look, blinking cursor), not the word font.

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

## Catalogs (`tiles/catalogs/*.json`)

Drafted by `mine_catalog.py` from the artist's own metadata: the pack's 3x3
autotile template gives the canonical 47 wall roles (pixel-matched to the
sheet), and the Tiled example map supplies decorated alternates, door pieces
and shadow tiles. Wall-role tiles get collision in the generated TileSet;
floors do not. Open `tiles/<name>_contact.tscn` in the editor to see every key
with its candidates in context.

Four DithArt packs are catalogued. They share one sheet layout (8 x 24 tiles:
blob walls in rows 0-9, wall-face detail in 10-11, floors in 12-18, sign glyphs
in 19-21, white props in 22-23), so the miner reads the sheet name, size and
foreign-tileset cutoff out of each pack's own `.tsx`, and only the floor
classification and the sign words are hand-written, in `PACKS` at the top of
`mine_catalog.py`:

| catalog | pack | zone |
| --- | --- | --- |
| `scifi_01` | SciFiTileset | station: grey steel. Tutorial, Levels 1-2 |
| `scifi_02` | SciFiTileset2 | medbay/lab: white panels, glass doors |
| `alien_01` | AlienShipTileset | infested alien hull: grey with red lit trim |
| `organic_01` | OrganicShipTileset | organic ship: dark flesh, amber glow |

A level picks one with `catalog =` and `tileset =` in `[meta]`.

Three things beyond the wall roles come out of the catalog because they differ per
pack: the sign glyphs (see Decoration), the `v` wall-vent hatch, and the slab the
`Door` scene repeats across its width -- so a door in a medbay level is glass and one
on the organic ship is a membrane, instead of every level wearing the station's orange.
All three sit at the same atlas slots in all four packs. A `Door` placed by hand and
never given a `sheet` keeps the station art.

Two things to know when adding a pack. The template match is forced to be
one-to-one (the 47 roles each take a different tile, cheapest pairs assigned
first): in the packs whose template PNG is a different revision from their
sheet, several roles otherwise match the same plain wall tile best and collapse
onto it, which glitches the walls. And the organic set has no yellow hazard
stripes, so its `hazard` group is the red hatch tile, which is what its door
thresholds get.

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

## Proof-of-concept levels for the other tilesets

`levels/test_medbay.level` (scifi_02), `test_alien.level` (alien_01) and
`test_organic.level` (organic_01): two or three rooms each, playable start to
airlock, built to show what each set does rather than to be designed levels. They
are deliberately **not** in `GameFlow.LEVELS`; run one directly with

```
$G --path . res://levels/test_alien.tscn
```

Between them they exercise the walls and face strips, floor plates, the hazard
threshold, vent and grate floors, wall vents feeding a stream, the doors and the
access panel, and the floor signs in both alphabets. What they also show is what is
still missing: the prop catalog is all station furniture, so grey crates read as a
mistake on the organic ship and only the medbay level can be furnished properly.
The alien and organic rooms are carried by their tilesets alone.

## Converting prototype levels

`tools/py/convert_proto_level.py <Godot3 level.tscn> <out.level> --room-scene <Room.tscn>`
decodes the Godot 3 TileMaps, flood-fills the playable floor from the player,
and emits a draft with rooms, spawn markers, pickups and prompt comments. It is
a draft: expect to fill wall pockets, widen 1-cell corridors and add hallway
rooms by hand (see the header of `levels/tutorial.level` for what was changed).


## Decoration (features, props, signs)

Rooms are furnished from data, never by placing sprites in the editor, and never
with random single objects: every obstacle is an intentional arrangement.

- **Catalog**: `python3 tools/py/mine_props.py [--sheet out.png]` scans the DithArt
  object and item packs into `props/catalogs/scifi_props.json` (never hand-edit;
  fix the rules and rerun). Each prop id has a kind (`solid` blocks movement on the
  World layer, `decal` is drawn on the floor, `wall` on a wall cell), size, variants
  (each a list of animation frames), `run` pieces for desks, and `pickup_like` for
  art that reads as a health or ammo pickup (kits never use those). Palette
  placeholders: `desk_{p}` becomes `desk_dark` or `desk_white` from `palette=`.
- **Features** (`props/features.json`): coherent arrangements placed as one thing:
  `bench_{p}` (desk run with equipment on it), `workstation_{p}` (monitors at both
  ends, keyboard), `tank_row` (animated specimen vats), `rack`, `lab_units`,
  `lounge_{p}` (sofa, table, sofa), `crate_row`, `crate_block`, `cabinet_row`,
  `barrels`, `planter_{p}`, `desk_v_{p}`, `counter_{p}` (tray counter), `table_{p}`
  (chair, table, chair), `arms_row` (weapon crates). A feature is placed whole or not at
  all. Palette note: the dark plants are red, the white ones green (`palette=white`).
- **Hand placement** (`[props]`): `Lab: workstation_{p} 5 0 w=4` (room-relative
  cells; `w`/`h` is the run length), or a single prop `Control: plant_{p}_v 0 12
  var=L01`. This is how finished levels are furnished: a few lines per room that
  say what the room is.
- **Kits** (`props/kits.json`, `decor=lab|control|storage|wreck`): drafts only.
  They lay features along the walls with two-cell gaps and single props in
  corners, seeded per room and cell so editing one room never reshuffles another.
  Floor and wall damage decals exist only in the `wreck` kit for later, damaged
  levels; early levels stay clean. Kits never place anything on or next to entity
  cells, within two cells of a door, or beside a doorway; the build fails if props
  would cut off any entity. `nodecor x y w h` keeps a kit out of a rectangle.
- **Signs**: `sign="AREA 03"` puts the tileset's letter and digit tiles on the floor
  against the top or bottom wall wherever furniture leaves room (a `Signs`
  TileMapLayer). The glyphs come from the catalog, so the words are per tileset:
  AREA, CARGO, DECK in the station set, and those plus MED in the other three.
  The alien and organic sets draw all four in their own alphabet, so a sign there
  reads as alien signage rather than as English.
- **Scene**: `Props/{Decals z2, WallDecals z2, Solids z7, Surface z7}`; solids are
  `StaticBody2D` on layer 1. A solid's collider is the convex outline of its drawn
  pixels (`hull` in the catalog, mined from the sprites' alpha), so nothing collides
  wider than it looks: a generator's narrow base can be walked past even though its
  footprint is 2x3 cells. Multi-piece runs (desks) keep a footprint rectangle. The flow
  field blocks every cell the outline reaches into. `build_level.gd --debug` lists props per room;
  `verify_scene.gd` checks bodies and that no marker, pickup, panel or the player
  sits inside furniture; `render_preview.py` draws props from the `Props` node's
  `preview` metadata.

## Level pieces (available; Level 1 does not use them yet)

- **NPC crewmate** (`n`, `npcs/Npc.tscn`, `npcs/npc.gd`): a companion that types at
  the nearest word it can claim (never the player's, never a mistake, human cadence
  with pauses), waits and fights in place until the player is in sight within
  `rescue_range` and no word is within `besieged_radius` of it, then follows at `follow_distance` without crowding closer than
  `min_distance`, steps away from nearby words, has health (bar over its head when
  hurt; hearts the player picks up heal it too) and dies. Options on the entity line: `health=`, `max_health=` (defaults to health), `speed=`, `follow_distance=`,
  `rescue_range=`, `engage_range=`, `rescued=true` (starts following). Events:
  `rescued:<Name>`, `died:<Name>`. `tools/test_npc.gd` covers it.
- **Alarm** (`alarm = true`, `fx/alarm.gd`): red pulse plus a looping siren
  (`assets/sfx/alarm.wav`, synthesized), stopped by `alarm_off` (default the first
  console used). Not used in Level 1: an unexplained alarm at the start confused
  more than it set the scene.
- **Staged words** (`staged=true` on a spawn line): the words are put in the room at
  level start and stand still until they come on screen, when they start moving
  (the rule's trigger or a hit can wake them earlier, while still out of view).
  They look like any other word: the player never sees a word standing inactive.
  `delay=s` postpones a spawn or wake.
- **Vents** (`v` on the wall cell directly above a floor cell, i.e. in the face strip):
  that cell is drawn with the hatch tile as part of the wall's edge, and a spawn
  marker on the floor cell below it makes words slide out of the hatch. Used with a stream (`Cargo.3 = fast_short every=5
  max=3`) to keep pressure on the player from behind.
- **Arrival points**: a spawn marker may belong to a room it is not inside:
  `1 LabIn1 26 8 room=Lab` in `[entities]`. Level 1's Lab uses this so its words
  come down the corridor from Control, off screen; the other rooms use staged words. Grid entities are addressed by their automatic names
  (`Doorlock`, `Doorlock2`, `Heart1`, `Spawn7`); `name=` renames them. (Door-lock
  consoles carry no story text: messages from elsewhere on the station will be a
  separate mechanism.)
- `tools/test_level1.gd` walks the whole level headlessly (arrivals off screen and
  from ahead, console, storage trigger, supply heart, stream, airlock).
- **Damage decals by hand**: `Power: explosionstain_on_floor_big 6 3`,
  `Galley: blood_on_wall 15 -1` (wall decals go on the wall row, y = -1). Level 2
  (`levels/level2.level`) uses them for a blood trail, cracked plates and a blown
  generator. A door run with no panel is simply a shut door: Level 2 opens on a copy
  of Level 1's Cargo room and airlock, both doors shut, and the player just outside.
- **Weapons** (GDD 7; `autoload/game_state.gd` Weapon, ammo, `weapon_changed`,
  `ammo_changed`): the standard gun is unlimited; auto-aim is the prototype's AutoAim
  (tazer): while selected, any letter key fires the correct next letter at the nearest
  word (`Shooter.type_auto`), one shot of ammo per key, green laser bullet and plasma
  pistol clips; a key with nothing on screen costs nothing and is not a misfire. Ammo
  pickups (`a`) add shots and select the weapon; Tab cycles through weapons with ammo
  (prototype reload clips); when the last shot goes the standard gun comes back on its
  own. Ammo carries across levels as in the prototype. HUD top-left: icon and count,
  shown once a second weapon has been picked up, red at zero, with a Tab hint until the
  first switch. The gun shows the prototype's spinning-orb tip while auto-aim is
  selected and its flame tip for the flamethrower (`assets/gfx/orb`, `assets/gfx/flametip`,
  built in code). The NPC's shooter never auto-aims. `tools/test_weapons.gd`.
  **Flamethrower** (GDD 7.2, the prototype's fireball): normal typing rules, but the
  bullets are fireballs (`weapons/BulletFireball.tscn`, `explode`), and the word a
  fireball completes blows up: every ordinary word within 288 px (the grenade flash at
  half size, `Word.FLAME_RADIUS`) dies with it; mini bosses are immune. One shot of
  fuel per completed word, charged when the word blows (a word finished with another
  weapon's bullet does not explode and costs nothing). Fireballs fly at 520 px/s
  (the prototype's fireball was slower than its laser in the same proportion).
  **Rifle** (GDD 7.11, new; art is the prototype's unused sniper rifle and red laser):
  one key fires a burst of six separate red bullets (`Shooter.type_burst`, 60 ms apart,
  `Bullet.start_delay`) at ONE word, the nearest that takes the letter, removing six
  letters; the next valid key is the letter after the burst. A key for a letter the burst
  already covers is swallowed (no bullet, no mistake); a wrong letter misfires as usual.
  One shot per burst whatever it removes, 20 per pickup. A code-drawn laser sight (line
  and dot to the current target) shows on the gun while selected.
- **Mini boss words** (`miniboss` in `words/types.cfg`, GDD 5.4): Russo One at 48 px;
  each letter shot off sheds a word of the type's `offspring` (fast_short) starting
  with that letter, launched out the far side of the boss along the bullet's line
  (`Word.launch`, 600 px/s decaying; no chasing while it coasts), as in the prototype. Grenade-immune, no contact self-destruct, and
  the NPC never targets one. `Power.3 = miniboss staged=true trigger=enter` in Level 2;
  `tools/test_miniboss.gd` covers it.
- **Shield** (GDD 7.6, `Player/shield.gd`, physics layer 32): the pickup raises a bubble
  around the player that words (mask 43) and letters (mask 35) cannot cross while the
  crewmate can; pressing words wear it down 5%/s each (the ring pulses red and the player's hurt zap plays softly while anything presses), letters 1%
  per hit, it pops below 40%, one at a time, refilled by another pickup; HUD bar above health. Words pressing
  on it behave as when pressed against the player. `tools/test_shield.gd`.
- **Shooter words** (`shooter` in `words/types.cfg`, GDD 5.5): a word with a
  `LetterShooter` child (`words/letter_shooter.gd`) that stops it now and then to fire the
  letters of a short word at the player as `words/LetterBullet.tscn` one-letter words
  (straight flight, hurt once for 2, die on walls). Shooting the whole volley pays 1000
  (`fx/fading_text.gd`) and drops a 12-point heart 40% of the time. Shooter words are
  tinted amber. `Power.4 = shooter staged=true trigger=enter` in Level 2;
  `tools/test_shooter_word.gd` covers it.
- **Single-letter words**: a level-local type `single = kind=standard length=single
  speed=medium` in `[types]`; Level 2's Airlock Bay holds a staged swarm of them.
- **Marker clearance**: the build warns when a spawn marker has too little room to
  either side for its group's words (two free cells for medium/long/any words, one for
  short and single letters); a word spawned into furniture or a wall cannot move.
  Words are as wide as their text (a ten-letter word is over four cells), so keep
  long-word markers in the open. Mini boss offspring check for a free spot before
  they appear, and a word that has made no progress for 1.5 s and whose body overlaps
  wall or furniture geometry is moved to the nearest cell it fits in (`words/word.gd`;
  words merely queued behind each other in a corridor are left alone, since words
  collide with words).
- `tools/test_level2.gd` walks Level 2 headlessly (Cargo and airlock behind the
  start, all words staged and slow, no streams, no duplicate texts, grenade ambush,
  single-letter bay, airlock, wide-word navigation). `tools/nav_probe.gd` drops one
  word at a cell and reports whether it reaches the player (contact); `tools/chase_probe.gd`
  does the same with the player jumping between waypoints, for chasing-word reports:
  `$G --headless --path . --script res://tools/nav_probe.gd -- res://levels/level2.tscn 70,15 73,16 10 600`.

## Later-level pieces (branch `claude/levels-and-boss`)

Used by the drafts `levels/level3`, `level4`, `level9`, `level11` and `level12`; each
draft has a headless test `tools/test_levelN.gd`, and `tools/test_mechanics.gd` and
`tools/test_boss.gd` cover the pieces on their own.

- **Final boss** (`boss` type, `words/boss_brain.gd`, GDD 5.9): a huge word that cycles
  vulnerable -> sheds minions -> shielded (its word turns into alien script under a
  shield) -> the shield breaks once its brood is dead -> the next, smaller word. Spawn
  line keys: `cycles=5`, `say=hunger/unmade/...` (one word per cycle), `minions=` (per
  cycle, `/`-joined, `+`-joined `type*N`), `leash=` (tiles), `shoot_from=` (cycle it
  starts firing letters). One fight can be split into acts: `flee_after=2 flee=9` makes
  it run to the room's group 9 markers after two words, raising `fled(Room.N)`; a later
  line with `start=2` brings it back smaller at its third word. Give the flee markers a
  rule of their own (`Core.9 = grunt trigger=never`) so nothing spawns on them.
- **Self-destruct** (`fx/self_destruct.gd`, GDD 9.6): `[meta] self_destruct =
  opened(Detonator)` and `countdown = 240`. When the trigger fires the countdown runs
  without pausing, the alarm sounds, the `self_destruct` event fires (usable as a
  spawn trigger), and `GameFlow.checkpoint` is taken; a retry restarts at that moment
  with the full countdown. The level must be in `GameFlow.LEVELS`.
- **Consoles**: `Doorlock name=Door1 locked=fled(Room.1)` stays LOCKED until the
  event (`hint="..."` shows on the console meanwhile; Level 12 no longer uses a lock:
  its boss has `leash=0` and its body bars the mouth of the shaft instead); `mode=close` shuts its door instead of opening it (crushing words in the
  doorway; the door is built open); `door=Door4` names the door instead of the nearest.
- **Streams** take `jitter=0.4` (each gap is `every` give or take that fraction) and
  `stop=opened(Valve)` (off for good once the event fires).
- **Sleeping words** (GDD 5.7): `sleeping=true` on any spawn line. Placed at level
  start, dim and still; a bullet passing within 150 px, a death within 230 px or a
  touch wakes one. Their default trigger is `never`; name one to wake the whole group.
- **Phrases**: `phrase=stop_no_do_not` gives the group's markers one word each, read
  top to bottom then left to right (underscores are spaces).
- **Traffic** (GDD 5.8): `faller` (dir down) and `crosser` (`dir=right|left|up|down`)
  hold a fixed line, ignore the player and leave when they can go no further; hit but
  not finished, one turns on the player (`provoke=false` to turn that off).
- **Blockers** (GDD 5.4): `blocker` holds a ring `ring=3` tiles from the player, ahead
  of where the player is heading.
- **Level openings**: every level from 3 on starts on a copy of the previous level's
  last room. `python3 tools/py/opening.py extract levels/levelN.level [--letter A]`
  prints the copy (walls, floor, both airlock doors, three hall cells) to paste into
  the next level's grid; `python3 tools/py/opening.py check` compares every copy in
  `GameFlow.LEVELS` with its original.
- **Long console codes**: `Doorlock name=Gate code_length=long` picks a long word
  (`code=` still sets one outright).
- **Streams that start late**: `start=looted(Loot)` holds a stream until the event;
  `looted(Room)` fires when any pickup in that room is taken.
- **Time freeze**: grid char `z` (`seconds=` on its entity line, default 5).
- **Dying crewmate**: `Npc1 doomed=true doom_after=2.5`: it fades once on screen and
  dies, never rescued.

## Word navigation

`navigation/flow_field.gd` (added to every level by `scenes/level.gd`) runs a
breadth-first search from the player's cell and every living crewmate's cell over the floor cells, minus closed
doors and solid props, whenever the player changes cell. Words head for the centre of the best
downhill neighbour of their cell, never cutting a corner, so paths run cell centre
to cell centre and bodies clear convex corners; a word wedged for a third of a
second nudges back to its cell centre. Bodies are the full text size (words are
physical objects) but under a cell tall, so each cell has a *horizontal* clearance
(free cells to its left and right) and there is one distance field per width class
(0..3: bodies up to 1, 3, 5 and 7 cells wide): class 0 may move diagonally, wider
words move orthogonally centre to centre through cells with enough clearance, and a
word too wide for an opening never routes through it. The goal cells of a field are
every cell on the player's row from which a body of that class touches the player and fits,
so a wide word still reaches a player standing against a wall or beside furniture. When
no such cell exists (the player is in a corridor narrower than the word), the field
ranks every cell the word fits in by walking distance to the player, so the word walks
to the nearest fitting spot it can reach (the corridor mouth) and waits there; a word
with no route at all holds still instead of pushing into a wall. The spawner never
picks a text that is already alive in the level. `ChaseMover` and a chasing `GuardMover` go straight at the nearest
player or crewmate when the line between them crosses only walkable cells and follow
the field (which leads to whoever is nearest by path) otherwise, so open rooms play as before and words find their way through doors and
around furniture. Cost: one BFS (about 1,500 cells in Level 1) per player cell
change, and a short cell walk per word per frame; no physics raycasts.

Knockback: each landing hit adds an impulse, capped at `knockback_max_speed` (320 px/s)
so a burst shoves a word about a cell and no further, and opens a `hit_grace` window
(1.5 s) in which the word is not released for leaving the screen or for a bullet meeting
a wall (the player's own shots put it there and it is on its way back); a blocked bullet
in the window is aborted and its letter is typed again.

Bullets aim at the frontmost displayed letter that has a clear line from the
shooter (`Word.aim_point`: three physics rays, centre and 6 px to either side, so a
grazing corner does not count as clear), so a word half hidden behind a wall is hit
on its visible part; the front letter is still the one removed.

## Automated player

`tools/autoplay.gd` plays levels with an automated player (`tools/autoplay/bot.gd`) at a
chosen typing speed and reports finishes, deaths and the damage taken in each room. See
`docs/AUTOPLAY.md`. `tools/test_exits.gd` checks that every level has a working exit.
