extends SceneTree
## Headless test of the NPC companion on tests/shooting_test.tscn (static words,
## a wall, no encounter director): fights in place, never misfires, human cadence,
## rescue by proximity, follow distances, player precedence on words, damage
## without a contact bite, death.
## godot --headless --path . --script res://tools/test_npc.gd
## (No compile-time references to game classes; see test_shooting.gd.)

var _scene: Node
var _player: Node2D
var _npc: Node2D
var _steps: Array[Dictionary] = []
var _i := 0
var _frames := 0
var _failures := 0
var _gs: Node
var _fire_frames: Array[int] = []
var _misfires := 0
var _total := 0
var _start_pos := Vector2.ZERO
var _min_d := INF
var _arrived := false
var _hp_at_5 := -1.0
var _first_target := ""


func _initialize() -> void:
	_gs = root.get_node("GameState")
	root.get_node("GameFlow").transitions_enabled = false
	_scene = (load("res://tests/shooting_test.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	_player = _scene.get_node("Player")
	_npc = (load("res://npcs/Npc.tscn") as PackedScene).instantiate()
	_npc.name = "Npc1"
	_npc.position = Vector2(1500, 300)
	_scene.add_child(_npc)
	# Node lookups, not @onready fields: _ready has not run yet during _initialize.
	var sh := _npc.get_node("Muzzle/Shooter")
	sh.fired.connect(func(w, _l, _b):
		_fire_frames.append(_total)
		if _first_target.is_empty():
			_first_target = String(w.original))
	sh.misfired.connect(func(_l): _misfires += 1)
	_build_steps()


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: %s" % msg)


func _step(name: String, action: Callable, until: Callable, timeout := 120) -> void:
	_steps.append({"name": name, "action": action, "until": until, "timeout": timeout, "started": false})


func _words() -> Array:
	return _scene.get_tree().get_nodes_in_group("words").filter(func(w): return is_instance_valid(w) and not w.is_queued_for_deletion())


func _spawn(text: String, pos: Vector2) -> Node:
	var w: Node = (load("res://words/Word.tscn") as PackedScene).instantiate()
	_scene.add_child(w)
	w.global_position = pos
	w.setup(text, 0.0)
	return w


func _move_player(pos: Vector2) -> void:
	_player.global_position = pos
	var cam := _scene.get_node_or_null("Camera2D") as Node2D
	if cam:
		cam.global_position = pos


func _physics_process(_delta: float) -> bool:
	_total += 1
	if _i >= _steps.size():
		if _failures == 0:
			print("npc test OK (%d steps)" % _steps.size())
			quit(0)
		else:
			push_error("npc test: %d failures" % _failures)
			quit(1)
		return false
	var s := _steps[_i]
	if not s.started:
		s.started = true
		_frames = 0
		if s.action.is_valid():
			s.action.call()
	_frames += 1
	if s.until.call():
		print("  ok  %s (%d frames)" % [s.name, _frames])
		_i += 1
	elif _frames > s.timeout:
		_failures += 1
		push_error("FAIL: %s timed out after %d frames" % [s.name, _frames])
		_i += 1
	return false


func _build_steps() -> void:
	_step("waiting: far from the player it stays put and types at the nearest word", func():
			_start_pos = _npc.global_position
			for w in _words():
				w.queue_free()
			_spawn("ape", Vector2(1000, 400))
			_spawn("cat", Vector2(1200, 640))
			_spawn("dog", Vector2(1700, 700))
			_spawn("emu", Vector2(1600, 520)),
		func():
			if _fire_frames.size() < 3:
				return false
			_expect(not _npc.rescued, "not rescued while the player is far")
			_expect(_npc.global_position.distance_to(_start_pos) < 3.0, "did not move while waiting")
			_expect(_gs.letters == 0, "NPC letters do not count for the player (%d)" % _gs.letters)
			_expect(_first_target == "emu", "typed at the nearest word first (got %s)" % _first_target)
			return true, 240)

	_step("cadence: at least 0.2 s between letters, never a misfire", Callable(),
		func():
			if _fire_frames.size() < 10:
				return false
			var min_gap := 9999
			for k in range(1, _fire_frames.size()):
				min_gap = mini(min_gap, _fire_frames[k] - _fire_frames[k - 1])
			_expect(min_gap >= 12, "min gap between keystrokes %d frames" % min_gap)
			_expect(_misfires == 0, "no misfires (%d)" % _misfires)
			return true, 900)

	_step("sight: a word behind the wall is not a target", func():
			for w in _words():
				w.queue_free()
			_npc.target = null
			_npc.global_position = Vector2(400, 900)   # the test wall stands at (1300, 900)
			_move_player(Vector2(1800, 1500))          # far away (no rescue yet), word still on screen
			_spawn("zoo", Vector2(1600, 900))
			_fire_frames.clear(),
		func():
			if _frames < 90:
				return false
			_expect(_npc.target == null, "no target through the wall")
			_expect(_fire_frames.is_empty(), "no shots fired at it")
			_npc.global_position = Vector2(1500, 300)
			return true, 100)

	_step("precedence: the NPC never takes the player's word", func():
			for w in _words():
				w.queue_free()
			_npc.target = null
			_spawn("box", Vector2(1300, 300))
			_spawn("fin", Vector2(1450, 500))
			_move_player(Vector2(700, 540)),  # both words stay on screen (off-screen words release)
		func():
			if _frames == 2:
				# The player claims "fin" (nearest to the NPC) first; a frame late so the camera has moved.
				_expect(_player.get_node("Muzzle/Shooter").type_letter("f"), "player fires at fin")
			if _frames < 3 or _npc.target == null:
				return false
			_expect(String(_npc.target.original) == "box", "NPC took the free word, not the player's (got %s)" % _npc.target.original)
			var fox = _words().filter(func(w): return w.original == "fin")
			if _npc.target.claimed_by == _npc.shooter and not fox.is_empty():
				_expect(_npc.target.label.label_settings.font_color == _npc.shooter.target_color, "NPC's word wears the companion colour")
				_expect(fox[0].label.label_settings.font_color == _player.get_node("Muzzle/Shooter").target_color, "player's word is red")
			return true, 240)

	_step("precedence: the player typing into the NPC's word takes it over", Callable(),
		func():
			var box = _words().filter(func(w): return w.original == "box")
			if box.is_empty() or _frames < 30:
				return false
			var w = box[0]
			if w.display.length() == 3 and _frames < 200:
				return false  # wait until the NPC has landed at least one letter
			var prefix: String = w.display
			var ps = _player.get_node("Muzzle/Shooter")
			ps.release_all(0)  # ESC: drop "fin" first; typing off-target while holding a word is a misfire by rule
			_expect(ps.type_letter(w.peek_next(ps)), "player types into box")
			_expect(w.claimed_by == _player.get_node("Muzzle/Shooter"), "box now belongs to the player")
			_expect(w.display == prefix, "typed prefix kept on steal")
			_expect(not _npc.shooter.targets.has(w), "NPC shooter dropped the word")
			return true, 300)

	_step("rescue: not while a word is still on it, even with the player in sight", func():
			for w in _words():
				w.queue_free()
			_npc.engage_range = 0.0  # do not let it clear the word itself during this check
			_spawn("pin", _npc.global_position + Vector2(90, 0))
			_move_player(_npc.global_position + Vector2(-300, 0)),
		func():
			if _frames < 30:
				return false
			_expect(not _npc.rescued, "besieged NPC is not rescued (player %.0f px away)" % _npc.global_position.distance_to(_player.global_position))
			_expect(_npc.is_besieged(), "reports besieged")
			return true, 40)

	_step("rescue: once the word is gone the follow starts, from across the room", func():
			for w in _words():
				w.queue_free()
			_npc.engage_range = 720.0
			_move_player(_npc.global_position + Vector2(-700, 0)),
		func(): return _npc.rescued, 60)

	_step("follow: catches up to follow_distance and never crowds the player", func():
			_move_player(Vector2(1600, 1400))
			_min_d = INF
			_arrived = false,
		func():
			var d: float = _npc.global_position.distance_to(_player.global_position)
			if d <= _npc.follow_distance + 6.0:
				_arrived = true
			if _arrived:
				_min_d = minf(_min_d, d)
				if _frames > 30 and d <= _npc.follow_distance + 6.0:
					_expect(_min_d >= _npc.min_distance - 6.0, "never closer than min_distance (%.0f)" % _min_d)
					return true
			return false, 600)

	_step("follow: backs off when the player walks onto it", func():
			_move_player(_npc.global_position + Vector2(20, 0)),
		func(): return _npc.global_position.distance_to(_player.global_position) >= _npc.min_distance - 6.0, 240)

	_step("a heart the player takes heals the following crewmate too", func():
			_npc.health = 20.0
			_npc.health_bar.value = 20.0
			_npc.health_bar.visible = true
			_gs.health = 50.0
			var pk: Node2D = (load("res://pickups/Pickup.tscn") as PackedScene).instantiate()
			pk.kind = 0
			pk.amount = 25.0
			pk.position = _player.global_position + Vector2(300, 0)
			_scene.add_child(pk)
			_move_player(pk.position),
		func():
			if _frames < 5:
				return false
			_expect(is_equal_approx(_npc.health, 45.0), "crewmate healed by the heart (%.0f)" % _npc.health)
			_expect(_gs.health > 50.0, "player healed too (%.0f)" % _gs.health)
			return true, 30)

	_step("words chase the nearer of player and crewmate", func():
			for w in _words():
				w.queue_free()
			_npc.engage_range = 0.0
			_move_player(_npc.global_position + Vector2(700, 0))
			var w = _spawn("prey", _npc.global_position + Vector2(200, 0))
			w.speed = 120.0
			w.setup("prey", 120.0),
		func():
			var ws := _words()
			if ws.is_empty():
				return false
			if _frames < 20:
				return false
			var w = ws[0]
			_expect(w.global_position.distance_to(_npc.global_position) < 190.0, "the word moved toward the crewmate, not the far player (%.0f px from it)" % w.global_position.distance_to(_npc.global_position))
			w.queue_free()
			return true, 30)

	_step("a word turns on whoever is shooting it", func():
			for w in _words():
				w.queue_free()
			_move_player(_npc.global_position + Vector2(700, 0))
			var w = _spawn("bite", _npc.global_position + Vector2(200, 0))
			w.setup("bite", 120.0),
		func():
			var ws := _words()
			if ws.is_empty():
				return false
			var w = ws[0]
			if _frames == 2:
				_expect(_player.get_node("Muzzle/Shooter").type_letter("b"), "player shoots the word near the crewmate")
			if _frames < 25:
				return false
			var to_player: float = w.global_position.distance_to(_player.global_position)
			_expect(to_player < 500.0 - 20.0, "the shot word heads for the player, not the crewmate (%.0f px from the player)" % to_player)
			w.queue_free()
			return true, 30)

	_step("damage: continuous contact, no bite; then death", func():
			_npc.health = 3.0  # dies from contact before the word's self-destruct timer
			_npc.speed = 0.0  # pinned, so stepping away from the word does not end the contact
			_npc.engage_range = 0.0  # and not shooting the word off itself
			_move_player(_npc.global_position + Vector2(700, 0))  # the player's body would push the word off
			_hp_at_5 = -1.0
			_spawn("hurt", _npc.global_position),
		func():
			if _frames == 5 and is_instance_valid(_npc):
				_hp_at_5 = _npc.health
				_expect(_hp_at_5 > 2.0 and _hp_at_5 < 3.0, "contact drains gradually, no bite (health %.2f after 5 frames)" % _hp_at_5)
				_expect(_npc.health_bar.visible, "health bar shown when hurt")
			if not is_instance_valid(_npc):
				return true
			if not _npc.alive:
				_expect(_npc.collision_layer == 0, "dead NPC no longer collides")
			return not _npc.alive and _frames > 40, 400)
