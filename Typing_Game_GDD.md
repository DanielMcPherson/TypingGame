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
-   **Open (2026-09-10):** how messages from other parts of the station reach
    the player (not via door-lock consoles; a separate terminal or comms
    device). Their sole purpose is to make the plot understood.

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
reset word; with nothing targeted, open the pause menu - Tab --- switch
weapons - Enter --- grenade key - F11 --- toggle fullscreen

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
that leaves the screen is released. **Amended (2026-09-14):** not within 1.5 s of
being hit: knockback from the player's own shots was pushing words off screen or
behind corners and deactivating them "because I'm too effective at typing". In that
window a word keeps its claim, and a bullet that meets a wall is aborted (its letter
is typed again) instead of releasing the word. Knockback speed is capped so a burst
shoves a word about a cell.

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

**Decided (2026-09-10):** a bullet flies to the nearest *visible* point of its
word: the frontmost displayed letter with a clear line from the shooter. The
front letter is still the one removed, and a word with no visible part is
handled as before (the bullet hits the wall, the target is released). This
keeps a word that is half hidden behind a wall shootable without changing any
other rule.

## 4.3 Word Visual State

-   Text label centered at position.
-   Shrinks from both sides toward center.
-   Collision area shrinks as letters are removed.
-   Two visual states:
    -   Default (likely white)
    -   Targeted (likely red)
-   Targeted by the companion: the companion's colour, a warm tan
    (decided 2026-09-11), so it is always clear whose word is whose

**Decided (2026-09):** Legibility comes first; "guess the word" is never part
of the challenge. Words use Chakra Petch SemiBold with a dark outline: an
angular military sci-fi face that stays clearly readable (the prototype's
horror-leaning fonts were collected for an earlier theme and are not used). Words scale in when they spawn; a word that
blows itself up swells orange and collapses (both from the prototype).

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

**Decided (2026-09-10):** words are physical objects: the collision body is
exactly the visible text, never smaller. Words never overlap walls or pass
through closed doors. Navigation respects this: the flow field has one
distance field per width class (one, three or five cells), so a word only
routes through openings it fits, centred, and a word too wide for a corridor
does not enter it. Blocking is acceptable; spilling over walls is not.

------------------------------------------------------------------------

## 5.3 Standard Word

Basic enemy. Destroyed when fully typed.

------------------------------------------------------------------------

## 5.4 Mini Boss Word

-   Larger font
-   Each letter removed spawns a standard word starting with that letter
-   Expands battlefield while being typed

Destroyed when fully typed.

**Decided (2026-09):** mini boss words use the Russo One font (Google Fonts,
OFL, `assets/fonts/russo_one.ttf`), a heavy blocky face that reads as a brute
next to the standard Chakra Petch words.

**Decided (2026-09-11, built):** as the prototype's BigWord: 48 px (standard words
are 32), and every letter shot off sheds one short, fast standard word starting
with that letter, kicked on along the bullet's line out the far side of the boss,
away from the player, coasting for a second before it turns to chase, so the boss
can be finished before the brood arrives (2026-09-15: the first port sent them
toward the player, which swarmed them instantly). Grenades do not
kill a mini boss and it never blows itself up on contact. Word type `miniboss`
(`kind="miniboss"`, long, slow, `offspring="fast_short"`). **The NPC companion
never targets a mini boss:** the player may want to clear the room before the
boss starts shedding words, and the crewmate must not jump the gun. Level 2's
Power room holds one as the sandbox. `tools/test_miniboss.gd`.

------------------------------------------------------------------------

## 5.5 Shooter Word

-   Fires projectile made of letters
-   Projectile travels toward player
-   Player can type letters to destroy projectile

If destroyed fully: bonus reward\
Projectiles collide with walls

**Decided (2026-09-14, built):** the prototype's LetterShooter. A shooter word is an
ordinary word (type `shooter`, tinted amber so it stands out) that moves for two
to three seconds, stops, fires the letters of a random short word at the player
one after another (0.1 s apart, 200-420 px/s, straight line, at where the player
is), waits about a second, and moves on. Each letter is a one-letter word: it
hurts for 2 once and is gone, dies on walls and furniture, and is typed like any
single-letter word, which always wins over longer candidates. Shooting every
letter of a volley pays 1000 points, shown floating up, and drops a 12-point heart
four times in ten (prototype values). The crewmate's kills do not count toward
the bonus. First one: Level 2's Power room.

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

**Decided (2026-09-11):** The NPC is a crewmate like the player (white
astronaut, pale blue tint; gun and typing poses). Built as `npcs/Npc.tscn`:
- Types at the nearest word within 720 px that it may claim; the Shooter
  cannot steal, so it never touches the player's word, and the player typing
  into its word takes it over (bullets abort, prefix kept). **Decided
  (2026-09-11):** the takeover happens only when no free word (or word of the
  player's own) takes the letter, so starting a new word never steals the
  crewmate's word by accident and wipes its progress; typing the crewmate's
  word when it is the only match still takes it over deliberately. No mistakes; pace
  0.22-0.45 s per letter, 0.7-1.6 s pause after a word, an occasional
  hesitation. Its letters do not count in the player's statistics.
- Waits where it is found and fights in place until the player is in sight
  within 760 px and no word is within 160 px of it (`rescued:<Name>`): clearing
  the words around it is the rescue. Then follows at 200 px, backs off inside
  110 px, hurries when left more than 640 px behind, and steps away from
  words that come within 110 px. Speed 250 vs the player's 300.
- Health 60, hurt flash and a small bar over its head when hurt; at zero it
  collapses and `died:<Name>` fires. Healed by the hearts the player picks up,
  by the same amount as the player (7.5). Words hurt it exactly as they hurt the
  player (continuous contact damage; no special bite).
- Level 1's surrounded, low-health crewmate is tuned from this base later.

**Decided (2026-09-11):** a rescued companion follows from level to level
until it is killed. It arrives beside the player at the start of the next
level with the health it had, hearts keep healing it, and Try Again restores
it to how it was when the level began. The results screen says nothing about
it; keeping it alive to the end is its own achievement.

**Open (2026-09-11):** How many crewmates exist in the game (a small named
cast is the current leaning); whether their placements are fixed per level
(leaning yes: the rescue setup is part of each level's design); whether more
than one can follow at once (mechanically unlimited today; leaning one at a
time, with a later crewmate on offer only if the earlier one died). Also to
watch in play:
whether the companion walks into words instead of around them when following
the player out of a room; a local avoidance layer on top of the flow field is
the fix if so.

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

**Decided (2026-09-14, built):** the prototype's fireball weapon. Typing is the
normal letter-by-letter rule, the bullets are slow fireballs, and the word the
last fireball completes explodes with the grenade's flash at half size (288 px),
killing every ordinary word inside it; mini bosses are immune, as they are to
grenades. Fuel is spent per completed word, when it blows (the prototype charged
per letter; the GDD rule wins). A word finished with another weapon's bullet does
not explode. Its skill is positioning: choosing the word in the middle of the
cluster; using it on scattered words wastes fuel. The pickup gives 50 (prototype
value); the gun shows the prototype's flame tip while selected. First pickup:
Level 2's Armory, on the way in.

## 7.3 Auto-Aim (was "Autofire")

-   Limited shots
-   Any keypress fires correct next letter
-   One shot per letter

**Decided (2026-09-14, built):** the prototype's name, Auto-Aim, is the accurate
one: it does not fire by itself, it aims the letter. The most fun weapon and the
most powerful: pure speed, no reading or accuracy cost. Any letter key fires the
next letter of the word being typed, else the first letter of the nearest word;
a key with nothing on screen spends nothing. One shot per key; the pickup gives
100 (prototype value); ammo carries across levels; when it runs out the standard
gun returns by itself (prototype: it stayed selected and misfired until Tab).
Green laser bullet, plasma-pistol shot clips and the reload clip on a switch are
the prototype's. First pickup: Level 2's Armory, beside the grenade.

**Decided (2026-09-14):** weapon progression raises letters-per-keystroke and
removes one skill cost each, since the player's typing speed cannot be changed:
standard (one letter per correct key), auto-aim (one per any key), flamethrower
(a word plus splash per word, needs positioning), and a planned burst rifle
(five or six letters per key, needs restraint). Ammo is the throttle. No
"forgives typos" weapon: auto-aim already is that, and it is the fun one.

## 7.4 Grenade

-   Dedicated key (Enter)
-   Destroys words within radius
-   Limited count

## 7.5 Health Pickup

Restores health.

**Decided (2026-09-15, built):** words can drop loot, as in the prototype: a spawn
line's `loot=` percent gives each of its words that chance to leave a heart (25)
or a grenade, even odds, where it dies (not when it blows itself up on the
player). The prototype used 1-3% on busy rooms; Level 2's Power room uses 3%.
Also ported: the prototype's sparking aura on the player when a word explodes on
them.

**Decided (2026-09-11):** one health pickup, and it heals everyone travelling
together: the player and every living, rescued crewmate gain the same amount.
No companion-only medkits and no regeneration for either: anything that heals
one and not the other cannot be justified in the world and needs explaining.
Accepted side effect: a full-health player may grab a heart to heal the
crewmate rather than save it for later.

## 7.6 Shield Pickup

Absorbs damage before health.

**Decided (2026-09-15, built):** the prototype's shield, a bubble rather than a
number. The pickup raises a circle about 145 px across around the player that
words and letter bullets cannot cross (the crewmate walks through), so contact
damage stops. It wears down by contact, 5% of its size per second per pressing
word and 1% per letter, shrinking through the prototype's ten shield frames and
pulsing red the whole time anything presses on it (the prototype's damage
animation), and pops below 40%; the words are on the player again.
One bubble at a time, a second pickup refills it. Added over the prototype: a
cyan bar above the health bar while a bubble exists, pickup, chip and pop
sounds, the `s` level marker. First one: Level 2's Power room entrance.

## 7.7 Immediate Activation Powerups

Activate immediately on contact.

## 7.8 Time Freeze (In Scope)

-   All words freeze
-   Player also frozen
-   Player can only type

## 7.9 Word Killer (Possible)

**Superseded (2026-09-14)** by the Rifle (7.11), a length-scaled version of this idea.

-   Typing the first letter of a word destroys the whole word: either one
    shot that blows up the word, or a burst of bullets, one per letter.
-   Limited shots.
-   Risk: a player who reflexively types the rest of the word wastes shots
    (the first letter already destroyed it), and the burst could be
    disorienting. Needs playtesting, and a weapon sprite has not been chosen.

## 7.10 Word Shortener (Possible)

-   Replaces current words with shorter ones
-   New words unaffected

## 7.11 Rifle

**Decided (2026-09-14, built):** the restraint weapon. One keystroke fires a burst
of six separate bullets, in rapid succession so it is plain what happened, at one
word: the current target, else the nearest word starting with the typed letter.
Six letters come off, so a short word dies in one key and a long one in two or
three; the next valid key is the letter after the burst. Typing on by reflex is
the mistake the weapon is built around, so a key for a letter the burst already
covers is swallowed with no bullet and no penalty, while a letter matching nothing
misfires as usual. One shot per burst whatever it removes (a burst on a three-letter
word is the cost of the wrong target); 20 per pickup. Six letters off a mini boss
means six offspring at once, which is intended: the boss has to be fully typed
before its children can be, and the flamethrower answers the cloud. Art: the
prototype's unused sniper rifle (pickup and HUD), its red laser bolt, its heavy
blaster boom clips (one per burst; the retro laser clips sounded like a pew), and a
code-drawn laser sight on the gun. First pickup: Level 2's Armory.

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

Introduces mechanics sequentially. Hard to fail, by design of its encounters,
but it can be failed like any level (decided 2026-09; it does not need to be
unlosable). Complete in the Godot 4 build as of 2026-09-09.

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

**Decided (2026-09-15):** guard and patrol words (types `guard`, `patrol`) hold a
post or a route and only chase once the player comes close or they are hit; a
guard that starts chasing keeps chasing (no leash, no return). They carry no
visual marker: the prototype's red backing sprite on guards was a design-time aid,
not a player cue. Keeping a post covered after its guard leaves is not the guard's
job but a level spawn rule (the prototype's GuardManager), to be added when a level
needs it. Neither type is used in the tutorial, Level 1 or Level 2 yet.

**Decided (2026-09):** Encounters are data in the level file, not level code.
Word *types* are named presets (kind, length, speed band, behaviour such as
chase, guard or patrol). Spawn markers in a room form numbered groups; a spawn
line names the group, the type and a trigger (level start, room entry, a
trigger marker, first hit on another group, a group cleared, a pickup, a
panel). Streams spawn continuously while the player is in a room, with a cap
and a total, which is how gauntlet hallways are written. See `tools/README.md`.

**Decided (2026-09-10):** Rooms are decorated from data: decor kits per room
(lab, quarters, cargo, corridor, wreck) scatter DithArt props deterministically
along walls and corners, hand-placed props carry story beats, and floor signs
("AREA 03") name rooms as the artist's examples do. Furniture blocks movement
and bullets like walls, and collides exactly with what is drawn (2026-09-11:
outline colliders mined from the sprites, after a generator's footprint blocked
the player well clear of its picture). See tools/README.md "Decoration".

**Decided (2026-09-11):** an unclaimed word chases whoever is nearest, the
player or a living crewmate (the flow field is seeded from all of them). A word
that is being shot turns on its shooter and stays on them while claimed, so the
player cannot tag a word next to the crewmate and leave it to attack him.

**Decided (2026-09-10):** Word movement uses a grid flow field toward the
player (breadth-first over floor cells minus closed doors and furniture,
smoothed per cell), with a straight chase whenever the line to the player is
clear. Words are horizontal text, so a word's
clearance is measured sideways only (free cells left and right), and the
field's goal is every cell from which the body touches the player, so long
words route around furniture and reach a player standing against a wall
(fixed 2026-09-11 after long words stuck on Galley tables). A word too wide for
the space the player is in walks to the nearest spot it fits and waits there;
with no route it holds still rather than pressing into a wall (2026-09-14,
after wide words sat pinned against a wall while the player stood in a
corridor). Chosen over Navigation2D and raycast steering, which the 2024
prototype found too heavy for dozens of words; this scales to hundreds.

### Level 1 (concept 2026-09-09; built 2026-09-10 as `levels/level1.level`)

The concept matters more than the prototype's exact shape: the outbreak catches
the player at work, and the level establishes the station as a real place. Built
as: **Lab** (14x9, "AREA 03": a row of specimen vats, the player's workstation, a
bench of equipment, a rack, a generator) -> **Control** (a row of workstations,
lockers, a lounge corner; the lockdown console shows the first message from Ops
and its code opens the door in the bottom wall) -> a quiet twisting **Passage**
-> **Storage** (crate rows and barrels along the walls, blocks in the far
corners; the fight starts at a trigger line a few cells in, not at the doorway)
with a **Supply** closet off it (heart, lockers) -> **Cargo** ("CARGO 13",
stacked freight, timed stream, grenade) -> airlock, and the hallway beyond it continues out of sight into the next
area (both here and in the tutorial: the player steps into a new part of the
station, not a closet). All short, easy words.

**Decided (2026-09-10):** the player has been working at the far edge of the
station, unaware; the words are only now reaching this section. So in Level 1
no word ever appears in view and none ever comes from where the player has
already been: the Lab's words come down the corridor from Control (off screen), and every
other room already holds its words, *staged*: present but motionless until they
come on screen, at which point they are simply moving. The player never sees a
word standing inactive ("I walked into a room; there are words here coming
towards me"). No invented dead-end corridors;
every space must have a reason to exist. The exception to "never from
behind" is deliberate pressure: wall vents in Storage and Cargo keep pouring
out short words so the player keeps moving and has a reason to open the
airlock rather than stand around. A few short words also wait in the twisting
passage. Nothing spawns in response to typing at a console. The door-lock
console sits on the near side of its door so it can be reached before the
room is cleared. Door-lock consoles sit on walls beside their
door and carry no story text; messages from elsewhere on the station will be a
separate mechanism (open).

**Decided (2026-09-10, after review):** early levels are clean and orderly: no
blood, damage or debris, no alarm, no dying survivor. Save destruction for later
levels where the infestation has spread. Decoration is a few intentional
features per room (a bench full of equipment, a lounge set, a crate row), never
random single objects in the way of movement or shooting, and never art that
reads as a pickup (medical boxes, ammo). The tutorial stays undecorated.

### Level 2 (Crew Deck; built 2026-09-11 as `levels/level2.level`, revised after review)

Opens on the end of Level 1: the Cargo room and its airlock exactly as the player
left them, the far door shut behind, and a hallway leading on. The words got here
first and left damage behind, kept deliberate and readable rather than chaotic: a
blood trail from the airlock through the Galley to its exit, cracked floor plates,
a burst plate in Hydroponics, and in Power one generator blown apart (scorched
floor and wall, scattered metal, dead electronics). Rooms still read as places.

**Decided (2026-09-11, after review):** the level reads as "there are already a lot
of words in this space", never as words spawning around the player. Every word is
staged (present from level start, motionless until it comes on screen), nothing
streams, no wave is triggered by hits or clears, and words wait ahead of the
player, never behind. All full words are slow; the diet is long words with a few
medium ones, so the player types the whole way without the level being hard
(the prototype's Level 2 is the difficulty reference). Single-letter words are
not mixed with full words: they get their own small final room. The spawner
never spawns a text that is already alive in the level.

**Arrival** hallway (two long words waiting ahead) -> **Galley** ("DECK 02": tray
counter, lounge sets, tables against the walls, lockers; four long and two medium
words) -> down to **Hydroponics** (green planters, vats, a rack; four long and two
medium, heart in the corner) -> **Junction** hallway (two long words waiting) with
a side branch up to the **Armory** (a wide arms store, 15x5: weapon crates, lockers;
a grenade in the middle, and taking it springs four short medium-speed words from
the far ends of the room, six cells away, so the player has a few seconds to start
typing before the first one arrives; the prototype's bonus room) -> down into **Power** ("AREA 04": generators, one blown;
four long and three medium) -> the small **Airlock Bay** (14x9: a swarm of nine
single letters, medium speed, between the player and the door-lock console; they
do not keep coming) -> airlock and the hallway beyond.

Until the later levels exist this level is also the sandbox for weapon upgrades,
mini bosses and new enemy types. `tools/test_level2.gd` walks it headlessly.

### Long Hallway level (concept, 2026-09-09)

The stress level, far more adrenaline than any typing game before it. An
opening hallway leads to a cache of grenades and plenty of autofire ammo,
where words spawn and attack from both sides at once; the hallway is narrow
so they cannot be dodged, and the player may need the new upgrades just to
escape while wanting to save them. Then a tight twisting passage with no
enemies builds tension. Then the long hallway itself: impossible to type
every word, so the player picks a path, typing and dodging, with heart and
weapon stashes along the way. The level turns a corner and the player fights
up a hallway to the airlock. A few mini boss words guard the console; the
player cannot clear them before typing the code (a longer password, not a
simple word) and must accept being hit while typing, then fight to the open
exit. Getting through without grenades and autofire should be near
impossible. Its music is more stressful (placeholder until new music).

**Added (2026-09-15):** the shape stays the prototype's: dangerous-to-approach
and escape-from loot rooms first, then the long horizontal hallway, a 90 degree
turn, and the fight up the vertical hallway to the exit, with many enemies and
several mini bosses. The art changes gradually along it: the station look gives
way step by step to the creepy organic ship art (the corruption ramp of 9.5
made literal), and the exit of this level is the full introduction to the
organic look. The level after it is entirely organic ship art and opens with
breathing room, few or no words at first, so the player can take in how
unsettling it is before the pressure returns.

Pipeline consequence: levels are built with one tileset each today. A within-
level transition needs either per-room tileset and catalog overrides in the
level file or a decal ramp over the station tiles that ends in an organic
section; both need the per-pack catalogs still on the pipeline list.

### Crossing level (concept, 2026-09-15)

The prototype's fixed-axis rooms (a room of words moving top to bottom, a room
of rows moving in opposite directions) were a good change of pace with no
reason behind them. **Decided:** no lore is added to justify them. The words are
enemies because this is an action typing game; any explanation (data trunks,
conveyors) invites the player to question the whole premise and cannot be
delivered without an info dump anyway. What is needed is a presentation that
makes sense on sight, delivered as an escalation, roughly as the prototype
level did:

1. A single line of words crossing the top of a room, vent to vent, completely
   uninterested in the player but still deadly to touch. Unlike any word so far.
   The player cannot shoot them all and shoots one or two to open a gap.
2. Two lanes.
3. A dense room of words streaming from the top wall to the bottom (the
   prototype's "falling" room; nothing falls, they walk through).
4. A room of criss-crossing lanes in opposite directions, needing real care.

Presentation rules: lane words enter through vents or doorways in one wall and
leave through the opposite wall, in ragged packs at uneven spacing (a perfect
grid reads as physics; traffic reads as behaviour). A stray chaser crossing the
lanes is fine; it shows the lane words are the exception. Weapons and grenades
are not disallowed; willingness to spend ammo is the limiter (a per-level grenade
radius stays available as a tuning knob). Best placed in a later level after
the switch to the alien ship art, where everything is already disorienting, and
the lane motif should recur in the final level so it is not a one-off: the
infestation on the move during the escape is the natural place.

**Open:** whether a lane word that is hit but not finished turns on the player
(the guard's provoke rule, which would punish typing at random and make
selective shooting the whole skill) or stays passive.

Engine cost: a through-traffic spawn rule (entry marker to exit marker in a
straight line, despawn at the exit, stream timing and packs from the existing
stream options), a passive mover, and the provoke rule if chosen.

### Sleeping words level (concept, 2026-09-15)

A large room of sleeping words: still or drifting in place, visibly asleep
(dim, no reaction), and easy to accept on sight. Any noise wakes the words
nearby: a shot wakes those around the shooter and the target, a word's death a
wider ring, a grenade the room. Woken words behave as normal chasers. The player
threads through, shooting only what is needed; typing at random cascades into an
unsurvivable wake. Fits the organic hive zone (a nest) or the medbay's cryo
storage. Engine cost: a wake-on-noise variant of staged words and a sleeping
style.

**Open:** - Individual level designs beyond the two above - NPC rescue timing - Difficulty
scaling model - What fills large expanses of wall mass on screen (hallways
and room approaches show mostly blank grey; decoration, denser layouts, or
something else, decided after more levels exist). Camera zoom per room exists
but enlarging enemy text is disliked.

**Decided (2026-09):** Every level exit is an airlock: a short chamber with a
door at each end. The code opens the near door; once the player is inside it
seals behind them (nothing else gets through; a rescued companion is called in
and the near door waits up to 3 s for it to reach the chamber), the far door opens onto the way ahead, and the level completes.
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

**Concept (2026-09-14):** the player escapes in a space shuttle as the station
explodes; calm "you beat the game" music. Arrows move the shuttle within the
screen, typing shoots; no walls, words chase straight. Three phases:

1. *Calm credits* (about 20-30 s): everything that must be legible: the
   developer, "made with Godot", fonts, DithArt, Kenney, the music attribution
   (CC BY: legally required while MacLeod's tracks are in), the word list in one
   line ("full notices in Licences"). Shot-up words do not count as displaying a
   notice, so the legal lines stay here.
2. *The turn*: the music goes ominous and the remaining credits (sound pack
   authors, tools, playtesters, thanks, the word list credit itself) fly in from
   the screen edges as attacking words, a credit arriving as a small formation of
   words; one or two as mini bosses in Russo One ("GODOT"). The point is that a
   credit the player has to type is a credit the player has actually read, letter
   by letter, which no scrolling list achieves. Legally this is flourish: SCOWL's
   only obligation is the shipped notice file (its strict UKACD component enters
   at level 80, far above our tiers 10 and 20), and CC BY music attribution and
   Godot's licence are covered by the calm scroll and the Licences screen.
3. *Endless*: once the credits are spent the normal word list takes over, rising
   in speed and number until the shuttle dies; game over shows the final score.

Needs: a top-down shuttle sprite and a starfield (Kenney Space Shooter Redux, CC0,
the source of the laser bolts), an ominous track (all music is placeholder), and a
Licences screen reachable from the credits or main menu showing Godot's and SCOWL's
full notices (SCOWL and its UKACD component require the notice displayed and shipped
with the game; a copy also goes next to the executable in the export).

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

**Decided (2026-09):** The prototype's four tracks are in place for now and will
be replaced. Each level picks a track; menus and results use track 0.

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
-   Pause menu and quit-to-menu from a level (built 2026-09-15). ESC is
    overloaded rather than given a neighbour: it clears the current target,
    and pauses when there is no target to clear. Mid-word that is two
    presses, and the word is released rather than resumed --- accepted, to
    be watched in playtesting. The menu is the `Pause` autoload
    (`ui/PauseMenu.tscn`), so generated levels need no node for it: Resume,
    Options, Restart Level, Quit to Menu, with ESC backing out one step.
-   Window mode: fullscreen default, F11 toggle, remembered (built
    2026-09-15)
-   Options: music and effects volume, on their own audio buses (built
    2026-09-15; `ui/OptionsPanel.tscn`, shown from the pause menu and the
    main menu). Settings live in `user://settings.cfg`.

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
