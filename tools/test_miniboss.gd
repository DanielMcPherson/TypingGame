extends SceneTree
## Headless test of the mini boss word (GDD 5.4) on tests/shooting_test.tscn: Russo One
## at 48 px, one short fast offspring word starting with each letter shot off, dies when
## fully typed, survives a grenade, and is never targeted by the NPC companion.
## godot --headless --path . --script res://tools/test_miniboss.gd
## (No compile-time references to game classes; see test_shooting.gd.)

var _scene: Node
var _player: Node2D
var _shooter: Node
var _spawner: Node
var _boss: Node2D
var _npc: Node2D
var _steps: Array[Dictionary] = []
var _i := 0
var _frames := 0
var _failures := 0
var _gs: Node
var _typed := ""
var _removed: Array[String] = []
var _boss_died := false
var _kid_seen := false


func _initialize() -> void:
	_gs = root.get_node("GameState")
	root.get_node("GameFlow").transitions_enabled = false
	_scene = (load("res://tests/shooting_test.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	_player = _scene.get_node("Player")
	_shooter = _player.get_node("Muzzle/Shooter")
	_spawner = load("res://words/word_spawner.gd").new()
	_spawner.name = "WordSpawner"
	_scene.add_child(_spawner)
	_build_steps()


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: %s" % msg)


func _step(name: String, action: Callable, until: Callable, timeout := 120) -> void:
	_steps.append({"name": name, "action": action, "until": until, "timeout": timeout, "started": false})


func _words() -> Array:
	return _scene.get_tree().get_nodes_in_group("words").filter(func(w): return is_instance_valid(w) and not w.is_queued_for_deletion())


func _offspring() -> Array:
	return _words().filter(func(w): return w.group == "boss" and w != _boss)


func _physics_process(_delta: float) -> bool:
	if _i >= _steps.size():
		if _failures == 0:
			print("miniboss test OK (%d steps)" % _steps.size())
			quit(0)
		else:
			push_error("miniboss test: %d failures" % _failures)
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


func _spawn_boss(pos: Vector2, text: String) -> void:
	var spec = load("res://words/word_types.gd").resolve("miniboss", {"speed": "0"})
	_boss = _spawner.spawn_typed(pos, spec, {"word": text, "group": "boss"})
	_boss.letter_removed.connect(func(_w, l, _d): _removed.append(l))
	_boss.destroyed.connect(func(_w, _k): _boss_died = true)


func _build_steps() -> void:
	_step("a mini boss word: Russo One, 48 px, wider than the same text would be as a grunt", func():
			for w in _words():
				w.queue_free()
			_player.global_position = Vector2(400, 300)
			_spawn_boss(Vector2(900, 300), "exterminate"),
		func():
			if _frames < 3:
				return false
			_expect(_boss.kind == "miniboss", "kind is miniboss")
			_expect(_boss.grenade_immune, "grenade immune")
			_expect(String(_boss.label.label_settings.font.resource_path).contains("russo_one"), "Russo One font, got %s" % _boss.label.label_settings.font.resource_path)
			_expect(_boss.label.label_settings.font_size == 48, "48 px, got %d" % _boss.label.label_settings.font_size)
			var grunt = _spawner.spawn_at(Vector2(900, 700), 2, 0.0)
			grunt.retext("bench", -1, false)  # a fixed length, so the comparison does not hang on the word drawn
			_expect(_boss.body_width() > grunt.body_width() * 1.3, "boss body %.0f wider than a grunt's %.0f" % [_boss.body_width(), grunt.body_width()])
			_expect(_boss.body_width() < 900.0, "boss body still a sane size (%.0f)" % _boss.body_width())
			grunt.queue_free()
			return true, 10)

	_step("shooting the first letter sheds one short fast word starting with it", func():
			_typed = "e"
			_expect(_shooter.type_letter("e"), "the boss takes 'e'"),
		func():
			if _removed.size() < 1:
				return false
			var kids := _offspring()
			if kids.is_empty():
				return false
			if not _kid_seen:
				_kid_seen = true  # let it take its first physics step before judging its motion
				return false
			_expect(kids.size() == 1, "one offspring word (got %d)" % kids.size())
			var k = kids[0]
			_expect(k.original.begins_with("e"), "offspring '%s' starts with the letter shot off" % k.original)
			_expect(k.original.length() < 5, "offspring is short: '%s'" % k.original)
			_expect(k.speed >= 130.0 and k.speed <= 180.0, "offspring is fast (%.0f)" % k.speed)
			_expect(k.kind == "standard" and not k.grenade_immune, "offspring is an ordinary word")
			_expect(not k.dormant, "offspring is awake")
			_expect(k.global_position.distance_to(_boss.global_position) < 400.0, "offspring appears beside the boss (%.0f px)" % k.global_position.distance_to(_boss.global_position))
			_expect(k.global_position.x > _boss.global_position.x, "offspring comes out the far side, away from the shooter")
			_expect(k.velocity.x > 200.0, "and is kicked on away from the player (vel %s)" % str(k.velocity.round()))
			_expect(k.velocity.length() > k.speed * 1.5, "faster than its own chase speed: coasting, not chasing yet")
			_expect(_boss.display == "xterminate", "boss lost its first letter: '%s'" % _boss.display)
			k.mover = null
			return true, 120)

	_step("typing the rest kills the boss and leaves one word per letter", func():
			for w in _offspring():
				w.mover = null,
		func():
			# Type the next letter once the previous bullet has landed.
			if not _boss_died and is_instance_valid(_boss) and _boss.in_flight.is_empty() and not _boss.remaining().is_empty():
				var l: String = _boss.remaining()[0]
				_shooter.type_letter(l)
				_typed += l
				for w in _offspring():
					w.mover = null
			if not _boss_died:
				return false
			_expect(_typed == "exterminate", "typed the whole boss: '%s'" % _typed)
			_expect(_removed.size() == 11, "11 letters removed (%d)" % _removed.size())
			var kids := _offspring()
			_expect(kids.size() == 11, "11 offspring words alive (got %d)" % kids.size())
			var letters := ""
			for w in kids:
				letters += w.original[0]
			for l in "exterminate":
				_expect(letters.count(l) == "exterminate".count(l), "an offspring for each '%s'" % l)
			_expect(_gs.words_typed >= 1 if _gs.get("words_typed") != null else true, "boss counted as a typed word")
			return true, 900)

	_step("a grenade kills the ordinary words around the boss but not the boss", func():
			for w in _words():
				w.queue_free()
			_boss_died = false
			_player.global_position = Vector2(900, 400)
			_spawn_boss(Vector2(900, 300), "cryostasis")
			var grunt = _spawner.spawn_at(Vector2(1000, 400), 0, 0.0)
			grunt.group = "grunt"
			_gs.grenades = 1
			_expect(_player.use_grenade(), "grenade thrown"),
		func():
			if _frames < 40:
				return false
			_expect(is_instance_valid(_boss) and not _boss_died and _words().has(_boss), "boss survives the grenade")
			_expect(_words().filter(func(w): return w.group == "grunt").is_empty(), "the grunt beside it died")
			return true, 60)

	_step("the boss never blows itself up on the player", func():
			_player.global_position = _boss.global_position,
		func():
			if _frames < 10:
				return false
			_expect(_boss.explode_timer.is_stopped(), "no self-destruct timer on a boss touching the player")
			_player.global_position = Vector2(400, 300)
			return true, 20)

	_step("the NPC companion never targets a mini boss, even when it is the only word in range", func():
			_npc = (load("res://npcs/Npc.tscn") as PackedScene).instantiate()
			_npc.name = "Npc1"
			_npc.position = Vector2(800, 320)
			_npc.set("rescued", true)
			_npc.set("engage_range", 900.0)
			_npc.set("speed", 0.0)
			_scene.add_child(_npc),
		func():
			if _frames < 180:
				_expect(_npc.target == null or _npc.target != _boss, "NPC target is not the boss")
				return false
			_expect(_npc._pick_target() == null, "with only the boss in range the NPC picks nothing")
			_expect(_boss.claimed_by == null, "boss unclaimed")
			var grunt = _spawner.spawn_at(Vector2(700, 320), 0, 0.0)
			grunt.group = "grunt"
			_expect(_npc._pick_target() == grunt, "an ordinary word beside it is picked instead")
			return true, 200)
