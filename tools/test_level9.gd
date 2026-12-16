extends SceneTree
## Headless checks on Level 9 (transit): the Shaft's columns fall straight down past the
## player and leave at the bottom; the Concourse's lanes cross in alternating directions;
## a crossing word that is hit and not killed turns on the player.
## godot --headless --path . --script res://tools/test_level9.gd

const CELL := 64.0
## The level opens on a copy of the previous level's last room, which moved the draft
## right by this many cells (tools/py/opening.py).
const SHIFT := Vector2(40, 0)

var _scene: Node
var _player: Node2D
var _shooter: Node
var _steps: Array[Dictionary] = []
var _i := 0
var _frames := 0
var _failures := 0
var _gs: Node
var _seen := {}   # word -> first position
var _poked: Node2D


func _initialize() -> void:
	_gs = root.get_node("GameState")
	root.get_node("GameFlow").transitions_enabled = false
	_scene = (load("res://levels/level9.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_player = _scene.get_node("Player")
	_shooter = _player.get_node("Muzzle/Shooter")
	_build_steps()


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: %s" % msg)


func _step(name: String, action: Callable, until: Callable, timeout := 120) -> void:
	_steps.append({"name": name, "action": action, "until": until, "timeout": timeout, "started": false})


func _words() -> Array:
	return _scene.get_tree().get_nodes_in_group("words").filter(func(w): return is_instance_valid(w) and not w.is_queued_for_deletion())


func _in(key: String) -> Array:
	return _words().filter(func(w): return w.group == key)


func _move_player(pos: Vector2) -> void:
	_player.global_position = pos
	var cam := _scene.get_node_or_null("LevelCamera") as Node2D
	if cam:
		cam.global_position = pos


func _physics_process(_delta: float) -> bool:
	_gs.health = _gs.max_health
	if _i >= _steps.size():
		if _failures == 0:
			print("level9 test OK (%d steps)" % _steps.size())
			quit(0)
		else:
			push_error("level9 test: %d failures" % _failures)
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
	_step("the Shaft: words fall in their columns, ignore the player and leave at the bottom", func():
			_move_player((Vector2(28.5, 21.5) + SHIFT) * CELL),
		func():
			for w in _in("Shaft.1"):
				if not _seen.has(w):
					_seen[w] = w.global_position
				else:
					_expect(absf(w.global_position.x - _seen[w].x) < 24.0, "faller %s keeps its column" % w.original)
			if _frames < 1100:
				return false
			_expect(_seen.size() >= 8, "a steady fall of words (%d)" % _seen.size())
			var gone := _seen.keys().filter(func(w): return not is_instance_valid(w)).size()
			_expect(gone >= 2, "fallers that reached the bottom are gone (%d)" % gone)
			_expect(_in("Shaft.1").size() <= 8, "the column stream stays within its max")
			return true, 1200)

	_step("the Concourse: lane 1 heads right, lane 2 heads left", func():
			for w in _words():
				w.queue_free()
			_seen.clear()
			_move_player((Vector2(71.5, 45.5) + SHIFT) * CELL),
		func():
			if _frames < 360:
				return false
			var right := 0
			var left := 0
			for w in _in("Concourse.1"):
				if w.velocity.x > 10.0: right += 1
			for w in _in("Concourse.2"):
				if w.velocity.x < -10.0: left += 1
			_expect(right >= 1 and left >= 1, "words cross both ways (right %d, left %d)" % [right, left])
			for w in _in("Concourse.1") + _in("Concourse.2"):
				_expect(absf(w.velocity.y) < 20.0, "crosser %s stays in its lane" % w.original)
			return true, 400)

	_step("a crossing word that is hit and not killed turns on the player", func():
			var ws := _in("Concourse.1").filter(func(w): return w.original.length() >= 3)
			ws.sort_custom(func(a, b): return a.global_position.distance_to(_player.global_position) < b.global_position.distance_to(_player.global_position))
			_poked = ws[0]
			for w in _words():
				if w != _poked:
					w.queue_free()
			_shooter.type_letter(_poked.remaining()[0]),
		func():
			if not is_instance_valid(_poked) or _frames < 90:
				return false
			var to_player := (_player.global_position - _poked.global_position).normalized()
			_expect(_poked.velocity.normalized().dot(to_player) > 0.5, "the poked word heads for the player")
			return true, 120)
