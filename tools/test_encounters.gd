extends SceneTree
## Headless test of the encounter rules on the built tutorial and range levels.
## godot --headless --path . --script res://tools/test_encounters.gd
## (No compile-time references to game classes; see test_shooting.gd.)

var _scene: Node
var _player: Node2D
var _director: Node
var _rooms := {}
var _steps: Array[Dictionary] = []
var _i := 0
var _frames := 0
var _failures := 0
var _phase := "tutorial"
var _gs: Node  # GameState autoload, fetched from the tree (not a global in --script mode)


func _initialize() -> void:
	_gs = root.get_node("GameState")
	_load_level("res://levels/tutorial.tscn")
	_build_tutorial_steps()


func _load_level(path: String) -> void:
	if _scene:
		root.remove_child(_scene)
		_scene.free()  # immediately, so group lookups never see the old level
	_scene = (load(path) as PackedScene).instantiate()
	root.add_child(_scene)
	_player = _scene.get_node("Player")
	_director = _scene.get_node("EncounterDirector")
	_rooms.clear()
	for r in _scene.get_node("Rooms").get_children():
		_rooms[r.name] = r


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


func _teleport(room_name: String, trigger_name: String) -> void:
	var area: Node2D = _rooms[room_name].get_node("Triggers/" + trigger_name)
	_move_player(area.global_position)


## Teleport and snap the camera with the player; a gliding camera would leave
## the destination off-screen, and off-screen words cannot be targeted.
func _move_player(pos: Vector2) -> void:
	_player.global_position = pos
	var cam := _scene.get_node_or_null("LevelCamera") as Node2D
	if cam:
		cam.global_position = pos


func _physics_process(_delta: float) -> bool:
	if _i >= _steps.size():
		if _phase == "tutorial":
			_phase = "range"
			_i = 0
			_steps.clear()
			_load_level("res://levels/shooting_range.tscn")
			_build_range_steps()
			return false
		if _failures == 0:
			print("encounter test OK")
			quit(0)
		else:
			push_error("encounter test: %d failures" % _failures)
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
		print("  ok  [%s] %s (%d frames)" % [_phase, s.name, _frames])
		_i += 1
	elif _frames > s.timeout:
		_failures += 1
		push_error("FAIL: [%s] %s timed out after %d frames" % [_phase, s.name, _frames])
		_i += 1
	return false


func _build_tutorial_steps() -> void:
	_step("start: Room1 group 1 spawns 3 medium slow words", Callable(),
		func():
			var ws := _words_in("Room1.1")
			if ws.size() < 3:
				return false
			for w in ws:
				_expect(w.original.length() >= 5 and w.original.length() < 10, "medium word, got '%s'" % w.original)
				_expect(w.speed <= 60.0, "slow speed, got %.0f" % w.speed)
			_expect(_words().size() == 3, "only Room1 words at start, got %d" % _words().size())
			return true, 30)

	_step("Room2 trigger spawns exactly one long word",
		func(): _teleport("Room2", "t1"),
		func():
			var ws := _words_in("Room2.1")
			if ws.is_empty():
				return false
			_expect(ws.size() == 1, "count=1, got %d" % ws.size())
			_expect(ws[0].original.length() >= 10, "long word, got '%s'" % ws[0].original)
			return true, 60)

	_step("hitting the long word spawns Room2 group 2 (fast short)",
		func():
			var w = _words_in("Room2.1")[0]
			w.mover = null
			_move_player(w.global_position + Vector2(0, 200))
			_expect(_player.get_node("Muzzle/Shooter").type_letter(w.original[0]), "player can fire at the long word"),
		func():
			var ws := _words_in("Room2.2")
			if ws.size() < 2:
				return false
			for w in ws:
				_expect(w.original.length() < 5, "short word, got '%s'" % w.original)
				_expect(w.speed >= 130.0, "fast speed, got %.0f" % w.speed)
			return true, 120)

	_step("hallway trigger spawns its word",
		func(): _teleport("Hallway", "t1"),
		func(): return _words_in("Hallway.1").size() == 1, 60)

	_step("heart pickup heals", func():
			_gs.damage(40.0)
			_move_player(_scene.get_node("Pickups/Heart1").global_position),
		func(): return _gs.health > 60.0 and _scene.get_node_or_null("Pickups/Heart1") == null, 30)
	_step("Room3 waits for the grenade pickup", Callable(), func():
		_expect(_words_in("Room3.1").is_empty(), "Room3 should not spawn before pickup")
		_move_player(_scene.get_node("Pickups/Grenade1").global_position)
		return true)
	_step("grenade pickup counts and spawns Room3", Callable(),
		func(): return _gs.grenades == 1 and _words_in("Room3.1").size() == 5, 60)
	_step("grenade destroys nearby words", func():
			_expect(_player.use_grenade(), "grenade thrown")
			_expect(_gs.grenades == 0, "grenade consumed"),
		func(): return _words_in("Room3.1").filter(func(w): return w.global_position.distance_to(_player.global_position) < _player.grenade_radius).is_empty(), 60)

	_step("Room4 trigger then panel event",
		func(): _teleport("Room4", "t1"),
		func(): return _words_in("Room4.1").size() == 3, 60)
	_step("panel event spawns Room4 group 2", func(): _director.fire_event("panel:Doorlock"),
		func(): return _words_in("Room4.2").size() == 3, 60)
	_step("events fire once", Callable(), func():
		var before := _words().size()
		_director.fire_event("panel:Doorlock")
		_director.fire_event("start")
		_expect(_words().size() == before, "re-firing events spawns nothing")
		return true)


func _build_range_steps() -> void:
	_step("range: guards spawn on enter and hold position while player is far",
		Callable(),
		func():
			var ws := _words_in("Range.1")
			if ws.size() < 5:
				return false
			for w in ws:
				_expect(w.mover != null and w.mover.get_script() != null and w.mover.get("radius") != null, "guard mover attached")
			return true, 60)
	_step("guards stay near home after 2 seconds", Callable(), func():
		if _frames < 120:
			return false
		for w in _words_in("Range.1"):
			var d: float = w.global_position.distance_to(w.home)
			_expect(d <= 3 * 64 + 40, "guard '%s' within radius of home, drifted %.0f px" % [w.original, d])
		return true, 130)
	_step("stream spawns up to max while inside, then more as they die",
		Callable(),
		func():
			if _frames < 60 * 3 * 3 + 30:
				return false
			var live := _words_in("Range.2").size()
			_expect(live <= 3, "stream respects max=3, got %d" % live)
			_expect(_director.spawned.get("Range.2", 0) >= 3, "stream spawned at least 3 by now, got %d" % _director.spawned.get("Range.2", 0))
			return true, 60 * 12)
