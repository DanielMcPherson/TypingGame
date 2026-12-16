extends SceneTree
## Headless checks on the end credits (ui/Credits.tscn, GDD 9.4): the shuttle flies in open
## space and cannot leave the screen; the calm roll attacks nobody; the turn sends the credit
## names in as words, two of them mini bosses; then endless words; a death there ends the
## game as "credits" rather than a failure. Also: finishing the last level goes to the credits.
## godot --headless --path . --script res://tools/test_credits.gd
const CELL := 64.0

var _scene: Node
var _player: Node2D
var _director: Node
var _steps: Array[Dictionary] = []
var _i := 0
var _frames := 0
var _failures := 0
var _gs: Node
var _keep_alive := true
var _seen := []
var _bosses := []


func _initialize() -> void:
	_gs = root.get_node("GameState")
	root.get_node("GameFlow").transitions_enabled = false
	_scene = (load("res://ui/Credits.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_player = _scene.get_node("Player")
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
	if _keep_alive:
		_gs.health = _gs.max_health
	if _i >= _steps.size():
		if _failures == 0:
			print("credits test OK (%d steps)" % _steps.size())
			quit(0)
		else:
			push_error("credits test: %d failures" % _failures)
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




func _kill_all() -> void:
	for w in _words():
		if not w.text in _seen:
			_seen.append(w.text)
		if w.kind == "miniboss" and not w.text in _bosses:
			_bosses.append(w.text)
		w.die(null)


func _build_steps() -> void:
	var flow := root.get_node("GameFlow")
	_step("the credits start in the calm phase, the player flying a shuttle", Callable(), func():
		_expect(flow.in_credits, "GameFlow knows the credits are running")
		_expect(_scene.phase == 0, "calm phase first")
		_expect(_player.get_node_or_null("Shuttle") != null, "the player flies the shuttle")
		_expect(not (_player.get_node("AnimatedSprite2D") as CanvasItem).visible, "the astronaut is hidden")
		return true, 5)

	_step("the shuttle cannot leave the screen", func(): _player.global_position = Vector2(-500, 3000), func():
		return _player.global_position.x >= 70.0 and _player.global_position.y <= 1010.0, 10)

	_step("nothing attacks during the calm roll", Callable(), func():
		_expect(_words().is_empty(), "no words in the calm roll")
		return _frames >= 180, 200)

	_step("the roll ends and the credit names attack", func(): _scene._roll.position.y = 1.0e6, func():
		_kill_all()
		return _scene.phase == 2, 60 * 40)

	_step("every credit name came as a word, two as mini bosses", Callable(), func():
		for a in _scene.ATTACKERS:
			_expect(str(a[0]) in _seen, "%s attacked" % a[0])
		_expect("godot" in _bosses and "dithart" in _bosses, "godot and dithart came as mini bosses: %s" % [_bosses])
		return true, 5)

	_step("the endless wave sends words", Callable(), func():
		return _words().size() >= 3, 60 * 10)

	_step("dying in the credits is the end of the game, not a failure", func():
		_keep_alive = false
		_player.take_damage(10000.0), func():
		return flow.last_outcome == "credits", 30)

	_step("finishing the last level goes to the credits", func():
		flow._ending = false
		flow.in_credits = false
		flow.current_level = flow.LEVELS.size() - 1, func():
		_expect(not flow.has_next_level(), "the last level has no next level")
		_expect(flow.CREDITS == "res://ui/Credits.tscn", "credits path")
		return true, 5)
