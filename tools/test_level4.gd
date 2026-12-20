extends SceneTree
## Headless checks on Level 4 (hab ring): the companion joins in the Quarantine Office;
## the Valve Hall floods through the open bulkhead until the Valve console shuts it,
## after which nothing more comes through; the Stairs console opens the way up; the
## Laundry's guards hold their ground at range.
## godot --headless --path . --script res://tools/test_level4.gd

const CELL := 64.0
## The level opens on a copy of the previous level's last room, which moved the draft
## right by this many cells (tools/py/opening.py).
const SHIFT := Vector2(40, 0)

var _scene: Node
var _player: Node2D
var _director: Node
var _steps: Array[Dictionary] = []
var _i := 0
var _frames := 0
var _failures := 0
var _gs: Node
var _flood_count := 0


func _initialize() -> void:
	_gs = root.get_node("GameState")
	root.get_node("GameFlow").transitions_enabled = false
	_scene = (load("res://levels/level4.tscn") as PackedScene).instantiate()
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
			print("level4 test OK (%d steps)" % _steps.size())
			quit(0)
		else:
			push_error("level4 test: %d failures" % _failures)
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
	var npc := func(): return _scene.get_tree().get_first_node_in_group("npc")
	_step("the companion is besieged in the Quarantine Office at 60 health", Callable(), func():
		if _frames < 10:
			return false
		var n = npc.call()
		_expect(n != null and is_equal_approx(n.health, 60.0), "a crewmate at 60 health")
		_expect(_in("Quarantine.1").size() == 6, "six words on him (%d)" % _in("Quarantine.1").size())
		_expect(not n.rescued, "not rescued before the player arrives")
		return true, 30)

	_step("reaching him rescues him", func():
			for w in _in("Quarantine.1"):
				w.die(null)
			_move_player((Vector2(37.5, 33.5) + SHIFT) * CELL),
		func(): return npc.call().rescued, 120)

	_step("Valve Hall: words pour through the open bulkhead", func():
			for w in _words():
				if not String(w.group).begins_with("Laundry"):
					w.queue_free()
			_move_player((Vector2(126.5, 33.5) + SHIFT) * CELL),
		func():
			_expect(_scene.get_node("Doors/Door6").is_open, "the bulkhead stands open")
			return _in("ValveHall.2").size() >= 3, 600)

	_step("the Valve console shuts the bulkhead and the flood stops", func():
			var p := _scene.get_node("Panels/Valve")
			_move_player(p.global_position + Vector2(-CELL, 0))
			_open_panel(p),
		func():
			if _frames < 60:
				return false
			_expect(not _scene.get_node("Doors/Door6").is_open, "the bulkhead is shut")
			for w in _in("ValveHall.2"):
				w.die(null)
			_flood_count = _director.spawned.get("ValveHall.2", 0)
			return true, 90)

	_step("nothing more comes through", Callable(), func():
		if _frames < 360:
			return false
		_expect(_director.spawned.get("ValveHall.2", 0) == _flood_count, "no flood words after the valve (%d -> %d)" % [_flood_count, _director.spawned.get("ValveHall.2", 0)])
		return true, 400)

	_step("the Stairs console opens the way up", func():
			var p := _scene.get_node("Panels/Stairs")
			_move_player(p.global_position + Vector2(0, CELL))
			_open_panel(p),
		func(): return _scene.get_node("Doors/Door3").is_open, 90)

	_step("Laundry: the rifle by the stair, two guards holding at the far end", func():
			_expect(_scene.get_node("Pickups").get_children().any(func(p): return String(p.name).contains("Rifle")), "rifle ammo in the Laundry")
			_move_player((Vector2(111.5, 15.0) + SHIFT) * CELL),
		func():
			if _frames < 240:
				return false
			var gs := _in("Laundry.1")
			_expect(gs.size() == 2, "two guards (%d)" % gs.size())
			for w in gs:
				_expect(w.global_position.x < (100 + SHIFT.x) * CELL, "guard %s holds its ground at the far end" % w.original)
			return true, 300)
