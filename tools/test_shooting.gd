extends SceneTree
## Headless smoke test of the shooting core on tests/shooting_test.tscn.
## godot --headless --path . --script res://tools/test_shooting.gd
##
## Note: this script must not name game classes (Word, Shooter, GameState) at
## compile time. In --script mode it is compiled before autoload globals exist,
## and any game script pulled in then fails to compile and stays failed. Game
## scripts compile later, when the scene instantiates, and see the autoloads.

var _scene: Node
var _player: Node
var _shooter: Node
var _proj: Node
var _w := {}
var _steps: Array[Dictionary] = []
var _i := 0
var _frames := 0
var _failures := 0
var _shooter2: Node
var _touch_word: Node
var _health_after_touch := 0.0
var _gs: Node   # GameState autoload, fetched from the tree (not a global in --script mode)
const RELEASE_ESC := 0  # Word.ReleaseReason.ESC


func _initialize() -> void:
	_gs = root.get_node_or_null("GameState")
	if _gs == null:
		push_error("GameState autoload not found under root; children: %s" % [root.get_children()])
		quit(1)
		return
	_scene = (load("res://tests/shooting_test.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	_player = _scene.get_node("Player")
	_shooter = _player.get_node("Muzzle/Shooter")
	_proj = _scene.get_node("Projectiles")
	for w in _scene.get_node("Words").get_children():
		_w[w.text] = w
		w.mover = null  # stationary regardless of speed, so speed can be asserted
	_build_steps()


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: %s" % msg)


func _step(name: String, action: Callable, until: Callable, timeout := 120) -> void:
	_steps.append({"name": name, "action": action, "until": until, "timeout": timeout, "started": false})


func _physics_process(_delta: float) -> bool:
	if _i >= _steps.size():
		if _failures == 0:
			print("shooting test OK (%d steps)" % _steps.size())
			quit(0)
		else:
			push_error("shooting test: %d failures" % _failures)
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


func _valid(n) -> bool:
	return is_instance_valid(n) and not n.is_queued_for_deletion()


func _word(name: String) -> Node:
	var w = _w.get(name)
	return w if _valid(w) else null


func _build_steps() -> void:
	# Words are looked up at call time so lambdas never capture freed objects.
	var ape = _w["ape"]
	var ate = _w["ate"]
	var apple = _w["apple"]
	var zoo = _w["zoo"]
	var moon = _w["moon"]

	_step("settle", Callable(), func(): return _frames >= 3)

	_step("type a: three targets, remainder shrinks, display not yet",
		func():
			ape.speed = 100.0
			_expect(_shooter.type_letter("a"), "type_letter('a') should fire")
			_expect(_shooter.targets.size() == 3, "3 targets, got %d" % _shooter.targets.size())
			_expect(ape.remaining() == "pe", "ape remaining 'pe', got '%s'" % ape.remaining())
			_expect(ape.display == "ape", "ape display unchanged before arrival")
			_expect(_proj.get_child_count() == 3, "3 bullets in flight, got %d" % _proj.get_child_count())
			_expect(ape.label.label_settings.font_color == ape.color_targeted, "targeted word is coloured")
			_expect(zoo.label.label_settings.font_color == zoo.color_normal, "untargeted word keeps normal colour"),
		func(): return true)

	_step("bullets arrive: displays lose first letter",
		Callable(),
		func():
			if ape.display == "pe" and ate.display == "te" and apple.display == "pple":
				# Player is below-left of ape, so the shove points up and right.
				_expect(ape._knockback.x > 0.0 and ape._knockback.y < 0.0, "knockback follows bullet travel, got %s" % ape._knockback)
				_expect(absf(apple._knockback.y) > 1.0, "apple (below-right of player) knocked with a vertical component, got %s" % apple._knockback)
				return true
			return false)
	_step("score after 3 letters", Callable(), func():
		_expect(_gs.score == 3, "score 3, got %d" % _gs.score)
		return true)

	_step("type p: 'ate' restored instantly, others narrow",
		func():
			_shooter.type_letter("p")
			_expect(not _shooter.targets.has(ate), "ate dropped from targets")
			_expect(ate.display == "ate" and ate.in_flight.is_empty(), "ate restored instantly, got '%s'" % ate.display)
			_expect(ape.remaining() == "e", "ape remaining 'e', got '%s'" % ape.remaining())
			_expect(apple.remaining() == "ple", "apple remaining 'ple', got '%s'" % apple.remaining()),
		func(): return true)

	_step("type x: misfire, mistake counted, targets speed up",
		func():
			_expect(not _shooter.type_letter("x"), "type_letter('x') should misfire")
			_expect(_gs.mistakes == 1, "mistakes 1, got %d" % _gs.mistakes)
			_expect(is_equal_approx(ape.speed, 110.0), "ape speed 110 after misfire, got %.1f" % ape.speed),
		func(): return true)

	_step("finish ape, then start moon before ape's bullets land",
		func():
			_shooter.type_letter("e")
			_expect(not _shooter.targets.has(apple) and apple.display == "apple", "apple restored when 'e' went to ape only")
			_expect(ape.remaining().is_empty() and ape.display == "pe", "ape fully typed, letters still in flight")
			_expect(_shooter.type_letter("m"), "next word starts while ape is pending")
			_expect(ape.display == "pe" and ape.in_flight.size() == 2, "finished word must not be restored by the next word (display '%s', %d bullets)" % [ape.display, ape.in_flight.size()])
			_expect(moon.claimed_by == _shooter, "moon claimed"),
		func(): return _word("ape") == null, 200)
	_step("words counted; moon is the only target", Callable(), func():
		_expect(_gs.words == 1, "words 1, got %d" % _gs.words)
		_expect(_shooter.targets.size() == 1 and _shooter.targets[0] == moon, "only moon targeted")
		return true)

	_step("regrow: moon lost a letter, then ESC",
		Callable(),
		func(): return moon.display == "oon")
	_step("ESC releases", func():
			_shooter.release_all(RELEASE_ESC)
			_expect(moon.claimed_by == null and _shooter.targets.is_empty(), "moon released by ESC"),
		func(): return moon.display == "moon", 120)

	_step("finish apple from scratch",
		func():
			for ch in ["a", "p", "p", "l", "e"]:
				_shooter.type_letter(ch),
		func(): return _word("apple") == null, 200)
	_step("ate restored by disambiguation", Callable(), func():
		_expect(ate.display == "ate" and ate.claimed_by == null, "ate untouched after apple, got '%s'" % ate.display)
		return true)

	_step("wall: zoo bullet blocked, zoo released, no letters lost",
		func(): _expect(_shooter.type_letter("z"), "type_letter('z') should fire at zoo"),
		func(): return zoo.claimed_by == null and _shooter.targets.is_empty())
	_step("zoo intact after wall hit", Callable(), func():
		_expect(zoo.display == "zoo", "zoo display intact, got '%s'" % zoo.display)
		return _proj.get_child_count() == 0)

	_step("no accidental steal: an unclaimed word taking the letter leaves the NPC's word alone",
		func():
			var scene := load("res://words/Word.tscn") as PackedScene
			var nut: Node2D = scene.instantiate()
			nut.text = "nut"
			nut.speed = 0.0
			_scene.get_node("Words").add_child(nut)
			nut.global_position = Vector2(1000, 700)
			var net: Node2D = scene.instantiate()
			net.text = "net"
			net.speed = 0.0
			_scene.get_node("Words").add_child(net)
			net.global_position = Vector2(1300, 700)
			var npc_shooter: Node = load("res://weapons/shooter.gd").new()
			npc_shooter.can_steal = false
			_scene.add_child(npc_shooter)
			npc_shooter.global_position = Vector2(700, 700)
			_expect(npc_shooter.type_letter("n"), "NPC shooter fires at the n words")
			if net.claimed_by == npc_shooter:
				net.release(0)  # leave it holding only nut
			_expect(nut.claimed_by == npc_shooter, "nut is the NPC's word")
			_expect(net.claimed_by == null, "net is free")
			_expect(_shooter.targets.is_empty(), "player holds nothing before typing")
			_expect(_shooter.type_letter("n"), "player types 'n'")
			_expect(net.claimed_by == _shooter, "the player gets the free word")
			_expect(nut.claimed_by == npc_shooter, "the NPC keeps nut")
			_shooter.release_all(0)
			npc_shooter.release_all(0)
			nut.queue_free()
			net.queue_free()
			npc_shooter.queue_free(),
		func(): return _proj.get_child_count() == 0, 120)

	_step("knockback grace: a bullet blocked right after a hit gives its letter back and keeps the claim",
		func():
			var scene := load("res://words/Word.tscn") as PackedScene
			var hut: Node2D = scene.instantiate()
			hut.name = "Hut"
			hut.text = "hut"
			hut.speed = 0.0
			_scene.get_node("Words").add_child(hut)
			hut.global_position = Vector2(1600, 1000)  # behind the wall from the player
			hut.apply_knockback(Vector2.RIGHT)  # what a landing hit does: starts the grace
			_expect(hut.in_grace(), "grace window open after a hit")
			_expect(_shooter.type_letter("h"), "player fires at hut"),
		func():
			var hut = _scene.get_node("Words/Hut")
			if _frames < 5 or not hut.in_flight.is_empty():
				return false
			_expect(hut.claimed_by == _shooter, "hut still claimed after its bullet met the wall")
			_expect(hut.remaining() == "hut" and hut.display == "hut", "the blocked letter is back to be typed again ('%s')" % hut.remaining())
			return true, 150)

	_step("knockback grace: leaving the screen right after a hit keeps the claim until the grace ends",
		func():
			var hut = _scene.get_node("Words/Hut")
			hut.apply_knockback(Vector2.RIGHT)
			hut.global_position = Vector2(6000, 6000),
		func():
			var hut = _scene.get_node("Words/Hut")
			if _frames == 30:
				_expect(hut.claimed_by == _shooter, "still claimed half a second off screen")
			if _frames < 110:
				return false
			_expect(hut.claimed_by == null, "released once the grace ran out")
			_shooter.release_all(0)
			hut.queue_free()
			return true, 120)

	_step("knockback is capped: a burst of hits shoves about a cell, not across the room",
		func():
			var scene := load("res://words/Word.tscn") as PackedScene
			var cap: Node2D = scene.instantiate()
			cap.name = "Cap"
			cap.text = "cap"
			cap.speed = 0.0
			_scene.get_node("Words").add_child(cap)
			cap.global_position = Vector2(900, 300)
			for i in 6:
				cap.apply_knockback(Vector2.RIGHT),
		func():
			var cap = _scene.get_node("Words/Cap")
			if _frames < 90:
				return false
			var moved: float = cap.global_position.x - 900.0
			_expect(moved > 20.0 and moved < 90.0, "six stacked hits moved the word %.0f px" % moved)
			cap.queue_free()
			return true, 100)

	_step("steal: second shooter claims moon, player takes it over",
		func():
			_shooter2 = load("res://weapons/shooter.gd").new()
			_shooter2.can_steal = false
			_scene.add_child(_shooter2)
			_shooter2.global_position = Vector2(400, 200)
			_expect(_shooter2.type_letter("m"), "shooter2 fires at moon")
			_expect(moon.claimed_by == _shooter2, "moon claimed by shooter2")
			_expect(_shooter.type_letter("m"), "player fires at NPC-claimed moon")
			_expect(moon.claimed_by == _shooter, "moon now claimed by player")
			_expect(_shooter2.targets.is_empty(), "shooter2 lost its target")
			_expect(moon.in_flight.size() == 1, "one bullet in flight after steal, got %d" % moon.in_flight.size()),
		func(): return true)

	_step("input wiring: key event reaches the shooter",
		func():
			var ev := InputEventKey.new()
			ev.keycode = KEY_O
			ev.pressed = true
			ev.unicode = 111
			Input.parse_input_event(ev)
			Input.flush_buffered_events()
			var shifted := InputEventKey.new()
			shifted.keycode = KEY_W
			shifted.pressed = true
			shifted.shift_pressed = true
			_expect(_shooter.letter_from_event(shifted) == "", "shift+W is movement, not a letter")
			var echo := InputEventKey.new()
			echo.keycode = KEY_A
			echo.pressed = true
			echo.echo = true
			_expect(_shooter.letter_from_event(echo) == "", "echo ignored"),
		func(): return moon.remaining() == "on", 10)

	_step("contact damage and explosion",
		func():
			_shooter.release_all(RELEASE_ESC)
			_touch_word = (load("res://words/Word.tscn") as PackedScene).instantiate()
			_scene.get_node("Words").add_child(_touch_word)
			_touch_word.mover = null
			_touch_word.global_position = _player.global_position + Vector2(20, 0)
			_touch_word.setup("hurt", 0.0),
		func(): return _gs.health < 100.0, 30)
	_step("explodes after touching", func(): _health_after_touch = _gs.health,
		func(): return not _valid(_touch_word), 260)
	_step("loot: a word with a 100% loot chance leaves a heart or a grenade where it dies", func():
			var scene := load("res://words/Word.tscn") as PackedScene
			var w: Node2D = scene.instantiate()
			w.name = "Loot"
			w.text = "gem"
			w.speed = 0.0
			_scene.get_node("Words").add_child(w)
			w.global_position = Vector2(700, 200)
			w.loot_chance = 100.0
			w.die(_shooter),
		func():
			var drops := _scene.get_tree().get_nodes_in_group("pickups").filter(func(p): return String(p.name).begins_with("Loot"))
			if drops.is_empty():
				return false
			_expect(drops.size() == 1, "one drop (%d)" % drops.size())
			_expect(drops[0].kind in [0, 1], "a heart or a grenade")
			_expect(drops[0].global_position.distance_to(Vector2(700, 200)) < 2.0, "dropped where the word died")
			drops[0].queue_free()
			return true, 10)

	_step("explosion damage applied", Callable(), func():
		_expect(_gs.health < _health_after_touch - 3.0, "explosion took health (%.1f -> %.1f)" % [_health_after_touch, _gs.health])
		_expect(_player.get_node_or_null("ElectricAura") != null, "the sparking aura plays on the player")
		return true)
