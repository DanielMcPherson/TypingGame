# TYPING GAME

## Game Design Document (v1.1)

> Open questions are marked as **Open:** throughout the document.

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

------------------------------------------------------------------------

# 2. Story

The player is a survivor on a space station overrun by hostile word
entities. The origin of the words is not explained. The station is
simply infested.

The player must: 1. Fight through the station 2. Initiate the
self-destruct sequence 3. Escape to a shuttle before the station
explodes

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

**Open:** Develop middle story beats per level.\
**Open:** Decide whether word enemies are sentient or incidental.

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

------------------------------------------------------------------------

## 4.2 Bullets

-   Travel at fixed speed.
-   Do not track moving words.
-   Pass through other words.
-   Collide with walls.

If *any* bullet hits a wall: - All in-flight bullets cancel. - Word
resets fully.

ESC also cancels bullets and resets word.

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

------------------------------------------------------------------------

# 5. Word Enemies

All enemies are rendered as text labels.

They: - Move toward player - Deal damage on contact

## 5.1 Movement

-   Navigate around walls
-   Collide with walls, player, and each other
-   Block each other (no pushing)

Activation: - Triggered by player entering zone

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

If both NPC and player target same word: - First bullet wins - Other
cancels and retargets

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

## 7.9 Word Shortener (Possible)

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

## 9.2 Levels 1--10

Station rooms and corridors.

Scaling factors: - Word length - Enemy count - Speed - Pickup
availability

Level 10 includes final boss + self-destruct.

**Open:** - Individual level designs - Station continuity - NPC rescue
timing - Difficulty scaling model

## 9.3 Final Level & Self-Destruct

-   Timer triggered mid-level
-   Runs continuously
-   No pause
-   Failure if timer expires

## 9.4 Credits Scene

After escape: - Station explodes - Credits appear as word enemies -
Unwinnable - Ends when player dies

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
-   Station map
-   Browser play

------------------------------------------------------------------------

**End of Game Design Document • v1.1**
