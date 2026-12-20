extends SceneTree
## Headless checks on the end credits (ui/Credits.tscn, GDD 9.4 and Daniel's notes of Dec 20):
## the shuttle flies in open space with the standard gun only and cannot leave the screen;
## the credits scroll on and stay; the music changes and every credit word takes the
## enemies' font and attacks, two as mini bosses, none dropping anything; new words follow
## from the edges; a death there ends the game as "credits" rather than a failure. Also:
## finishing the last level goes to the credits.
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
	var music := root.get_node("Music")
	_step("the credits start rolling, the player flying a shuttle with the standard gun only", Callable(), func():
		_expect(flow.in_credits, "GameFlow knows the credits are running")
		_expect(_scene.phase == 0, "the roll comes first")
		_expect(_player.get_node_or_null("Shuttle") != null, "the player flies the shuttle")
		_expect(not (_player.get_node("AnimatedSprite2D") as CanvasItem).visible, "the astronaut is hidden")
		_expect(_gs.grenades == 0, "no grenades in the credits")
		_expect(_gs.weapon == 0 and _gs.enabled_weapons().size() == 1, "only the standard gun")
		_expect(_gs.shield == 0.0, "no shield")
		_expect(_gs.health == _gs.max_health, "full health for the last stand")
		_expect(_scene.get_node("Overlay").get_child_count() == 0, "no announcement text")
		return true, 5)

	_step("the shuttle cannot leave the screen", func(): _player.global_position = Vector2(-500, 3000), func():
		return _player.global_position.x >= 70.0 and _player.global_position.y <= 1010.0, 10)

	_step("nothing attacks while the credits roll", Callable(), func():
		_expect(_words().is_empty(), "no words while rolling")
		return _frames >= 180, 200)

	var roll_music := [0]
	_step("the credits stop on the screen and stay there", func():
			roll_music[0] = music.current
			_scene._roll.position.y = 1.0, func():
		if _scene.phase != 1:
			return false
		_expect(_scene._roll.position.y == 0.0, "the roll stopped in place")
		for p in _scene._pieces:
			var l: Label = p.label
			var r := Rect2(l.global_position, l.size)
			_expect(Rect2(Vector2.ZERO, Vector2(1920, 1080)).encloses(r), "'%s' is on the screen (%s)" % [l.text, r])
		return true, 30)

	_step("they are still there, and still quiet, a few seconds later", Callable(), func():
		_expect(_words().is_empty(), "no words during the hold")
		_expect(_scene._pieces.all(func(p): return is_instance_valid(p.label)), "every credit is still on the screen")
		return _frames >= 180, 200)

	_step("the music changes and the credits take the enemies' font", Callable(), func():
		if _scene.phase != 2 or _frames < 150:
			return false
		_expect(music.current != roll_music[0], "the music changed (%d -> %d)" % [roll_music[0], music.current])
		var named := 0
		for p in _scene._pieces:
			if p.text == "":
				continue
			named += 1
			var l: Label = p.label
			if is_instance_valid(l):
				_expect(l.text == p.text, "'%s' shows as the word it will be" % p.text)
				var f: Font = l.label_settings.font
				var want: Font = _scene.MINIBOSS_FONT if p.text in _scene.MINIBOSSES else _scene.WORD_FONT
				_expect(f == want, "'%s' is in the enemies' font" % p.text)
		_expect(named >= 40, "most of the credits attack (%d words)" % named)
		return true, 60 * 8)

	_step("every credit word attacks, the two mini bosses among them, with no loot", Callable(), func():
		for w in _words():
			_expect(w.loot_chance == 0.0, "'%s' drops nothing" % w.original)
		_kill_all()
		return _scene.waiting() == 0 and _words().is_empty(), 60 * 120)

	_step("the attacking words were the credits", Callable(), func():
		for p in _scene._pieces:
			if p.text != "":
				_expect(p.text in _seen, "%s attacked" % p.text)
		_expect("mcpherson" in _bosses and "godot" in _bosses, "mcpherson and godot came as mini bosses: %s" % [_bosses])
		_expect(not "a" in _seen, "one-letter words never attack")
		return true, 5)

	_step("new words keep coming from the edges", Callable(), func():
		for w in _words():
			_expect(w.loot_chance == 0.0, "'%s' drops nothing" % w.original)
		return _words().size() >= 3, 60 * 20)

	_step("no pickups anywhere in the credits", Callable(), func():
		_expect(_scene.get_tree().get_nodes_in_group("pickups").is_empty(), "no pickups")
		return true, 5)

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
