extends SceneTree
## Headless checks on Level 5 (pump station): it opens on Level 4's Laundry; the Filter
## Room's auto-aim is a 20-shot teaser; the Pump Hall's four vents stream words for as long
## as the player stays (no total: killing them only brings more); its console has a long
## code and opens the way to the Pipe Gallery.
## godot --headless --path . --script res://tools/test_level5.gd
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
	_scene = (load("res://levels/level5.tscn") as PackedScene).instantiate()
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
			print("level5 test OK (%d steps)" % _steps.size())
			quit(0)
		else:
			push_error("level5 test: %d failures" % _failures)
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
	_opening_step("Laundry")

	_step("the Filter Room's auto-aim is a 20-shot teaser", Callable(), func():
		var a := _pickup("Filter_AutoAim1")
		_expect(a != null and int(a.amount) == 20, "auto-aim with 20 shots in the Filter Room")
		return true, 5)

	_step("the Pump Hall's vents pour words in", func():
			for w in _words():
				w.queue_free()
			_move_player(_room_center("PumpHall")),
		func(): return _in("PumpHall.2").size() >= 5, 1800)

	_step("it never runs dry: kill them all and more come, never more than five at once", func():
			for w in _in("PumpHall.2"):
				w.queue_free(),
		func():
			_expect(_in("PumpHall.2").size() <= 5, "at most five from the vents")
			return _in("PumpHall.2").size() >= 4 and _frames > 60, 900)

	_step("the Pump console's code is long, and it opens the way on", func():
			var p := _panel("Pump")
			_expect(str(p.code).length() >= 10, "a long code (%s)" % p.code)
			_open_panel(p),
		func(): return _panel("Pump").get_node(_panel("Pump").door_path).is_open, 120)
