extends SceneTree
## Headless checks on Level 6 (service ducts): it opens on Level 5's Control; the Junction
## Box holds one blocker and nothing else, and it keeps its distance in the player's way
## rather than closing in; the Fan Room pairs a blocker with two slow chasers; a time freeze
## lies in front of the Relay Room's eight staged words; the Locker has fuel and rifle ammo.
## godot --headless --path . --script res://tools/test_level6.gd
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
	_scene = (load("res://levels/level6.tscn") as PackedScene).instantiate()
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
			print("level6 test OK (%d steps)" % _steps.size())
			quit(0)
		else:
			push_error("level6 test: %d failures" % _failures)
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
	_opening_step("Control")

	_step("the Junction Box holds one blocker, alone", func():
			_move_player(_room_center("JunctionBox") + Vector2(-3 * CELL, 0)),
		func():
			if _frames < 30:
				return false
			var ws := _words().filter(func(w): return String(w.group).begins_with("JunctionBox"))
			_expect(ws.size() == 1, "one word in the Junction Box (%d)" % ws.size())
			_expect(ws.size() == 1 and ws[0].mover != null and ws[0].mover.get("ring") != null, "it is a blocker")
			return true, 60)

	_step("the blocker holds off at its ring instead of touching", Callable(), func():
		var ws := _in("JunctionBox.1")
		if ws.is_empty() or _frames < 240:
			return false
		var d: float = ws[0].global_position.distance_to(_player.global_position)
		_expect(d > 1.2 * CELL, "the blocker keeps away from the player (%.0f px)" % d)
		return true, 300)

	_step("the Fan Room: a blocker and two slow chasers", func():
			for w in _words():
				if String(w.group).begins_with("JunctionBox"):
					w.queue_free()
			_move_player(_room_center("FanRoom")),
		func():
			if _frames < 20:
				return false
			_expect(_in("FanRoom.1").size() == 1, "one blocker")
			_expect(_in("FanRoom.2").size() == 4, "four chasers")
			return true, 60)

	_step("a time freeze in front of eight staged words; fuel and rifle in the Locker", Callable(), func():
		_expect(_pickup("Duct3_TimeFreeze1") != null, "the time freeze lies in the duct")
		_expect(_in("Relay.1").size() == 8, "eight staged words in the Relay Room (%d)" % _in("Relay.1").size())
		_expect(_pickup("Locker_Flamethrower1") != null and _pickup("Locker_Rifle1") != null, "fuel and rifle ammo in the Locker")
		return true, 5)
