# TYPING GAME

## Game Design Document (v1.3)

> Open questions are marked as **Open:** throughout the document.
> Decisions made after v1.1 are marked as **Decided (2026-09):**.

**Changes in v1.2 (2026-09-04):** station setting and zone themes (2, 9.5),
presentation and art sources (1, 9.6), level structure and camera rules (9.2,
9.7), linear progression with revisits (9.2), level design pipeline (13).
**Changes in v1.3 (2026-09-06):** shooting rules settled from the prototype
(4.1, 4.2, 6): homing bullets, slow regrow after a wall hit, player takes over a
shared word, mistakes speed up targeted words.

------------------------------------------------------------------------

# 1. Concept

An action typing game set on a space station infested with hostile
words. The player moves freely using arrow keys and shoots word enemies
by typing their letters. Movement and typing happen simultaneously. The
player is never locked into a typing-only mode.

This simultaneous movement + typing is the core differentiator from
standard typing games.

**Target Platform** - PC - Linux - Mac\
- Steam and/or itch.io\
- Possibly browser playable

**Content Scope** - Tutorial - 10 levels - Playable credits scene

**Target Play Time** - \~2 hours

**Stretch Goal** - Randomly generated levels for replayability

**Presentation** --- **Decided (2026-09):** Godot 4.6, 1920x1080, top-down
with a slight front angle (wall faces visible on downward edges), 64 px tiles.
Art is the DithArt sci-fi tile family used the way the artist's examples use
it: everything that is not floor is wall mass, rooms and corridors are carved
out of it, so no void is ever on screen (see 9.6). Word enemies are rendered
text, not sprites.

------------------------------------------------------------------------

# 2. Story

The player is a survivor on a space station overrun by hostile word
entities. The origin of the words is not explained. The station is
simply infested.

The player must: 1. Fight through the station 2. Initiate the
self-destruct sequence 3. Escape to a shuttle before the station
explodes

**Decided (2026-09):** The station is a large, modular orbital station,
not a small or ground-based one. It is presented to the player as a
handful of named modules (zones), each with its own look (9.5). Levels do
not need to fit together into one literal floorplan; cohesion comes from
zone theming, level names, and a consistent direction of travel. Long
corridors and right-angle turns are read as connecting spines between
modules. Infestation spreads visibly from zone to zone: alien lettering
appears in otherwise normal areas before the fully alien and organic
zones.

## Story Delivery

Story is communicated through:

-   **Terminal conversations** with off-site characters (text on access
    panel screens)
-   **Word enemy group phrases** in later levels that spell meaningful
    messages

### Ending

The player reaches the shuttle.\
The station explodes.\
Credits roll.

**Open:** Develop middle story beats per level (one beat per zone
transition is the minimum).\
**Open:** Decide whether word enemies are sentient or incidental. Note
the organic "hive" zone (9.5) implies an origin, and the final boss
phrases (5.6) imply speech; the answer should reconcile both.

------------------------------------------------------------------------

# 3. Controls

**Movement** - Arrow Keys --- move in 4 directions - Shift + WASD ---
alternate movement (to confirm via playtesting)

**Typing** - Letter Keys --- targeting, shooting, password entry

**Combat / Utility** - ESC --- cancel current target, clear bullets,
reset word - Tab --- switch weapons - Enter --- grenade key

------------------------------------------------------------------------

# 4. Core Typing Mechanic

Typing fires bullets. Each correct letter fires one bullet. Bullets
travel physically and remove the *front* letter upon arrival.

Typing can be faster than bullet travel --- there is visible lag.

## 4.1 Targeting

-   Only visible words can be targeted.
-   Pressing a letter highlights all visible words matching that next
    letter.
-   Additional letters narrow selection.
-   Once only one remains, player locks onto it.

**Example** - ape - ate - apple

A → all highlight\
P → ate drops\
P → ape drops\
Now locked onto apple

### Mistypes

-   While multiple candidates: mistypes ignored.
-   While locked: mistype plays misfire sound.
-   ESC abandons target.

**Decided (2026-09):** A keystroke that no candidate word takes is a
*misfire*: misfire sound, no bullet, counted as a mistake, and every word the
player currently targets speeds up 10% (tunable). Targeted words that could
not take the typed letter are dropped and restored to full text instantly (the
"ape / ate / apple" narrowing). A single-letter word always wins over
multi-letter candidates. Only on-screen words can be targeted; a targeted word
that leaves the screen is released.

------------------------------------------------------------------------

## 4.2 Bullets

-   Travel at fixed speed.
-   **Decided (2026-09):** home toward their word every frame (replaces
    "do not track moving words"). A bullet only hits a wall when the word is
    genuinely behind cover.
-   Pass through other words.
-   Collide with walls.

**Decided (2026-09):** If a bullet hits a wall: - the word is deselected - its
other in-flight bullets cancel - letters already shot off **regrow one at a
time** on a timer unless the word is re-targeted (replaces "word resets
fully"). Letters leave the *remaining* text when typed but leave the *displayed*
text only when the bullet arrives, so typing runs ahead of the bullets.

ESC deselects everything, cancels bullets, and starts the same regrow.

------------------------------------------------------------------------

## 4.3 Word Visual State

-   Text label centered at position.
-   Shrinks from both sides toward center.
-   Collision area shrinks as letters are removed.
-   Two visual states:
    -   Default (likely white)
    -   Targeted (likely red)

------------------------------------------------------------------------

## 4.4 Access Panels

Some doors are locked.

-   Player approaches panel.
-   Password displayed.
-   Must type entire password.
-   Any mistake restarts from scratch.
-   While at panel: cannot shoot.

Player exits panel by walking away.

Words can still damage player during panel use.

Passwords may be readable words or random strings.

**Decided (2026-09):** The panel is a DithArt keyboard and computer mounted on
the wall above a floor cell; the door is DithArt orange slabs in a dark frame
whose halves slide apart into the walls, spanning the corridor. Codes are
medium words from the word list. First keystroke at a panel and the door
opening are both encounter triggers.

------------------------------------------------------------------------

# 5. Word Enemies

All enemies are rendered as text labels.

They: - Move toward player - Deal damage on contact

## 5.1 Movement

-   Navigate around walls
-   Collide with walls, player, and each other
-   Block each other (no pushing)

Activation: - Triggered by player entering zone

**Decided (2026-09):** Behaviours are swappable movement components: *chase*
(straight at the player), *guard* (wander near the spawn point until the player
is near or the word is hit), *patrol* (walk the group's markers in a loop until
provoked). Planned: words navigate around walls by a shared flow field with
straight-line pursuit when in line of sight; the NPC uses context steering over
the same field.

De-aggro types:

1.  **Standard** --- stop if too far
2.  **Guard** --- return to starting position

------------------------------------------------------------------------

## 5.2 Collision Shape

-   Rectangular
-   Width proportional to text length
-   Height fixed
-   Shrinks as letters removed

------------------------------------------------------------------------

## 5.3 Standard Word

Basic enemy. Destroyed when fully typed.

------------------------------------------------------------------------

## 5.4 Mini Boss Word

-   Larger font
-   Each letter removed spawns a standard word starting with that letter
-   Expands battlefield while being typed

Destroyed when fully typed.

------------------------------------------------------------------------

## 5.5 Shooter Word

-   Fires projectile made of letters
-   Projectile travels toward player
-   Player can type letters to destroy projectile

If destroyed fully: bonus reward\
Projectiles collide with walls

------------------------------------------------------------------------

## 5.6 Final Boss

-   Oversized word
-   Must be typed multiple times
-   Retreats each time
-   Spawns waves
-   Untargetable during wave

Approach includes phrase groups like: - "what are you doing" - "stop
fighting me" - "you will destroy us all" - "stand still and accept your
fate"

Boss blocks shuttle exit.\
Self-destruct timer runs during fight.

------------------------------------------------------------------------

# 6. NPC Companion

Rescuable survivor.

After rescue: - Follows player - Types and shoots automatically - Uses
same bullet system

NPC properties: - Random typing speed - No typing mistakes - Slower than
skilled player - Has health - Can die

Targets closest word.

**Decided (2026-09):** The player takes precedence on a shared word. The NPC
never targets a word the player has claimed. If the player types into the
NPC's word, the NPC's bullets abort and it retargets; the player continues
from the displayed text. (Replaces "first bullet wins".)

NPC continues fighting during panel use.

------------------------------------------------------------------------

# 7. Weapons & Pickups

Player always has Standard Gun.

Switch weapons with Tab.

Auto-return to Standard when ammo depleted.

## 7.1 Standard Gun

-   Unlimited ammo
-   One bullet per correct letter

## 7.2 Flamethrower

-   Limited ammo
-   Completing word causes explosion
-   One ammo per completed word

## 7.3 Autofire

-   Limited shots
-   Any keypress fires correct next letter
-   One shot per letter

## 7.4 Grenade

-   Dedicated key (Enter)
-   Destroys words within radius
-   Limited count

## 7.5 Health Pickup

Restores health.

## 7.6 Shield Pickup

Absorbs damage before health.

## 7.7 Immediate Activation Powerups

Activate immediately on contact.

## 7.8 Time Freeze (In Scope)

-   All words freeze
-   Player also frozen
-   Player can only type

## 7.9 Word Killer (Possible)

-   Typing the first letter of a word destroys the whole word: either one
    shot that blows up the word, or a burst of bullets, one per letter.
-   Limited shots.
-   Risk: a player who reflexively types the rest of the word wastes shots
    (the first letter already destroyed it), and the burst could be
    disorienting. Needs playtesting, and a weapon sprite has not been chosen.

## 7.10 Word Shortener (Possible)

-   Replaces current words with shorter ones
-   New words unaffected

------------------------------------------------------------------------

# 8. Drones & Turrets (Stretch)

Not in initial scope.

## 8.1 Drones

-   Follow player
-   Shoot automatically
-   Limited ammo
-   Cannot be damaged

**Open:** Deployment model.

## 8.2 Turrets

-   Stationary
-   Shoot automatically

**Open:** - Placement model - Ammo model

------------------------------------------------------------------------

# 9. Level Structure & Progression

Game includes: - Tutorial - 10 levels - Credits scene

## 9.1 Tutorial

Introduces mechanics sequentially. Cannot be failed.

**Decided (2026-09):** Tutorial prompts are level data: each prompt has text,
a show event and a hide event drawn from the encounter events, and an optional
arrow over a target cell. The tutorial's sequence follows the prototype: type
to shoot, move, type to shoot again, ESC to clear the target, pick up the
heart, pick up the grenade, use it, access the computer, type the code, go
through the airlock.

## 9.2 Levels 1--10

Station rooms and corridors.

Scaling factors: - Word length - Enemy count - Speed - Pickup
availability

Level 10 includes final boss + self-destruct.

**Decided (2026-09):** Progression is a linear list of levels, not a
Metroidvania. One or two later levels are *revisits*: the same shape as
an earlier level, retextured with the organic tileset, repopulated, and
ideally traversed in reverse. The escape after self-destruct is the
natural place for a revisit. Light gating (a door in one level opened by
a code found later) may be added after playtesting if exploration proves
fun; it is not planned.

**Decided (2026-09):** Level building blocks, all proven in the Godot 3
prototype and all expressible in the level pipeline (13):

-   **Fullscreen room** --- 28x13 tiles interior; fills the screen with
    walls at 1920x1080. The default room.
-   **Small room** --- deliberately smaller, for pacing and variety.
-   **Bonus room** --- small side room with loot and a fight, off a
    hallway; optional.
-   **Hallway** --- 3 tiles wide, straight or with right-angle turns.
-   **Gauntlet hallway** --- long narrow hallway full of continuously
    spawning words; frantic, and reaching the end is a big moment.
    (Last complete prototype level: fight down a long hall, turn a
    corner, fight up a long vertical hall to the exit.)
-   **Wide room** --- larger than the screen; camera locks one axis.

**Decided (2026-09):** Encounters are data in the level file, not level code.
Word *types* are named presets (kind, length, speed band, behaviour such as
chase, guard or patrol). Spawn markers in a room form numbered groups; a spawn
line names the group, the type and a trigger (level start, room entry, a
trigger marker, first hit on another group, a group cleared, a pickup, a
panel). Streams spawn continuously while the player is in a room, with a cap
and a total, which is how gauntlet hallways are written. See `tools/README.md`.

**Open:** - Individual level designs - NPC rescue timing - Difficulty
scaling model - What fills large expanses of wall mass on screen (hallways
and room approaches show mostly blank grey; decoration, denser layouts, or
something else, decided after more levels exist). Camera zoom per room exists
but enlarging enemy text is disliked.

**Decided (2026-09):** Every level exit is an airlock: a short chamber with a
door at each end. The code opens the near door; once the player is inside it
seals behind them (nothing else gets through, a companion follows within a short
grace period), the far door opens onto the way ahead, and the level completes.
This explains why the way back is closed, gives level completion a physical
moment, and lets a level optionally start inside the far side of the previous
airlock. Interior coded doors simply open and stay open. The results screen
shows the prototype's statistics: score gained, damage (health lost), accuracy
(correct keys over all keys), words typed, letters typed; with Try Again, Next
Level and Quit.

## 9.3 Final Level & Self-Destruct

-   Timer triggered mid-level
-   Runs continuously
-   No pause
-   Failure if timer expires

## 9.4 Credits Scene

After escape: - Station explodes - Credits appear as word enemies -
Unwinnable - Ends when player dies

## 9.5 Zones & Tilesets

**Decided (2026-09):** Each level uses a single tileset. Zones appear in
this order of travel, matching the DithArt packs owned:

1.  **Habitation / work areas** --- SciFi Tileset (grey station). Early
    levels and the tutorial.
2.  **Medbay / labs** --- SciFi Tileset 2 (white tiles). Where the
    outbreak is understood.
3.  **Alien takeover** --- Alien Ship Tileset (red tint, alien
    lettering).
4.  **Hive** --- Organic Ship Tileset (creepy organic growth). Final
    levels, reactor, self-destruct, shuttle run.

The SciFi Dungeon pack (stone walls) is not used.

**Corruption ramp:** alien lettering and stains are introduced as
decorations on normal tiles before the alien zone, controlled by a single
per-level value; the same mechanism later lets organic growth creep into
alien levels.

## 9.6 Art Sources

**Decided (2026-09):** - Tiles: DithArt packs above, 64 px upscaled
sheets, used as in the artist's example screenshots (kept in
`LevelArt/DithArt/SciFiTileset/examples/`): wall mass everywhere, the
detailed face strip only on downward-facing edges, thin slab edges on room
bottoms, single-tile side walls, two tiles between vertically stacked floors,
mostly plain floors with sparse accents. - Player and NPC: DithArt SciFi Characters. - Pickups and props:
DithArt SciFi Items and Sci-Fi Objects. - Words: text. - Mini boss,
shooter, final boss, and effects (explosions, shields): placeholders or
prototype sprites until each mechanic is proven; then decide whether to
generate matching art.

## 9.7 Camera

**Decided (2026-09):**

-   In a room the camera sits on the room's centre.
-   In a hallway or corridor it follows the player.
-   In rooms wider or taller than the screen it locks one axis to the
    room centre and follows the other.
-   Transitions are a gentle glide (about a third of a screen per
    second, eased in and out) that a player should barely notice.
-   The player is always kept inside the central 80% of the view; a slow
    glide never loses them at a doorway.
-   The camera ignores the NPC companion. If the NPC is left behind it
    catches up off screen.

------------------------------------------------------------------------

# 10. Audio

Music via Ovani Sound Godot plugin.

Sound effects include: - Misfire - Word completion - Bullet impact -
Word death - Player damage

------------------------------------------------------------------------

# 11. HUD

Displays: - Health - Shield - Weapon & ammo - Grenade count -
Self-destruct timer (Level 10)

------------------------------------------------------------------------

# 12. Scope & Stretch Goals

## In Scope

-   Tutorial + 10 levels + credits
-   Standard, mini boss, shooter, final boss
-   Standard gun, flamethrower, autofire
-   Grenades, health, shields
-   NPC companion
-   Access panels
-   Self-destruct timer
-   Dynamic music
-   Time freeze powerup

## Stretch Goals

-   Random generation
-   Difficulty settings
-   Drones and turrets
-   Multiple NPCs
-   Achievements
-   Internationalization
-   Accuracy bonuses
-   Station map (a module diagram is also a cheap way to reinforce the
    zone framing in 9.5)
-   Browser play

------------------------------------------------------------------------

# 13. Level Design Pipeline (Production)

**Decided (2026-09):** The Godot 3 prototype is a source of validated
ideas, not a codebase to port. The current phase is rapid prototyping of
a better version: rebuild the mechanics in a modular form, then iterate
quickly on level ideas.

Levels are authored as **shape files** (`levels/*.level`): an ASCII grid
of floor cells plus markers, rooms as one-line rectangles with a camera
mode, and encounter configuration. A headless build step derives the
walls, picks tiles from the full DithArt sheet with seeded variety, and
writes a normal Godot scene. Nothing is generated at runtime.

-   The shape file is a shortcut for the first version of a level. Final
    polish happens in the Godot editor; after that the shape file is a
    reference, and an un-bake tool can regenerate it from the scene.
-   Rooms, camera modes, encounters (waves, triggers, continuous
    streams), pickups, doors and locks are data in the file and become
    nodes with editable properties. Props and one-off tiles are editor
    work.
-   Wall tiles are chosen by neighbour pattern from a catalog mined from
    the artist's own metadata; style rules (face strips, doorway caps)
    live in the catalog, so a look change is a data change.
-   A level's theme is its tileset and catalog; the four packs share one
    atlas layout, so each zone costs one catalog.
-   Random generation (stretch) means generating shape files; it needs
    no new pipeline.

Tooling and conventions are documented in `tools/README.md`.

**Mechanics order for the prototype-to-game rebuild:** 1. Standard word,
targeting, bullets, wall-reset, misfire; player health and HUD; exit;
access panel; health and grenade pickups (the tutorial). 2. Spawner and
encounter config: waves, triggers, streams (the gauntlet). 3. Mini boss,
shooter word, weapon types, shield. 4. NPC companion. 5. Final boss and
self-destruct.

------------------------------------------------------------------------

**End of Game Design Document • v1.3**
