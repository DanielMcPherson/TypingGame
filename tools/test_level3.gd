extends SceneTree
## Headless checks on Level 3 (triage): taking the flamethrower in Containment pops eight
## short words out of the tanks in one tight bunch with the "middle" prompt; the Pharmacy
## holds two hearts; Isolation's mini boss waits for the player.
## godot --headless --path . --script res://tools/test_level3.gd
const CELL := 64.0
## The level opens on a copy of the previous level's last room, which moved the draft
## right by this many cells (tools/py/opening.py).
const SHIFT := Vector2(26, 0)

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
	_scene = (load("res://levels/level3.tscn") as PackedScene).instantiate()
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
			print("level3 test OK (%d steps)" % _steps.size())
			quit(0)
		else:
			push_error("level3 test: %d failures" % _failures)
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
	_step("Triage: the staged words lie among the beds", Callable(), func():
		if _frames < 10:
			return false
		_expect(_in("Triage.1").size() == 10, "ten words in Triage (%d)" % _in("Triage.1").size())
		_expect(_scene.get_node("Pickups").get_children().filter(func(p): return String(p.name).begins_with("Pharmacy_Heart")).size() == 2, "two hearts in the Pharmacy")
		return true, 30)

	_step("taking the flamethrower pops a tight pack of eight short words", func():
			for w in _words():
				if not String(w.group).begins_with("Isolation"):
					w.queue_free()
			_move_player(_scene.get_node("Pickups/Containment_Flamethrower1").global_position),
		func():
			var ws := _in("Containment.1")
			if ws.size() < 8:
				return false
			var c := Vector2.ZERO
			for w in ws:
				c += w.global_position
				_expect(w.original.length() <= 5, "short word, got %s" % w.original)
			c /= ws.size()
			for w in ws:
				_expect(w.global_position.distance_to(c) < 4.5 * CELL, "word %s is in the bunch" % w.original)
			_expect(_scene.get_node("Pickups").get_node_or_null("Containment_Flamethrower1") == null, "the flamethrower was taken")
			return true, 60)

	_step("the prompt says only to type the one in the middle", Callable(), func():
		var labels := _scene.find_children("*", "Label", true, false).filter(func(l): return l.visible and l.is_visible_in_tree() and l.text == "Type the one in the middle.")
		return not labels.is_empty(), 60)

	_step("Isolation: the mini boss waits", Callable(), func():
		var ws := _in("Isolation.1")
		_expect(ws.size() == 1 and ws[0].kind == "miniboss", "one mini boss in Isolation")
		return true, 10)
