# Level progression (tentative)

Drafted 2026-09-17. Twelve levels, not counting the tutorial or the playable
credits scene. Nothing here is settled — the point of writing it down is that
reshuffling it now costs minutes, where rebuilding a level used to cost hours.

## What the player is actually doing

Not clearing rooms. In the harder levels it won't be possible to type every word
in a room, and it shouldn't be — the skill the game is really asking for is
cutting a path through and getting out. "Type everything before you leave" is the
wrong goal.

But being able to stroll past a whole room is a room-design failure. The
prototype's Level 5 could be finished without typing a word until the first door
lock, and that's not a missing mechanism, it's a room that was drawn too sparse
and too slow. The fix isn't a lock that opens when the room is clear. It's
density, speed and geometry: enough words, moving fast enough, in a space narrow
enough that going around isn't on offer. Words are solid — the player's body
collides with them — so a few words in a three-tile corridor is a wall, and that
costs nothing to build. It's a decision about where the hallway goes.

The test for a room is therefore not "can the player clear it" but **"can the
player ignore it."** If yes, the room is wrong.

A door that opens only when the room is cleared is a possibility, but the plan
doesn't need it. The same pressure comes for free from the end-of-level console:
if the room around it is busy enough, you can't safely type the code without
thinning the crowd first, and you can't reach the open door afterwards if you
haven't. That's the prototype's best finale shape and it needs no new code.

### Two exits

A room with more than one way out, where one looks easier than the other and the
harder one leads to health, grenades or a weapon — at least often enough that
it's worth checking. This makes the greed decision structural instead of a side
room bolted on, and it's the cleanest way to give a route real texture. Level 4
introduces it; it should recur.

## Difficulty

This is the answer to a problem I can't otherwise solve: nobody can currently
judge how hard these levels are. You've been playing this game on and off for
years, so "two minutes, dying one run in twenty" tells us about you and almost
nothing about a first-time player.

Three modes, scaling the dials the pipeline already has:

- **Easier** — fewer words, slower, more pickups and a higher loot-drop chance.
- **Harder** — many more words, fast, and weapon drops thin out.
- **Insane** — no typing-assist weapons at all. No auto-aim, no rifle, maybe a
  couple of grenades. Every word you kill, you type.

Insane mode imposes a constraint on every level in this plan: **each one has to
be completable with the standard gun alone.** That means the Long Hallway can't
actually *require* the hoard, only reward it. Worth holding onto, because it's
easy to design a level that quietly depends on auto-aim and not notice.

Difficulty is currently a stretch goal in GDD 12. It should move up — not for
completeness, but because it's the thing that lets a room be tuned tight enough
to stop an expert strolling through without making it impossible for everyone
else.

### Measuring it

Timing a run doesn't tell us much, but there's something adjacent that does. A
playtest log that records, per room, how many words were alive when you entered,
how many you killed, how long you stayed and what it cost you would answer the
question that actually matters: *did the player engage with this room or walk
past it?* That's a room-design failure you can see in a number, and it shows up
in your own play just as clearly as in a stranger's — even if your absolute times
don't transfer, "walked past eight of ten words in Hydroponics" is damning at any
skill level.

## The weapons

The metering is the difficulty curve. Every weapon arrives as a teaser — a taste
with too few shots to lean on. The first auto-aim pickup is twenty shots, enough
to understand why you want it and nowhere near enough to rely on. After that the
levels hand out less than they consume, so the player is always deciding whether
this room is worth the ammo, and the hoard builds toward the Long Hallway, which
is where it's meant to be spent.

That only works if the arithmetic holds. If levels 4 through 9 give out more than
they take, the hoard never forms and Level 10 has nothing behind it.

## The crewmates

The first one you meet can't be saved. You come through the door in time to watch
him die — no mechanic, no failure state, just the first clear statement of what
is loose on this station and what it does to people. It also sets up the second
one, because by the time you find someone alive you already know what the
alternative looks like.

The rescuable crewmate turns up around the midpoint, in the quiet deep-deck level
where finding anyone alive is a surprise. From then on he's a second typist who
helps and who can die to ordinary bad luck. He is never a requirement: no room is
locked behind him, no door needs him breathing. Finishing the game with him alive
is an achievement.

A third, later, is an interesting maybe — possibly appearing only if you've
already lost the first, which would quietly soften a bad run without ever saying
so. Two following at once is the ceiling, and it may be one too many.

## The twelve

### The station (1-4)

**1. Sci-Lab.** Built, but the crewmate in it needs to change: right now he's a
rescuable companion, and he should be the one who dies in front of you. Otherwise
this is the teaching level — typing, targeting, dropping a word with ESC. A heart
and a grenade.

**2. Crew Deck.** Built. The first level where a room is already full when you
walk in, and the first single-letter swarm in the bay before the airlock. It also
holds one of every weapon in the game because it's been doubling as the sandbox;
that has to come out. A heart and a grenade.

**3. Medbay.** The airlock ambush. You step out of Level 2's airlock and a swarm
of single letters is waiting the moment the far door opens — a spike in the first
five seconds, before the player has settled. Then a long quiet ward, then it
builds again toward the exit. The flamethrower is here with fifteen shots, which
is one good moment and no more.

**4. Labs.** Where the route forks. Two ways on from the main ward: a clear one,
and one through a lab that's badly infested. The auto-aim pickup and its twenty
shots are down the bad one, and getting back out costs most of the twenty. First
statement of a pattern the rest of the game leans on.

### Going deeper (5-7)

**5. Engineering.** The valve, and the best idea the prototype had. A door stands
open and words are pouring through it; the console doesn't unlock anything, it
*shuts the door*. Until you reach it and type, the pressure doesn't stop — the
first level you can't outrun. Behind it, a mini boss that already got through.

**6. Deep decks.** The trough, and the rescue. Service corridors, dim and mostly
empty, with words holding posts that wake only when you come close. Sparse and
tense rather than busy, which makes it the right place to find someone alive. The
rifle is here too; its six-letter burst is the precise answer to a single guard at
range.

**7. Reactor.** Words that shoot back. Shooter words change how you move, because
standing in the open to type now costs health, and the level ends at a console in
a room with nowhere good to stand — busy enough that you have to thin the crowd
before you dare type, and thin it again before you can reach the door.

### The infestation (8-10)

**8. Alien growth.** The station starts turning into something else. The shield is
here, the first pickup that buys time rather than damage, and the environment
itself starts reading as hostile.

**9. Crossing.** Words with somewhere else to be. Traffic crosses the room and
leaves, falling words drop through, packs arrive ragged instead of even. A room
you get across rather than a fight you finish. If a third survivor exists, this is
where he'd be.

**10. The Long Hallway.** The hardest level, and the reason the hoard existed. A
cache at the mouth, a moment to choose what to carry, then the longest unbroken
stretch of typing in the game — down the hall, around the corner, back up the
other side, with a mini boss on the console at the end. The art shifts from
station to organic along its length, so you can see where you're going before you
get there. Rewards the hoard; must not require it.

### The organic ship (11-12)

**11. Arrival.** Quiet, and meant to be unsettling rather than dangerous. You've
just come through the worst of it and this level lets you look. The words here are
asleep and wake at noise — a shot, a death, a grenade — so almost nothing is
forced, and the tension is entirely in what you choose to disturb. A grenade in
here is a catastrophe you chose.

This is also where the game tells you the only way to end it is to destroy the
station, and that you'll have to reach the core. How it says that is open; GDD 2
lists station messages as an unbuilt mechanism, and this is the scene that most
needs one.

**12. The core.** Three movements. You fight inward to the self-destruct console
with the boss keeping you off it, until enough damage sends him away. You engage
the self-destruct. Then the timer starts and you fight back out to the shuttle
bay, with the boss returning there to stop you leaving.

**Failing anywhere in the back half puts you back at the moment you engaged the
self-destruct, not at the start of the level.** Dying with thirty seconds left
should cost you the escape, not the twenty minutes before it. That checkpoint is
what lets this be one level instead of two.

## What has to be built

Roughly in the order the levels need it:

- A build-time check that each level's opening room still matches the end of the
  one before. Needed from Level 3 on.
- Difficulty modes, and the per-level scaling that goes with them. Early, because
  every room tuned from here on should be tuned against them.
- The playtest log — words present, words killed, time and cost per room.
- A console that closes a door rather than opening one. Level 5, and the
  highest-value new mechanic here.
- The patrol mover put on the flow field; it currently steers straight at the
  player and walks into walls. Level 6.
- Props that suit the alien and organic tile sets; the furniture catalog is all
  station kit. Level 8 onward.
- Words that cross and words that fall — the fixed-direction and axis-locked
  movers left behind in the port. Level 9, along with deciding the provoke rule.
- Per-room tileset overrides, and longer console passwords than the current single
  medium word. Level 10.
- Words that sleep and wake on noise, with a dim sleeping look. Level 11.
- Whatever mechanism delivers station messages. Level 11.
- The self-destruct timer and readout, the final boss, and a mid-level checkpoint.
  Level 12.

Levels 3, 4 and 7 need nothing new, and 1 and 2 exist, so the first stretch of new
work rests on the valve plus difficulty scaling.

## Still undecided

**One crewmate or two at a time**, and whether the third appears only when the
first has been lost.

**How the station tells you about the self-destruct.** Level 11 is built around
that beat and there's no mechanism for it.

**Whether a cleared-room door ever earns its place.** The plan doesn't need it,
but it might be worth having for one specific room rather than as a general tool.
