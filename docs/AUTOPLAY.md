# Automated player

`autoplay/bot.gd` plays the game through the real controls, and
`tools/autoplay.gd` runs it through the levels and reports how each attempt went.
Nothing in it ships: the web and desktop presets leave `tools/` out.

```
G=~/bin/Godot_v4.6.1-stable_linux.x86_64
$G --headless --fixed-fps 60 --path . --script res://tools/autoplay.gd -- \
    levels=1-12 mode=fresh wpm=50 accuracy=0.96 seed=1 tries=1 limit=600 out=/tmp/run.json
```

`--fixed-fps 60` runs game time as fast as the machine allows: all twelve levels take
about a minute and a half. Options:

| option | default | meaning |
|---|---|---|
| `wpm` | 45 | typing speed, five letters a word |
| `accuracy` | 0.96 | chance each key is the right one; a wrong key is a real misfire |
| `levels` | 1-12 | e.g. `3`, `5,7,10`, `1-12` |
| `mode` | campaign | `campaign`: health, grenades, ammo, weapons and the companion carry over and a death retries the level (from the checkpoint in Level 12) up to `tries` times. `fresh`: every level starts from a new game, so each is measured on its own |
| `tries` | 3 | attempts per level in campaign mode |
| `limit` | 900 | most seconds of game time per attempt |
| `style` | normal | how it plays: `normal`, `pacifist`, `lazy` or `aggressive` (below) |
| `heat` | 0 | `1` adds a `heat` record to each attempt for the heat maps (below) |
| `trace` | 0 | `1` prints a line a second: position, health, words close, what it is doing |
| `out` | | write every attempt as JSON |

Each attempt prints one JSON line: outcome (`complete`, `died`, `timeout`), game time,
damage taken and healed, lowest health, words, keys, mistakes, grenades, the most
words close at once, and `rooms`, the damage taken in each room. `rooms` is the
quickest way to find what makes a level hard.

## How it plays

It plays like a person with two hands and a keyboard, and sees only what a player sees:

- Letters are real key events at `wpm`, with a pause before each new word and a wrong
  key now and then. Incoming letters from shooters are answered first, mid-word, as
  the game allows.
- It types at the nearest awake word on screen and leaves sleeping, dormant, shielded
  and emerging words alone.
- It either walks or types. It stands to fight while a word is on screen within about
  six cells, and backs off from a word about to touch it (unless backing off does not
  open a gap). After nine seconds standing with nothing very close, it pushes on for a
  moment, as a player gives up on clearing a flood.
- It walks a shortest path to the exit airlock, through shut doors to their consoles
  (typing the code), waits at a door that opens on an event, steers round sleeping
  words, and detours for pickups in plain sight (hearts only when hurt).
- It throws a grenade when under a third of its health with three words close.

It does not dodge cleverly, use the rifle or flamethrower on purpose, or play for
score, so it is weaker than a good player at the same speed. Read its numbers as a
comparison between levels, not as what a person will feel.

## Playing styles

`style=` changes how the automated player plays, so one run can ask whether a level can
be beaten by ignoring it:

| style | plays like |
|---|---|
| `normal` | the player described above: stands and types what is close, walks on otherwise |
| `pacifist` | never types at a word, not even a letter fired at it. It routes round awake words, steps away from any that get close and types only door consoles. No grenades |
| `lazy` | routes round words like the pacifist, and types one only when it has to: a word within 2.2 cells (`lazy_radius`), or a letter fired at it |
| `aggressive` | types every awake word on screen, near or far, and stands its ground until the screen is clear; it gives up on a flood only after 30 seconds |

A pacifist or lazy player finishing a level means the level can be walked through, which
it never should be.

`tools/py/playtest.py` runs every style at several speeds and accuracies, all levels
fresh, in parallel, and prints a table per style (finished runs out of runs, and median
damage) for each level and setting. `--check` exits 1 if a pacifist or lazy run finished
any level, so it can be run after every level change:

```
python3 tools/py/playtest.py --godot $G --check
python3 tools/py/playtest.py --godot $G --styles lazy --levels 4-6 --wpm 50 --accuracy 0.95 --seeds 1,2,3
```

Defaults: all four styles, 35, 50 and 70 wpm, 90% and 97% accuracy, two seeds, Levels
1 to 12, 600 seconds of game time per level. The full default run is 48 games of twelve
levels and takes about 45 minutes on four cores. It is not part of the `tools/test_*.gd`
suite, which stays quick and green; `--check` fails today (below).

### Results (December 22, 2026, main at a5e7d0c)

Finished runs out of 12 per level (two seeds at each of the six speed and accuracy
settings):

| level | pacifist | lazy | normal | aggressive |
|---|---|---|---|---|
| 1 | 0 | 11 | 12 | 12 |
| 2 | 2 | 7 | 12 | 11 |
| 3 | 4 | 10 | 12 | 12 |
| 4 | 1 | 7 | 10 | 11 |
| 5 | 0 | 7 | 7 | 6 |
| 6 | 0 | 7 | 10 | 8 |
| 7 | 0 | 2 | 8 | 12 |
| 8 | 4 | 7 | 7 | 12 |
| 9 | 8 | 9 | 12 | 11 |
| 10 | 0 | 0 | 7 | 8 |
| 11 | 12 | 12 | 12 | 11 |
| 12 | 0 | 0 | 9 | 6 |

- **Level 11 (Hive)** is walked through by every pacifist and lazy run, with almost no
  damage: tiptoeing round the sleepers is all it asks.
- **Level 9 (Transit)** lets the pacifist through 8 times in 12: the traffic can be
  dodged without typing a word.
- **The lazy player gets through most of Levels 1 to 9.** Chasers come to it one or two at
  a time, and typing only those that reach it is enough. Only Level 7 (shooters), Level 10
  (the Long Hallway) and Level 12 stop it.
- **Level 12** stops both: the creature bars the shaft until it is typed, so they wait
  there until the time runs out ("plan gave up").
- **Aggressive does about as well as normal or better**, most clearly in Levels 7 and 8:
  typing words before they come close costs less than waiting for them. Slow aggressive
  players (35 wpm) do worse in the floods (Levels 5 and 10), where they stand too long.

## Watching a bot in the game

The same automated player can play inside the real game, so you can watch it in a
browser or a desktop window (`autoload/bot_watch.gd`, the `BotWatch` autoload). The bot
now lives in `autoplay/bot.gd`, outside `tools/`, so the web and desktop exports carry it.
Nothing changes for a normal player: with no options the game starts at the main menu.

Three ways to start a run:

- **Level select:** pick a style on the Bot row (None, Normal, Pacifist, Lazy,
  Aggressive), then a level. Every level starts as a new game, as before.
- **Web address:** `index.html?bot=lazy&level=9`, or the short form `index.html#lazy-9`.
  A claude.ai page passes only a plain `#name` to the game, so use the short form there:
  `#pacifist-11`, `#normal-credits`, `#lazy-9-70` (the last part is wpm). Served from
  your own server, either form works.
- **Command line:** `typing.x86_64 -- bot=lazy level=9`, or from the project with
  `godot --path . -- bot=lazy level=9`.

| option | default | meaning |
|---|---|---|
| `bot` | | `normal`, `pacifist`, `lazy` or `aggressive`; anything else plays as usual |
| `level` | 1 | `tutorial` or `0`, `1` to `12`, `credits` or `13` |
| `wpm` | 50 | typing speed |
| `accuracy` | 0.96 | chance each key is the right one |
| `speed` | 1 | game speed, 0.5 to 3 |
| `seed` | 1 | the bot's random seed, for a different run of the same level |

A line at the top of the screen says which bot is playing, the level and its speed. When
the level ends the usual results screen shows; choose Next Level or Retry and the bot plays
on, or go back to the main menu to stop it. `tools/test_bot_watch.gd` covers the options
and checks that a watched bot walks and types.

## Heat maps

A heat map shows, over a level's map, where the automated players spent their time,
where they were hurt, where they died, where they stood still and which words they left
alive, one panel per playing style. It is the quickest way to see a level's dead zones
and the route a pacifist or lazy player slips through.

Play the levels with heat logging, then draw:

```
G=~/bin/Godot_v4.6.1-stable_linux.x86_64
python3 tools/py/playtest.py --godot $G --heat --wpm 50,70 --accuracy 0.95 \
    --seeds 1,2,3,4,5 --out /tmp/heat
python3 tools/py/heatmap.py /tmp/heat --out /tmp/heat/maps
```

That is ten runs per style per level (two speeds, five seeds), about 40 minutes for all
twelve levels on four cores. For one level you are working on, narrow it and play it more:
`--levels 9 --seeds 1,2,3,4,5,6,7,8,9,10`. The maps are drawn from the `.level` files, so
they follow your edits. Everything is in cells, so a heat map of an edited level lines up
with its new map.

`/tmp/heat/maps` gets one `levelN.png` per level and `summary.md` (how each style's runs
ended). In each panel:

| mark | meaning |
|---|---|
| yellow haze | where the player spent its time, summed over the runs |
| red blobs | where it took damage; bigger is more |
| white X on red | where a run died |
| cyan rings | where it stood still three seconds or more; bigger is longer |
| magenta dots | where words still alive at the end were first seen: what it walked past |
| green lines | the whole path of a pacifist or lazy run that finished, which should never happen |

A panel whose title bar is red is a pacifist or lazy panel with a finished run.

## Results (December 20, 2026)

`mode=fresh`, four runs per speed, accuracy 0.96. Finished runs out of runs, and
median damage taken (100 is a death). The target is the wave in the design (GDD 9.2):
1 to 3 climb gently, 4 empowering, 5 harder, 6 a breather, 7 to 9 climb again, 10 the
peak, 11 quiet but tense, 12 climactic but below 10.

| level | 35 wpm | 50 wpm | 65 wpm |
|---|---|---|---|
| 1 | 4/4, 0 | 4/4, 0 | 4/4, 0 |
| 2 | 2/4, 63 | 2/4, 62 | 3/4, 85 |
| 3 | 4/4, 21 | 4/4, 10 | 4/4, 0 |
| 4 | 3/4, 18 | 4/4, 0 | 4/4, 13 |
| 5 | 1/4, 100 | 3/4, 38 | 4/4, 1 |
| 6 | 3/4, 26 | 3/4, 11 | 4/4, 0 |
| 7 | 3/4, 63 | 4/4, 20 | 4/4, 46 |
| 8 | 3/4, 60 | 4/4, 16 | 3/4, 28 |
| 9 | 4/4, 88 | 4/4, 39 | 4/4, 0 |
| 10 | 0/4, 70 | 3/4, 87 | 4/4, 35 |
| 11 | 4/4, 1 | 4/4, 1 | 4/4, 1 |
| 12 | 3/4, 77 | 4/4, 65 | 3/4, 31 |

Damage varies a lot from run to run, because the words and their arrival differ each
time; a single run says little. At 35 wpm Levels 5 and 10 are out of reach, as a slow
typist would find them; at 50 wpm Level 10 is the only one that kills more often than
Level 2 does.

The automated player handles mini bosses worse than a person does (it keeps typing the
mini boss while its brood closes in), so rooms with mini bosses read harder here than
they will play.

### End credits and Level 12's boss (December 20)

`levels=13` plays the end credits: the bot types until it dies, and `time` is how long it
lasted (about 19 s of that is the roll and the pause before the turn). Three seeds each:

| wpm | lasted (s) | words |
|---|---|---|
| 40 | 77 to 79 | 22 to 25 |
| 50 | 79 to 85 | 26 to 27 |
| 65 | 85 to 95 | 31 to 52 |

Level 12 with the boss holding the shaft's mouth (`leash=0`, no lock on the console):
finished in all six runs at 40, 50 and 60 wpm (two seeds each), median damage 58 at 50.

### Endings and mini bosses (December 19 and 20)

- Every level from 3 to 11 ends under fire: a stream in the last room starts when the
  player walks in (`<Room>.9 ... start=enter(Room)`), and a faster burst of short words
  comes out near the airlock the moment its console opens (`<Room>.8 ...
  start=opened(Airlock)`, the Gate's console in Level 10; in the Hive the burst comes
  from near the airlock only, away from the sleepers). The streams
  only run while the player is in that room, so stepping into the airlock is the
  relief. The rates climb with the level and back off for 6 and 11; Level 7's Dome has
  only the burst, because its four shooters are already the event.
- Mini bosses throughout from Level 4: one each in 4 (Commissary), 5 (Filter), 6
  (Relay), 7 (Telescope Room), 9 (Platform) and 11 (Gut), two in 8 (Docking Ring,
  Crossing), four in 10 (one in the First Hallway and the Gate's three, as in the
  GDD), with Level 2's and Level 3's mini bosses before them. Most shed `brood` words
  that walk, and the early ones have short words.
- The final boss speaks: each word typed sends out a sentence as part of its brood,
  in a row that reads left to right (`speak=do_not_do_this/stop/you_will_die_too/
  you_are_alone/no`), and its later broods hold mini bosses again (`lesser`, a mini
  boss with medium words and a walking brood).
- Level 10's Gate console has an ordinary code now, not a long one, since it has its
  three mini bosses back.
- The automated player runs for the airlock once it is open and close by, and its
  report counts the words still close when the airlock seals (`left`).

### Earlier tuning (December 19)

- Level 5, Pump Hall: the vents poured faster (every 1.2 s, up to 10) than a 50 wpm
  player can type. Now every 2.5 s, up to 5.
- Level 7: the Dome has four shooters, not six.
- Level 10: the hallway streams stop once the player is through to the next part.
- Level 12: the final boss's brood is set per cycle (`minions=`), and the escape run
  streams a little slower.

Two whole playthroughs in `mode=campaign` at 45 wpm (before the endings were added)
finished all twelve levels without a death: carried grenades, ammo and weapons make a
run through the game easier than each level on its own.
