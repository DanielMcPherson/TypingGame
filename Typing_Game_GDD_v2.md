# TYPING GAME

## Game Design Document

*v2.0*

> *Open questions appear throughout as set-apart italic notes like this one.*

------------------------------------------------------------------------

# 1. Concept

An action typing game set on a space station infested with hostile words. The
player moves freely with the arrow keys and attacks by typing the letters of the
words hunting them. Movement and typing happen at the same time, and the player
is never locked into a typing-only mode. That simultaneity is the core
differentiator from standard typing games.

The player is always making two decisions at once: which word to kill, and where
to stand. A half-typed word is physically smaller and easier to slip past. A word
left alone is a body in a doorway. Levels are built so that neither typing nor
movement alone is enough.

| | |
|---|---|
| **Content scope** | Tutorial + 12 levels + playable credits scene |
| **Target play time** | Approximately two hours |
| **Platform** | PC — Linux, Mac, Windows. Steam and/or itch.io |
| **Stretch goal** | Randomly generated levels for replayability |

The game runs at 1920x1080, viewed top-down with a slight front angle so that
wall faces are visible along downward-facing edges. Tiles are 64 px. Word enemies
are rendered text, not sprites — the word *is* the enemy.

------------------------------------------------------------------------

# 2. Story

The player is a survivor on a space station overrun by hostile word entities. The
nature and origin of the words is not explained. The station is simply infested.

The player must fight through the station, initiate the self-destruct sequence,
and escape to a shuttle before the station explodes.

The station is a large modular orbital structure, presented as a handful of named
modules rather than one literal floorplan. Cohesion comes from zone theming,
level names and a consistent direction of travel. Long corridors and right-angle
turns read as connecting spines between modules. The infestation spreads visibly
from zone to zone: alien lettering and growth appear as decoration on normal
station tiles well before the player reaches the alien and organic zones.

## Story delivery

Story reaches the player through two channels. Messages arrive from elsewhere on
the station, from people the player never meets. Later levels also use the words
themselves: enemies arrive in groups that together spell legible phrases, so the
thing attacking the player is also the thing speaking to them.

Door-lock consoles carry no story. They are functional locks, and burying plot in
them would mean hiding it behind a mechanic the player is trying to get past.

> *Open: what device delivers station messages. It needs to interrupt play
> briefly without stopping it, and it carries the most important beat in the
> game — the moment the player learns the station has to be destroyed.*

> *Open: the middle of the story. One beat per zone transition is the minimum.*

> *Open: whether the words are sentient and speaking deliberately, or whether the
> phrases are incidental. The organic hive zone implies an origin and the final
> boss implies speech; the answer should reconcile both.*

## Ending

The player reaches the shuttle. The station explodes. Credits roll, and then
attack.

------------------------------------------------------------------------

# 3. Controls

| | |
|---|---|
| **Arrow keys** | Move in four directions. Movement is always active; the player moves and types simultaneously. |
| **Shift + WASD** | Alternative movement. To be confirmed as comfortable during playtesting. |
| **Letter keys** | Used exclusively for typing: targeting and shooting words, and entering passwords at access panels. |
| **ESC** | Cancel the current target. In-flight bullets are cancelled and lost letters begin to regrow. With nothing targeted, ESC opens the pause menu. |
| **Tab** | Switch between weapons that have ammo. |
| **Enter** | Throw a grenade. |
| **F11** | Toggle fullscreen. |

ESC does double duty because every letter key is gameplay and there is no
spare key to give the pause menu. Mid-word this costs two presses, and the word
is dropped rather than resumed.

------------------------------------------------------------------------

# 4. Core Typing Mechanic

Typing is how the player attacks. Each correctly typed letter fires one bullet
toward the target word, and the bullet removes the front letter of that word when
it arrives. The player can type faster than bullets travel, so there is a visible
lag between what has been typed and what the word shows.

## 4.1 Targeting

Only words currently on screen can be targeted. When the player presses a letter,
every visible word whose next required letter matches is highlighted as a
candidate. Further letters narrow the field, words that no longer match drop out,
and once one word remains the player is locked onto it.

With 'ape', 'ate' and 'apple' on screen: A highlights all three, P drops 'ate',
the second P drops 'ape', and 'apple' is the sole target.

A word dropped from the running is restored to its full text immediately. A
single-letter word always wins over longer candidates, so a swarm of loose
letters can always be answered.

**Incoming letters are always available.** The letters a shooter word fires (5.6)
are one-letter words flying at the player, and they can be typed at any time,
including while the player is locked onto something else. A player halfway
through 'waffles' who sees 'b', 'i' and 'g' coming at them can shoot all three,
in any order, and then carry straight on with 'waffles' from where they left off.

This is the one exception to committing to a word, and it exists because the
alternative is miserable. Without it the player has to recognise the threat,
press ESC, lose everything they had typed, deal with the letters and start the
word over, all while more letters are arriving. Defending yourself should never
cost you a word.

Nothing else is available while locked. The player still cannot begin a different
full word without pressing ESC first, and the locked word keeps its progress
throughout — answering a projectile is not abandoning it.

When a key matches both the next letter of the locked word and an incoming
projectile, it does both at once: the projectile dies and the word advances on the
same keystroke. Answering a volley costs the player neither their word nor a
keypress. A key that fits several incoming letters kills all of them, exactly as
typing a word kills every copy of that word on screen.

A volley letter will not start a word the player was not already typing, though.
That key was pressed to defend, not to choose a target.

This applies to the letters a shooter word fires and to nothing else. An ordinary
single-letter word enemy is still a word the player chose not to fight, and
starting one still means abandoning what they were typing.

The exception belongs to ordinary typing — the standard gun and the flamethrower,
which fire by the same rules. Auto-aim and the rifle pick their own targets, and
what they do about projectiles is described with each weapon in 7.

A keystroke that no candidate takes is a misfire: a sound, no bullet, a mark
against the player's accuracy, and every word they are currently targeting speeds
up slightly. Mistakes make the situation worse rather than merely wasting time.

Words that leave the screen are released — but not in the moment after being hit.
The player's own shots knock words backwards, and without that grace period good
typing would repeatedly shove words out of view and deactivate them.

## 4.2 Bullets

Bullets travel at a fixed speed and home toward their target word, so a moving
word is still hittable. They pass through other words and collide with walls. A
bullet flies to the nearest visible part of its word, which keeps a word that is
half behind a corner shootable.

If a bullet hits a wall, the word is deselected and its other in-flight bullets
are cancelled. Letters already shot off regrow one at a time, on a timer, unless
the player re-targets the word first. The bullet visibly striking the wall tells
the player why the word was not damaged, which is clearer than silently refusing
to target around corners.

ESC has the same effect deliberately: everything is released and begins to
regrow. Abandoning a word costs something.

Letters leave the word's *remaining* text the moment they are typed but leave its
*displayed* text only when the bullet lands. That gap is what lets typing run
ahead of the bullets.

## 4.3 Word visual state

A word is a text label centred on its position. As letters are removed the label
shrinks from both sides toward the centre, and its collision area shrinks with
it — a partly typed word is physically smaller and easier to dodge.

Words are white by default and red while the player is typing them. A word being
typed by a crewmate is a warm tan instead, so it is always clear whose word is
whose. Shooter words are tinted amber. Words scale in as they appear, and a word
that destroys itself against the player swells and collapses.

Legibility comes first. Guessing the word is never part of the challenge, so
words are set in a clear angular sci-fi face with a dark outline against any
background.

## 4.4 Access panels

Some doors are locked. The player walks up to a panel beside the door, where a
password is displayed, and types it from beginning to end. Any mistake restarts
the password.

While at a panel all letter keys go to the password and the player cannot shoot.
Walking away with the arrow keys leaves the panel. Word enemies keep moving and
can damage the player throughout, which is the entire tension of the mechanic:
the player is deliberately choosing to stand still and stop defending themselves.

This is why a busy room around a console is a threat rather than a formality. The
player has to thin the crowd before they dare start typing, and thin it again
before they can reach the door they just opened.

Passwords are ordinary words from the game's word list. Longer levels use longer
passwords.

------------------------------------------------------------------------

# 5. Word Enemies

All enemies are words — text rendered directly on screen with no character
sprite. They move toward the player and damage them on contact.

## 5.1 Movement and behaviour

Words navigate around walls to reach the player, using a shared understanding of
the level's layout rather than blindly steering. A word only routes through
openings wide enough for it, so a long word will not attempt a narrow corridor.

Words collide with walls, with the player and with each other. They block but
never push, so a fast word can be stuck behind a slow one in a passage. This
matters more than it sounds: a few words in a narrow corridor form a wall the
player has to shoot through rather than walk around.

Words start idle and begin chasing when the player enters a trigger area, so the
designer controls when and how many wake. Three behaviours cover ordinary
enemies:

- **Chase** — head for the player directly.
- **Guard** — hold a post, wandering slightly, until the player comes close or
  the word is hit. Used for doorways and chokepoints.
- **Patrol** — walk a fixed route until provoked.
- **Block** — get in the player's way rather than at the player. See 5.4.

A standard word gives up if the player gets far enough away. A guard returns to
its post.

## 5.2 Collision shape

A word's collision area is a rectangle exactly matching its visible text: as wide
as the letters, a fixed height, narrowing as letters are removed. Words never
overlap walls or pass through closed doors. Blocking a corridor is acceptable;
spilling over a wall is not.

## 5.3 Standard word

The basic enemy. Moves toward the player, damages on contact, and is destroyed
when all its letters are removed.

## 5.4 Blocker word

A word that never tries to reach the player. It closes to a short distance and
then works to stay in their way.

When the player is still it circles them — loosely and a little unpredictably,
rather than on a clean orbit. When the player moves it breaks off and cuts across
their line of travel, heading for the space in front of them instead of the space
they are in. It anticipates rather than pursues.

In every other respect it is a standard word. It damages on contact, it destroys
itself against the player after sustained contact, it is typed the same way and
it dies the same way. Only its movement is different.

Blockers are fast. Getting in front of a moving player is the entire role, and a
blocker too slow to cut anyone off cannot do its job.

Its purpose is to close the oldest hole in the design. A player who is good at
feinting can slip a room full of chasing words, because a chaser always steers at
where the player is and can therefore always be led somewhere else. A blocker
cannot be led — being where the player is *not* is its entire job. In a room
holding both, dodging stops being free: the chasers punish standing still, the
blockers punish running, and the player has to actually remove something.

## 5.5 Mini boss word

Displayed larger than standard words and set in a heavy blocky face so it reads
as a brute at a glance. Every letter shot off a mini boss sheds a new short, fast
word beginning with that letter, kicked out the far side along the line of the
bullet, away from the player. The offspring coast for a moment before they turn
to chase, which gives the player a chance to finish the boss before its brood
arrives.

Grenades do not kill a mini boss, and it never destroys itself against the
player. Fighting one is a commitment.

Crewmates never target mini bosses. The player may want the room cleared before
the boss starts shedding, and a companion must not make that decision for them.

## 5.6 Shooter word

A word that fights back. It moves for a few seconds, stops, and fires the letters
of a short word at the player one after another, then pauses and moves on.

Each letter in flight is itself a one-letter word: it can be typed out of the air
like anything else, it hurts once and is gone if it lands, and it dies against
walls. They can be answered in any order. Destroying an entire volley pays a large
score bonus and often drops health.

A volley never repeats a letter. One key kills every incoming copy it fits, so a
word like 'dodge' would lose both of its Ds to the first keystroke — surprising
the player at exactly the moment they are least able to absorb it.

Shooter words change how the player moves, because standing still in the open to
type now costs health. Their letters can always be typed, whatever else the
player is in the middle of (4.1).

Levels do not mix shooter words with single-letter word enemies. Both put loose
letters on screen, and a player should never have to work out at a glance which
loose letters are chasing them and which are being fired at them.

## 5.7 Sleeping words

Words that are present but dormant, and wake at noise rather than at proximity —
a shot fired nearby, a word dying, a grenade. They are drawn dimmer than active
words so the player can read the situation.

They invert the usual pressure. Nothing forces the player to engage, and the
tension is entirely in deciding what to disturb. A grenade among sleeping words
is a catastrophe the player chose.

## 5.8 Crossing and falling words

Words with somewhere else to be. They enter a room, cross it on a fixed line and
leave the other side, ignoring the player unless provoked. Some fall through a
room from top to bottom; some are locked to one axis.

They turn a room from a fight to be finished into a space to be crossed, and they
arrive in ragged packs rather than even waves so the rhythm cannot be memorised.

> *Open: the provoke rule. If the player hits a passing word without killing it,
> does it turn on them? It makes crossing traffic genuinely dangerous to poke at,
> but it may punish ambiguous-prefix typing unfairly.*

## 5.9 Final boss

An oversized word that must be typed several times. Each time it is fully typed
it retreats and spawns a wave of standard and mini boss words, becoming
untargetable until the wave is destroyed. Waves grow with each retreat.

The boss appears in three acts. He first blocks the way to the self-destruct
console and has to be beaten back before the player can reach it. Once he has
taken enough damage he flees. He returns at the shuttle bay to stop the player
leaving, with the self-destruct timer running throughout.

In the approach to the boss, ordinary word enemies arrive in groups that spell
out phrases: *what are you doing*, *stop fighting me*, *you will destroy us all*,
*stand still and accept your fate*. These are normal targetable enemies. The
player types the boss's dialogue in order to destroy it.

------------------------------------------------------------------------

# 6. Crewmates

The first crewmate the player meets cannot be saved. The player arrives in time
to watch him die. There is no mechanic here and no failure state — it is the
first clear statement of what is loose on this station and what it does to
people, and it means that by the time the player finds someone alive they already
know what the alternative looks like.

A second crewmate is found around the midpoint of the game, in a quiet level
where finding anyone alive is a surprise. He is rescued by clearing the words
around him, and from then on he follows the player.

A rescued crewmate is a second typist. He picks the nearest word he is allowed to
take, types it at a human pace with pauses and hesitations, and never makes a
mistake — but he is slower than a skilled player, so he helps without dominating.
He never touches a word the player has claimed, and if the player deliberately
types into his word he abandons it and finds another. His letters do not count
toward the player's statistics.

He has health, can be hurt by anything that hurts the player, and can die. Health
pickups heal everyone travelling together by the same amount, which means a
full-health player may still want a heart for their companion. A surviving
crewmate travels from level to level, arriving with the health he had.

**He is never a requirement.** No room is locked behind him and no door needs him
breathing. He is help the player can lose, and finishing the game with him alive
is an achievement rather than an objective.

Word enemies target whichever of the two is closest, and a crewmate actively
shooting at a word draws its attention. He cannot use access panels; while the
player is typing a password he keeps fighting.

> *Open: how many crewmates exist, and whether more than one can follow at once.
> Two at a time is the ceiling and may be one too many.*

> *Open: whether a third crewmate appears late, and whether he appears only if
> the first rescued one has died — which would quietly soften a bad run without
> ever announcing it.*

------------------------------------------------------------------------

# 7. Weapons & Pickups

The player always has the standard gun. Everything else is found in levels, has
limited ammo, and is switched to with Tab. When a weapon runs out the standard
gun returns automatically.

Ammo, grenades, the shield and health all carry from one level to the next.
Nothing is topped up at an airlock. This is what makes conserving anything
meaningful — a hoarded grenade is only worth hoarding if it survives the door —
and it means a level can be entered in poor shape as a consequence of the last
one, though never hopelessly so (9.3).

The weapon ladder raises letters-per-keystroke and removes one skill cost at each
step, since the player's actual typing speed cannot be changed. Ammo is the
throttle, and the scarcity of it is the real difficulty curve. Every weapon
arrives as a teaser — a taste with too few shots to lean on — and the player
spends the rest of the game deciding whether this room is worth the ammo.

## 7.1 Standard gun

Always available, unlimited. One bullet per correctly typed letter.

## 7.2 Auto-aim

Any letter key fires the correct next letter, whatever the player actually
pressed: the next letter of the word being typed, or the first letter of the
nearest word. It removes reading and accuracy entirely and leaves pure speed,
which makes it the most powerful weapon and the most fun one.

One shot per key. A key pressed with nothing on screen costs nothing. Ammo
carries from level to level, so it can be hoarded.

Auto-aim does not break a contract. Once it is working on a word it goes on
firing at that word, including while a shooter word's letters are in the air. It
fires at a projectile letter only when that letter is the nearest target and the
player has no word engaged. Predictability matters more here than optimality: a
weapon that decided for itself when an incoming letter outranked the word in
progress would be a weapon the player could not read.

The first pickup holds twenty shots — enough to understand why you want it and
nowhere near enough to rely on.

## 7.3 Flamethrower

Typing works normally, but the bullets are slow fireballs and the word that the
last fireball completes explodes, killing every ordinary word in a radius around
it. Mini bosses are immune.

Fuel is spent per completed word, when it blows. Its skill is positioning:
choosing the word in the middle of a cluster. Used on scattered words it is
wasted.

The flamethrower answers a shooter word's letters exactly as the standard gun
does, without disengaging from the word in progress (4.1). Unlike auto-aim and
the rifle it chooses nothing for itself — the player types the letter — so there
is nothing here to make unpredictable.

This does make it briefly far stronger while a volley is in the air: a single
keypress completes a one-letter word, and that word explodes. The cost keeps it
honest. Fuel is charged per explosion rather than per letter, so a blast from a
projectile costs exactly what a blast from a nine-letter word costs. A volley
buys the player faster explosions, not cheaper ones.

> *Open: whether this becomes a reason to keep a shooter word alive and farm its
> volleys for quick blasts. Every one still costs full price in fuel, so it may be
> a fair trade rather than an exploit, but it is worth watching in play.*

## 7.4 Rifle

One keystroke fires a burst of six bullets in quick succession at a single
word — the current target, or the nearest word starting with the letter
pressed. Six letters come off at once, so a short word dies in one key.

The mistake the weapon is built around is typing on by reflex, so a key for a
letter the burst has already covered is swallowed harmlessly. One shot is spent
per burst whatever it removes, which makes a burst fired at a three-letter word
the cost of choosing the wrong target.

It is the restraint weapon, and it is the precise answer to a single guard at
range.

Like auto-aim, the rifle stays on the word it is engaged with and does not break
off for a shooter word's letters. With nothing engaged it will fire at a
projectile like any other target, removing the single letter and spending a whole
shot for it — exactly what it does on the last letter of an ordinary word. That
is a waste of the weapon, and it is left to the player to notice rather than
being forbidden.

## 7.5 Grenade

A consumable with its own key rather than a weapon slot. Destroys every ordinary
word within a radius of the player instantly, bypassing typing altogether. Mini
bosses are immune.

## 7.6 Health

Restores health to the player and to every crewmate travelling with them. Health
is not refilled between levels and does not regenerate, so a heart left behind is
a heart the player may want two levels later.

Words also drop loot occasionally when killed — a heart or a grenade, on a small
chance set per level, which rewards fighting through a busy room rather than
going around it.

## 7.7 Shield

A bubble rather than a number. The pickup raises a circle around the player that
words and letter-bullets cannot cross, so contact damage stops entirely.
Crewmates pass through freely.

It wears down while anything presses against it, faster with more attackers,
pulsing red the whole time, and pops once it is too far gone. Only one exists at
a time; a second pickup refills it rather than stacking.

It buys time rather than damage, which makes it the right pickup for levels where
the player has someone to protect or somewhere to reach.

## 7.8 Time freeze

Activates the moment the player steps on it. Every word stops — and so does the
player, who can no longer move but can still type.

Freezing the player too is the whole point. It prevents the powerup being used to
simply run past a room, and it turns the pause into a decision about how many
words can be cleared before everyone starts moving again.

## 7.9 Possible powerups

**Word shortener** — replaces every word on screen with a shorter one beginning
with the same letter. Words spawning afterwards are unaffected.

------------------------------------------------------------------------

# 8. Difficulty

The game ships with difficulty settings, and they are not a convenience feature.
Levels are tuned tightly enough that a skilled player cannot walk through a room
untouched, and a room tuned to that standard is punishing for someone who has
never played. The settings are what let one room serve both.

- **Easier** — fewer words, moving more slowly, with more pickups on the floor
  and a higher chance of loot dropping.
- **Harder** — many more words, faster, with weapon pickups thinned out.
- **Insane** — no typing-assist weapons at all. No auto-aim, no rifle, perhaps a
  couple of grenades. Every word the player kills, they type.

Insane mode places a constraint on the whole game: **every level must be
completable with the standard gun alone.** Levels may reward a stockpile of
weapons but must never require one. This is easy to violate without noticing, so
it is a design rule rather than an aspiration.

------------------------------------------------------------------------

# 9. Level Structure & Progression

The game has a tutorial, twelve levels and a credits scene. Levels are completed
by reaching an exit airlock, which is usually behind a locked door.

## 9.1 What the player is actually doing

Not clearing rooms. In the later levels it is not possible to type every word in
a room, and it should not be — the skill the game asks for is cutting a path
through and getting out. "Type everything before you leave" is the wrong goal.

But being able to stroll past an entire room is a room-design failure. The test
applied to every room is not *can the player clear it* but **can the player
ignore it.** If the answer is yes, the room is wrong.

The fix is never a lock that opens when the room is clear. It is density, speed
and geometry: enough words, moving fast enough, in a space narrow enough that
going around is not on offer. Because words are solid and block each other, a
corridor is a far stronger tool than a large room, and the same words that are
scenery in an open hall are a wall in a passage.

**Rooms with two exits** are the other structural tool. One way on looks clear
and one looks bad, and the bad one leads to health, grenades or a weapon — often
enough that it is always worth a look. This makes the decision to fight a real
choice rather than a side room bolted onto a corridor.

Geometry is the structural half of this. **Blocker words (5.4) are the
mechanical half**, and they work where geometry cannot: in a room too large to
make narrow, a blocker is the thing that makes running across it expensive.

Optional content is honest about being optional. A room that is not dangerous to
skip is a room the player is allowed to skip.

## 9.2 Pacing

Typing is physical in a way that shooting is not. Nobody sustains eighty words a
minute for two hours, and a game that asks for it stops being fun partway through
the second act.

So the intense levels are spaced, and the quiet ones are genuinely quiet — real
levels with their own character, not corridors between fights. Two levels are
deliberately calm. One is sparse and tense, a dim stretch of service corridors
where each word is a decision rather than a flurry. The other is the arrival on
the organic ship, which is calm for a different reason: the player has just come
through the hardest level in the game and needs to be allowed to look at
something genuinely unsettling before anything else is asked of them.

The hardest level is not the last one. The player earns their way off the station
with it, then gets to breathe, and then the ending happens.

## 9.3 Dying and restarting

A level can be restarted from the pause menu or after dying, and either way the
player begins it in exactly the condition they first entered it.

Weapons, ammo, grenades and the shield are restored to what they were at the
start of the level. Anything found during the attempt is gone. A player who
enters a level with fifty auto-aim rounds and four grenades, spends forty rounds,
picks up two more grenades and then dies, retries with fifty rounds and four
grenades. The level's own pickups are all still there to be found again, so
carrying them over would let a player farm supplies by collecting and dying
repeatedly.

Health follows the same rule as everything else — a retry gives back the health
the player arrived with — but with a floor beneath it. **A player never begins a
level, or resumes from a checkpoint, below one third of full health.**

The floor exists to prevent an unwinnable spiral. Because health carries between
levels, a player can finish one level at five percent and begin the next with no
realistic way of surviving long enough to reach its first health pickup. Without
a floor, every retry hands them the same five percent and the level is simply
lost. The floor guarantees that every attempt is winnable, while leaving carried
health its full meaning everywhere above it: arriving at eighty percent and
arriving at forty are still very different levels.

The floor applies on arrival as well as on retry, and that detail is the whole
point. A floor that applied only to retries would mean a player arriving below it
was better off dying immediately to be topped up — the same dominant strategy in
a smaller costume. Applied to both, the number a player starts a level with is
the number they get back, and there is never anything to gain by dying.

The floor is also a natural difficulty dial: more generous on the easier setting,
and on insane mode it may not exist at all.

A crewmate is restored like equipment rather than like health: at whatever health
he had when the level began, alive if he was alive, regardless of what happened
to him during the attempt. Losing a companion is therefore recoverable by
restarting, and that is deliberate. A player who wants to finish the game with
him alive is allowed to keep trying, and the price is replaying the level rather
than an ending they can no longer reach.

The final level's checkpoint (9.6) follows the same rule, anchored to the moment
the self-destruct was engaged rather than to the start of the level.

> *Open: the exact floor. One third is the proposal — enough to cross a room and
> reach a heart, not enough to feel safe. A health pickup restores a quarter of
> the bar, which is the number to tune it against.*

> *Open: whether the crewmate gets the same floor. Nothing becomes unwinnable
> without one, since he is not a fail state, but a player retrying a level for the
> achievement would find a companion who arrived at five percent dies every single
> time, with no way to change that.*

## 9.4 Tutorial

Introduces mechanics in sequence: movement, targeting a single word, targeting
among several, access panels, pickups, weapon switching. Enemy pressure is
minimal. It is hard to fail by design of its encounters, but it can be failed
like any level; it is not artificially unlosable.

## 9.5 The twelve levels

**The station**

1. **Sci-Lab.** The player is working at the far edge of the station when the
   words reach their section. Teaches typing, targeting and abandoning a word.
   This is where the first crewmate dies.
2. **Crew Deck.** The first level where rooms are already full when the player
   walks in, and the first swarm of loose single letters, in the bay before the
   airlock.
3. **Medbay.** The player steps out of the previous level's airlock and a swarm
   is waiting the moment the far door opens — a spike in the first five seconds,
   before they have settled. It opens out into a long quiet ward and builds again
   toward the exit. The flamethrower is here.
4. **Labs.** Where the route first forks. One way on is clear, the other runs
   through a badly infested lab holding the auto-aim pickup. Getting back out
   costs most of the twenty shots, which is the lesson.

**Going deeper**

5. **Engineering.** A door stands open and words are pouring through it, and the
   console beside it does not unlock anything — it *shuts the door*. Until the
   player reaches it and types, the pressure does not stop. This is the first
   level that cannot be outrun. Beyond it waits a mini boss that already got
   through.
6. **Deep decks.** Dim service corridors, mostly empty, with words holding posts
   that wake only when approached. Sparse and tense rather than busy, which makes
   it the right place to find a survivor. The rifle is here.
7. **Reactor.** Words that shoot back. The level ends at a console in the middle
   of a room with nowhere good to stand.

**The infestation**

8. **Alien growth.** The station begins turning into something else, and the
   environment itself starts reading as hostile. The shield is here.
9. **Crossing.** Traffic moves through the rooms on its own business, words fall
   from above, and packs arrive ragged. A level to get across rather than a fight
   to finish.
10. **The Long Hallway.** The hardest level in the game and the reason to have
    hoarded anything. A cache at the mouth, a moment to choose a loadout, then
    the longest unbroken stretch of typing anywhere — down the hall, around the
    corner, back up the far side, with a mini boss on the console at the end. The
    art shifts from station to organic along its length, so the player can see
    where they are going before they get there.

**The organic ship**

11. **Arrival.** Quiet, and meant to be unsettling rather than dangerous. The
    words here are asleep. Almost nothing is forced, and the tension is entirely
    in what the player chooses to wake. This is where the station tells them the
    only way to end this is to destroy it, and that they will have to reach the
    core.
12. **The core.** Described below.

## 9.6 The final level and the self-destruct

The last level has three movements. The player fights inward to the self-destruct
console with the boss actively keeping them off it, until enough damage sends him
away. The player engages the self-destruct. The timer starts, and the player
fights all the way back out to the shuttle bay, with the boss returning there to
stop them leaving.

The countdown appears prominently on the HUD and runs continuously. It does not
pause, including through the boss fight. If it reaches zero the station explodes
with the player still aboard.

**Failing anywhere in the second half returns the player to the moment they
engaged the self-destruct, not to the start of the level.** Dying with thirty
seconds left should cost the escape, not the twenty minutes before it.

## 9.7 Credits scene

The player escapes in a shuttle as the station explodes, and the credits play out
in three phases while they fly.

First, a calm scroll over quiet music carrying everything that must be legible:
the developer, the engine, the fonts, the art, the music attribution, the word
list. Then the music turns, and the remaining credits fly in from the edges of
the screen as attacking words — a credit arriving as a small formation, one or
two of them as mini bosses. A credit the player has to type is a credit the
player has actually read, letter by letter, which no scrolling list achieves.
Finally the credits run out and ordinary words take over, rising in speed and
number until the shuttle dies and a final score is shown.

The scene is unwinnable by design. It ends when the player does.

## 9.8 Zones and tilesets

Each level uses a single tileset. The zones appear in this order of travel:

1. **Habitation and work areas** — grey station. The tutorial and early levels.
2. **Medbay and labs** — white clinical tiles. Where the outbreak is understood.
3. **Alien takeover** — red tint and alien lettering.
4. **Hive** — organic growth. The final levels, the core and the shuttle run.

Corruption runs ahead of the zones: alien lettering and stains appear as
decoration on ordinary station tiles before the alien zone, and organic growth
creeps into alien levels the same way.

## 9.9 Camera

In a room the camera sits on the room's centre and holds still. In a hallway it
follows the player. In a room larger than the screen it locks one axis to the
room's centre and follows the other.

Transitions between these are a gentle glide that a player should barely notice,
and the player is always kept well inside the view. The camera ignores crewmates
entirely; a companion left behind catches up off screen.

------------------------------------------------------------------------

# 10. Art Direction

The station is built from a single family of sci-fi tile art, used the way its
own example screenshots use it: everything that is not floor is solid wall mass,
with rooms and corridors carved out of it, so empty void is never visible on
screen. Detailed wall faces appear only on downward-facing edges, side walls stay
thin, and floors are mostly plain with sparse accents. The result reads as a
built structure rather than a set of rooms floating in blackness.

The player and crewmates are astronauts in the same style, distinguished by
tint — the crewmate pale blue, and his targeted words a warm tan — so that two
similar figures are never confusable in a crowd.

Rooms are furnished by hand from a catalog of station props, and carry names and
signage that make them read as places with a function. Damage is placed
deliberately rather than scattered: a blood trail leading somewhere, cracked
plates in a line, one generator blown apart. A room should look like something
happened in it, not like a texture was applied to it.

Words are text and always legible. Font choices carry meaning — standard words in
a clear angular face, mini bosses in something heavy and blunt — and colour
carries state rather than decoration.

------------------------------------------------------------------------

# 11. Audio

Each level has its own music track, and menus and results share one. Music
intensity rises dynamically with the number of words on screen, which ties the
audio to the actual pressure of the moment without any per-level scripting.

Sound effects cover misfires, word completion, bullet impact, word death, player
damage, pickups, doors and panels. Word deaths use a small set of clips levelled
to equal loudness so that a busy room does not become noise.

------------------------------------------------------------------------

# 12. HUD & Menus

The HUD shows health, shield, current weapon and its ammo, grenade count, and
score. Weapon and grenade indicators stay hidden until the player has something
to show, so the first level is uncluttered. During the final level the
self-destruct countdown is shown prominently.

Levels open in fullscreen by default. The pause menu offers resume, options,
restart and quit to the main menu. Options cover music and effects volume and
window mode, and are remembered between sessions. A licences screen, reachable
from the main menu and the credits, carries the notices the game's fonts, art and
word list require.

------------------------------------------------------------------------

# 13. Scope & Stretch Goals

**In scope for the initial release**

- Tutorial, twelve levels, playable credits scene
- Word enemy types: standard, blocker, mini boss, shooter, sleeping, crossing,
  final boss
- Weapons: standard gun, auto-aim, flamethrower, rifle
- Grenades, health, shield, time freeze
- Crewmate companions
- Access panels and locked doors
- Self-destruct timer and the final boss
- Difficulty settings, including insane mode
- Dynamic music
- Pause menu, options and remembered window mode
- Achievements, including finishing with a crewmate alive

**Stretch goals**

- Randomly generated levels
- Drones and turrets — automatic typists, found in a level rather than carried,
  deployed where they stand
- More rescuable crewmates
- Internationalization
- Accuracy bonuses and combo scoring
- Station map, reinforcing the modular framing
- Browser play

------------------------------------------------------------------------

# 14. How Levels Are Made

Levels are not built by hand in the editor. A level is authored as a compact
description — its rooms, corridors, doors, pickups, enemy groups and triggers —
and a build step turns that into a finished scene, choosing wall and floor tiles
from the art catalog with seeded variety and furnishing rooms from a prop set.
Nothing is generated while the game is running.

This matters to the design rather than only to production. Rebuilding a level
costs seconds, so a level that is not working can be thrown away instead of
defended, and pacing can be planned across the whole game and then adjusted. The
intent behind each level — what it is for, how it should feel — is kept alongside
its description, so a level can be regenerated from its purpose rather than
reverse-engineered from its geometry.

Randomly generated levels, as a stretch goal, mean generating those descriptions.
They need no separate pipeline.

------------------------------------------------------------------------

# 15. Current State

Playable today: the tutorial and the first two levels. All the core mechanics
described above exist except blocker words, sleeping words, crossing and falling
words, the time freeze, the self-destruct timer, the final boss and difficulty
settings. The crewmate exists as a rescuable companion and needs revising to
match section 6.

The twelve levels are planned but not built; `levels/design/progression.md` is
the working surface for them.

------------------------------------------------------------------------

**End of Game Design Document • v2.0**
