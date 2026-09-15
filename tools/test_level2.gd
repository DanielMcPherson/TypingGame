extends SceneTree
## Headless walk through Level 2: the level opens on Level 1's Cargo room and airlock (far
## door shut behind the player), every word is already in place and slow, nothing streams,
## no two words share a text, the Armory grenade ambush, the single-letter swarm in the
## Airlock Bay, the airlock exit, and wide-word navigation around furniture.
## godot --headless --path . --script res://tools/test_level2.gd
## (No compile-time references to game classes; see test_shooting.gd.)

const CELL := 64.0

var _scene: Node
var _player: Node2D
var _director: Node
var _steps: Array[Dictionary] = []
var _i := 0
var _frames := 0
var _failures := 0
var _gs: Node
var _completed := false
var _events: Array[String] = []
var _nav_word: Node2D


func _initialize() -> void:
	_gs = root.get_node("GameState")
	root.get_node("GameFlow").transitions_enabled = false
	_scene = (load("res://levels/level2.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	_player = _scene.get_node("Player")
	_director = _scene.get_node("EncounterDirector")
	_director.event_fired.connect(func(e): _events.append(e))
	_build_steps()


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


func _clear(prefixes: Array) -> void:
	for w in _words():
		for p in prefixes:
			if String(w.group).begins_with(p):
				w.queue_free()
				break


func _hold() -> void:
	for w in _words():
		w.mover = null


func _cell(x: int, y: int) -> Vector2:
	return Vector2(x + 0.5, y + 0.5) * CELL


func _in_rect(w: Node2D, x0: int, y0: int, x1: int, y1: int) -> bool:
	var c := Vector2i((w.global_position / CELL).floor())
	return c.x >= x0 and c.x <= x1 and c.y >= y0 and c.y <= y1


func _move_player(pos: Vector2) -> void:
	_player.global_position = pos
	var cam := _scene.get_node_or_null("LevelCamera") as Node2D
	if cam:
		cam.global_position = pos


## Every staged word of a room is awake, slow, and of the length its group promises.
func _check_room(room: String, long_n: int, medium_n: int, rect: Array) -> bool:
	var longs := _words_in(room + ".1")
	var mediums := _words_in(room + ".2")
	if longs.size() < long_n or mediums.size() < medium_n or (longs + mediums).any(func(w): return w.dormant):
		return false
	_expect(longs.size() == long_n and mediums.size() == medium_n, "%s holds %d long and %d medium words (got %d, %d)" % [room, long_n, medium_n, longs.size(), mediums.size()])
	for w in longs:
		_expect(w.original.length() >= 10, "%s long word, got '%s'" % [room, w.original])
	for w in mediums:
		_expect(w.original.length() >= 5 and w.original.length() < 10, "%s medium word, got '%s'" % [room, w.original])
	for w in longs + mediums:
		_expect(w.speed <= 60.0, "%s word '%s' is slow, got %.0f" % [room, w.original, w.speed])
		_expect(_in_rect(w, rect[0], rect[1], rect[2], rect[3]), "word %s is inside %s" % [w.original, room])
	return true


func _physics_process(_delta: float) -> bool:
	if _i >= _steps.size():
		if _failures == 0:
			print("level2 test OK (%d steps)" % _steps.size())
			quit(0)
		else:
			push_error("level2 test: %d failures" % _failures)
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
	_step("start: Level 1's Cargo room and airlock lie behind the player, far door shut", Callable(), func():
		if _frames < 10:
			return false
		var flow = root.get_node("GameFlow")
		_expect(flow.LEVELS.find("res://levels/level2.tscn") == flow.LEVELS.find("res://levels/level1.tscn") + 1, "Level 2 follows Level 1")
		var cargo = _scene.get_node_or_null("Rooms/Cargo")
		_expect(cargo != null, "a Cargo room exists")
		var cargo_props := _scene.get_node("Props/Solids").get_children().filter(func(n): return String(n.name).begins_with("Cargo_"))
		_expect(cargo_props.size() >= 15, "Cargo is furnished like Level 1's (%d props)" % cargo_props.size())
		_expect(_scene.get_node_or_null("Panels/Cargo") != null, "Cargo's airlock console is there")
		var far = _scene.get_node("Doors/Door2")
		var near = _scene.get_node("Doors/Door1")
		_expect(far.global_position.x < _player.global_position.x and far.global_position.distance_to(_player.global_position) < 4 * CELL, "the airlock's far door is just behind the player")
		_expect(near.global_position.x < far.global_position.x and far.global_position.x - near.global_position.x < 5 * CELL, "the airlock chamber and its near door lie beyond it")
		_expect(not far.get_node("Body").get_child(0).disabled and not near.get_node("Body").get_child(0).disabled, "both airlock doors are shut")
		_expect(_words().all(func(w): return w.global_position.x > 36 * CELL), "no word in Cargo or the airlock")
		var ws := _words_in("Arrival.1")
		_expect(ws.size() == 2, "two Arrival words (got %d)" % ws.size())
		for w in ws:
			_expect(w.original.length() >= 10 and w.speed <= 60.0, "long slow word, got '%s' at %.0f" % [w.original, w.speed])
			_expect(w.global_position.x > _player.global_position.x + 8 * CELL, "word %s waits ahead down the hall, x=%.0f" % [w.original, w.global_position.x])
		_expect(is_equal_approx(_gs.health, 100.0), "full health at start")
		return true, 20)

	_step("every other word is already in place, dormant, and nothing streams", Callable(), func():
		var staged := _words().filter(func(w): return w.dormant)
		_expect(staged.size() == 32, "32 staged words waiting in the rooms ahead (got %d)" % staged.size())
		for w in staged:
			_expect(w.velocity == Vector2.ZERO, "dormant word %s does not move" % w.original)
			_expect(w.global_position.x > 54 * CELL, "staged word %s is beyond the Arrival hall" % w.original)
		for r in _scene.get_node("Rooms").get_children():
			_expect(Array(r.get_meta("streams", [])).is_empty(), "%s has no stream" % r.name)
		var texts := {}
		for w in _words():
			_expect(not texts.has(w.original), "word '%s' appears only once in the level" % w.original)
			texts[w.original] = true
		_expect(_scene.get_node("Props/Decals").get_child_count() >= 25, "destruction decals are placed (%d)" % _scene.get_node("Props/Decals").get_child_count())
		return true)

	_step("Galley: its six words are moving when the player walks in", func():
			_clear(["Arrival."])
			_move_player(_cell(68, 10)),
		func(): return _check_room("Galley", 4, 2, [55, 4, 82, 16]), 60)

	_step("Hydroponics: six words; the heart heals", func():
			_clear(["Galley."])
			_gs.health = 50.0
			_move_player(_cell(65, 28)),
		func():
			if not _check_room("Hydroponics", 4, 2, [52, 22, 79, 34]):
				return false
			_hold()
			_move_player(_scene.get_node("Pickups/Hydroponics_Heart1").global_position)
			return true, 60)

	_step("heart taken", Callable(), func():
		if _scene.get_node_or_null("Pickups/Hydroponics_Heart1") != null:
			return false
		_expect(_gs.health > 70.0, "heart healed to %.0f" % _gs.health)
		return true, 60)

	_step("Junction: two long words wait in the hallway ahead", func():
			_clear(["Hydroponics."])
			_move_player(_cell(82, 32)),
		func():
			var ws := _words_in("Junction.1")
			if ws.size() < 2 or ws.any(func(w): return w.dormant):
				return false
			for w in ws:
				_expect(w.global_position.x > _player.global_position.x + 5 * CELL, "word %s is ahead, x=%.0f" % [w.original, w.global_position.x])
			return true, 60)

	_step("Armory: nothing there until the grenade is taken; the tazer pickup arms auto-aim", func():
			_clear(["Junction."])
			_move_player(_cell(88, 20)),
		func():
			if _frames < 30:
				return false
			_expect(_words_in("Armory.1").is_empty(), "no Armory words before the pickup")
			var tazer = _scene.get_node_or_null("Pickups/Armory_AutoAim1")
			_expect(tazer != null, "the auto-aim pickup sits in the arms store")
			_expect(_scene.get_node_or_null("Pickups/Armory_Flamethrower1") != null, "so does the flamethrower")
			_expect(_scene.get_node_or_null("Pickups/Armory_Rifle1") != null, "and the rifle")
			if tazer:
				_move_player(tazer.global_position)
			return true, 40)

	_step("auto-aim picked up: 100 shots, tazer selected, words still untouched", Callable(),
		func():
			if _scene.get_node_or_null("Pickups/Armory_AutoAim1") != null:
				return false
			_expect(_gs.weapon == _gs.Weapon.AUTO_AIM, "auto-aim is the current weapon")
			_expect(int(_gs.ammo[_gs.Weapon.AUTO_AIM]) == 100, "100 shots (got %d)" % int(_gs.ammo[_gs.Weapon.AUTO_AIM]))
			_expect(_words_in("Armory.1").is_empty(), "the tazer does not spring the ambush")
			_move_player(_scene.get_node("Pickups/Armory_Flamethrower1").global_position)
			return true, 30)

	_step("flamethrower picked up: 50 words of fuel, now the current weapon", Callable(),
		func():
			if _scene.get_node_or_null("Pickups/Armory_Flamethrower1") != null:
				return false
			_expect(_gs.weapon == _gs.Weapon.FLAMETHROWER, "flamethrower is the current weapon")
			_expect(int(_gs.ammo[_gs.Weapon.FLAMETHROWER]) == 50, "50 shots (got %d)" % int(_gs.ammo[_gs.Weapon.FLAMETHROWER]))
			_expect(int(_gs.ammo[_gs.Weapon.AUTO_AIM]) == 100, "auto-aim ammo kept")
			_move_player(_scene.get_node("Pickups/Armory_Rifle1").global_position)
			return true, 30)

	_step("rifle picked up: 20 bursts, now the current weapon", Callable(),
		func():
			if _scene.get_node_or_null("Pickups/Armory_Rifle1") != null:
				return false
			_expect(_gs.weapon == _gs.Weapon.RIFLE, "rifle is the current weapon")
			_expect(int(_gs.ammo[_gs.Weapon.RIFLE]) == 20, "20 bursts (got %d)" % int(_gs.ammo[_gs.Weapon.RIFLE]))
			_expect(_words_in("Armory.1").is_empty(), "no pickup but the grenade springs the ambush")
			return true, 30)

	_step("Armory: picking up the grenade springs four short words from the far ends of the room", func():
			_move_player(_scene.get_node("Pickups/Armory_Grenade1").global_position),
		func():
			var ws := _words_in("Armory.1")
			if ws.size() < 4:
				return false
			_expect(ws.size() == 4, "four ambush words (got %d)" % ws.size())
			_expect(_gs.grenades >= 1, "grenade in hand (%d)" % _gs.grenades)
			_expect(_events.has("pickup:Armory_Grenade1"), "pickup event named after the room")
			for w in ws:
				_expect(w.original.length() < 5, "short word, got '%s'" % w.original)
				_expect(w.speed >= 75.0 and w.speed <= 110.0, "medium speed, got %.0f" % w.speed)
				_expect(_in_rect(w, 82, 19, 96, 23), "word %s spawned inside the Armory" % w.original)
				_expect(w.global_position.distance_to(_player.global_position) >= 5 * CELL, "word %s appears well away from the grenade (%.0f px)" % [w.original, w.global_position.distance_to(_player.global_position)])
			return true, 60)

	_step("Power: seven words already there, the blown generator among them", func():
			_clear(["Armory."])
			_move_player(_cell(98, 44)),
		func():
			if not _check_room("Power", 4, 3, [85, 38, 112, 50]):
				return false
			var solids := _scene.get_node("Props/Solids").get_children()
			_expect(solids.any(func(n): return String(n.name).begins_with("Power_") and n.get_meta("prop", "") == "generator_orange"), "generator_orange in Power")
			_expect(_scene.get_node("Props/Decals").get_children().any(func(n): return n.get_meta("prop", "") == "explosionstain_on_floor_big"), "explosion stain on the Power floor")
			var bosses := _words_in("Power.3")
			_expect(bosses.size() == 1 and bosses[0].kind == "miniboss" and not bosses[0].dormant, "one mini boss awake in Power (got %d)" % bosses.size())
			var shooters := _words_in("Power.4").filter(func(w): return w.kind == "shooter")
			_expect(shooters.size() == 1, "one shooter word in Power (got %d)" % shooters.size())
			_expect(_scene.get_node_or_null("Pickups/Power_Shield1") != null, "a shield pickup waits by the Power entrance")
			return true, 60)

	_step("Airlock Bay: a swarm of nine single letters and nothing else", func():
			_clear(["Power."])
			_move_player(_cell(121, 44)),
		func():
			var ws := _words_in("AirlockBay.1")
			if ws.size() < 9 or ws.any(func(w): return w.dormant):
				return false
			_expect(ws.size() == 9, "nine single letters (got %d)" % ws.size())
			for w in ws:
				_expect(w.original.length() == 1, "single letter, got '%s'" % w.original)
				_expect(w.speed >= 75.0 and w.speed <= 110.0, "medium speed, got %.0f" % w.speed)
				_expect(_in_rect(w, 119, 40, 132, 48), "letter %s is inside the bay" % w.original)
			_expect(_words().filter(func(w): return _in_rect(w, 119, 40, 132, 48) and w.original.length() > 1).is_empty(), "no full words mixed into the bay")
			var bay = _scene.get_node("Rooms/AirlockBay")
			_expect(Array(bay.get_meta("streams", [])).is_empty(), "the letters do not keep coming")
			return true, 60)

	_step("airlock console beside the door opens it", func():
			_hold()
			var panel = _scene.get_node("Panels/Airlock")
			_move_player(panel.global_position),
		func():
			var panel = _scene.get_node("Panels/Airlock")
			if not panel.accepting:
				return false
			var airlock = _scene.get_node("Doors/Airlock")
			_expect(panel.get_node(panel.door_path) == airlock.get_node(airlock.near_door_path), "the console unlocks the near airlock door")
			for ch in panel.code:
				panel.type_letter(ch)
			return panel.opened, 60)

	_step("airlock: through the chamber to level complete",
		func():
			root.get_node("GameFlow").level_completed.connect(func(): _completed = true)
			_move_player(_scene.get_node("Doors/Airlock").global_position),
		func():
			var airlock = _scene.get_node("Doors/Airlock")
			if airlock._far_open and not _completed:
				var far = airlock.get_node(airlock.far_door_path)
				_player.global_position = _player.global_position.move_toward(far.global_position + Vector2(40, 0), 300.0 / 60.0)
			return _completed, 500)

	_step("outcome", Callable(), func():
		_expect(root.get_node("GameFlow").last_outcome == "complete", "level marked complete")
		return true)

	_step("props collide with what is drawn: the player can step past the generator's narrow base", func():
			# The generator's footprint is 2x3 cells, but its base is drawn far narrower than
			# that; the player standing just right of the footprint at its bottom row must be
			# free to walk left toward the picture's real edge.
			_move_player(Vector2(87 * CELL + 14.0, 40 * CELL + 46.0)),
		func():
			if _frames < 2:
				return false
			var body = _scene.get_node("Props/Solids").get_children().filter(func(n): return n.get_meta("cell", Vector2i(-1, -1)) == Vector2i(85, 38))
			_expect(body.size() == 1 and body[0].get_node("CollisionShape2D").shape is ConvexPolygonShape2D, "the generator has an outline collider")
			_expect(not _player.test_move(_player.global_transform, Vector2(-10.0, 0.0)), "the player can walk left from the footprint edge")
			_expect(_player.test_move(_player.global_transform, Vector2(-80.0, 0.0)), "but not through the generator itself")
			return true, 10)

	_step("navigation: a ten-letter word above a Galley table reaches the player beside it", func():
			for w in _words():
				w.queue_free()
			_gs.health = 100.0
			_move_player(_cell(73, 16))
			var spawner = _scene.get_node("WordSpawner")
			var spec = load("res://words/word_types.gd").resolve("grunt", {"speed": "120"})
			_nav_word = spawner.spawn_typed(_cell(70, 15), spec, {"word": "mmmmmmmmmm"}),
		func():
			if not is_instance_valid(_nav_word):
				return false
			var field = _scene.get_node("FlowField")
			if _frames == 1:
				_expect(load("res://navigation/flow_field.gd").class_for(_nav_word.body_width()) >= 2, "a ten-letter word is at least five cells wide (class %d)" % load("res://navigation/flow_field.gd").class_for(_nav_word.body_width()))
				_expect(not field.has_line_of_sight(_nav_word.global_position, _player.global_position, _nav_word.body_width()), "its body has no straight line past the table")
			return _gs.health < 100.0, 600)

	_step("navigation: a word too wide for the player's corridor walks to its mouth and waits", func():
			_nav_word.queue_free()
			_gs.health = 100.0
			_move_player(_cell(86, 25))  # in the 3-wide Armory branch
			var spawner = _scene.get_node("WordSpawner")
			var spec = load("res://words/word_types.gd").resolve("grunt", {"speed": "150"})
			_nav_word = spawner.spawn_typed(_cell(76, 26), spec, {"word": "nanotechnology"}),
		func():
			if _frames == 3:
				_gs.health = 100.0  # the freed Galley word bites once more in the frame it is freed
			if _frames < 600:
				return false
			var c := Vector2i((_nav_word.global_position / CELL).floor())
			_expect(c.y >= 31 and c.x >= 83 and c.x <= 89, "the word came to the Junction under the corridor mouth (cell %s)" % str(c))
			_expect(_nav_word.velocity == Vector2.ZERO, "and waits there rather than pushing at the wall (velocity %s)" % str(_nav_word.velocity))
			_expect(is_equal_approx(_gs.health, 100.0), "no contact while the player is out of reach")
			return true, 610)

	_step("navigation: once the player steps out into the hallway the waiting word attacks", func():
			_move_player(_cell(86, 32)),
		func(): return _gs.health < 100.0, 300)

	_step("navigation: a wide word reaches a player standing against a wall", func():
			_nav_word.queue_free()
			_gs.health = 100.0
			_move_player(_cell(55, 8))
			var spawner = _scene.get_node("WordSpawner")
			var spec = load("res://words/word_types.gd").resolve("grunt", {"speed": "120"})
			_nav_word = spawner.spawn_typed(_cell(66, 13), spec, {"word": "mmmmmmmmmmmmm"}),
		func(): return _gs.health < 100.0, 600)
