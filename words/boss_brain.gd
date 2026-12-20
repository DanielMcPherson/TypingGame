class_name BossBrain
extends Node
## The final boss (GDD 5.9), added to a Word by Word.make_boss() and used as its mover.
##
## It fights in cycles of three states:
##   VULNERABLE  shows an ominous English word, typed like any other word;
##   (spawning)  typing it out sheds a brood of minions around it;
##   SHIELDED    untargetable inside a glowing shield, its text turned to shifting
##               alien script (AlienScript), until every minion is dead. Then the
##               shield fractures and a new word resolves.
## Each cycle leaves it smaller and its shield more broken (the prototype's shield
## animation 10 -> 1, here assets/gfx/shield/shield_100 -> shield_10), so progress
## shows without a health bar. Its last word is the last thing typed: it dies.
##
## One fight can be split into acts (GDD 9.6): `flee_after=2` makes it run once two
## words are typed, raising "fled:<group>"; a later spawn line with `start=2`
## resumes at the third cycle with the same `cycles` total.
##
## Spec keys (words/types.cfg [boss], overridable on the spawn line):
##   cycles      total words in the whole fight (default 5)
##   start       cycle this appearance begins at (default 0)
##   flee_after  words typed in this appearance before it flees (0 = fight to the end)
##   flee        spawn group (digit) in its room whose markers it flees to
##   say         the words it speaks, one per cycle, joined by "/" (else from POOL)
##   minions     per cycle, joined by "/": "+"-joined "type*N" (else a default schedule)
##   speak       per cycle, joined by "/": a sentence it speaks when that word is typed,
##               words joined by "_" ("you_will_die_too"); the words come out as part
##               of the brood, in a row that reads left to right (GDD 5.9: "the boss
##               itself speaks in whole fragments")
##   leash       tiles it will stray from home toward the player (default 5); 0 holds a
##               doorway: it rests on the floor of its home cell, barring the gap below
##   shoot_from  first cycle at which it fires letters at the player (default 2)

enum Phase { VULNERABLE, SHIELDED, FLEEING, DEAD }

## Curated ominous words (GDD 5.9: what the boss says matters). Short to medium:
## the boss is drawn very large and a long word would wall off a room.
const POOL := [
	"consume", "devour", "hunger", "wither", "perish", "obey", "kneel", "silence",
	"swarm", "spread", "infest", "inherit", "erase", "hollow", "decay", "dissolve",
	"oblivion", "dominion", "unmake", "forget", "smother", "ruin", "rot", "breed",
	"multiply", "engulf", "nothing", "endless", "surrender", "extinct", "vanish",
	"remain", "become", "unwritten", "outlast", "eclipse", "sever", "drown",
]
## Text size of the first word and of the last; sizes between are interpolated.
const FONT_MAX := 104
const FONT_MIN := 52
const SHIELD_FRAMES := 10  # shield_10 .. shield_100
const MINION_LAUNCH := 520.0

signal phase_changed(boss: Word, phase: int)

var word: Word
var phase := Phase.VULNERABLE
var cycles := 5
var cycle := 0
var start_cycle := 0
var flee_after := 0
var flee_group := 0
var say: PackedStringArray = []
var minion_plan: PackedStringArray = []
var speech: PackedStringArray = []
var leash := 320.0
var shoot_from := 2
var minions: Array[Node] = []

var _shield: Sprite2D
var _script: AlienScript
var _gun: Node
var _rng := RandomNumberGenerator.new()
var _bob := 0.0
var _flee_target := Vector2.INF


func configure(spec: Dictionary) -> void:
	_rng.randomize()
	cycles = maxi(int(str(spec.get("cycles", "5"))), 1)
	start_cycle = clampi(int(str(spec.get("start", "0"))), 0, cycles - 1)
	cycle = start_cycle
	flee_after = int(str(spec.get("flee_after", "0")))
	flee_group = int(str(spec.get("flee", "0")))
	leash = str(spec.get("leash", "5")).to_float() * 64.0
	shoot_from = int(str(spec.get("shoot_from", "2")))
	var s := str(spec.get("say", ""))
	say = s.split("/", false) if not s.is_empty() else PackedStringArray()
	var m := str(spec.get("minions", ""))
	minion_plan = m.split("/", true) if not m.is_empty() else PackedStringArray()
	var sp := str(spec.get("speak", ""))
	speech = sp.split("/", true) if not sp.is_empty() else PackedStringArray()


## Called once the word is in the tree (Word.make_boss).
func attach(w: Word) -> void:
	word = w
	_script = AlienScript.new()
	_script.name = "AlienScript"
	_script.visible = false
	_script.z_index = 1
	word.add_child(_script)
	_shield = Sprite2D.new()
	_shield.name = "BossShield"
	_shield.visible = false
	_shield.z_index = 2
	word.add_child(_shield)
	_gun = Node.new()
	_gun.name = "LetterShooter"
	_gun.set_script(load("res://words/letter_shooter.gd"))
	word.add_child(_gun)
	_gun.process_mode = Node.PROCESS_MODE_DISABLED
	var first := word_for(cycle)
	word.retext(first, font_size_for(cycle))
	_enter_vulnerable(false)


# --- the cycle -------------------------------------------------------------------

func word_for(i: int) -> String:
	if i < say.size() and not say[i].strip_edges().is_empty():
		return say[i].strip_edges().to_lower()
	var alive := []
	for w in word.get_tree().get_nodes_in_group("words"):
		alive.append(w.get("original"))
	for attempt in 20:
		var pick: String = POOL[_rng.randi() % POOL.size()]
		if pick not in alive and pick != word.original:
			return pick
	return POOL[_rng.randi() % POOL.size()]


func font_size_for(i: int) -> int:
	var t := float(i) / float(maxi(cycles - 1, 1))
	return int(round(lerpf(FONT_MAX, FONT_MIN, t)))


## Shield frame (10..100) shown after the word of cycle `i` has been typed: whole
## after the first word, nearly gone before the last.
func shield_frame_for(i: int) -> int:
	if cycles <= 2:
		return 100
	var t := float(i) / float(cycles - 2)
	return clampi(int(round(lerpf(10.0, 1.0, t))), 1, SHIELD_FRAMES) * 10


## The boss's word has just been typed out. Returns true when the boss lives on
## (it sheds minions or flees), false when this was its last word.
func absorb_completion() -> bool:
	if phase != Phase.VULNERABLE:
		return true
	GameState.add_score(GameState.SCORE_WORD * 10)
	if cycle >= cycles - 1:
		phase = Phase.DEAD
		_gun.process_mode = Node.PROCESS_MODE_DISABLED
		word.call_deferred("boss_death")
		return false
	var typed_here := cycle - start_cycle + 1
	if flee_after > 0 and typed_here >= flee_after:
		_flee()
		return true
	var typed_cycle := cycle
	_enter_shielded()
	_spawn_minions(typed_cycle)
	return true


func _enter_vulnerable(announce := true) -> void:
	phase = Phase.VULNERABLE
	word.shielded = false
	word.override_size = Vector2.ZERO
	word.label.visible = true
	_script.visible = false
	_shield.visible = false
	word.refit()
	word.set("hold", false)
	if cycle >= shoot_from:
		_gun.process_mode = Node.PROCESS_MODE_INHERIT
	if announce:
		phase_changed.emit(word, phase)


func _enter_shielded() -> void:
	phase = Phase.SHIELDED
	word.release(Word.ReleaseReason.DISAMBIGUATED)
	word.shielded = true
	_gun.process_mode = Node.PROCESS_MODE_DISABLED
	word.set("hold", false)
	# The next word is already chosen; while shielded it shows as alien script of
	# the same length, at the size it will have.
	cycle += 1
	var next := word_for(cycle)
	word.retext(next, font_size_for(cycle), false)
	word.label.visible = false
	_script.glyph_height = word.text_height()
	_script.set_count(next.length())
	_script.visible = true
	word.override_size = _script.line_size()
	word.refit()
	_show_shield(shield_frame_for(cycle - 1))
	phase_changed.emit(word, phase)


func _show_shield(frame: int) -> void:
	_shield.texture = load("res://assets/gfx/shield/shield_%d.png" % frame)
	var size := word.rect().size
	var tex := _shield.texture.get_size()
	_shield.scale = Vector2(size.x * 1.45 / tex.x, maxf(size.y * 2.6, size.x * 0.45) / tex.y)
	_shield.modulate = Color(1, 1, 1, 0)
	_shield.visible = true
	var t := word.create_tween()
	t.tween_property(_shield, "modulate:a", 1.0, 0.25)


## Every minion is dead: the shield fractures, the script resolves, a new word.
func _break_shield() -> void:
	if phase != Phase.SHIELDED:
		return
	var fx := _shield.duplicate() as Sprite2D
	word.add_child(fx)
	var t := word.create_tween()
	t.tween_property(fx, "scale", fx.scale * 1.5, 0.35)
	t.parallel().tween_property(fx, "modulate", Color(1.6, 1.6, 1.6, 0.0), 0.35)
	t.tween_callback(fx.queue_free)
	for i in 5:
		ImpactSmoke.spawn(word.get_parent(), word.global_position + Vector2(_rng.randf_range(-1, 1) * word.rect().size.x * 0.5, _rng.randf_range(-30, 30)))
	word.get_tree().call_group("level_camera", "shake", 0.35, 10.0)
	_enter_vulnerable()
	word.play_spawn_animation()


func _spawn_minions(i: int) -> void:
	var spawner := word.get_tree().get_first_node_in_group("word_spawner")
	if spawner == null:
		_break_shield.call_deferred()
		return
	var placed: Array = []
	var list := minion_list(i)
	var n := list.size()
	var player := FlowField.prey_for(word)
	var away := Vector2.DOWN
	if player:
		away = (word.global_position - player.global_position).normalized()
	for k in n:
		# Fan out around the boss, more of the brood on the far side from the player.
		var a := lerpf(-PI * 0.8, PI * 0.8, (k + 0.5) / float(n)) + _rng.randf_range(-0.15, 0.15)
		var dir := away.rotated(a)
		var spec := WordTypes.resolve(list[k])
		var m: Word = spawner.spawn_typed(word.global_position, spec, {"group": word.group})
		var reach := Vector2(word.rect().size.x * 0.5 + m.body_width() * 0.5 + 8.0, word.rect().size.y * 0.5 + 40.0)
		var spot := word.global_position + Vector2(dir.x * reach.x, dir.y * reach.y)
		if spawner.has_method("_is_free") and not spawner._is_free(word, spot, m.body_width(), 40.0):
			spot = word.global_position + Vector2(0.0, reach.y * signf(dir.y if dir.y != 0.0 else 1.0))
		var mhalf := Vector2(m.body_width() * 0.5 + 4.0, 28.0)
		spot = _floor_spot(spot, mhalf, placed)
		placed.append(Rect2(spot - mhalf, mhalf * 2.0))
		m.global_position = spot
		m.home = spot
		m.launch(_launch_dir(spot, dir, player), MINION_LAUNCH)
		minions.append(m)
		m.tree_exiting.connect(_on_minion_gone.bind(m))
	_speak(i, spawner, player, placed)
	word.get_tree().call_group("level_camera", "shake", 0.3, 6.0)


## The sentence for cycle `i`, if any: its words in a row between the boss and the
## player, reading left to right, slow, part of the brood like any minion.
func _speak(i: int, spawner: Node, player: Node2D, placed: Array) -> void:
	if i >= speech.size() or speech[i].strip_edges().is_empty():
		return
	var texts := speech[i].strip_edges().to_lower().split("_", false)
	var spec := WordTypes.resolve("grunt")
	spec["speed"] = "slow"
	var ws: Array[Word] = []
	var total := 0.0
	for t in texts:
		var w: Word = spawner.spawn_typed(word.global_position, spec, {"group": word.group, "word": t})
		ws.append(w)
		total += w.body_width() + 24.0
	var toward := Vector2.DOWN
	if player:
		toward = (player.global_position - word.global_position).normalized()
	var centre := word.global_position + toward * (word.rect().size.y * 0.5 + 110.0)
	var x := centre.x - total * 0.5
	for w in ws:
		var half := w.body_width() * 0.5
		var whalf := Vector2(half + 4.0, 28.0)
		var spot := _floor_spot(Vector2(x + half, centre.y), whalf, placed)
		placed.append(Rect2(spot - whalf, whalf * 2.0))
		w.global_position = spot
		w.home = spot
		x += w.body_width() + 24.0
		minions.append(w)
		w.tree_exiting.connect(_on_minion_gone.bind(w))


## A spot on the floor for a minion: `spot` when it is on walkable floor that the boss
## can see, else the nearest such cell within six cells, else the boss's own position.
## A boss against a wall would otherwise launch part of its brood into the void beyond
## it, where nobody can reach or see it and the shield never breaks.
func _floor_spot(spot: Vector2, half: Vector2, placed: Array = []) -> Vector2:
	var field := FlowField.find(word)
	if field == null or field.walkable.is_empty():
		return spot
	var from := word.global_position
	var body := word.rect().grow_individual(half.x, half.y, half.x, half.y)
	var fits := func(p: Vector2) -> bool:
		if not field.walkable.has(FlowField.cell_of(p)) or body.has_point(p) or not field.has_line_of_sight(from, p):
			return false
		# Both ends of the word on the floor, and clear of the brood already placed.
		if not field.walkable.has(FlowField.cell_of(p + Vector2(half.x - 4.0, 0))) or not field.walkable.has(FlowField.cell_of(p - Vector2(half.x - 4.0, 0))):
			return false
		var r := Rect2(p - half, half * 2.0)
		for q in placed:
			if r.intersects(q):
				return false
		return true
	if fits.call(spot):
		return spot
	var c := FlowField.cell_of(spot)
	var best := from
	var best_d := INF
	for r in range(1, 9):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var p := (Vector2(c + Vector2i(dx, dy)) + Vector2.ONE * 0.5) * FlowField.CELL
				var d := p.distance_to(spot)
				if d < best_d and fits.call(p):
					best_d = d
					best = p
		if best_d < INF:
			break
	return best


## The launch direction for a minion at `spot`: `dir`, unless that throws it into a
## wall, then straight back, then toward the player.
func _launch_dir(spot: Vector2, dir: Vector2, player: Node2D) -> Vector2:
	var field := FlowField.find(word)
	if field == null or field.walkable.is_empty():
		return dir
	var options := [dir, -dir]
	if player:
		options.append((player.global_position - spot).normalized())
	for d in options:
		var ok := true
		for k in [1.0, 2.0]:
			if not field.walkable.has(FlowField.cell_of(spot + d * FlowField.CELL * k)):
				ok = false
		if ok:
			return d
	return Vector2.ZERO


## Minion types for cycle `i`: from the `minions` plan, else a schedule that grows
## from a handful of grunts to mini bosses and shooters (GDD 5.9: mini bosses,
## shooter words, ordinary words).
func minion_list(i: int) -> Array[String]:
	var out: Array[String] = []
	if i < minion_plan.size() and not minion_plan[i].strip_edges().is_empty():
		for part in minion_plan[i].split("+", false):
			var bits := part.strip_edges().split("*")
			var n := int(bits[1]) if bits.size() > 1 else 1
			for k in n:
				out.append(bits[0])
		return out
	var grunts := 3 + i
	for k in grunts:
		out.append("fast_short" if k % 2 else "grunt")
	if i >= 1:
		out.append("shooter")
	if i >= 3:
		out.append("shooter")
	if i >= 2:
		out.append("miniboss")
	if i >= 4:
		out.append("miniboss")
	return out


func _on_minion_gone(m: Node) -> void:
	minions.erase(m)


## Everything it spawned is dead: its minions and their own brood (a mini boss
## minion's offspring carry the boss's group too). Letters in flight do not count.
func brood_alive() -> bool:
	if not minions.is_empty():
		return true
	for w in word.get_tree().get_nodes_in_group("words"):
		if w == word or not is_instance_valid(w) or w.is_queued_for_deletion() or w.get("_dying"):
			continue
		if w.get("group") == word.group and w.get("kind") != "letter" and w.get("kind") != "boss":
			return true
	return false


# --- fleeing (GDD 9.6: beaten back from the console, it runs) ---------------------

func _flee() -> void:
	phase = Phase.FLEEING
	word.release(Word.ReleaseReason.DISAMBIGUATED)
	word.shielded = true
	_gun.process_mode = Node.PROCESS_MODE_DISABLED
	word.label.visible = false
	_script.glyph_height = word.text_height() * 0.7
	_script.set_count(maxi(word.original.length() - 2, 3))
	_script.visible = true
	word.override_size = _script.line_size()
	word.refit()
	_show_shield(shield_frame_for(cycle))
	word.collision_layer = 0
	word.collision_mask = 0
	word.hurtbox.set_deferred("monitoring", false)
	_flee_target = _find_flee_target()
	phase_changed.emit(word, phase)


func _find_flee_target() -> Vector2:
	if flee_group > 0:
		var room_name := word.group.get_slice(".", 0)
		for room in word.get_tree().get_nodes_in_group("rooms"):
			if room.name == room_name and room.has_method("spawn_points"):
				var pts: Array = room.spawn_points(flee_group)
				if not pts.is_empty():
					return (pts[0] as Node2D).global_position
	var player := FlowField.prey_for(word)
	var away := (word.global_position - player.global_position).normalized() if player else Vector2.UP
	return word.global_position + away * 1400.0


var _brood_check := 0.0
var _clear_for := 0.0
## Minion -> seconds it has spent off the walkable floor.
var _lost := {}


## A minion that has been off the floor for two seconds (pushed or launched into the
## void, out of reach and out of sight) dies, so it cannot hold the shield up forever.
func _cull_lost_brood() -> void:
	var field := FlowField.find(word)
	if field == null or field.walkable.is_empty():
		return
	for m in minions.duplicate():
		if not is_instance_valid(m) or m.is_queued_for_deletion():
			continue
		if field.walkable.has(FlowField.cell_of(m.global_position)):
			_lost.erase(m)
			continue
		_lost[m] = float(_lost.get(m, 0.0)) + 0.2
		if _lost[m] >= 2.0:
			_lost.erase(m)
			m.die(null)


func _physics_process(delta: float) -> void:
	if word == null:
		return
	if phase == Phase.SHIELDED:
		_brood_check -= delta
		if _brood_check <= 0.0:
			_brood_check = 0.2
			_cull_lost_brood()
			_clear_for = _clear_for + 0.2 if not brood_alive() else 0.0
			if _clear_for >= 0.6:
				_clear_for = 0.0
				_break_shield()
		return
	if phase != Phase.FLEEING:
		return
	word.global_position = word.global_position.move_toward(_flee_target, 300.0 * delta)
	if word.global_position.distance_to(_flee_target) < 2.0 or not word.is_on_screen():
		phase = Phase.DEAD
		var key := word.group
		var t := word.create_tween()
		t.tween_property(word, "modulate:a", 0.0, 0.3)
		t.tween_callback(func():
			word.get_tree().call_group("encounter_director", "fire_event", "fled:%s" % key)
			word.queue_free())


# --- movement (the word's mover) -------------------------------------------------

## Hold the ground between home (what it guards) and the player: it never chases,
## it bars the way, drifting with a slow bob (the prototype's boss barely moved).
func desired_velocity(w: CharacterBody2D, delta: float) -> Vector2:
	if phase == Phase.FLEEING or phase == Phase.DEAD:
		return Vector2.ZERO
	_bob += delta
	var player := FlowField.prey_for(w)
	var home: Vector2 = w.get("home")
	var target := home
	if leash <= 0.0:
		# leash=0: it holds a doorway. It rests on the floor of its home cell (the wall
		# below the gap it guards) with no vertical bob, so there is no slot under it.
		var size: Vector2 = w.get("_size")
		var floor_y := (floorf(home.y / 64.0) + 1.0) * 64.0
		target = Vector2(home.x + sin(_bob * 0.7) * 8.0, floor_y - size.y * 0.5 - 1.0)
	else:
		if player:
			target = home + (player.global_position - home).limit_length(leash)
		target += Vector2(sin(_bob * 0.7) * 40.0, sin(_bob * 1.1) * 18.0)
	var to := target - w.global_position
	if to.length() < 6.0:
		return Vector2.ZERO
	var spd: float = w.get("speed") * (1.6 if phase == Phase.SHIELDED else 1.0)
	return to.normalized() * minf(spd, to.length() * 3.0)
