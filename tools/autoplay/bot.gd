extends Node
## Automated player for playtesting (tools/autoplay.gd runs it). It plays like a person
## at a given typing speed and accuracy, through the real controls:
##  - letters are real key events, at `wpm` with some jitter, a pause before each new
##    word and a wrong key now and then (a misfire, as the game punishes it);
##  - it types at the nearest awake word on screen, incoming letters first, and leaves
##    sleeping, dormant, shielded and emerging words alone;
##  - it walks with the movement actions along a path to the exit airlock, stopping to
##    open each shut door on the way at that door's console (typing the code like any
##    player), and waits at a door that opens on an event (a locked console, Level 12's
##    airlock) while it fights;
##  - like a person with two hands, it either walks or types: it stands to fight while
##    any awake word is on screen and close, and after standing a long time with words
##    still coming it pushes on for a moment, as a player gives up on clearing a flood;
##  - it throws a grenade when badly hurt and crowded.
## It never reads anything a player could not see except the word's next letter, which
## is on screen, and the console code, which the console shows.
##
## `style` picks how it plays (tools/playtest.gd runs them side by side):
##  - normal: as above.
##  - pacifist: never types at a word, not even a letter fired at it. It walks round
##    awake words, steps away from any that get close and types only door consoles.
##    It should never finish a level.
##  - lazy: walks round words like the pacifist and types one only when it has to: a
##    word about to touch it, or a letter fired at it. It should never finish a level.
##  - aggressive: types every awake word it can see, near or far, and stands its ground
##    until the screen is clear; it only gives up on a flood after a long stand.

const CELL := 64.0
const LETTERS := "abcdefghijklmnopqrstuvwxyz"

## Typing speed in words per minute (five characters a word).
@export var wpm := 45.0
## Chance that a keystroke is the right key.
@export var accuracy := 0.96
## Seconds before the first letter of a new word (finding it, choosing it).
@export var reaction := 0.45
## Awake words closer than this make it stop and fight.
@export var fight_radius := 6.5 * CELL
## After standing this long with words still on screen, walk on for `push_time`.
@export var push_after := 9.0
@export var push_time := 1.6
## Step back from a word closer than this (a person backs off rather than be touched).
@export var retreat_radius := 1.6 * CELL
@export var retreat_time := 0.35
## Grenade when health is under this fraction and this many words are close.
@export var grenade_health := 0.35
@export var grenade_crowd := 3
@export var seed := 1
## normal, pacifist, lazy or aggressive (see above).
@export var style := "normal"
## Lazy: a word this close is a threat it has to type.
@export var lazy_radius := 2.2 * CELL
## Print a line every second: where it is, health, what is close, what it is doing.
@export var trace := false
var _trace_clock := 0.0

var player: Node2D
var level: Node
var field: Node
var rng := RandomNumberGenerator.new()
var _gs: Node

## Report counters.
var grenades_thrown := 0
var pushes := 0
var max_close := 0
var stand_time_total := 0.0
var note := ""  # why it is waiting, for the report
## Damage taken in each room (by the director's enter events), for the report.
var room_damage := {}
## Kinds of word and movers seen in the level (miniboss, shooter, boss, guard, ...).
var seen := {}
var _seen_clock := 0.0
var _room := "start"
var _hp := -1.0

var _key_clock := 0.0
var _target: Node = null
var _release_queue: Array[InputEventKey] = []
var _path: Array[Vector2i] = []
var _replan := 0.0
var _goal := Vector2.INF
var _hold := false  # at the goal but waiting (a locked console, an event door)
## The way to the airlock is open, or only its own console is left: run for it.
var _endgame := false
var _dash := false
## Awake words within twelve cells when the airlock sealed: how hot the ending was.
var left_at_seal := -1
var _stand := 0.0
var _push_left := 0.0
var _last_pos := Vector2.ZERO
var _stuck := 0.0
var _unstick := Vector2.ZERO
var _unstick_left := 0.0
var _moving := {}
var _retreat_left := 0.0
var _retreat := Vector2.ZERO
var retreats := 0
var _no_retreat := 0.0
var _esc_clock := 0.0
var escapes := 0
var _retreat_from := -1.0


func _ready() -> void:
	rng.seed = seed
	if style == "aggressive":
		fight_radius = 40.0 * CELL  # anything on screen
		push_after = 30.0
	_gs = get_node("/root/GameState")
	process_physics_priority = -10  # decide before the player moves


func setup(lvl: Node) -> void:
	level = lvl
	player = lvl.get_node("Player")
	field = lvl.get_node_or_null("FlowField")
	_last_pos = player.global_position
	var doors := lvl.get_node_or_null("Doors")
	if doors:
		for a in doors.get_children():
			if a is Area2D and a.has_signal("sealed"):
				a.sealed.connect(func():
					var n := 0
					for w in get_tree().get_nodes_in_group("words"):
						if _awake(w) and (w as Node2D).global_position.distance_to(player.global_position) < 12.0 * CELL:
							n += 1
					left_at_seal = n)
	var director := lvl.get_node_or_null("EncounterDirector")
	if director:
		director.event_fired.connect(func(e: String): if e.begins_with("enter:"): _room = e.substr(6))


func _physics_process(delta: float) -> void:
	for ev in _release_queue:
		Input.parse_input_event(ev)
	_release_queue.clear()
	if player == null or not is_instance_valid(player):
		return
	if _hp >= 0.0 and _gs.health < _hp:
		room_damage[_room] = snappedf(float(room_damage.get(_room, 0.0)) + _hp - _gs.health, 0.1)
	_hp = _gs.health
	_seen_clock -= delta
	if _seen_clock <= 0.0:
		_seen_clock = 1.0
		for w in get_tree().get_nodes_in_group("words"):
			if not is_instance_valid(w):
				continue
			seen[str(w.get("kind"))] = true
			var mv = w.get("mover")
			if mv != null and mv.get_script() != null:
				seen[str(mv.get_script().resource_path).get_file().get_basename()] = true
	if field == null:
		field = level.get_node_or_null("FlowField")
	_replan -= delta
	if _replan <= 0.0:
		_replan = 0.4
		_plan()
	var panel: Node = player.get("_panel")
	var close := _close_words()
	max_close = maxi(max_close, close.size())
	_maybe_grenade(close)
	var fighting := panel == null and (not close.is_empty() or _typing_in_progress())
	if _avoider():
		# Pacifist and lazy players walk on; the lazy one stops only for a threat.
		fighting = panel == null and style == "lazy" and (not _threats(close).is_empty() or _typing_in_progress())
	if _dash and _nearest(close) > 1.2 * CELL:
		fighting = false  # the airlock is open: run for it
	var walk := Vector2.ZERO
	if panel != null:
		_stand = 0.0
	elif fighting and _push_left <= 0.0:
		_stand += delta
		stand_time_total += delta
		var wait := push_after * (0.5 if _endgame else 1.0)
		var room := (1.6 if _endgame else 3.0) * CELL
		if _stand > wait and not _hold and _nearest(close) > room:
			_push_left = push_time
			_stand = 0.0
			pushes += 1
	_no_retreat -= delta
	if panel == null and _retreat_left <= 0.0 and _no_retreat <= 0.0:
		var nearest := _nearest(close)
		if _retreat_from >= 0.0 and nearest <= _retreat_from + 8.0:
			# Backing off did not open a gap (pinned, or words on both sides): stand and type.
			_no_retreat = 1.5
			_retreat_from = -1.0
		else:
			_retreat_from = -1.0
			var away := _away(close)
			if away != Vector2.ZERO:
				_retreat = away
				_retreat_left = retreat_time
				_retreat_from = nearest
				retreats += 1
	if _retreat_left > 0.0 and panel == null:
		_retreat_left -= delta
		walk = _retreat
	elif _push_left > 0.0:
		_push_left -= delta
		walk = _walk_dir()
	elif not fighting and panel == null:
		_stand = 0.0
		walk = _walk_dir()
	_steer(walk, delta)
	if trace:
		_trace_clock -= delta
		if _trace_clock <= 0.0:
			_trace_clock = 1.0
			var nd := INF
			for w in close:
				nd = minf(nd, (w as Node2D).global_position.distance_to(player.global_position) / CELL)
			print("t hp=%d pos=%s close=%d near=%.1f mode=%s target=%s goal=%s %s" % [_gs.health, str(_cell(player.global_position)), close.size(), nd,
				"panel" if panel else ("push" if _push_left > 0.0 else ("fight" if fighting else "walk")),
				str(_target.get("display")) if is_instance_valid(_target) else "-", str(_cell(_goal)) if _goal != Vector2.INF else "-", note])
			for w in get_tree().get_nodes_in_group("words"):
				var bb: Node = w.get("boss_brain")
				if bb != null:
					var ms := []
					for m in bb.get("minions"):
						if is_instance_valid(m):
							ms.append("%s@%s%s" % [m.get("display"), str(_cell((m as Node2D).global_position)), "" if m.is_on_screen() else "(off)"])
					print("   boss %s phase=%d at %s minions=%s brood=%s" % [w.get("original"), int(bb.get("phase")), str(_cell((w as Node2D).global_position)), str(ms), str(bb.brood_alive())])
				var dw: float = (w as Node2D).global_position.distance_to(player.global_position) / CELL
				if dw < 3.0:
					print("   w %s kind=%s d=%.1f sleep=%s dorm=%s emerg=%s shield=%s screen=%s" % [w.get("display"), w.get("kind"), dw, w.get("sleeping"), w.get("dormant"), w.get("emerging"), w.get("shielded"), w.is_on_screen()])
	# Typing: one hand at a time, so only when standing.
	if walk == Vector2.ZERO:
		_type(delta, panel)
	else:
		_key_clock = minf(_key_clock, 0.0)


# --- typing -------------------------------------------------------------------

func _interval() -> float:
	return 60.0 / (wpm * 5.0) * rng.randf_range(0.7, 1.3)


func _type(delta: float, panel: Node) -> void:
	_key_clock -= delta
	_esc_clock -= delta
	if _key_clock > 0.0:
		return
	var letter := ""
	if panel != null:
		if not panel.get("accepting"):
			return
		var code: String = panel.get("code")
		var typed: String = panel.get("typed")
		if not code.begins_with(typed) or typed.length() >= code.length():
			return
		letter = code[typed.length()]
	else:
		if style == "pacifist":
			return
		var shooter: Node = player.get("shooter")
		var incoming := _incoming_letter(shooter)
		if incoming != null:
			# A letter on its way in: answer it at once, without dropping the word in
			# progress (the game lets one key do both).
			letter = incoming.peek_next(shooter)
			if rng.randf() > accuracy:
				letter = LETTERS[rng.randi() % LETTERS.length()]
			_press(letter)
			_key_clock = _interval()
			return
		var current := _current_word(shooter)
		if false and current != null and _esc_clock <= 0.0 and current.get("kind") == "miniboss" and current.remaining().length() >= 3:
			# Part-way through a long word (a mini boss shedding words) with something
			# about to touch: let it go (ESC) and deal with what is close.
			for w in _close_words():
				if w != current and _awake(w) and _dist(w) < 1.8 * CELL and not w.peek_next(shooter).is_empty():
					_press_esc()
					_esc_clock = 1.5
					_key_clock = reaction * 0.5
					return
		if current == null:
			var w := _choose(shooter)
			if w == null:
				return
			if w != _target:
				_target = w
				_key_clock = reaction * rng.randf_range(0.7, 1.4)
				return
			letter = w.peek_next(shooter)
		else:
			_target = current
			letter = current.peek_next(shooter)
	if letter.is_empty():
		return
	if rng.randf() > accuracy:
		var wrong := letter
		while wrong == letter:
			wrong = LETTERS[rng.randi() % LETTERS.length()]
		letter = wrong
	_press(letter)
	_key_clock = _interval()


func _press(letter: String) -> void:
	var code := KEY_A + LETTERS.find(letter)
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.unicode = letter.unicode_at(0)
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	_release_queue.append(up)


## The nearest letter fired at the player that is close enough to matter.
func _incoming_letter(shooter: Node) -> Node:
	var best: Node = null
	var best_d := 4.5 * CELL
	for w in get_tree().get_nodes_in_group("words"):
		if is_instance_valid(w) and w.get("kind") == "letter" and not w.peek_next(shooter).is_empty():
			var d := _dist(w)
			if d < best_d:
				best_d = d
				best = w
	return best


func _press_esc() -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.physical_keycode = KEY_ESCAPE
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	_release_queue.append(up)
	escapes += 1


func _typing_in_progress() -> bool:
	return _current_word(player.get("shooter")) != null


## The word the player's gun is part-way through, if any.
func _current_word(shooter: Node) -> Node:
	for w in shooter.get("targets"):
		if is_instance_valid(w) and not w.remaining().is_empty() and not w.peek_next(shooter).is_empty():
			return w
	return null


func _awake(w: Node) -> bool:
	return is_instance_valid(w) and not w.is_queued_for_deletion() and not w.get("sleeping") \
		and not w.get("dormant") and not w.get("emerging") and not w.get("shielded") and not w.get("_dying")


## Next word to start: incoming letters first, then the nearest awake word on screen.
## The lazy player starts only a word that is about to touch it.
func _choose(shooter: Node) -> Node:
	var best: Node = null
	var best_score := INF
	for w in get_tree().get_nodes_in_group("words"):
		if not _awake(w) or w.peek_next(shooter).is_empty():
			continue
		if style == "lazy" and _dist(w) > lazy_radius:
			continue
		if style == "aggressive" and not w.is_on_screen():
			continue
		var d: float = (w as Node2D).global_position.distance_to(player.global_position)
		if w.get("kind") == "letter":
			d *= 0.3
		if d < best_score:
			best_score = d
			best = w
	return best


## Distance from the player to the nearest edge of a word's body (a boss is large).
func _dist(w: Node) -> float:
	var r: Rect2 = w.rect()
	var p := player.global_position
	var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
	return p.distance_to(q)


## Words close enough to stop for: awake ones to fight, and shielded or emerging ones
## too, which cannot be typed yet but should not be walked into.
func _close_words() -> Array:
	var out := []
	for w in get_tree().get_nodes_in_group("words"):
		if not is_instance_valid(w) or w.is_queued_for_deletion() or w.get("sleeping") or w.get("dormant") or w.get("_dying"):
			continue
		if w.is_on_screen() and _dist(w) < fight_radius:
			out.append(w)
	return out


## Pacifist and lazy players walk round words instead of fighting them.
func _avoider() -> bool:
	return style == "pacifist" or style == "lazy"


## Awake words close enough that the lazy player has to deal with them.
func _threats(close: Array) -> Array:
	var out := []
	for w in close:
		if _awake(w) and _dist(w) <= lazy_radius:
			out.append(w)
	return out


func _nearest(ws: Array) -> float:
	var n := INF
	for w in ws:
		n = minf(n, _dist(w))
	return n


## Direction to back away in when a word is about to touch, or zero.
func _away(close: Array) -> Vector2:
	var push := Vector2.ZERO
	var pos := player.global_position
	for w in close:
		var v: Vector2 = pos - (w as Node2D).global_position
		var d := _dist(w)
		if d < retreat_radius:
			push += v.normalized() / maxf(d, 8.0)
	if push == Vector2.ZERO:
		return Vector2.ZERO
	var dir := push.normalized()
	for turn in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8]:
		var d2 := dir.rotated(turn)
		if field == null or field.has_line_of_sight(pos, pos + d2 * CELL * 1.5, 44.0):
			return d2
	return Vector2.ZERO


func _maybe_grenade(close: Array) -> void:
	if style == "pacifist":
		return
	if _gs.grenades <= 0 or _gs.health > _gs.max_health * grenade_health:
		return
	var n := 0
	for w in close:
		if _dist(w) < 3.5 * CELL:
			n += 1
	if n >= grenade_crowd and player.call("use_grenade"):
		grenades_thrown += 1


# --- walking ------------------------------------------------------------------

func _steer(dir: Vector2, delta: float) -> void:
	if dir != Vector2.ZERO:
		var moved := player.global_position.distance_to(_last_pos)
		if moved < 40.0 * delta:
			_stuck += delta
		else:
			_stuck = 0.0
		if _stuck > 1.2 and _unstick_left <= 0.0:
			_unstick = dir.rotated(rng.randf_range(-2.2, 2.2))
			_unstick_left = 0.4
			_stuck = 0.0
			_replan = 0.0
		if _unstick_left > 0.0:
			_unstick_left -= delta
			dir = _unstick
	_last_pos = player.global_position
	var want := {
		"move_left": maxf(-dir.x, 0.0), "move_right": maxf(dir.x, 0.0),
		"move_up": maxf(-dir.y, 0.0), "move_down": maxf(dir.y, 0.0),
	}
	for a in want:
		if want[a] > 0.05:
			Input.action_press(a, want[a])
			_moving[a] = true
		elif _moving.get(a, false):
			Input.action_release(a)
			_moving[a] = false


func release_all() -> void:
	for a in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(a)
	_moving.clear()
	for ev in _release_queue:
		Input.parse_input_event(ev)
	_release_queue.clear()


func _walk_dir() -> Vector2:
	if _goal == Vector2.INF:
		return Vector2.ZERO
	var pos := player.global_position
	if _path.is_empty():
		return Vector2.ZERO if _hold or pos.distance_to(_goal) < 24.0 else (_goal - pos).normalized()
	# Drop waypoints already reached, then head for the farthest one in a clear line.
	var c := _cell(pos)
	var at := _path.find(c)
	if at > 0:
		_path = _path.slice(at)
	var aim := _centre(_path[0])
	for i in range(mini(_path.size(), 7) - 1, -1, -1):
		var p := _centre(_path[i])
		if field == null or field.has_line_of_sight(pos, p, 44.0):
			aim = p
			break
	if _path.size() <= 1:
		aim = _goal
	if _hold and pos.distance_to(_goal) < 40.0:
		return Vector2.ZERO
	if pos.distance_to(aim) < 6.0:
		return Vector2.ZERO
	return (aim - pos).normalized()


func _cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))


func _centre(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2.ONE * 0.5) * CELL


## Shut doors: door node -> its cells.
func _shut_doors() -> Dictionary:
	var out := {}
	var doors := level.get_node_or_null("Doors")
	if doors == null or field == null:
		return out
	for d in doors.get_children():
		if d.get("width_tiles") == null or d.get("is_open"):
			continue
		out[d] = field.call("_door_cells", d)
	return out


func _airlock() -> Node:
	var doors := level.get_node_or_null("Doors")
	if doors:
		for a in doors.get_children():
			if a is Area2D:
				return a
	return null


func _panel_for(door: Node) -> Node:
	var panels := level.get_node_or_null("Panels")
	if panels == null:
		return null
	for p in panels.get_children():
		if p.get_node_or_null(p.get("door_path")) == door and p.get("mode") != "close":
			return p
	return null


## Choose where to walk: toward the exit, and on the way to the console of the first
## shut door in the way (and so on, if that console is behind another shut door).
func _plan() -> void:
	if field == null or field.get("walkable").is_empty():
		return
	var airlock := _airlock()
	if airlock == null:
		return
	var near: Node2D = airlock.get_node_or_null(airlock.get("near_door_path"))
	var far: Node2D = airlock.get_node_or_null(airlock.get("far_door_path"))
	var axis: Vector2 = (far.global_position - near.global_position).normalized()
	var start := _cell(player.global_position)
	var goal := far.global_position + axis * CELL * 1.5
	_hold = false
	_endgame = false
	_dash = false
	note = ""
	var shut := _shut_doors()
	var door_at := {}
	for d in shut:
		for c in shut[d]:
			door_at[c] = d
	if far.get("is_open"):
		_set_path(start, goal, door_at)
		_endgame = true
		_dash = true
		return
	if near.get("is_open") and player.global_position.distance_to(near.global_position) < 14.0 * CELL:
		_endgame = true
		_dash = true
	var pk := _wanted_pickup()
	if pk != null:
		# A pickup in plain sight: go and get it, as a player does.
		_path.clear()
		_goal = pk.global_position
		note = "pickup"
		return
	var target := far.global_position
	for _i in 6:
		var path := _bfs(start, _cell(target), door_at)
		if path.is_empty():
			note = "no path"
			_set_path(start, target, door_at)
			return
		var blocker: Node = null
		var before := start
		for c in path:
			if door_at.has(c) and door_at[c] != far:
				blocker = door_at[c]
				break
			before = c
		if blocker == null:
			_path = path
			_goal = target if target != far.global_position else far.global_position - axis * 0.0
			return
		var panel := _panel_for(blocker)
		if blocker == near and player.global_position.distance_to(near.global_position) < 14.0 * CELL:
			_endgame = true
		if panel == null or panel.get("opened") or panel.get("locked"):
			# Wait in front of it and fight: it opens on an event (a boss, a locked console).
			note = "waiting at %s" % blocker.name if panel == null else "waiting for %s" % panel.name
			_hold = true
			var wait := _centre(before)
			if panel != null and not panel.get("opened"):
				# Locked console: stand near it, off its plate, so the unlock is seen.
				wait = panel.global_position + Vector2(0, 2.0 * CELL)
				if not field.get("walkable").has(_cell(wait)):
					wait = panel.global_position + Vector2(0, CELL)
			_set_path(start, wait, door_at)
			_goal = wait
			return
		target = panel.global_position
	note = "plan gave up"


## The nearest pickup in a clear straight line and on screen (a heart only when hurt).
func _wanted_pickup() -> Node2D:
	var holder := level.get_node_or_null("Pickups")
	if holder == null:
		return null
	var pos := player.global_position
	var best: Node2D = null
	var best_d := 9.0 * CELL
	for p in holder.get_children():
		if not is_instance_valid(p) or p.is_queued_for_deletion() or not (p is Area2D):
			continue
		if int(p.get("kind")) == 0 and _gs.health > _gs.max_health * 0.85:
			continue
		var d := pos.distance_to(p.global_position)
		if d < best_d and field.has_line_of_sight(pos, p.global_position, 44.0):
			best_d = d
			best = p
	return best


func _set_path(start: Vector2i, to: Vector2, door_at: Dictionary) -> void:
	_path = _bfs(start, _cell(to), door_at)
	_goal = to


## Shortest 4-way path over the floor (closed doors included, so a plan can see what
## is behind them), preferring cells away from the walls.
func _bfs(start: Vector2i, goal: Vector2i, door_at: Dictionary) -> Array[Vector2i]:
	var walk: Dictionary = field.get("walkable")
	var clear: Dictionary = field.get("clearance")
	# Give sleeping words a wide berth, as a careful player tiptoes round them.
	var quiet := {}
	for w in get_tree().get_nodes_in_group("words"):
		if is_instance_valid(w) and w.get("sleeping"):
			var wc := _cell((w as Node2D).global_position)
			for dy in range(-2, 3):
				for dx in range(-3, 4):
					quiet[wc + Vector2i(dx, dy)] = true
	if _avoider():
		# Route round awake words: the cells near each one cost more, the nearer the dearer.
		for w in get_tree().get_nodes_in_group("words"):
			if _awake(w) and w.is_on_screen():
				var wc := _cell((w as Node2D).global_position)
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						var k := wc + Vector2i(dx, dy)
						if k != start:
							quiet[k] = true
	if not walk.has(goal) and not door_at.has(goal):
		# Aim for a walkable neighbour of the goal (a console stands on a wall cell).
		for d in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i(1, 1), Vector2i(-1, 1)]:
			if walk.has(goal + d):
				goal = goal + d
				break
	# Dijkstra with small integer costs via bucket queue (costs 1..11).
	var dist := {start: 0}
	var prev := {}
	var buckets: Array = [[start]]
	var b := 0
	while b < buckets.size():
		var bucket: Array = buckets[b]
		var i := 0
		while i < bucket.size():
			var c: Vector2i = bucket[i]
			i += 1
			if int(dist[c]) != b:
				continue
			if c == goal:
				var out: Array[Vector2i] = []
				var k := c
				while k != start:
					out.push_front(k)
					k = prev[k]
				return out
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var n: Vector2i = c + d
				if not walk.has(n) and not door_at.has(n):
					continue
				var cost := 1 + (2 if int(clear.get(n, 1)) == 0 and not door_at.has(n) else 0) + (8 if quiet.has(n) else 0)
				var nd := b + cost
				if nd < int(dist.get(n, 1 << 30)):
					dist[n] = nd
					prev[n] = c
					while buckets.size() <= nd:
						buckets.append([])
					buckets[nd].append(n)
		b += 1
	var empty: Array[Vector2i] = []
	return empty
