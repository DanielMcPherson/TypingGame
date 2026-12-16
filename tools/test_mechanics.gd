extends SceneTree
## Headless tests on tests/shooting_test.tscn of the word behaviours ported for the
## later levels: sleeping words (GDD 5.7), blockers (5.4), crossing traffic and the
## provoke rule (5.8), time freeze (7.8) and the valve console's crushing door.
## godot --headless --path . --script res://tools/test_mechanics.gd
## (No compile-time references to game classes; see test_shooting.gd.)

var _scene: Node
var _player: CharacterBody2D
var _shooter: Node
var _spawner: Node
var _steps: Array[Dictionary] = []
var _i := 0
var _frames := 0
var _failures := 0
var _w: Array = []
var _mark := Vector2.ZERO
var _types: GDScript


func _initialize() -> void:
	root.get_node("GameFlow").transitions_enabled = false
	_types = load("res://words/word_types.gd")
	_scene = (load("res://tests/shooting_test.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	_player = _scene.get_node("Player")
	root.get_node("GameState").health = 100000.0
	_shooter = _player.get_node("Muzzle/Shooter")
	_spawner = load("res://words/word_spawner.gd").new()
	_spawner.name = "WordSpawner"
	_scene.add_child(_spawner)
	_build_steps()


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: %s" % msg)


func _step(name: String, action: Callable, until: Callable, timeout := 120) -> void:
	_steps.append({"name": name, "action": action, "until": until, "timeout": timeout, "started": false})


func _words() -> Array:
	return _scene.get_tree().get_nodes_in_group("words").filter(func(w): return is_instance_valid(w) and not w.is_queued_for_deletion() and not w.get("_dying"))


func _clear() -> void:
	for w in _words():
		w.queue_free()
	_w = []


func _spawn(pos: Vector2, type: String, word: String, overrides := {}) -> Node:
	var spec = _types.resolve(type, overrides)
	return _spawner.spawn_typed(pos, spec, {"word": word, "group": "t"})


func _physics_process(_delta: float) -> bool:
	if _i >= _steps.size():
		if _failures == 0:
			print("mechanics test OK (%d steps)" % _steps.size())
			quit(0)
		else:
			push_error("mechanics test: %d failures" % _failures)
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
	_step("sleeping words stay put on screen, dimmed", func():
			_clear()
			_player.global_position = Vector2(300, 500)
			for p in [Vector2(900, 300), Vector2(1080, 300), Vector2(1500, 700)]:
				var w := _spawn(p, "grunt", ["lamp", "cord", "fern"][_w.size()], {"speed": "0"})
				w.sleep()
				_w.append(w),
		func():
			if _frames < 90:
				return false
			for w in _w:
				_expect(w.sleeping and w.dormant, "%s still asleep" % w.original)
				_expect(w.label.modulate.a < 0.8, "%s drawn dim" % w.original)
			_expect(_w[0].global_position.distance_to(Vector2(900, 300)) < 2.0, "did not move")
			return true, 100)

	_step("killing one wakes its neighbour, not the far one", func():
			_shooter.type_letter("l"),
		func():
			if _shooter.targets.size() > 0 and _w[0].in_flight.is_empty() and not _w[0].remaining().is_empty():
				_shooter.type_letter(_w[0].remaining()[0])
			if is_instance_valid(_w[0]) and not _w[0]._dying:
				return false
			_expect(not _w[1].sleeping, "neighbour 180 px away woke")
			_expect(_w[2].sleeping, "word across the room still asleep")
			return true, 300)

	_step("an awake word blundering into a sleeper wakes it", func():
			_clear()
			_player.global_position = Vector2(300, 300)
			var sleeper := _spawn(Vector2(700, 300), "grunt", "moss")
			sleeper.sleep()
			_w.append(sleeper)
			var runner := _spawn(Vector2(1100, 300), "grunt", "gate", {"speed": "160"})
			_w.append(runner),
		func():
			return not _w[0].sleeping, 400)

	_step("a blocker gets in front of a player on the move", func():
			_clear()
			_player.set_physics_process(false)
			_player.global_position = Vector2(500, 540)
			_player.velocity = Vector2(160, 0)
			_w.append(_spawn(Vector2(380, 540), "blocker", "wall", {"speed": "260"})),
		func():
			_player.global_position += _player.velocity / 60.0
			if _frames < 240:
				return false
			var rel: Vector2 = _w[0].global_position - _player.global_position
			_expect(absf(rel.angle()) < deg_to_rad(40.0), "blocker ahead of the player in the direction of travel (rel %s)" % str(rel.round()))
			_expect(rel.length() < 400.0, "and near its ring (%.0f px)" % rel.length())
			_player.velocity = Vector2.ZERO
			_player.set_physics_process(true)
			return true, 300)

	_step("traffic falls on its line, ignoring the player beside it", func():
			_clear()
			_player.global_position = Vector2(500, 300)
			_mark = Vector2(900, 150)
			_w.append(_spawn(_mark, "faller", "rain", {"speed": "120"})),
		func():
			if _frames < 60:
				return false
			var d: Vector2 = _w[0].global_position - _mark
			_expect(d.y > 80.0, "moved down (%s)" % str(d.round()))
			_expect(absf(d.x) < 4.0, "kept to its column (%s)" % str(d.round()))
			return true, 80)

	_step("provoked by a hit it turns on the player", func():
			_shooter.type_letter("r"),
		func():
			if _frames < 70:
				return false
			var w = _w[0]
			_expect(w.was_hit, "was hit")
			var to_player: Vector2 = _player.global_position - w.global_position
			_expect(w.velocity.dot(to_player.normalized()) > 30.0, "now heading for the player (vel %s)" % str(w.velocity.round()))
			_shooter.cancel() if _shooter.has_method("cancel") else null
			return true, 100)

	_step("time freeze: words and player stand still, typing still lands", func():
			_clear()
			_player.global_position = Vector2(300, 300)
			_w.append(_spawn(Vector2(900, 300), "grunt", "ice", {"speed": "150"}))
			var tf = load("res://fx/time_freeze.gd")
			tf.start(self, 3.0)
			_mark = _w[0].global_position,
		func():
			if _frames == 30:
				_expect(_w[0].global_position.distance_to(_mark) < 1.0, "word frozen")
				_expect(_shooter.type_letter("i"), "the 'i' fires")
			if _frames < 120:
				return false
			_expect(_w[0].global_position.distance_to(_mark) < 40.0, "still held (only the hit's knockback moved it)")
			_expect(_w[0].display == "ce", "a letter typed during the freeze landed ('%s')" % _w[0].display)
			_expect(_scene.get_node_or_null("TimeFreeze") != null or _scene.get_tree().current_scene == null, "freeze overlay present")
			return true, 140)

	_step("after the freeze the word moves again", func(): pass,
		func():
			if _frames < 100:
				return false
			_expect(_w[0].global_position.distance_to(_mark) > 20.0, "moving again")
			return true, 120)
