extends SceneTree
## Headless test of the auto-aim weapon (GDD 7.3, the prototype's AutoAim) on
## tests/shooting_test.tscn: ammo pickup selects it, any key fires the correct next
## letter at the nearest word with a green bullet, one shot per key, nothing to shoot
## costs nothing, the last shot hands back the standard gun, Tab cycles, and the
## crewmate's shooter is untouched.
## godot --headless --path . --script res://tools/test_weapons.gd

var _scene: Node
var _player: Node2D
var _shooter: Node
var _spawner: Node
var _gs: Node
var _steps: Array[Dictionary] = []
var _i := 0
var _frames := 0
var _failures := 0
var _changes: Array = []
var _fired: Array = []


func _initialize() -> void:
	_gs = root.get_node("GameState")
	root.get_node("GameFlow").transitions_enabled = false
	_scene = (load("res://tests/shooting_test.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	_player = _scene.get_node("Player")
	_shooter = _player.get_node("Muzzle/Shooter")
	_spawner = load("res://words/word_spawner.gd").new()
	_scene.add_child(_spawner)
	_gs.weapon_changed.connect(func(w, r): _changes.append([w, r]))
	_shooter.fired.connect(func(w, l, b): _fired.append([w.original, l, b]))
	_build_steps()


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: %s" % msg)


func _step(name: String, action: Callable, until: Callable, timeout := 120) -> void:
	_steps.append({"name": name, "action": action, "until": until, "timeout": timeout, "started": false})


func _words() -> Array:
	return _scene.get_tree().get_nodes_in_group("words").filter(func(w): return is_instance_valid(w) and not w.is_queued_for_deletion())


func _key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	ev.unicode = code if code >= KEY_A and code <= KEY_Z else 0
	_player._unhandled_key_input(ev)


func _physics_process(_delta: float) -> bool:
	if _i >= _steps.size():
		if _failures == 0:
			print("weapons test OK (%d steps)" % _steps.size())
			quit(0)
		else:
			push_error("weapons test: %d failures" % _failures)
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
	_step("start: standard gun only, no weapon panel", func():
			for w in _words():
				w.queue_free()
			_player.global_position = Vector2(400, 540),
		func():
			_expect(_gs.weapon == _gs.Weapon.STANDARD, "standard gun selected")
			_expect(_gs.enabled_weapons() == [_gs.Weapon.STANDARD], "only the standard gun is enabled")
			_expect(not _gs.weapons_seen, "no second weapon seen yet")
			return true)

	_step("pickup: an auto-aim pickup adds shots and takes up the tazer", func():
			var pk = (load("res://pickups/Pickup.tscn") as PackedScene).instantiate()
			pk.name = "AutoAim1"
			pk.kind = 2
			pk.amount = 3.0
			_scene.add_child(pk)
			pk.global_position = _player.global_position,
		func():
			if _gs.weapon != _gs.Weapon.AUTO_AIM:
				return false
			_expect(int(_gs.ammo[_gs.Weapon.AUTO_AIM]) == 3, "3 shots (got %d)" % int(_gs.ammo[_gs.Weapon.AUTO_AIM]))
			_expect(_gs.weapons_seen, "weapon panel now shows")
			_expect(_changes.size() >= 1 and _changes[-1][1] == "pickup", "weapon change reason is pickup (%s)" % str(_changes))
			_expect(_gs.enabled_weapons().has(_gs.Weapon.AUTO_AIM), "auto-aim is enabled")
			return true, 30)

	_step("auto-aim: pressing 'q' fires the nearest word's first letter with a green bullet", func():
			_spawner.spawn_at(Vector2(900, 540), 1, 0.0).text = ""
			for w in _words():
				w.queue_free()
			var near = _spawner.spawn_typed(Vector2(800, 540), load("res://words/word_types.gd").resolve("grunt", {"speed": "0"}), {"word": "moon"})
			var far = _spawner.spawn_typed(Vector2(1500, 540), load("res://words/word_types.gd").resolve("grunt", {"speed": "0"}), {"word": "zebra"})
			near.set_meta("near", true)
			_fired.clear(),
		func():
			if _frames == 2:
				_key(KEY_Q)
			if _fired.is_empty():
				return false
			_expect(_fired[0][0] == "moon" and _fired[0][1] == "m", "fired 'm' at the nearest word 'moon' (got %s at %s)" % [_fired[0][1], _fired[0][0]])
			_expect(String(_fired[0][2].get_node("Sprite2D").texture.resource_path).contains("laser_green"), "auto-aim bullet is the green laser")
			_expect(int(_gs.ammo[_gs.Weapon.AUTO_AIM]) == 2, "one shot spent (%d left)" % int(_gs.ammo[_gs.Weapon.AUTO_AIM]))
			_expect(_gs.mistakes == 0, "no mistake recorded")
			return true, 30)

	_step("auto-aim: the next key continues the same word", Callable(),
		func():
			if _frames == 1:
				_key(KEY_X)
			if _fired.size() < 2:
				return false
			_expect(_fired[1][0] == "moon" and _fired[1][1] == "o", "second shot is 'o' at moon (got %s)" % _fired[1][1])
			_expect(int(_gs.ammo[_gs.Weapon.AUTO_AIM]) == 1, "two shots spent")
			return true, 30)

	_step("auto-aim: the last shot spends the ammo and the standard gun comes back", Callable(),
		func():
			if _frames == 1:
				_key(KEY_Z)
			if _fired.size() < 3:
				return false
			_expect(_fired[2][1] == "o", "third shot is the second 'o' (got %s)" % _fired[2][1])
			_expect(int(_gs.ammo[_gs.Weapon.AUTO_AIM]) == 0, "ammo gone")
			_expect(_gs.weapon == _gs.Weapon.STANDARD, "standard gun selected again")
			_expect(_changes[-1][1] == "empty", "reason is empty (%s)" % str(_changes[-1]))
			_expect(_gs.enabled_weapons() == [_gs.Weapon.STANDARD], "auto-aim no longer enabled")
			return true, 30)

	_step("standard gun: a wrong key is a misfire again", Callable(),
		func():
			if _frames == 1:
				_key(KEY_Q)
			if _frames < 3:
				return false
			_expect(_gs.mistakes == 1, "misfire counted with the standard gun (%d)" % _gs.mistakes)
			_expect(_fired.size() == 3, "no bullet fired")
			return true, 10)

	_step("nothing to shoot: an auto-aim key costs nothing and is not a misfire", func():
			_shooter.release_all(0)
			for w in _words():
				w.queue_free()
			_gs.add_ammo(_gs.Weapon.AUTO_AIM, 5),
		func():
			if _frames == 2:
				_key(KEY_Q)
			if _frames < 4:
				return false
			_expect(int(_gs.ammo[_gs.Weapon.AUTO_AIM]) == 5, "no shot spent with nothing on screen (%d)" % int(_gs.ammo[_gs.Weapon.AUTO_AIM]))
			_expect(_gs.mistakes == 1, "no extra mistake")
			return true, 10)

	_step("Tab cycles: auto-aim -> standard -> auto-aim", Callable(),
		func():
			if _frames == 1:
				_key(KEY_TAB)
				_expect(_gs.weapon == _gs.Weapon.STANDARD and _changes[-1][1] == "switch", "Tab to the standard gun")
				_key(KEY_TAB)
				_expect(_gs.weapon == _gs.Weapon.AUTO_AIM, "Tab back to auto-aim")
			return _frames >= 2, 10)

	_step("flamethrower pickup: 50 words of fuel, flamethrower selected", func():
			_shooter.release_all(0)
			for w in _words():
				w.queue_free()
			var pk = (load("res://pickups/Pickup.tscn") as PackedScene).instantiate()
			pk.kind = 3
			pk.amount = 50.0
			_scene.add_child(pk)
			pk.global_position = _player.global_position,
		func():
			if _gs.weapon != _gs.Weapon.FLAMETHROWER:
				return false
			_expect(int(_gs.ammo[_gs.Weapon.FLAMETHROWER]) == 50, "50 shots (got %d)" % int(_gs.ammo[_gs.Weapon.FLAMETHROWER]))
			return true, 30)

	_step("flamethrower: fireballs, and the completed word blows up its neighbours, one shot per word", func():
			var spec = load("res://words/word_types.gd").resolve("grunt", {"speed": "0"})
			_spawner.spawn_typed(Vector2(800, 540), spec, {"word": "box"})
			_spawner.spawn_typed(Vector2(950, 560), spec, {"word": "kelp"})   # 150 px away: burns
			_spawner.spawn_typed(Vector2(1500, 540), spec, {"word": "zebra"}) # 700 px away: safe
			var boss = _spawner.spawn_typed(Vector2(800, 700), load("res://words/word_types.gd").resolve("miniboss", {"speed": "0"}), {"word": "cryostasis"})  # 160 px: immune
			boss.set_meta("boss", true)
			_fired.clear(),
		func():
			if _frames == 2:
				_key(KEY_B)
				_expect(_fired.size() == 1 and _fired[0][0] == "box", "fireball fired at box")
				_expect(_fired[0][2].get("explode") == true and _fired[0][2].get_node_or_null("AnimatedSprite2D") != null, "the bullet is the fireball")
			if _frames == 4:
				_key(KEY_O)
			if _frames == 6:
				_expect(int(_gs.ammo[_gs.Weapon.FLAMETHROWER]) == 50, "no fuel spent per letter")
				_key(KEY_X)
			var box := _words().filter(func(w): return w.original == "box")
			if _frames < 8 or not box.is_empty():
				return false
			var alive := _words().map(func(w): return w.original)
			_expect(not alive.has("kelp"), "kelp within the blast burned (alive: %s)" % str(alive))
			_expect(alive.has("zebra"), "zebra outside the blast survived")
			_expect(alive.has("cryostasis"), "the mini boss shrugs off the blast")
			_expect(int(_gs.ammo[_gs.Weapon.FLAMETHROWER]) == 49, "one shot spent for the completed word (%d left)" % int(_gs.ammo[_gs.Weapon.FLAMETHROWER]))
			_expect(_scene.get_tree().get_nodes_in_group("words").size() >= 2, "blast visual did not remove the survivors")
			return true, 180)

	_step("a word finished with the standard gun does not explode", func():
			_gs.weapon = _gs.Weapon.STANDARD
			for w in _words():
				if w.original != "zebra":
					w.queue_free()
			var spec = load("res://words/word_types.gd").resolve("grunt", {"speed": "0"})
			_spawner.spawn_typed(Vector2(1620, 560), spec, {"word": "ink"}),
		func():
			if _frames == 2:
				for l in [KEY_Z, KEY_E, KEY_B, KEY_R, KEY_A]:
					_key(l)
			var zebra := _words().filter(func(w): return w.original == "zebra")
			if _frames < 4 or not zebra.is_empty():
				return false
			_expect(_words().any(func(w): return w.original == "ink"), "ink beside it survived a plain kill")
			_expect(int(_gs.ammo[_gs.Weapon.FLAMETHROWER]) == 49, "no fuel spent")
			return true, 180)

	_step("rifle pickup: 20 bursts, rifle selected", func():
			_shooter.release_all(0)
			for w in _words():
				w.queue_free()
			var pk = (load("res://pickups/Pickup.tscn") as PackedScene).instantiate()
			pk.kind = 4
			pk.amount = 20.0
			_scene.add_child(pk)
			pk.global_position = _player.global_position,
		func():
			if _gs.weapon != _gs.Weapon.RIFLE:
				return false
			_expect(int(_gs.ammo[_gs.Weapon.RIFLE]) == 20, "20 bursts (got %d)" % int(_gs.ammo[_gs.Weapon.RIFLE]))
			return true, 30)

	_step("rifle: one key fires six separate red bullets at the nearest word only", func():
			var spec = load("res://words/word_types.gd").resolve("grunt", {"speed": "0"})
			_spawner.spawn_typed(Vector2(800, 540), spec, {"word": "administration"})
			_spawner.spawn_typed(Vector2(1400, 540), spec, {"word": "apple"})  # also starts with 'a', farther
			_fired.clear()
			_gs.mistakes = 0,
		func():
			if _frames == 2:
				_key(KEY_A)
			if _frames < 3:
				return false
			var adm = _words().filter(func(w): return w.original == "administration")[0]
			var apple = _words().filter(func(w): return w.original == "apple")[0]
			_expect(adm.in_flight.size() == 6, "six bullets reserved on administration (got %d)" % adm.in_flight.size())
			_expect(apple.in_flight.is_empty() and apple.claimed_by == null, "apple, farther away, is untouched")
			var delays: Array = adm.in_flight.map(func(b): return b.start_delay)
			_expect(delays == [0.0, 0.06, 0.12, 0.18, 0.24, 0.3], "bullets leave one after another (%s)" % str(delays))
			for b in adm.in_flight:
				_expect(String(b.get_node("Sprite2D").texture.resource_path).contains("laser_red"), "rifle bullets are the red laser")
			_expect(_fired.size() == 1, "one shot sound per burst (%d)" % _fired.size())
			_expect(adm.remaining() == "stration", "the next valid letter is the seventh ('%s' left)" % adm.remaining())
			_expect(int(_gs.ammo[_gs.Weapon.RIFLE]) == 19, "one burst spent (%d left)" % int(_gs.ammo[_gs.Weapon.RIFLE]))
			return true, 10)

	_step("rifle: reflex-typing a letter the burst covers is swallowed; a wrong letter misfires", Callable(),
		func():
			if _frames == 1:
				_key(KEY_D)  # second letter, already in flight
				_expect(_gs.mistakes == 0, "reflex 'd' is not a mistake")
				_expect(int(_gs.ammo[_gs.Weapon.RIFLE]) == 19, "and costs nothing")
				_key(KEY_Q)
				_expect(_gs.mistakes == 1, "'q' is a misfire")
			return _frames >= 2, 10)

	_step("rifle: the seventh letter fires the next burst; two more finish the word", Callable(),
		func():
			var adm := _words().filter(func(w): return w.original == "administration")
			if _frames == 40:
				_key(KEY_S)
				_expect(int(_gs.ammo[_gs.Weapon.RIFLE]) == 18, "second burst spent (%d)" % int(_gs.ammo[_gs.Weapon.RIFLE]))
			if _frames == 80 and not adm.is_empty():
				_expect(adm[0].remaining() == "on", "two letters left ('%s')" % adm[0].remaining())
				_key(KEY_O)
				_expect(int(_gs.ammo[_gs.Weapon.RIFLE]) == 17, "third burst spent on two letters (%d)" % int(_gs.ammo[_gs.Weapon.RIFLE]))
			if _frames < 90 or not adm.is_empty():
				return false
			_expect(_words().any(func(w): return w.original == "apple"), "apple still stands")
			return true, 200)

	_step("the crewmate's shooter never auto-aims and never spends ammo", func():
			_spawner.spawn_typed(Vector2(800, 300), load("res://words/word_types.gd").resolve("grunt", {"speed": "0"}), {"word": "kelp"}),
		func():
			var npc_shooter: Node = load("res://weapons/shooter.gd").new()
			_scene.add_child(npc_shooter)
			npc_shooter.global_position = Vector2(700, 300)
			_expect(not npc_shooter.type_letter("q"), "a wrong letter from the NPC shooter is a plain misfire")
			_expect(int(_gs.ammo[_gs.Weapon.AUTO_AIM]) == 5, "NPC shooting spends no ammo")
			npc_shooter.queue_free()
			return true)
