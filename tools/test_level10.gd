extends SceneTree
## Headless checks on Level 10 (the Long Hallway): it opens on Level 9's Concourse; the
## Loot Room is quiet until something in it is taken, then words stream ahead (out of its
## far end) and behind (in the passage back); the First and Second Hallways stream; the Gate
## holds three mini bosses in front of a console with a long code.
## godot --headless --path . --script res://tools/test_level10.gd
const CELL := 64.0

var _scene: Node
var _player: Node2D
var _director: Node
var _steps: Array[Dictionary] = []
var _i := 0
var _frames := 0
var _failures := 0
var _gs: Node


func _initialize() -> void:
	_gs = root.get_node("GameState")
	root.get_node("GameFlow").transitions_enabled = false
	_scene = (load("res://levels/level10.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_player = _scene.get_node("Player")
	_director = _scene.get_node("EncounterDirector")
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


func _open_panel(p: Node) -> void:
	p.activate()
	for ch in str(p.code):
		p.type_letter(ch)


func _physics_process(_delta: float) -> bool:
	_gs.health = _gs.max_health
	if _i >= _steps.size():
		if _failures == 0:
			print("level10 test OK (%d steps)" % _steps.size())
			quit(0)
		else:
			push_error("level10 test: %d failures" % _failures)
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



func _pickup(name: String) -> Node:
	return _scene.get_node("Pickups").get_node_or_null(name)


func _panel(name: String) -> Node:
	return _scene.get_node("Panels/%s" % name)


func _room_center(name: String) -> Vector2:
	var r := _scene.get_node("Rooms/%s" % name) as Node2D
	var shape := r.get_child(0) as CollisionShape2D
	return shape.global_position


## Every level after Level 2 opens on a copy of the previous level's last room: the player
## stands in the hall past its airlock, with both of its doors shut and no console for them.
func _opening_step(room: String) -> void:
	_step("opens on the copy of %s, both doors shut behind" % room, Callable(), func():
		_expect(_scene.get_node_or_null("Rooms/%s" % room) != null, "the copied room %s is there" % room)
		var doors := _scene.get_node("Doors").get_children()
		doors.sort_custom(func(a, b): return a.global_position.distance_to(_player.global_position) < b.global_position.distance_to(_player.global_position))
		for d in doors.slice(0, 2):
			_expect(not d.is_open, "door %s behind the player is shut" % d.name)
			_expect(d.global_position.distance_to(_player.global_position) < 6 * CELL, "door %s is right behind the player" % d.name)
			for p in _scene.get_node("Panels").get_children():
				_expect(p.get_node_or_null(p.door_path) != d, "no console opens %s" % d.name)
		return true, 5)

func _build_steps() -> void:
	_opening_step("Concourse")

	_step("the Gate: three mini bosses before a console with a long code", Callable(), func():
		if _frames < 10:
			return false
		var ws := _in("Gate.1")
		_expect(ws.size() == 3 and ws.all(func(w): return w.kind == "miniboss"), "three mini bosses (%d)" % ws.size())
		_expect(str(_panel("Gate").code).length() >= 10, "a long code (%s)" % _panel("Gate").code)
		return true, 30)

	_step("the Loot Room is quiet while nothing is taken", func():
			for w in _words():
				w.queue_free()
			_move_player(Vector2(55.5, 40.5) * CELL),
		func():
			if _frames < 240:
				return false
			_expect(_in("Loot.1").is_empty(), "no words in the Loot Room yet")
			_expect(_pickup("Loot_AutoAim1") != null and int(_pickup("Loot_AutoAim1").amount) == 40, "40 auto-aim shots")
			return true, 300)

	_step("taking a heart springs the trap ahead", func(): _move_player(_pickup("Loot_Heart1").global_position),
		func(): return _in("Loot.1").size() >= 2, 600)

	_step("and behind, in the passage back", func(): _move_player(Vector2(48.5, 40.5) * CELL),
		func(): return _in("Passage.1").size() >= 2, 900)

	_step("the First Hallway streams from its far end", func():
			for w in _words():
				w.queue_free()
			_move_player(Vector2(30.5, 60.5) * CELL),
		func(): return _in("FirstHallway.2").size() >= 2, 900)

