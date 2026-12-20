# Level plan: what each level looks like

A concrete proposal for the twelve levels in GDD 9.5, written against the level
progression notes. Each level gets a tileset, a room sequence, the one thing the
player should remember, what is introduced, and what it needs from the code.
Everything here is a suggestion to argue with. All twelve levels are drafted on the
`claude/levels-and-boss` branch (Levels 1 and 2 are Daniel's; 3 to 12 are drafts, one
way to build each and cheap to throw away): `levels/levelN.level` and the built
`.tscn`, each with a headless test `tools/test_levelN.gd`. They are in
`GameFlow.LEVELS` in order, so the run plays through to the end credits
(`ui/Credits.tscn`). Every level from 3 on opens on a copy of the previous level's last
room and airlock, made by `tools/py/opening.py extract` and checked by
`python3 tools/py/opening.py check` (Level 2's copy of Level 1's Cargo bay sits one row
lower than Level 1's own; left as it is). Their furniture is a first pass.

## Where things are introduced

| Level | New for the player | Pickups worth noting |
|---|---|---|
| Tutorial | move, type, hearts, a grenade, a console | |
| 1 Outbreak | vents, the dying crewmate | hearts |
| 2 Crew Deck | guard words, grenades as a resource, single-letter swarm | 3 grenades (Armory) |
| 3 Medbay | flamethrower, first mini boss | flamethrower 30 |
| 4 Hab Ring | companion, the valve, rifle | rifle 10 |
| 5 Pump Station | endless room, auto-aim teaser | auto-aim 20, before the pump hall |
| 6 Service Ducts | blocker words, time freeze | 1 time freeze |
| 7 Observation | shooter words, shield pickup | shield before the last room |
| 8 Breach | first phrases, alien art, traffic glimpsed | |
| 9 Transit | falling columns, crossing rows | |
| 10 Long Hallway | three mini bosses at once | the big loot room (a trap) |
| 11 Hive | sleeping words, station message | loot deep in the hive |
| 12 Core | final boss, self-destruct timer, checkpoint | everything carries |

Two choices behind this table that the notes leave open:

- **Mini boss in Level 3.** It belongs early enough that the Long Hallway's three
  are a callback, not a surprise. Level 3 already wants a spike, and a mini boss
  is the best possible first target for the flamethrower: it sheds a tight cluster
  of short words, and the flamethrower punishes clusters. The player learns both
  weapons' meaning in one room.
- **Rifle in 4, auto-aim in 5.** The rifle is the answer to a single guard at
  range, and Level 4 is where the companion gives the player a reason to deal with
  threats before they arrive. Auto-aim arrives as a 20-shot teaser right before the
  endless room in Level 5, so its first use is exactly the panic it is built for,
  and the player learns in the same level what it feels like to have spent it.

## The levels

### Tutorial (exists)
Keep as is.

### 1. Outbreak, "Sci-Lab" (scifi_01, exists)
Lab -> Control -> twisting passage -> Storage -> Supply closet -> Cargo -> airlock.
The existing level already does most of its job: words come in through the Lab
door, every other room holds staged words, vents feed pressure from behind.

Change: put the **unsavable crewmate** in Cargo. He is visible from the Cargo
doorway with his back to a crate wall, typing at five words, health 10, and his
words are already on him. He dies a few seconds after the player sees him, close
enough that the player believes they nearly made it. No prompt, no comment.

Remember: *the words got here, and they kill people.*

### 2. Spatial pressure, "Crew Deck" (scifi_01, exists)
Arrival hallway -> Galley -> Hydroponics -> Junction (Armory branch) -> Power ->
Airlock Bay. Retune rather than rebuild:

- **Two guards** on the Galley's lower doorway, a third in the middle of the
  Junction. They hold the doorway until the player is near, so the chasers staged
  in the Galley arrive while the player is still fighting at the door.
- **Armory** becomes the first "two exits" side room: three grenades, and taking
  them wakes the four short words in its corners. Grenades are a resource from
  here on.
- **Move the mini boss out of Power** to Level 3 and give Power a second guard pair
  at its exit instead. Keep the single-letter swarm in the Airlock Bay; it is a
  good finale for a clearable level.

Remember: *you cannot just walk past them any more.*

### 3. Medbay and labs, "Triage" (scifi_02, white)
Triage (beds, staged words lying among them) -> Ward corridor (3 wide, follow
camera, beds in alcoves) -> Pharmacy (two hearts, a dead end, optional) ->
Specimen Lab (tank_row along both walls) -> Containment (flamethrower on a
bench) -> Isolation (the mini boss) -> airlock.

- Picking up the flamethrower pops a pack of eight short words out of the
  specimen tanks in one tight bunch: the perfect first fireball. A prompt says
  only "Type the one in the middle."
- **Isolation** is the spike: a mini boss in a 28x13 room with two pillars. Every
  letter shot off it sheds a word, so the room fills with clusters, and the
  player with flamethrower fuel left discovers what the weapon is for.
- Everything is still killable.

Remember: *the fireball makes clusters a good thing.*

### 4. Confidence, the companion and the valve, "Hab Ring" (scifi_01)
Dormitory -> Quarantine Office (the companion) -> Commissary -> **Valve Hall** ->
Laundry (rifle) -> airlock.

- The **companion** has barricaded himself in the Quarantine Office at 60 health
  with six words on him. Clearing them rescues him; he follows from there.
- **Valve Hall** is a wide room (lockv camera) with a bulkhead standing open on
  the right and words streaming through it (every 1.5 s, max 8). The console
  next to the bulkhead does not open anything: it shuts the bulkhead. The way on
  is a normal door at the top of the room. A player who types the console code
  stops the flood and gets the room back. A prompt never says so; the console's
  screen reads "BULKHEAD 4: OPEN".
- **Laundry** holds the rifle (10 shots) and two guards at range across a long
  room, which is exactly what the rifle is for.

Remember: *with him beside me I can just go for the console.*

### 5. The rules change, "Pump Station" (scifi_01, darker decoration)
Intake corridor -> Filter Room (auto-aim 20, a little supply room on the side) ->
**Pump Hall** -> Pipe Gallery -> Control -> airlock.

- **Pump Hall** is 48 wide, scrolling (lockv). Four wall vents along the top
  stream words forever (every 2.5 s, max 5, no total). Its exit door is shut and
  the console for it is at the far end. There is no valve: the player who solved
  Level 4 looks for one and finds open pipes.
- The console code here is long (a long word) so the player has to buy space to
  type it.
- **Pipe Gallery** is a narrow L-corridor: whatever survived the Pump Hall follows
  the player into it, which is the second lesson.
- **Control** is the last room: a console, and the pursuers arriving behind.

Remember: *you can't clear this. Make a path and get out.*

### 6. Breathing room, "Service Ducts" (scifi_01, dim)
Short (7-9 min). Narrow service corridors and four small rooms; at most a dozen
words on screen at once, often three.

- **Blocker words** are introduced here in a readable encounter: one fast blocker
  and nothing else in a small square room, so the player can watch it slide
  around them into the path. Then a blocker with two slow chasers.
- A **time freeze** pickup sits in front of a room of staged words, so the player
  can see what it buys.
- A side room has flamethrower fuel and rifle ammo, so the companion level ends
  with a stockpile.

Remember: *that word wasn't trying to hit me. It was trying to be in my way.*

### 7. Shooter words, "Observation Deck" (scifi_02 or scifi_01)
Corridor -> Gallery (first shooter, alone, with crates as cover) -> Lounge (two
shooters among chasers) -> Telescope Room (shield bubble on a plinth) ->
**Dome** -> airlock.

- The first shooter is alone so the player can watch it stop, aim and fire.
- The **Dome** is the typing bullet-hell: four shooters around the edge, a few
  chasers, and the console in the middle of the room with no cover near it. The
  shield bubble from the Telescope Room is the intended answer, and a player who
  burned it earlier has to dodge.
- No single-letter words in this level (GDD 5.6).

Remember: *standing still in the open to type is a choice now.*

### 8. Alien transition, "Breach" (alien_01)
Docking Ring -> Breach (a hole torn into the alien hull) -> Hull Gallery ->
Spine -> airlock.

- The first room is decorated with station props and crates; alien lettering
  in the floor signs. Each room after loses more station furniture.
- **First phrase**: in the Hull Gallery two staged words sit side by side across
  the corridor, GO and BACK, and wake together. Later NOT and HERE. Nothing
  comments on them.
- **Traffic glimpsed**: a room where a column of words falls across the far end,
  ignoring the player, unless the player gets in the way.

Remember: *wait. Did those words just say something?*

### 9. Word traffic, "Transit" (alien_01)
Platform -> **The Shaft** (falling columns) -> Junction -> **The Concourse**
(crossing rows) -> airlock.

- **The Shaft** is tall (lockh, follows vertically) with five columns of words
  falling top to bottom. The player crosses left to right and has to shoot gaps
  open high up before they arrive.
- **The Concourse** has four horizontal lanes alternating direction. Chasers from
  the Junction follow the player in and barge through the lanes.
- Hitting a crossing word without killing it turns it into a chaser (the provoke
  rule), so poking at traffic is dangerous.

Remember: *they're going somewhere, and it isn't toward me.*

### 10. The Long Hallway (alien_01, organic gate at the exit)
As in the progression notes, 15-20 minutes:
Entry -> split -> the obvious right-hand passage -> **Loot Room** (5 hearts,
40 auto-aim, 3 grenades; taking any of it springs streams ahead and behind) ->
back to the split -> the upward branch (quiet) -> **First Hallway** (60 wide,
nooks and crates, constant streams, a heart and ammo along it) -> **Second
Hallway** (upward, more open, survivors following from below, new words from
above) -> **three mini bosses** (medium words, a walking brood) in front of the console -> organic gate.

Remember: *I could have spent it all in the loot room.*

### 11. The hive, "Hive" (organic_01)
Membrane Passage -> Gut (a few slow words, eerie music) -> **Comms Node** (the
station message: the station must be destroyed) -> **Hive** -> airlock.

- The **Hive** is a large scrolling room with about sixty sleeping words in
  clumps, a winding gap through them, and three loot pockets deep inside
  (auto-aim, grenades, a heart).
- A single awake word wanders the gap: the player must kill it before it
  blunders into a clump.

Remember: *don't shoot unless you mean it.*

### 12. The core (organic_01)
Approach (phrases: STOP, NO, DO NOT) -> **Core Chamber**: the boss sits in the mouth
of the shaft, its body barring the self-destruct console; two cycles and it flees through a membrane -> the
player engages self-destruct (checkpoint, 4:00 timer) -> **Escape**: a new route
opened by the first explosions, streams everywhere -> **Shuttle Bay**: the boss
returns and blocks the shuttle, three more cycles; its last word is the last
thing typed in the game -> shuttle.

Remember: *there is no later any more. Spend everything.*

## What the code needs, in order of the levels

All of these are on the `claude/levels-and-boss` branch, each with a headless test.

| Needed by | Mechanic | Where |
|---|---|---|
| 1 | dying crewmate (`Npc1 doomed=true doom_after=2.5`) | `npcs/npc.gd`; not placed in Level 1, which is yours |
| 3 | a pickup that springs a pack (`trigger=pickup(Room_Flamethrower1)`) | existing; Level 3 draft |
| 4 | valve console (`Doorlock2 name=Valve mode=close`), a stream that stops (`stop=opened(Valve)`) | `doors/access_panel.gd`, `encounters/encounter_director.gd`; Level 4 draft |
| 6 | blocker words (`blocker`), time freeze pickup (`z`) | `words/movers/blocker_mover.gd`, `fx/time_freeze.gd`; `tools/test_mechanics.gd` |
| 8 | phrases (`phrase=go_back` across a group's markers) | encounter director; Level 12 draft opens on one |
| 9 | falling and crossing words (`faller`, `crosser`), ragged packs (`jitter=`), provoke rule | `words/movers/cross_mover.gd`; Level 9 draft |
| 11 | sleeping words (`sleeping=true`), station message (a `[prompts]` pair for now) | `words/word.gd`; Level 11 draft |
| 12 | final boss (`boss`), holding the shaft's mouth until it flees (`leash=0`), self-destruct timer and checkpoint (`self_destruct=` / `countdown=` in `[meta]`) | `words/boss_brain.gd`, `words/alien_script.gd`, `fx/self_destruct.gd`; Level 12 draft, `tools/test_boss.gd` |

## Endings and mini bosses (December 20)

Daniel's playtest: the levels ended in calm, with every word typed and time to open the
lock at leisure. They now end under fire, as GDD 9.1 asks ("can the player ignore it?"):
the last room streams words while the player is in it, and a burst comes out near the
airlock the moment its console opens, so the player fights through to the airlock and
the doors sealing behind them are the relief. Mini bosses appear throughout from Level 4
on (see docs/AUTOPLAY.md for where), and the final boss speaks in sentences and sheds
mini bosses again. The difficulty follows the wave in GDD 9.2, checked with the
automated player.

