extends SceneTree
## Headless checks on Level 11 (the hive): sixty sleepers in six clumps stay asleep and
## still, one patrol word walks the gap, a kill in a clump wakes that clump and not the
## others, and the Comms Node shows the station's message.
## godot --headless --path . --script res://tools/test_level11.gd

const CELL := 64.0
## The level opens on a copy of the previous level's last room, which moved the draft
## right by this many cells (tools/py/opening.py).
const SHIFT := Vector2(38, 0)

var _scene: Node
var _player: Node2D
var _steps: Array[Dictionary] = []
var _i := 0
var _frames := 0
var _failures := 0
var _events: Array[String] = []
var _start_pos := {}


func _initialize() -> void:
	root.get_node("GameFlow").transitions_enabled = false
	_scene = (load("res://levels/level11.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_player = _scene.get_node("Player")
	_scene.get_node("EncounterDirector").event_fired.connect(func(e): _events.append(e))
	_build_steps()


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: %s" % msg)


func _step(name: String, action: Callable, until: Callable, timeout := 120) -> void:
	_steps.append({"name": name, "action": action, "until": until, "timeout": timeout, "started": false})


func _words() -> Array:
	return _scene.get_tree().get_nodes_in_group("words").filter(func(w): return is_instance_valid(w) and not w.is_queued_for_deletion())


func _hive(n: int) -> Array:
	return _words().filter(func(w): return w.group == "Hive.%d" % n)


func _move_player(pos: Vector2) -> void:
	_player.global_position = pos
	var cam := _scene.get_node_or_null("LevelCamera") as Node2D
	if cam:
		cam.global_position = pos


func _physics_process(_delta: float) -> bool:
	if _i >= _steps.size():
		if _failures == 0:
			print("level11 test OK (%d steps)" % _steps.size())
			quit(0)
		else:
			push_error("level11 test: %d failures" % _failures)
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
	_step("sixty sleepers in six clumps of ten, asleep from the start", Callable(), func():
		if _frames < 10:
			return false
		var total := 0
		for n in range(1, 7):
			var ws := _hive(n)
			_expect(ws.size() == 10, "clump %d holds ten sleepers (got %d)" % [n, ws.size()])
			for w in ws:
				_expect(w.sleeping, "clump %d word %s is asleep" % [n, w.original])
				_start_pos[w] = w.global_position
			total += ws.size()
		_expect(total == 60, "sixty sleepers (got %d)" % total)
		_expect(_hive(9).size() == 1 and _hive(9)[0].dormant, "the patrol word waits, dormant, until the player walks in")
		if not _hive(9).is_empty():
			_start_pos[_hive(9)[0]] = _hive(9)[0].global_position
		return true, 30)

	_step("the station's message shows in the Comms Node", func(): _move_player((Vector2(63.5, 11.5) + SHIFT) * CELL),
		func(): return _events.has("enter:Comms"), 60)

	_step("entering the Hive sends one word patrolling the gap; the sleepers stay put", func():
			_move_player((Vector2(78.5, 11.5) + SHIFT) * CELL),
		func():
			if _frames < 180:
				return false
			var p := _hive(9)
			_expect(p.size() == 1, "one patrol word (got %d)" % p.size())
			for w in p:
				_expect(not w.dormant and w.global_position.distance_to(_start_pos[w]) > 32.0, "the patrol word %s walks the gap" % w.original)
			for n in range(1, 7):
				for w in _hive(n):
					_expect(w.sleeping, "sleeper %s still asleep" % w.original)
					_expect(w.global_position.distance_to(_start_pos[w]) < 4.0, "sleeper %s has not moved" % w.original)
			return true, 240)

	_step("a kill in clump 3 wakes its neighbours and no other clump", func():
			for w in _hive(9):
				w.die(null)
			var ws := _hive(3)
			ws.sort_custom(func(a, b): return a.global_position.y < b.global_position.y)
			ws[ws.size() / 2].die(null),
		func():
			if _frames < 20:
				return false
			var woke := _hive(3).filter(func(w): return not w.sleeping).size()
			_expect(woke >= 2, "at least two of clump 3 woke (%d)" % woke)
			for n in [1, 2, 4, 5, 6]:
				for w in _hive(n):
					_expect(w.sleeping, "clump %d word %s sleeps on" % [n, w.original])
			return true, 60)
