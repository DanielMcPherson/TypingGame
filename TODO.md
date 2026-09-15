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
3. Level-start continuity rule: Level N+1 opens on a copy of Level N's last room and
   airlock; either a build-time check that the copy still matches, or a camera limit that
   shows only the airlock section. Needed before Level 3. (GDD 9.2 Level 2)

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
6. Level 3 onward in the station/medbay zones; the Long Hallway needs longer console
   passwords and a mini boss guarding the console. (GDD 9.2)
7. Crossing level pieces: through-traffic lane words (entry marker to exit marker,
   despawn at the exit), ragged packs, and the provoke rule (decide: hit-not-finished
   turns on the player). (GDD 9.2 Crossing level)
8. Sleeping words: staged words that wake on noise (shot radius, death ring, grenade
   room), with a dim sleeping style. (GDD 9.2 Sleeping words level)
9. Guard-post respawn spawn rule, only if a level wants it. (GDD 9.2 guards note)
10. Patrol mover: use the flow field and the nearest of player/crewmate like other words.

## 4. Crewmate and story
11. Crewmate local avoidance layer (walks into words when following out of a room);
    tune vent emergence speed, companion colours, console glow. (playtest list)
12. Decide crewmate count, placement, rescue timing. (GDD 6 Open)
13. Station messages: the device that delivers story text (door locks carry none). (GDD 2 Open)

## 5. Remaining in-scope systems
14. Time freeze powerup. (GDD 7.8)
15. Self-destruct timer and HUD readout; the final level. (GDD 9.3, 11)
16. Final boss. (GDD 5.6; the prototype has only a sketch)
17. Credits scene (calm scroll, the turn, credits attack in the shuttle, endless) and a
    Licences screen showing Godot's and SCOWL's notices; LICENSES folder in the export.
    (GDD 9.4, CREDITS.md)
18. Music: replace the placeholder tracks; dynamic music. (GDD 10)
19. CREDITS.md TODOs: confirm the origin of the prototype's sound set and effect art,
    the Commodore font licence.

## 6. Pipeline and housekeeping
20. Un-bake tool (scene back to shape file); second decoration pass on Level 1.
21. Open bug: a short word seen standing beside Power's barrels in Level 2, not
    reproduced (tools/chase_probe.gd); needs the exact text and whether it was moving.

## Stretch (GDD 12)
- Drone/turret: the crewmate's automatic typist on a placed or following body with ammo.
- Difficulty settings, accuracy bonuses, achievements, station map, random generation,
  internationalization, browser play.
