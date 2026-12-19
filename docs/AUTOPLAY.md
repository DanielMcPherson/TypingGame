# Automated player

`tools/autoplay/bot.gd` plays the game through the real controls, and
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

## Results (December 19, 2026)

`mode=fresh`, four runs per speed, accuracy 0.96. Finished runs out
of runs, and median damage taken (100 is a death).

| level | 35 wpm | 50 wpm | 65 wpm | where the damage comes from |
|---|---|---|---|---|
| 1 | 4/4, 0 | 4/4, 0 | 4/4, 0 | |
| 2 | 4/4, 22 | 4/4, 4 | 4/4, 48 | Junction, Power |
| 3 | 4/4, 21 | 4/4, 40 | 4/4, 0 | Specimen Lab, Triage |
| 4 | 3/4, 55 | 4/4, 26 | 4/4, 0 | Valve Hall |
| 5 | 0/4 | 4/4, 41 | 4/4, 0 | Pump Hall |
| 6 | 4/4, 4 | 4/4, 0 | 4/4, 0 | |
| 7 | 2/4 | 4/4, 38 | 4/4, 19 | Lounge, Dome |
| 8 | 4/4, 25 | 4/4, 0 | 4/4, 0 | |
| 9 | 4/4, 8 | 4/4, 0 | 4/4, 0 | |
| 10 | 0/4 | 4/4, 56 | 3/4, 20 | Gate, both hallways |
| 11 | 4/4, 1 | 4/4, 1 | 4/4, 1 | |
| 12 | 3/4, 62 | 4/4, 12 | 4/4, 0 | Shuttle Bay |

Damage varies a lot from run to run, because the words and their arrival differ each
time; a single run says little.

### What changed because of it

- Level 5, Pump Hall: the vents poured faster (every 1.2 s, up to 10) than a 50 wpm
  player can type, so the only way through was to run, and the automated player died
  every time. Now every 2.2 s, up to 6.
- Level 7: the Dome has four shooters, not six; the extra slow words added on
  December 17 are gone and the Dome's chasers are back to three.
- Level 10: the hallway streams stop once the player is through to the next part, and
  the Gate holds two mini bosses with medium words whose brood walks (`brood`, a new
  word type) instead of three with long words and a fast brood. Before, no run at any
  speed got through the Gate.
- Level 12: the final boss's brood is set per cycle (`minions=` on both spawn lines),
  lighter than the default schedule, and the escape run streams a little slower.
- Level 3: the four extra words added to Isolation on December 17 are gone, so the mini
  boss is the spike again.

### What it shows about the curve

At 50 wpm every level is finishable. The damage does not climb steadily, though:
Levels 6, 8, 9 and 11 cost almost nothing (their new mechanics, blockers, phrases,
traffic and sleepers, are about avoiding words, which the automated player does well),
and Level 12, the finale, costs less than Level 10.

Two whole playthroughs in `mode=campaign` at 45 wpm (seeds 91 and 92) finished all
twelve levels without a single death, lowest health 34. Carried grenades, ammo and
weapons make a run through the game noticeably easier than each level on its own, so
later levels can afford to be harder than the fresh numbers suggest.
