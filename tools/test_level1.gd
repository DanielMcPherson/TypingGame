extends SceneTree
## Headless walk through Level 1: words arrive from ahead (never in view, never from
## behind), the Control console opens the door, the Storage trigger fight, the Supply
## heart, the Cargo stream and the airlock exit.
## godot --headless --path . --script res://tools/test_level1.gd
## (No compile-time references to game classes; see test_shooting.gd.)

const CELL := 64.0

var _scene: Node
var _player: Node2D
var _director: Node
var _rooms := {}
var _steps: Array[Dictionary] = []
var _i := 0
var _frames := 0
var _failures := 0
var _gs: Node
var _completed := false
var _events: Array[String] = []
var _count_before := 0
var _awake_before := 0
var _saw_emerging := false
var _nav_word: Node2D
var _aim_len := 0


func _initialize() -> void:
	_gs = root.get_node("GameState")
	root.get_node("GameFlow").transitions_enabled = false
	_scene = (load("res://levels/level1.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	_player = _scene.get_node("Player")
	_director = _scene.get_node("EncounterDirector")
	_director.event_fired.connect(func(e): _events.append(e))
	# The crewmate in Control would change word counts mid-test; park it (tools/test_npc.gd covers it).
	var npcs := _scene.get_node_or_null("NPCs")
	if npcs:
		for n in npcs.get_children():
			n.set("engage_range", 0.0)
			n.set("speed", 0.0)
	for r in _scene.get_node("Rooms").get_children():
		_rooms[r.name] = r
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


## Remove the words of rooms already dealt with. (The headless viewport is square,
## so words in the next room can come "into view" through walls early; never free
## those, or the next step finds them missing.)
func _clear(prefixes: Array) -> void:
	for w in _words():
		for p in prefixes:
			if String(w.group).begins_with(p):
				w.queue_free()
				break


func _cell(x: int, y: int) -> Vector2:
	return Vector2(x + 0.5, y + 0.5) * CELL


func _move_player(pos: Vector2) -> void:
	_player.global_position = pos
	var cam := _scene.get_node_or_null("LevelCamera") as Node2D
	if cam:
		cam.global_position = pos


func _physics_process(_delta: float) -> bool:
	if _i >= _steps.size():
		if _failures == 0:
			print("level1 test OK (%d steps)" % _steps.size())
			quit(0)
		else:
			push_error("level1 test: %d failures" % _failures)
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
	_step("start: staged words wait dormant in the other rooms, none in the Lab", Callable(), func():
		if _frames < 60:
			return false
		_expect(_words_in("Lab.1").is_empty(), "no Lab words in the first second")
		var staged := _words().filter(func(w): return w.dormant)
		_expect(staged.size() == 29, "29 staged words waiting (got %d)" % staged.size())
		for w in staged:
			_expect(w.global_position.x > 21 * CELL or w.global_position.y > 30 * CELL, "staged word %s is outside the Lab" % w.original)
			_expect(w.velocity == Vector2.ZERO, "dormant word %s does not move" % w.original)
		_expect(_scene.get_node_or_null("Alarm") == null, "no alarm in Level 1")
		return true, 70)

	_step("Lab words arrive after a delay, from the corridor to Control (off screen)", Callable(),
		func():
			var ws := _words_in("Lab.1")
			if ws.size() < 2:
				return false
			for w in ws:
				_expect(w.global_position.x > 25 * CELL, "word %s spawned ahead, x=%.0f" % [w.original, w.global_position.x])
			_expect(_frames > 100, "arrival was delayed (%d frames)" % _frames)
			_expect(is_equal_approx(_gs.health, 100.0), "level starts at full health, got %.0f" % _gs.health)
			for w in ws:
				_expect(w.original.length() < 5, "short word, got '%s'" % w.original)
				_expect(w.speed <= 60.0, "slow speed, got %.0f" % w.speed)
			var lab_props := _scene.get_node("Props/Solids").get_children().filter(func(n): return String(n.name).begins_with("Lab_"))
			_expect(lab_props.size() >= 8, "Lab is furnished (%d props)" % lab_props.size())
			_expect(_scene.get_node_or_null("Signs") != null, "floor signs layer exists")
			return true, 300)

	_step("Lab stream spawns more words while the player stays", Callable(),
		func(): return _words_in("Lab.2").size() >= 1, 700)

	_step("entering Control wakes its 6 staged words",
		func(): _move_player(_cell(36, 6)),
		func():
			var ws := _words_in("Control.1") + _words_in("Control.2")
			if ws.size() < 6 or ws.any(func(w): return w.dormant):
				return false
			for w in _words_in("Control.1"):
				_expect(w.original.length() >= 10, "long word, got '%s'" % w.original)
			_expect(_words_in("Storage.1").all(func(w): return w.dormant), "Storage words still dormant")
			return true, 60)

	_step("standing at the Lockdown console (on the wall by the door)", func():
			for w in _words():
				w.mover = null  # hold the words so contact damage does not muddy the checks
			_move_player(_scene.get_node("Panels/Lockdown").global_position),
		func():
			var panel = _scene.get_node("Panels/Lockdown")
			if not panel.accepting:
				return false
			_expect(panel.ui.get_node_or_null("Message") == null, "no message on a door lock")
			var frame_y: float = panel.ui.global_position.y
			var door = panel.get_node(panel.door_path)
			_expect(frame_y < door.global_position.y, "readout sits above the door (inside the room)")
			return true, 30)

	_step("typing at the console spawns nothing", func():
			_count_before = _words().size()
			_awake_before = _words().filter(func(w): return not w.dormant).size()
			var panel = _scene.get_node("Panels/Lockdown")
			_expect(panel.type_letter(panel.code[0]), "first code letter accepted"),
		func():
			if _frames < 30:
				return false
			_expect(_words().size() == _count_before, "word count unchanged by typing (%d -> %d)" % [_count_before, _words().size()])
			_expect(_words().filter(func(w): return not w.dormant).size() == _awake_before, "no word woke from typing")
			return true, 40)

	_step("typing the code opens the Control door", func():
			var panel = _scene.get_node("Panels/Lockdown")
			for ch in panel.code.substr(1):
				panel.type_letter(ch)
			_expect(panel.opened, "Lockdown unlocked"),
		func():
			var panel = _scene.get_node("Panels/Lockdown")
			var door = panel.get_node(panel.door_path)
			return door.get_node("Body").get_child(0).disabled and _player.typing_enabled, 120)

	_step("Passage: its 3 staged words move once in view", func():
			_clear(["Lab.", "Control."])
			_move_player(_cell(36, 18)),
		func():
			var ws := _words_in("Passage.1")
			return ws.size() == 3 and not ws.any(func(w): return w.dormant), 60)

	_step("Storage: its 6 words are moving as soon as they are in view", func():
			_clear(["Passage."])
			_move_player(_cell(39, 32)),
		func():
			var ws := _words_in("Storage.1")
			return ws.size() == 6 and not ws.any(func(w): return w.dormant), 60)

	_step("Storage vent stream: words slide out of the wall vents behind the player", Callable(),
		func():
			var ws := _words_in("Storage.3")
			if ws.is_empty():
				return false
			var w = ws[0]
			if w.emerging:
				_saw_emerging = true
				_expect(w.z_index < 0 and w.collision_layer == 0, "emerging word is under the wall and not solid")
				_expect(w.global_position.y < _cell(0, 31).y, "emerging word %s has not yet reached its floor cell, y=%.0f" % [w.original, w.global_position.y])
				_expect(w.global_position.y >= _cell(0, 30).y - 1.0, "emerging word %s starts in the face-strip cell, y=%.0f" % [w.original, w.global_position.y])
				return false
			_expect(_saw_emerging, "the vent word was seen emerging")
			_expect(absf(w.global_position.y - _cell(0, 31).y) < 2.0 and w.z_index == 8 and w.collision_layer == 8, "vent word %s finished on the floor cell below the vent, solid again" % w.original)
			return true, 700)

	_step("words never look different while dormant", Callable(), func():
		for w in _words():
			_expect(w.label.modulate == Color.WHITE, "word %s label is plain white" % w.original)
		return true)

	_step("Supply closet: two staged words wake, the heart heals", func():
			_clear(["Storage."])
			_gs.health = 60.0
			_move_player(_scene.get_node("Pickups/Supply_Heart1").global_position),
		func():
			if _scene.get_node_or_null("Pickups/Supply_Heart1") != null:
				return false
			_expect(_gs.health > 75.0, "heart healed to %.0f" % _gs.health)
			var ws := _words_in("Supply.1")
			_expect(ws.size() == 2 and not ws.any(func(w): return w.dormant), "both closet words in view and moving (count %d, dormant %s, positions %s, player %s)" % [ws.size(), str(ws.map(func(w): return w.dormant)), str(ws.map(func(w): return w.global_position)), str(_player.global_position)])
			return true, 60)

	_step("Cargo: all 8 words are in view on entry and moving; grenade pickup", func():
			_clear(["Supply."])
			_move_player(_scene.get_node("Pickups/Cargo_Grenade1").global_position),
		func():
			var ws := _words_in("Cargo.1") + _words_in("Cargo.2")
			return ws.size() == 8 and not ws.any(func(w): return w.dormant) and _gs.grenades == 1, 60)

	_step("Cargo vent stream keeps the pressure on", Callable(),
		func(): return _words_in("Cargo.3").size() >= 1, 400)

	_step("airlock console opens the near door", func():
			for w in _words():
				w.mover = null
			var panel = _scene.get_node("Panels/Airlock")
			_move_player(panel.global_position)
			# Bring the parked crewmate along so the airlock has a companion to wait for.
			var n = _scene.get_node_or_null("NPCs/Npc1")
			if n:
				n.speed = 250.0
				n.rescued = true
				n.global_position = panel.global_position + Vector2(-120, 0),
		func():
			var panel = _scene.get_node("Panels/Airlock")
			if not panel.accepting:
				return false
			for ch in panel.code:
				panel.type_letter(ch)
			return panel.opened, 60)

	_step("airlock: through the chamber to level complete",
		func():
			var flow = root.get_node("GameFlow")
			flow.level_completed.connect(func(): _completed = true)
			var airlock = _scene.get_node("Doors/Airlock")
			_expect(airlock.get_node_or_null(airlock.far_door_path) != null, "far door exists")
			_move_player(airlock.global_position),
		func():
			var airlock = _scene.get_node("Doors/Airlock")
			if airlock._far_open and not _completed:
				var far = airlock.get_node(airlock.far_door_path)
				_player.global_position = _player.global_position.move_toward(far.global_position + Vector2(40, 0), 300.0 / 60.0)
			return _completed, 500)

	_step("outcome", Callable(), func():
		_expect(root.get_node("GameFlow").last_outcome == "complete", "level marked complete")
		var n = _scene.get_node_or_null("NPCs/Npc1")
		var airlock = _scene.get_node("Doors/Airlock")
		if n:
			_expect(airlock.get_overlapping_bodies().has(n) or n.global_position.distance_to(airlock.global_position) < 160.0, "crewmate made it into the airlock (%.0f px from its centre)" % n.global_position.distance_to(airlock.global_position))
			_expect(not _gs.companion.is_empty() and is_equal_approx(float(_gs.companion.get("max_health", 0)), 150.0), "companion carried over with its health (%s)" % str(_gs.companion))
		return true)

	_step("the companion arrives with the player in the next level", func():
			root.remove_child(_scene)
			_scene.free()
			_scene = (load("res://levels/level1.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_player = _scene.get_node("Player"),
		func():
			var c = _scene.get_node_or_null("NPCs/Companion")
			if c == null:
				return false
			_expect(c.rescued, "arrives already following")
			_expect(is_equal_approx(float(c.max_health), 150.0), "keeps its maximum health (%.0f)" % c.max_health)
			_expect(c.global_position.distance_to(_player.global_position) < 200.0, "starts beside the player")
			_expect(_scene.get_node_or_null("NPCs/Npc1") != null, "the level's own cornered crewmate is still there too")
			return true, 30)

	_step("navigation: a word in Storage's corner reaches the player up the corridor", func():
			for w in _words():
				w.queue_free()
			_move_player(_cell(39, 28))
			var spawner = _scene.get_node("WordSpawner")
			_nav_word = spawner.spawn_at(_cell(32, 32), 1, 160.0)
			_nav_word.set_meta("test", true),
		func():
			if not is_instance_valid(_nav_word):
				return false
			var field = _scene.get_node("FlowField")
			if _frames == 1:
				_expect(field.walkable.size() > 1000, "flow field knows the floor (%d cells)" % field.walkable.size())
				_expect(not field.walkable.has(Vector2i(31, 31)), "solid props are not walkable")
				_expect(not field.has_line_of_sight(_nav_word.global_position, _player.global_position, _nav_word.body_width()), "no straight line from the corner to the corridor")
			return _nav_word.global_position.y < _cell(0, 30).y, 900)

	_step("navigation: a three-cell-wide word takes the corridor centred, body intact", func():
			if is_instance_valid(_nav_word):
				_nav_word.queue_free()
			_move_player(_cell(39, 28))
			var spawner = _scene.get_node("WordSpawner")
			_nav_word = spawner.spawn_at(_cell(55, 41), 1, 160.0)
			_nav_word.setup("particular", 160.0)
			var w: float = _nav_word.body_width()
			_expect(is_equal_approx(w, _nav_word._hurt_shape.size.x - 12.0), "body is the full text width (%.0f px)" % w)
			_expect(w > 64.0 and w <= 192.0, "'particular' is a three-cell word (%.0f px)" % w),
		func():
			if not is_instance_valid(_nav_word):
				return false
			if _nav_word.global_position.y < _cell(0, 29).y:
				_expect(absf(_nav_word.global_position.x - _cell(39, 0).x) < 8.0, "in the corridor the word is centred (x=%.0f)" % _nav_word.global_position.x)
			return _nav_word.global_position.y < _cell(0, 30).y, 1200)

	_step("navigation: a word too wide for the corridor does not enter it", func():
			if is_instance_valid(_nav_word):
				_nav_word.queue_free()
			var spawner = _scene.get_node("WordSpawner")
			_nav_word = spawner.spawn_at(_cell(39, 33), 1, 160.0)
			_nav_word.setup("characteristically", 160.0)
			_expect(_nav_word.body_width() > 192.0, "'characteristically' is wider than three cells (%.0f px)" % _nav_word.body_width()),
		func():
			if _frames < 240:
				return false
			_expect(_nav_word.global_position.y > _cell(0, 31).y - 40.0, "too-wide word stayed in the room (y=%.0f)" % _nav_word.global_position.y)
			return true, 250)

	_step("crewmate navigation: from Storage's corner it comes up the corridor to the player", func():
			if is_instance_valid(_nav_word):
				_nav_word.queue_free()
			var n = _scene.get_node("NPCs/Npc1")
			n.speed = 250.0
			n.rescued = true
			n.engage_range = 0.0
			n.global_position = _cell(32, 32)
			_move_player(_cell(39, 27)),
		func():
			var n = _scene.get_node("NPCs/Npc1")
			return n.global_position.distance_to(_player.global_position) <= n.follow_distance + 6.0, 900)

	_step("crewmate navigation: it settles without flicker", Callable(),
		func():
			var n = _scene.get_node("NPCs/Npc1")
			if _frames < 60:
				return false
			_expect(n.velocity.length() < 1.0, "standing still at follow distance (speed %.0f)" % n.velocity.length())
			n.speed = 0.0
			n.global_position = _cell(6, 7)  # park it far away: words chase the nearest of player and crewmate
			return true, 70)

	_step("aim: a word half hidden behind the corridor wall is hit on its visible part", func():
			if is_instance_valid(_nav_word):
				_nav_word.queue_free()
			_move_player(_cell(39, 27))
			var spawner = _scene.get_node("WordSpawner")
			_nav_word = spawner.spawn_at(Vector2(2480.0, _cell(0, 31).y), 1, 0.0)
			_nav_word.setup("nanotechnology", 0.0)
			_nav_word.mover = null
			var muzzle: Vector2 = _player.get_node("Muzzle").global_position
			var aim: Vector2 = _nav_word.aim_point(muzzle)
			_expect(aim.distance_to(_nav_word.hit_point()) > 20.0, "aim moved off the hidden first letter")
			_expect(aim.x > _cell(38, 0).x - 32.0 and aim.x < _cell(40, 0).x + 32.0, "aim lies within the corridor mouth (x=%.0f)" % aim.x)
			_aim_len = _nav_word.display.length()
			_expect(_player.get_node("Muzzle/Shooter").type_letter("n"), "player fires at the hidden word"),
		func():
			if not is_instance_valid(_nav_word):
				return false
			if _frames > 5:
				_expect(_nav_word.claimed_by != null or _nav_word.display.length() < _aim_len, "target not released by a wall hit")
			return _nav_word.display.length() < _aim_len, 90)

	_step("navigation: through a doorway into the Supply closet", func():
			if is_instance_valid(_nav_word):
				_nav_word.queue_free()
			_move_player(_cell(23, 36))
			var spawner = _scene.get_node("WordSpawner")
			_nav_word = spawner.spawn_at(_cell(44, 40), 1, 160.0),
		func():
			if not is_instance_valid(_nav_word):
				return false
			return _nav_word.global_position.distance_to(_player.global_position) < CELL * 1.5, 900)
