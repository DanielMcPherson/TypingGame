extends SceneTree
## Headless walk through Level 12 (the core): the approach phrase, the boss guarding the
## locked Detonator and fleeing after two words, the console unlocking, engaging the
## self-destruct (countdown, checkpoint, brood), a retry from the checkpoint, the boss's
## return in the Shuttle Bay (smaller, three words, "silence" last), and the countdown
## killing the player at zero.
## godot --headless --path . --script res://tools/test_level12.gd
## (No compile-time references to game classes; see test_shooting.gd.)

const CELL := 64.0
## The level opens on a copy of the previous level's last room, which moved the draft
## right by this many cells (tools/py/opening.py).
const SHIFT := Vector2(66, 0)
const PATH := "res://levels/level12.tscn"

var _scene: Node
var _player: Node2D
var _director: Node
var _shooter: Node
var _steps: Array[Dictionary] = []
var _i := 0
var _frames := 0
var _failures := 0
var _gs: Node
var _flow: Node
var _events: Array[String] = []
var _boss: Node2D
var _boss_words: Array[String] = []
var _boss_sizes: Array[int] = []
var _cp_position := Vector2.ZERO


func _initialize() -> void:
	_gs = root.get_node("GameState")
	_flow = root.get_node("GameFlow")
	_flow.transitions_enabled = false
	_flow.checkpoint = {}
	_load_level()
	_build_steps()


func _load_level() -> void:
	if _scene:
		# Like a scene change: the old level is gone before the new one looks for its rooms.
		root.remove_child(_scene)
		_scene.free()
	_events.clear()
	_scene = (load(PATH) as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_player = _scene.get_node("Player")
	_director = _scene.get_node("EncounterDirector")
	_shooter = _player.get_node("Muzzle/Shooter")
	_director.event_fired.connect(func(e): _events.append(e))


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: %s" % msg)


func _step(name: String, action: Callable, until: Callable, timeout := 120) -> void:
	_steps.append({"name": name, "action": action, "until": until, "timeout": timeout, "started": false})


func _words() -> Array:
	return _scene.get_tree().get_nodes_in_group("words").filter(func(w): return is_instance_valid(w) and not w.is_queued_for_deletion())


func _words_in(key: String) -> Array:
	return _words().filter(func(w): return w.group == key)


func _cell(x: int, y: int) -> Vector2:
	return (Vector2(x + 0.5, y + 0.5) + SHIFT) * CELL


func _move_player(pos: Vector2) -> void:
	_player.global_position = pos
	var cam := _scene.get_node_or_null("LevelCamera") as Node2D
	if cam:
		cam.global_position = pos


func _panel() -> Node:
	return _scene.get_node("Panels/Detonator")


func _sd() -> Node:
	return _scene.get_node_or_null("SelfDestruct")


## Everything but the boss dies; the player never takes contact damage meanwhile.
func _cull(except: Node = null) -> void:
	for w in _words():
		if w != except and w.kind != "boss":
			w.die(null)
	_gs.health = _gs.max_health


## Type the boss's next letter whenever the last bullet has landed and keep the arena
## clear of its brood; true once it has died or fled.
func _fight(group: String, words_wanted: int) -> bool:
	_gs.health = _gs.max_health
	if _boss == null or not is_instance_valid(_boss) or _boss.is_queued_for_deletion():
		var bs := _words_in(group)
		if bs.is_empty():
			return _boss_words.size() >= words_wanted
		_boss = bs[0]
	if _boss.boss_brain == null:  # dying
		return false
	if _boss.boss_brain.phase == _boss.boss_brain.Phase.FLEEING or _boss.boss_brain.phase == _boss.boss_brain.Phase.DEAD:
		return false
	if _boss.shielded:
		_cull()
		return false
	if _boss_words.is_empty() or _boss_words[-1] != _boss.original + str(_boss.boss_brain.cycle):
		_boss_words.append(_boss.original + str(_boss.boss_brain.cycle))
		_boss_sizes.append(_boss.label.label_settings.font_size)
	if _boss.in_flight.is_empty() and not _boss.remaining().is_empty():
		_shooter.type_letter(_boss.remaining()[0])
	return false


func _physics_process(_delta: float) -> bool:
	if _i >= _steps.size():
		_flow.checkpoint = {}
		if _failures == 0:
			print("level12 test OK (%d steps)" % _steps.size())
			quit(0)
		else:
			push_error("level12 test: %d failures" % _failures)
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
	_step("start: the approach spells STOP NO DO NOT, the console is locked, no countdown", Callable(), func():
		if _frames < 10:
			return false
		var ws := _words_in("Approach.1")
		ws.sort_custom(func(a, b): return a.global_position.x < b.global_position.x)
		var texts := ws.map(func(w): return w.original)
		_expect(texts == ["stop", "no", "do", "not"], "phrase reads stop no do not, got %s" % [texts])
		_expect(_panel().locked, "the Detonator is locked while the boss lives")
		_expect(str(_panel().locked_hint) == "Drive it off", "the locked Detonator says what it waits for")
		_expect(_sd() != null and not _sd().running, "the self-destruct is waiting, not running")
		_expect(_words_in("Core.9").is_empty(), "nothing spawns on the flee markers")
		return true, 30)

	_step("Core: the boss waits by the console and says 'hunger'", func():
			for w in _words_in("Approach.1"):
				w.die(null)
			_move_player(_cell(36, 9)),
		func():
			var bs := _words_in("Core.1")
			if bs.is_empty() or bs[0].dormant:
				return false
			_expect(bs[0].kind == "boss", "the Core word is the boss")
			_expect(bs[0].original == "hunger", "its first word is 'hunger', got '%s'" % bs[0].original)
			return true, 90)

	_step("two words and it flees for the membrane; the Detonator unlocks", Callable(), func():
		_fight("Core.1", 2)
		if not _events.has("fled:Core.1"):
			return false
		_expect(_boss_words.size() == 2, "it fled after two words, typed %s" % [_boss_words])
		_expect(_words_in("Core.1").is_empty(), "the boss is gone from the core")
		return not _panel().locked, 2400)

	_step("the Detonator arms the ship: countdown, checkpoint, shaft door open, brood", func():
			_cull()
			_move_player(_panel().global_position + Vector2(-CELL, 0))
			_panel().activate()
			for ch in str(_panel().code):
				_panel().type_letter(ch),
		func():
			if not _events.has("self_destruct"):
				return false
			_expect(_sd().running and _sd().time_left > 235.0, "the countdown runs from 4:00 (%.1f)" % _sd().time_left)
			var cp: Dictionary = _flow.checkpoint
			_expect(cp.get("level", "") == PATH, "the checkpoint is this level")
			_expect((cp.get("events", []) as Array).has("opened:Detonator"), "the checkpoint remembers the console")
			_cp_position = cp.get("position", Vector2.ZERO)
			_expect(_cp_position.distance_to(_player.global_position) < 2.0, "the checkpoint is where the player stood")
			var door = _panel()._door
			_expect(door != null and door.is_open, "the console opened the shaft door")
			_expect(_scene.get_node_or_null("Alarm") != null, "the alarm sounds")
			return true, 120)

	_step("the brood pours out of the core walls", Callable(), func():
		return _words_in("Core.2").size() >= 3, 120)

	_step("retry from the checkpoint: same place, console open, boss and phrase gone, clock full", func():
			_gs.health = 20.0
			_flow.restart_level()  # transitions off: restores the state, the test reloads
			_load_level(),
		func():
			if _frames < 30 or _sd() == null:
				return false
			_expect(_player.global_position.distance_to(_cp_position) < 2.0, "the player is back at the console")
			_expect(_panel().opened, "the Detonator stays opened")
			_expect(_sd().running and _sd().time_left > 235.0, "the countdown restarts at 4:00 (%.1f)" % _sd().time_left)
			_expect(_words_in("Core.1").is_empty(), "the boss does not come back to the core")
			_expect(_words_in("Approach.1").is_empty(), "the approach phrase is not respawned")
			_expect(_gs.health >= _gs.max_health / 3.0 - 0.01, "the health floor holds on retry (%.0f)" % _gs.health)
			return true, 120)

	_step("Shuttle Bay: the boss is back, smaller, starting at its third word", func():
			_cull()
			_boss = null
			_boss_words.clear()
			_move_player(_cell(100, 31)),
		func():
			var bs := _words_in("ShuttleBay.1")
			if bs.is_empty() or bs[0].dormant:
				return false
			_expect(bs[0].original == "everything", "it resumes with 'everything', got '%s'" % bs[0].original)
			_expect(bs[0].label.label_settings.font_size < 104, "it is smaller than in the core (%d)" % bs[0].label.label_settings.font_size)
			return true, 90)

	_step("three more words; the last thing typed is 'silence' and it dies", Callable(), func():
		_fight("ShuttleBay.1", 3)
		if not _words_in("ShuttleBay.1").is_empty() or _boss_words.size() < 3:
			return false
		var plain := _boss_words.map(func(s): return s.rstrip("0123456789"))
		_expect(plain == ["everything", "remember", "silence"], "its words were %s" % [plain])
		_expect(not _events.has("fled:ShuttleBay.1"), "it died rather than fled")
		return true, 3600)

	_step("the boss's last word opens the shuttle airlock: no console to type at", Callable(), func():
		var airlock := _scene.get_node("Doors/Airlock")
		var near := airlock.get_node(airlock.get("near_door_path"))
		return bool(near.get("is_open")), 120)

	_step("at zero the ship goes up and takes the player with it", func():
			_cull()
			_sd().time_left = 0.2,
		func():
			return _gs.health <= 0.0, 180)
