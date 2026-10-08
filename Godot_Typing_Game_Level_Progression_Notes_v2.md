# Godot Typing Game — Level Progression Notes

## Purpose of this planning phase

The goal is to stay at the **high-level level-design layer** before asking Claude Code to build anything.

The old workflow made levels expensive to create, so there was a strong tendency to keep a level simply because so much time had already been spent laying it out. The new workflow changes that: levels can be generated from descriptions or rough sketches, rebuilt quickly, and discarded without much cost.

That means the right questions are now:

- Why does this level exist?
- What should it feel like?
- What should the player experience or realize here?
- What changes compared with the previous level?
- What should the player remember afterward?

Only after those are clear should the design move into exact room layouts, pickup counts, enemy placement, or implementation tasks.

---

## Overall progression philosophy

The game should feel like a continuous journey through a station that has already been overwhelmed.

The player begins in a remote section of the station, unaware that the infestation has spread through most of it. The word enemies are only just reaching the player's area. As the player travels deeper, they see increasing destruction, increasingly alien environments, more dangerous enemy behavior, and finally the organic heart of the infestation.

The game should not feel like a collection of unrelated puzzle levels. Each level is still fundamentally built from the same core activity:

- move through rooms and hallways
- type words to attack
- create space to move
- reach and operate consoles
- survive long enough to get out

The variation comes from **how rooms, hallways, enemy behavior, pressure, weapons, loot, and the NPC change the player's experience**.

---

## Broad act structure

### Act I — Outbreak / Learning the rules

The station still looks mostly normal.

The player learns:

- typing to shoot
- movement while typing
- health
- grenades
- opening doors through consoles
- that words are dangerous
- that not every word has to be killed

For roughly the first three levels, it should be possible to kill every word in the level, even though it is not required.

The player's natural assumption should initially be:

> "This is a typing game. There are words. I should type all the words."

The early levels should gently undermine that assumption by making it obvious that some words can simply be bypassed.

### Act II — Adaptation / Becoming capable

The player begins getting stronger tools and becomes comfortable with the core game.

Possible developments:

- flamethrower
- rifle / sniper-style burst weapon
- auto-aim
- more grenades and loot opportunities
- introduction of the rescuable NPC

The middle of the game should be fun and empowering. The player is getting better at typing, understands the rules, starts moving more confidently, and gets to use the special weapons.

The game should introduce one meaningful new idea per level, but that does **not** have to mean one brand-new mechanic per level. A new experience can come from a different room structure, pressure pattern, enemy behavior, NPC situation, or use of existing mechanics.

### Act III — Descent / Losing control

The station becomes more damaged and alien.

This is where the player's mental model changes from:

> "Clear the room."

into:

> "Create a route and get out."

The player should eventually reach a level or room where words simply do not stop spawning.

That encounter teaches two lessons:

1. You cannot clear everything.
2. You also cannot simply run away, because surviving words follow you into the next room.

The correct strategy becomes:

- kill enough to create a path
- move forward
- manage pursuit
- clear enough space around the final console to type the door code
- fight through the newly opened exit

That is likely one of the game's major progression beats.

### Act IV — Siege / Mechanical climax

The player now understands the whole combat language of the game.

They have access to all major weapon types, understand resource conservation, and know how to move through pressure rather than trying to wipe out every enemy.

This act culminates in the **Long Hallway**, the hardest sustained combat sequence in the game.

### Act V — Hive / Endgame

After the Long Hallway, the game should deliberately become quieter.

The player enters the OrganicShip environment. The music becomes eerie and restrained. The game shifts away from pure aggression and toward dread, caution, and restraint.

This section leads into:

- sleeping words
- the revelation that the station must be destroyed
- the first confrontation with the final boss
- activating self-destruct
- a timed escape
- the final boss fight at the shuttle
- escape
- playable credits scene

---

## Level geometry and camera

Level design is built from a mixture of:

- full-screen rooms
- narrow hallways
- larger scrolling rooms

The camera:

- follows the player through hallways
- lerps to the center of most rooms
- remains fixed in full-screen rooms
- may continue following the player in especially large rooms

These spatial modes create different rhythms.

### Hallways

Useful for:

- forward pressure
- chokepoints
- pursuit
- enemies blocking movement
- threats ahead and behind
- sustained movement

### Full-screen rooms

Useful for:

- readable encounters
- staged threats
- deliberate enemy placement
- consoles
- moments where the player can understand the whole tactical situation

### Large scrolling rooms

Useful for:

- sustained uncertainty
- larger battles
- encounters where the player cannot instantly read the whole room
- escalation without changing the basic mechanics

---

## Early enemy behavior and guard words

Some prototype levels failed because the player could simply walk around most enemies and reach the exit without engaging.

The preferred solution is **better level design**, not artificial "kill everything to open the door" rules.

Guard words are one tool for this.

A guard word:

- remains near a strategically important location, such as a doorway
- does not simply chase the player away from its post
- forces the player to engage if they want to pass
- buys time for other pursuing words to catch up

Guard words probably should not appear immediately in Level 1. The first level should establish the baseline behavior of ordinary words first. Level 2 is a natural place to begin introducing positioned threats.

---

## Word spawning progression

### Level 1

The player begins in a remote section of the station.

The invasion has already happened elsewhere, but the player does not yet know its full extent.

The first words physically come in through the door.

For the rest of Level 1:

- words are already present in rooms
- the player does not visibly see words materialize in the middle of the room
- slow reinforcement can arrive through air vents or similar offscreen/environmental routes

This helps the infestation feel like something that has physically spread through the station rather than an arcade spawn system.

### Later levels

Eventually, visible spawning becomes normal.

Words can:

- appear in the room
- animate rapidly from a speck to full size
- give the player roughly half a second to react
- then begin moving

Later still, one major encounter should use **continuous spawning** to force the player to abandon the "clear everything" strategy.

---

## NPC companion

There are two important crewmate beats.

### Unsavable crewmate

Early in the game, probably Level 1 or 2, the player encounters another crewmate fighting words.

He has very low health and is effectively impossible to save.

The purpose is narrative:

- show that other people were here
- show what the words do to them
- establish the cost of failure before the player later finds someone who can actually be rescued

### Rescuable companion

The real companion should appear **before the midpoint**, so the player can potentially travel with him for most of the game.

He:

- follows the player
- automatically shoots word enemies
- never makes typing mistakes
- types at a variable human-like rate
- is useful but slower than a skilled player
- can draw pressure away from the player
- can die permanently if the player finishes a level without him

Early on, the NPC can feel like a power boost. The player may be able to move directly toward a goal while trusting the companion to clean up some enemies.

Later, as enemy density increases, that relationship changes. The NPC cannot keep up and starts requiring protection.

Keeping the NPC alive all the way to the shuttle should be difficult and uncommon, and should grant a special achievement.

### NPC reset rule

A level restart should restore the exact state that existed when the level began.

If the player enters a level with:

- the NPC alive
- a certain amount of NPC health
- a particular weapon/ammo loadout
- a particular grenade count

then restarting the level restores that snapshot.

If the NPC dies during the level and the player restarts, the NPC returns.

If the player completes the level with the NPC dead, that death becomes permanent for the next level.

This same snapshot rule should apply to player resources as well.

For the final level, activating self-destruct creates a checkpoint snapshot. If the NPC is alive at that checkpoint, retries of the escape restore him. If he died before the checkpoint, he remains dead.

---

## Weapons and resource progression

There are three special typing weapons, plus grenades.

### Flamethrower

The player still types normally.

Completing a word causes it to explode and destroy nearby ordinary words.

Its tactical lesson is target selection and positioning.

### Rifle / sniper-style weapon

One keystroke removes roughly six letters at once.

Its tactical lesson is efficiency against dangerous or long targets.

### Auto-aim

The player can button mash and rapidly fire the correct letters without normal typing accuracy.

This is the most powerful and least typing-like weapon.

It should feel like a panic button and power fantasy.

### Grenades

Grenades are the most common special resource.

Words have a very small random chance to drop:

- hearts
- grenades

There are also multiple loot rooms and multiple opportunities throughout the game to acquire ammunition for all three special weapons.

None of the weapons is a one-time "unlock" that must be rationed across the entire game.

The important progression question is therefore:

> When does the player first learn what each resource is good for, and when does the game begin expecting them to make intelligent decisions about spending it?

The player should become familiar enough with auto-aim that they are willing to use it, but also learn what it feels like to wish they had saved more.

---

## Loot rooms

Loot rooms should become part of the game's recurring language.

Early:

- exciting bonuses

Middle:

- risk/reward choices

Late:

- potentially ominous

By the Long Hallway, seeing unusually generous supplies should make the player think:

> "What is the game about to do to me?"

---

# The Long Hallway

The Long Hallway is the last level completed in the Godot 3 prototype and is currently the hardest and most fun/stressful encounter in the game.

It should remain the **mechanical climax**.

It is inspired by long single-camera fight scenes such as the hallway fight in *Oldboy*.

## Opening

The level begins relatively simply.

The player receives some loot.

A narrow passage reaches a split.

Continuing right feels like the obvious, safer route.

There is a manageable series of words to fight through.

Eventually the player reaches a major loot room containing things such as:

- health
- auto-aim ammunition
- grenades

## Loot-room trap

Picking up the loot triggers chaos.

The player must fight back through the same narrow corridor.

Words now spawn both:

- ahead
- behind

The player has to alternate attention between both directions.

A panicked player could burn through all the newly acquired loot just getting back to the junction, but that would be a poor decision.

## The real route

Back at the crossroads, the player takes the upward branch.

The pressure temporarily drops.

The player reaches the top, turns right, and enters the actual long hallway.

## First long hallway

This is the largest sustained fight in the game so far.

There are vastly more words than the player could ever type individually.

The player must:

- keep moving
- create temporary breathing room
- use obstacles and nooks
- conserve and spend resources intelligently
- pick up additional hearts, grenades, and auto-aim ammo along the way
- accept that many enemies will remain alive behind them

## Second hallway

The player turns upward into another long section.

It is somewhat more open.

Pressure comes from:

- words spawning ahead
- surviving words from the first hallway turning the corner and pursuing from below

At the top are three mini-bosses blocking access to the final door console.

Each mini-boss creates additional words as it is typed.

The finale should be extremely high-adrenaline.

A player who conserved resources may be able to:

- use grenades aggressively
- burn auto-aim ammo
- button mash through the final chaos

A likely tactic is to reserve a grenade for immediately after typing the exit code so there is enough space to reach the newly opened door.

Keeping the NPC alive through this level should be especially difficult.

---

# OrganicShip transition

After the Long Hallway, the player enters the OrganicShip environment.

This should be a dramatic tonal reset.

The Long Hallway was:

- fast
- loud
- crowded
- exhausting

The OrganicShip section becomes:

- slow
- quiet
- eerie
- restrained
- unsettling

The music should reflect that change.

There should still be enough enemies to keep the player alert, but not enough to recreate the previous combat intensity.

The emotional goal is:

> "Something worse is coming, and I do not know what it is yet."

---

# Sleeping-word hive

The player eventually reaches a hive of dormant words.

Sleeping words:

- look visually distinct from active words
- float in place
- do not pursue the player until disturbed

They can wake from:

- being touched
- being shot
- another awakened word touching them
- nearby disturbance

This allows chain reactions.

A careless shot can:

1. wake one word
2. cause it to chase the player
3. make it collide with another sleeper
4. wake that one
5. cause a spreading cascade

Random aggression should be potentially catastrophic.

The player must instead:

- move carefully
- choose which words actually need to die
- kill selected words quickly and accurately
- avoid allowing awakened words to reach neighboring sleepers
- carve a minimal path through the hive

This level deliberately reverses the rhythm of the Long Hallway.

The Long Hallway rewards decisive aggression.

The hive rewards restraint.

## Hive loot

The hive can contain tempting optional loot.

The safest route should not necessarily pass through the richest areas.

A player may see valuable resources deeper in the sleeping cluster and have to choose whether they are worth the risk.

This reinforces the game's recurring loot-room language while changing its meaning.

---

# Story delivery near the end

The player eventually learns that the station cannot be saved and must be destroyed.

The exact delivery mechanism is still open.

One idea is communication terminals placed throughout the game.

They could deliver short messages from elsewhere on the station or from off-station.

The final important message would explain:

- the infestation cannot be contained
- the player must reach the self-destruct system
- the player must then escape by shuttle

The hostile words themselves should probably **not** be the ones telling the player to destroy the station.

Instead, the two channels can serve different purposes:

### Communications

Deliver practical story information and objectives.

### Word dialogue

Give the infestation personality and show that it is aware of the player.

Possible phrases include ideas such as:

- "turn back"
- "we see you"
- "you are alone"
- "do not enter"
- "stop"
- "no"
- "do not do this"
- "you will die too"

The final boss can emit whole sentences or groups of words while trying to prevent the player from reaching self-destruct.

By this point it should be clear that at least some of the meaningful word formations are deliberate communication.

---

# Final boss and self-destruct

The player reaches the self-destruct console.

This is the first direct encounter with the final boss.

The boss attempts to stop the player from reaching or using the console.

After taking significant damage, it retreats.

The player activates self-destruct.

A countdown begins.

The exact timer length is not decided yet.

The player must now reach the shuttle before the station explodes.

The timer adds a different kind of difficulty from the Long Hallway.

The Long Hallway is the hardest raw combat sequence.

The escape is difficult because the player is under time pressure.

---

# Final boss structure

The final boss is a giant word.

It should not behave like an ordinary word with a large health bar.

The fight works in phases.

## Vulnerable phase

The boss displays an English word.

The player can type it.

The boss should probably draw its words from a curated pool of ominous or meaningful terms rather than the general randomized word list.

## Spawn phase

Typing the boss causes it to create subordinate enemies such as:

- mini-bosses
- shooter words
- ordinary words

## Shield phase

The boss becomes untargetable.

It:

- develops a glowing shield
- displays shifting alien text instead of readable English
- cannot be typed while its children remain alive

The player must destroy all spawned enemies.

When they are gone:

- the shield weakens or fractures
- the alien writing resolves back into English
- the boss becomes vulnerable again
- a new boss word appears

Each full cycle makes the boss physically smaller and the shield more damaged.

The boss continues blocking the shuttle exit until the final cycle is completed.

The **last thing the player types in the main game should be the final boss word**.

There should be no additional door code or final enemy afterward.

The boss dies, the route opens, and the player runs into the shuttle.

---

# Self-destruct resource psychology

The endgame creates a useful resource arc:

### Long Hallway

**Spend intelligently.**

### OrganicShip / Hive

**Do not shoot unless you mean it.**

### Self-destruct escape

**There is no later anymore. Spend everything.**

The player has spent much of the game wondering whether to save grenades, rifle ammo, flamethrower fuel, or auto-aim ammo.

Once self-destruct begins, that question disappears.

This is what the stockpile was for.

---

# Final checkpoint rule

Activating self-destruct creates a checkpoint snapshot.

That snapshot should include:

- player health
- weapon ammo
- grenade count
- NPC alive/dead state
- NPC health
- full countdown timer

If the player dies during the escape, the game returns to that snapshot.

The player should not have to replay the entire inward journey to the self-destruct console every time they fail the timed escape.

---

# Playable credits

The player reaches the shuttle and escapes.

The station explodes.

Credits begin normally.

Then the credits themselves become attacking words.

The player can type them while flying in the shuttle.

Eventually ordinary hostile words take over and the sequence becomes intentionally unwinnable.

The scene ends when the player dies and the final score is shown.

This is an epilogue / dessert rather than part of the main progression, but it gives the game a distinctive final joke and one last burst of play after the narrative ending.

---

# Current high-level design questions still open

- Exact number of levels
- Exact act-to-level breakdown
- Which level introduces guard words
- Exact timing of each special weapon's first appearance
- Exact level where the rescuable NPC joins
- Exact level where continuous spawning first forces the player to abandon room-clearing
- Whether the unsavable crewmate appears in Level 1 or Level 2
- How communication terminals work
- How much story they carry
- Exact self-destruct timer length
- Exact final boss word pool
- How long the quiet OrganicShip / hive stretch should last
- Whether the hive and self-destruct sequence are one level or multiple levels
- How difficulty settings interact with the intentionally brutal late-game sections

---

# Current strongest structural idea

The overall game arc is increasingly clear:

1. **Learn to kill words.**
2. **Learn that movement matters too.**
3. **Gain new tools and a companion.**
4. **Learn that not every fight can be finished.**
5. **Learn to cut paths through pressure.**
6. **Survive the Long Hallway using everything learned so far.**
7. **Enter the OrganicShip and suddenly slow down.**
8. **Learn restraint in the sleeping-word hive.**
9. **Discover that the station must be destroyed.**
10. **Fight inward to self-destruct.**
11. **Trigger the countdown and spend everything escaping.**
12. **Type the final boss word as the last input of the main game.**
13. **Escape — then survive the credits for as long as possible.**
---

# September 28 Update — More Defined 12-Level Progression

The broad act structure above still holds, but the discussion since this document was first written has made the likely twelve-level shape considerably more specific.

The exact layouts, room counts, pickup counts, and implementation details are **still intentionally undecided**. This is a high-level progression plan: what each level is for, how it should feel, and what new idea or pressure it contributes.

## Suggested overall pacing

The game should not consist of twelve equal-length levels.

A useful starting rhythm is:

| Level | Approximate length | Intensity | Primary job |
|---|---:|---|---|
| Tutorial | 5–7 min | Very low | Teach the basic verbs |
| 1 | 6–8 min | Low → medium | First real outbreak |
| 2 | 8–10 min | Medium | Spatial pressure / guards |
| 3 | 8–10 min | Medium with a spike | MedBay/lab transition, first special weapon |
| 4 | 9–11 min | Medium / empowering | Player confidence, likely NPC rescue |
| 5 | 10–12 min | Medium → high | Break the "clear every room" assumption |
| 6 | 7–9 min | Low → medium | Breather / tactical development |
| 7 | 10–12 min | High | Shooter-word escalation |
| 8 | 9–11 min | Medium → high | Alien transition, first phrases |
| 9 | 8–10 min | High but unusual | Crossing / falling word traffic |
| 10 | 15–20 min | Peak combat | Long Hallway |
| 11 | 8–12 min | Low but tense | OrganicShip / sleeping hive / revelation |
| 12 | 15–20 min | Climactic | Self-destruct, timed escape, final boss |

These are proportions rather than targets. Real playtesting with new players should determine actual times.

The pacing should feel like a **wave**, not a staircase:

- Levels 1–3 climb gently.
- Level 4 lets the player enjoy feeling capable.
- Level 5 changes the player's understanding of what the game is asking.
- Level 6 backs off.
- Levels 7–9 climb again in different ways.
- Level 10 is the raw combat peak.
- Level 11 becomes eerily quiet.
- Level 12 ramps back up through urgency and narrative stakes rather than simply exceeding Level 10's enemy density.

---

# More Specific Level Roles

## Tutorial — Learn the verbs

The tutorial teaches:

- type to shoot
- arrow keys to move
- health pickups
- picking up and using a grenade
- operating a door console

It should stay mechanically focused and low-pressure.

---

## Level 1 — Outbreak

The player is working in a remote section of the station while the infestation has already devastated areas elsewhere.

The important narrative idea is:

> The words are only now reaching you.

The first words physically enter through a door.

For the rest of the level:

- words are already present in rooms
- no word should visibly materialize in the middle of a room
- slow reinforcement can arrive through air vents or similar environmental openings
- the player can kill every word if they want, but does not need to
- the player should be able to discover naturally that some enemies can simply be maneuvered around

The player's instinct should probably be:

> "This is a typing game. I should type all the words."

The level quietly establishes that this assumption is not actually a rule.

The unsavable crewmate belongs either here or in Level 2. The player sees another person fighting the words, but that person has so little health that saving them is effectively impossible.

No special typing weapons should be introduced yet.

---

## Level 2 — Spatial pressure

The game can begin introducing words whose job is not simply to chase.

### Guard words

A guard word remains near an important location such as a doorway.

Its purpose is to:

- prevent the player from simply walking past
- force at least some engagement
- hold the player in place long enough for chasing words to catch up

This is a better solution than artificial "kill every word before the door opens" rules.

Level 2 is a good candidate for the first restrained use of guard words because Level 1 has already established ordinary chase behavior.

Grenades can become a normal resource here rather than merely something demonstrated in the tutorial.

The level should still be reasonably clearable.

---

## Level 3 — MedBay / Labs

This is the first strong visual change from the normal SpaceStation tiles.

The clinical white environment gives the game a different mood without yet looking fully alien.

This is a natural place to introduce the first special typing weapon.

The exact order of the three special weapons is still flexible, but the broad progression should move from less transformative to more transformative:

1. flamethrower
2. rifle / six-letter burst weapon
3. auto-aim

The flamethrower is a particularly natural early special weapon because the player still types normally; it changes target choice and spatial tactics rather than replacing typing accuracy.

The player should still be able to kill nearly everything in this stage of the game.

---

## Level 4 — Confidence / Companion

This is a good place for the rescuable NPC, because introducing the companion before the numerical midpoint gives the player a chance to travel with them for most of the game.

The NPC initially feels like a power increase.

The player may be able to:

- enter a room
- move directly toward the objective
- trust the NPC to pick up some words and keep them away

The NPC:

- follows the player
- types automatically
- never makes typing mistakes
- types at a variable human-like rate
- is useful but slower than a skilled player
- can draw enemy attention
- can die

The player should have enough time with the NPC that keeping them alive to the shuttle feels meaningful.

A surviving NPC should become increasingly difficult to protect in the later game, especially in the Long Hallway.

Escaping with the NPC alive should be uncommon and grant a special achievement.

This level should feel relatively empowering rather than immediately punishing the player for having a companion.

---

## Level 5 — The rules change

This is the likely conceptual midpoint even though it is not the numerical midpoint.

The player encounters a room or sequence where words **do not stop spawning**.

The important lesson is not merely "there are lots of enemies." It is:

> This encounter cannot be cleared.

The player may initially try to kill everything and discover that the room never converges toward empty.

Then comes the second lesson:

> Running blindly is not enough either.

Any surviving chasing words can follow the player into the next-to-last or final room.

The player therefore has to:

- clear enough space to move
- move before the room is empty
- manage the pursuit
- clear enough room around the final console to type the door code
- fight their way to the opened exit

This is the moment when the player's mental model changes from:

> "Clear the room."

to:

> "Create a route and get out."

After this level, later encounters can assume the player understands that typing often manufactures **temporary safety**, not permanent victory.

---

## Level 6 — Breathing room / tactical variation

The game should not continuously climb in intensity.

A shorter, lower-pressure level here gives the player room to:

- enjoy their growing skill
- spend time with the NPC
- use special weapons without a major set-piece
- encounter more deliberate guard/chokepoint situations
- learn another enemy type or tactical idea without being overwhelmed

This level does not need a huge new mechanic.

A new use of existing mechanics is enough.

---

## Level 7 — Shooter words

Shooter words can become a defining idea here.

A shooter word:

- is itself an ordinary typeable word
- periodically fires individual letter projectiles at the player
- fires toward where the player was standing at the moment of the shot
- does not fire homing projectiles
- therefore creates a dodgeable attack

The individual projectile letters can also be typed out of the air.

A Galaga-inspired bonus appears when the player destroys an entire volley, such as a visible **+1000**.

### Revised projectile-input idea

The original targeting behavior creates frustration if the player is already typing another word and wants to intercept a projectile.

The preferred direction is that projectile letters act as opportunistic defensive targets without cancelling the player's current offensive target.

When the player presses a letter:

- if it matches the next needed letter of the currently targeted enemy, it still advances that target
- if it also matches an incoming projectile letter, it may destroy that projectile as well
- if it does not match the current target but does match an incoming projectile, it destroys the projectile and should not count as a misfire
- only a key matching neither the current target nor an incoming projectile is a normal misfire

The projectile letters do **not** need to be destroyed in word order. If the volley spells DOG, the player can destroy D, O, and G in any order.

The likely bonus condition is simply:

> Destroy every projectile letter from that volley before any of them hit the player or leave play.

This keeps three possible responses:

1. dodge the volley
2. type the projectile letters for the bonus
3. kill the shooter before it fires again

### Shooter escalation

The first appearance can still be one or two shooters mixed with ordinary words.

Then a later room in the same level, or perhaps early in the next, can be dominated by shooters.

A memorable "typing bullet hell" room could contain mostly shooters, turning the mechanic into the room's main event without making an entire level consist exclusively of them.

---

## Level 8 — Alien transition / first communication

This is where the normal station begins giving way clearly to AlienShip art.

The first meaningful phrases from the words should probably appear **just before or during this transition**, rather than waiting until the player is already fully inside alien territory.

The first phrase should be short and slightly uncanny rather than delivering a giant exposition dump.

Possible early phrases:

- GO BACK
- LEAVE
- NOT HERE

The intended reaction is:

> "Wait. Did those words just say something?"

Later phrases can become unmistakably deliberate:

- TURN BACK
- YOU ARE ALONE
- WE SEE YOU
- DO NOT ENTER

By the final act, the communication can become direct and desperate:

- STOP
- NO
- DO NOT DO THIS
- YOU WILL DIE TOO

The art transition and the language transition should overlap, making it feel as though the player is crossing into a part of the infestation that is more organized and more aware.

Level 8 can also begin foreshadowing organized non-chasing word behavior.

---

## Level 9 — Word traffic / alien systems

This is the strongest current home for the prototype's axis-locked word movement.

The important justification does **not** need a complicated lore explanation such as corrupted data streams or conveyor belts.

The player sees that some words in the alien-controlled area are simply moving through the structure according to a system that has nothing to do with attacking the player.

The visual message is:

> These words are going somewhere.

The player does not need to know why.

This is useful worldbuilding because it suggests:

> You are not the center of this thing. The infestation has activity of its own.

### Falling columns

In one room, words fall in Matrix-like vertical columns from the top of the screen to the bottom.

The player needs to create a gap **before** that gap reaches their position.

This means shooting words farther up the screen, anticipating the motion, and then stepping through when the opening arrives.

### Horizontal crossing rows

In another room, words move left-to-right and right-to-left in alternating rows.

The player must:

- read the moving lanes
- create gaps
- time movement through them
- avoid being hit by moving words

Chasing words from the previous room may follow the player into this room, barging through the organized horizontal traffic and disrupting the pattern.

That keeps the encounter connected to the rest of the game rather than turning it into a detached minigame.

### Placement

A small amount of this behavior can be foreshadowed in Level 8.

Level 9 can then make it the defining idea.

This is a good final major spatial concept before the Long Hallway.

---

## Level 10 — Long Hallway

The Long Hallway remains the mechanical climax.

The detailed structure described earlier still stands:

- manageable opening
- apparently natural route toward a loot room
- major loot pickup
- all hell breaks loose
- fight back through a narrow corridor with threats ahead and behind
- return to the crossroads
- take the previously ignored upward route
- brief calm
- turn into the true long hallway
- overwhelming sustained pressure
- obstacles and nooks that create temporary shelter
- additional loot along the route
- turn upward into a second, more open hallway
- enemies from below continue pursuing
- new enemies arrive from above
- three mini-bosses block the final door console
- player may need to conserve a grenade specifically for creating space after typing the door code

The first loot-room fight acts as a warning:

> You could spend everything now, but that would be a mistake.

The true hallway then explains why.

The Long Hallway should be the hardest raw combat sequence in the game.

Keeping the NPC alive here should be particularly difficult and should not be the baseline balancing target.

The environmental art should move toward OrganicShip imagery, with the final exit using the creepy OrganicShip gates.

---

## Level 11 — OrganicShip / sleeping hive

After the Long Hallway, the player crosses into the OrganicShip environment.

This level must **not** try to top the Long Hallway's enemy density.

The contrast is the point.

The music becomes slow and eerie.

There are enough active words to prevent complete relaxation, but the dominant emotion should be:

> "What is going to happen next?"

Eventually the player reaches the sleeping-word hive.

### Sleeping words

Sleeping words:

- float dormant in place
- look visually different from active words
- wake if touched
- wake if shot
- may wake from nearby disturbance
- can be awakened when an already-active word touches them

A single mistake can therefore produce a cascade:

1. one word wakes
2. it chases the player
3. it touches another sleeper
4. that word wakes
5. the disturbance spreads

Random aggression may become unsurvivable.

The correct skill is restraint:

- choose which words actually need to die
- kill them accurately
- kill them quickly enough that they do not crash into neighboring sleepers
- move through the minimum necessary opening

### Optional hive loot

Tempting loot should exist away from the safest route.

This creates a pure risk/reward choice:

> "I can probably creep straight through this place, but there is auto-aim ammo over there."

The player should wonder why the game is again becoming generous with resources.

### Story revelation

Somewhere in this quieter section, the player learns that the infestation cannot be contained and that the station must be destroyed.

The hostile words should probably **not** be the source of that practical instruction.

A communications system can carry objective information while word phrases carry personality and hostility.

The exact communications interface remains open.

---

## Level 12 — Self-destruct / escape

The player fights inward toward the self-destruct console.

The final boss appears for the first time and actively attempts to stop the player.

After taking enough damage, the boss retreats.

The player reaches the console and activates self-destruct.

This creates the final checkpoint snapshot and begins the countdown.

The second half is a timed escape to the shuttle.

This should feel different from Long Hallway:

- Long Hallway = maximum sustained combat pressure
- Escape = known combat systems plus urgent time pressure

The final boss returns at the shuttle and blocks the exit.

The detailed shield / spawn / English-word cycle described earlier still stands.

The final boss word should come from a curated ominous word pool rather than the ordinary random list.

The **last thing typed in the main game is the final boss word**.

Then the path opens and the player enters the shuttle.

---

# Enemy-Roster Brainstorming Is Not Finished

The current enemy roster is already enough to make the game, but it should not be treated as closed.

The prototype grew while the game itself and Godot were being learned at the same time, so some ideas emerged accidentally and others may still be undiscovered.

A useful design rule for future enemy brainstorming is:

> A new enemy should create a different movement, targeting, or spatial decision—not merely have more health or move faster.

Another strong test is:

> Can the player understand the important thing about this enemy after watching it for a few seconds, without a tutorial popup?

The best current enemies satisfy that:

- chaser — comes after you
- guard — holds space
- mini-boss — attacking it creates more enemies
- shooter — fires letters
- sleeping word — wakes when disturbed
- crossing/falling word — moves through the room according to its own path

Avoid overcomplicated typing-rule gimmicks unless they prove unusually strong. The most distinctive direction for this game may be **different ways words manipulate and occupy space while the player is typing**.

---

# Orbiting Word — Promising New Enemy Idea

The most promising new brainstorm so far is the **orbiting word**.

It does not charge the player directly.

Instead, it approaches until it reaches an orbit radius and then circles the player.

Its role is:

> Claim space the player may want to move into.

Compared with other enemies:

- chaser: "Move or I catch you."
- guard: "You cannot pass here without dealing with me."
- shooter: "Do not stand where I can shoot you."
- mini-boss: "Attacking me creates more problems."
- orbiting word: **"This space is not reliably yours."**

The orbiting word may actually be relatively safe by itself.

Its danger appears through combination with other enemies.

Examples:

- A chaser forces the player backward while the orbiting word sweeps through the obvious escape lane.
- A shooter fires at the player's position and the orbiting word occupies the space the player would normally dodge into.
- Two orbiting words moving in opposite directions can make movement increasingly awkward without either one directly charging.

The behavior should remain simple and visually readable:

1. approach the player
2. establish an orbit radius
3. circle clockwise or counterclockwise
4. if the player gets too far away, close the distance and re-establish the orbit

It remains an ordinary typeable word.

No special shield or typing rule is necessary.

The first appearance should occur in a relatively readable encounter so the player can notice:

> "Why isn't that word coming directly at me?"

Later levels can combine orbiting words with chasers and shooters.

The exact level of introduction is still open, but it likely belongs somewhere in the middle-to-late game rather than the opening levels.

---

# Phrase Progression

The word-enemy dialogue should escalate alongside the environmental corruption.

A likely progression is:

### Early game

No intentional phrases.

Words are simply enemies.

### Late station / beginning of alien transition

First short phrase appears.

It should be uncanny enough that the player wonders whether it was deliberate.

Examples:

- GO BACK
- LEAVE
- NOT HERE

### Alien-controlled levels

Communication becomes unmistakable.

Examples:

- TURN BACK
- YOU ARE ALONE
- WE SEE YOU
- DO NOT ENTER

### OrganicShip / final act

The infestation clearly knows what the player intends.

Examples:

- STOP
- NO
- DO NOT DO THIS
- YOU WILL DIE TOO

The final boss may emit whole sentence fragments.

This means the answer to the old question "are the meaningful phrases intentional?" is increasingly leaning toward **yes, at least by the late game**.

---

# Current Level-Progression Skeleton

The current best working structure is:

1. **Outbreak** — basic words, normal station, no visible spawning, possibly unsavable crewmate
2. **Spatial pressure** — guard words begin shaping movement
3. **MedBay / Labs** — strong visual change, first special weapon
4. **Confidence / Companion** — rescue NPC, let the player enjoy becoming stronger
5. **The Rules Change** — endless spawning teaches that rooms cannot always be cleared
6. **Breathing Room** — shorter tactical level, lower pressure
7. **Shooters** — ranged attacks and projectile interception become important
8. **Alien Transition** — AlienShip art takes over, first intentional phrases
9. **Word Traffic** — falling columns and horizontal crossing streams
10. **Long Hallway** — hardest sustained combat sequence
11. **OrganicShip / Hive** — eerie calm, sleeping words, restraint, self-destruct revelation
12. **Self-Destruct / Escape** — first boss confrontation, timer, escape, final boss, shuttle

Then:

13. **Playable credits** — the credits attack the player and eventually become unwinnable survival

This is still a planning framework, not a locked production schedule.

---

# Updated Open Questions

Some questions from the earlier notes are now more settled:

- **Likely level count:** twelve plus tutorial and playable credits is the current strongest structure.
- **Rescuable NPC:** likely around Level 4, definitely before the midpoint.
- **Continuous-spawn turning point:** likely around Level 5.
- **First phrases:** likely around Level 8, just before or during the AlienShip takeover.
- **Crossing/falling words:** strongest fit is Level 9, with possible foreshadowing in Level 8.
- **Long Hallway:** Level 10.
- **OrganicShip / sleeping hive:** Level 11.
- **Self-destruct / final escape:** Level 12.

Still genuinely open:

- whether the unsavable crewmate appears in Level 1 or Level 2
- exact ordering and first-use levels for flamethrower, rifle, and auto-aim
- exact introduction point for mini-bosses
- exact introduction point for orbiting words
- whether shooter projectile interception destroys one matching projectile or all matching projectiles currently threatening the player
- whether a keypress can simultaneously advance the targeted enemy and destroy a matching projectile
- how communication terminals/messages work
- how much story they carry before the final revelation
- exact self-destruct timer length
- exact final boss word pool
- how much optional loot belongs in the OrganicShip / hive section
- how difficulty modes alter the brutal late-game encounters
- whether more useful enemy behaviors can still be discovered before the roster is considered finished

---

# Current Design Principle to Keep Returning To

The strongest emerging identity of the game is not merely:

> "Type words quickly."

It is:

> **Typing changes the space around you, and movement determines which typing problems matter.**

The player begins by treating enemies as a list of words to erase.

By the end, they are:

- deciding what not to type
- clearing only enough of a long word or group to create a route
- managing words behind and ahead
- dodging shooter volleys while continuing another target
- moving around guards and orbiting threats
- timing gaps in flowing word traffic
- protecting a companion
- deciding whether optional loot is worth the danger
- creeping through a sleeping hive without waking it
- spending every remaining resource during a timed escape

That progression is the central thread tying the levels together.
