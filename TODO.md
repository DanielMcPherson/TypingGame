# TODO (priority order)

Agreed 2026-09-15 after the prototype port was completed. Everything from the Godot 3
prototype is in except the final boss. Details for each item live in the GDD section
named. Reorder freely; keep this file the single list.

## 1. Unblock the levels
1. ~~Tile catalogs for the other DithArt packs (SciFi2 medbay/lab, Alien Ship, Organic),
   with sign letters per set.~~ Done 2026-09-15: `tiles/catalogs/{scifi_02,alien_01,organic_01}.json`
   and their TileSets and contact sheets, sign glyphs per set, and one proof-of-concept level
   each (`levels/test_{medbay,alien,organic}.level`). Still to do before a real level uses
   them: props that suit the alien and organic sets (the furniture catalog is all station
   kit), and a decoration pass. (GDD 9.5, 13)
2. Per-room tileset/catalog overrides or a decal ramp, so the Long Hallway can shift from
   station art to the organic ship art along its length. (GDD 9.2 Long Hallway)
3. ~~Level-start continuity rule~~ Done on `claude/levels-and-boss`: Levels 3-12 open on
   a copy of the previous level's last room (`tools/py/opening.py extract`), and
   `python3 tools/py/opening.py check` compares every copy with its original. It flags
   Level 2's copy of Level 1's Cargo bay (one row lower). (GDD 9.2 Level 2)

## 2. Things every playtester hits
4. ~~Pause menu and quit to menu; window mode (fullscreen default, toggle, remembered);
   music and effects volume.~~ Done 2026-09-15: `Pause` autoload (`ui/PauseMenu.tscn`) with
   Resume / Options / Restart Level / Quit to Menu; shared `ui/OptionsPanel.tscn` also on the
   main menu; `Settings` autoload over Music/Sfx buses, saved to `user://settings.cfg`;
   fullscreen by default with F11. The pause key question was settled by overloading ESC:
   it clears the target, and pauses when there is nothing to clear. Test: `tools/test_pause.gd`.
   (GDD 3, 12)
5. Dev level select screen (the prototype had one) to start any level directly.

## 3. Levels and their pieces
6. ~~Level 3 onward~~ Drafted on `claude/levels-and-boss` (Levels 3-12, see
   docs/LEVEL_PLAN.md); the Long Hallway (Level 10) has `code_length=long` consoles and
   three mini bosses at its Gate. Furniture is a first pass. (GDD 9.2)
7. ~~Crossing level pieces~~ Done on `claude/levels-and-boss`: `faller` and `crosser`
   types (a fixed line, leaving when they can go no further), `jitter=` on streams for
   ragged packs, and the provoke rule (hit but not finished turns on the player).
   Level 9 draft. (GDD 9.2 Crossing level)
8. ~~Sleeping words~~ Done on `claude/levels-and-boss`: `sleeping=true`, dim and still,
   woken by a bullet passing close, a death nearby, or a touch. Level 11 draft.
   (GDD 9.2 Sleeping words level)
9. Guard-post respawn spawn rule, only if a level wants it. (GDD 9.2 guards note)
10. Patrol mover: use the flow field and the nearest of player/crewmate like other words.

## 4. Crewmate and story
11. Crewmate local avoidance layer (walks into words when following out of a room);
    tune vent emergence speed, companion colours, console glow. (playtest list)
12. Decide crewmate count, placement, rescue timing. (GDD 6 Open)
13. Station messages: the device that delivers story text (door locks carry none). (GDD 2 Open)

## 5. Remaining in-scope systems
14. ~~Time freeze powerup~~ Done on `claude/levels-and-boss`: grid char `z`. (GDD 7.8)
15. ~~Self-destruct timer and HUD readout; the final level~~ Done on
    `claude/levels-and-boss`: `[meta] self_destruct=` and `countdown=`, the checkpoint
    on engagement, and the Level 12 draft. (GDD 9.3, 11)
16. ~~Final boss~~ Done on `claude/levels-and-boss`: the `boss` type
    (`words/boss_brain.gd`): word, minions, shield that breaks as it weakens, alien
    script while shielded, flees and returns. (GDD 5.9)
17. ~~Credits scene and Licences screen~~ Done on `claude/levels-and-boss`:
    `ui/Credits.tscn` (shuttle in open space; the credits scroll on and stay; then the
    music changes, every credit word takes the enemies' font and attacks, `mcpherson` and
    `godot` as mini bosses, with new words from the edges; standard gun only, no grenades,
    shield or pickups; until death, then THE END with the final score),
    also on the main menu; `ui/Licences.tscn` shows Godot's licence, SCOWL's notice and the
    fonts' OFL. The shuttle sprite is drawn by `tools/py/draw_shuttle.py` (no outside art). (GDD 9.4)
18. Music: dynamic music is in (`autoload/music.gd`: Ovani layered songs through Ovani's
    player, intensity from the words on screen). The Ovani player and songs are kept out
    of this public repo; without them the prototype tracks play. Still to do: choose the
    final Ovani packs (Hyper Action Countdown and Back Again are placeholders). (GDD 10)
19. CREDITS.md TODOs: confirm the origin of the prototype's sound set and effect art,
    the Commodore font licence.

## 6. Pipeline and housekeeping
20. Un-bake tool (scene back to shape file); second decoration pass on Level 1.
21. Open bug: a short word seen standing beside Power's barrels in Level 2, not
    reproduced (tools/chase_probe.gd); needs the exact text and whether it was moving.

## 7. Other languages
Promoted out of Stretch 2026-11-05: worth planning properly, but it blocks nothing above
it and should not be started before the levels exist. The game is a typing game, so this
is a deeper change than ordinary UI localisation.

22. Word lists per language. The gating work is licensing, not sourcing: every asset has
    to allow commercial use, so each candidate needs reading before it is used. Hunspell /
    LibreOffice spelling dictionaries are the obvious source and their licences vary by
    language; OpenSubtitles and Wiktionary frequency lists are CC BY-SA, which needs a
    decision about share-alike on embedded data; Leipzig Corpora is CC BY-NC and is out.
    A list also has to be ordered by frequency or `WordList._weighted` has nothing to
    weight, and bucket thresholds are language-specific (German compounds make "long"
    mean something else).
23. Typability: the word must be typed the way that language is actually typed.
    - `Shooter.letter_from_event` accepts only `KEY_A`-`KEY_Z` and reads the keycode, not
      the character. It has to read `unicode` instead, or no layout but US works.
    - `WordList.pick` builds single-letter words from `char(97..122)`, so letter swarms
      and shooter volleys stay Latin whatever list is loaded. The alphabet belongs in the
      list.
    - Diacritics: decide whether `é` must be typed as `é` or whether `e` matches it. It is
      one key on AZERTY and a dead-key pair on US, so requiring the exact character makes a
      word list playable only on the right keyboard. Accepting the base letter is
      layout-proof but widens ambiguous-prefix matching, which is a real rule change.
    - Dead keys compose one character from two keystrokes, against the core one-key-one-
      bullet rule. Either they resolve before the game sees them, or that language needs a
      different answer.
    - Case folding must be invariant: Turkish lowercases `I` to `ı`.
    - Scope: Latin, Cyrillic and Greek are one keystroke per character and plausible. CJK
      needs an IME composing many keystrokes into one character and breaks the core rule.
      Out of scope, and saying so now is cheaper than discovering it later.
    - Font coverage per script, or missing glyphs render as boxes. Chakra Petch, Russo One
      and Kenney Future all need checking, and a fallback face is likely.
24. Incomplete and user-supplied lists must degrade, never hang. The prototype's freeze
    (a mini boss shedding a word for a letter with no entry) is already guarded by
    `WordList.pick_starting_with`, which falls back to the ANY bucket and finally to the
    letter itself; keep that as the contract and test it. Beyond that, validate a list when
    it loads and report what is wrong in readable terms: minimum words per bucket, and at
    least one word per starting letter per bucket. Note `pick`'s `avoid_starts` rule drops
    avoidance below a third of the bucket, which a small list will hit constantly.
25. Moddability: word lists as data the player can drop in (`user://wordlists/`) and choose
    in Options. A list carries its words, its alphabet, its bucket thresholds, a display
    name and its licence notice. Shipped lists need a profanity decision; the prototype
    offered "sexy" as a mini boss, so the current SCOWL list is evidently unfiltered.
    What players supply is their own business.
26. UI text (menus, HUD, prompts, tutorial prompt strings in the level files, the licences
    screen) is ordinary localisation and separate from all of the above. Cheap by
    comparison, and worth keeping separate so neither waits on the other.

## Stretch (GDD 12)
- Drone/turret: the crewmate's automatic typist on a placed or following body with ammo.
- Difficulty settings, accuracy bonuses, achievements, station map, random generation,
  browser play.
