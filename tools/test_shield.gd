extends SceneTree
## Headless test of the shield bubble (GDD 7.6, the prototype's Shield) on
## tests/shooting_test.tscn: the pickup raises a full bubble, a pressing word wears it
## down while the player takes no damage, a letter bullet chips it and dies, it pops below
## 40% and damage resumes, a second pickup refills and never stacks.
## godot --headless --path . --script res://tools/test_shield.gd

var _scene: Node
var _player: Node2D
var _spawner: Node
var _gs: Node
var _word: Node2D
var _size_when_touched := -1.0
var _steps: Array[Dictionary] = []
var _i := 0
var _frames := 0
var _failures := 0


func _initialize() -> void:
	_gs = root.get_node("GameState")
	root.get_node("GameFlow").transitions_enabled = false
	_scene = (load("res://tests/shooting_test.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	_player = _scene.get_node("Player")
	_spawner = load("res://words/word_spawner.gd").new()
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


func _shield() -> Node:
	return _player.get_node_or_null("Shield")


func _pickup() -> void:
	var pk = (load("res://pickups/Pickup.tscn") as PackedScene).instantiate()
	pk.kind = 5
	_scene.add_child(pk)
	pk.global_position = _player.global_position


func _physics_process(_delta: float) -> bool:
	if _i >= _steps.size():
		if _failures == 0:
			print("shield test OK (%d steps)" % _steps.size())
			quit(0)
		else:
			push_error("shield test: %d failures" % _failures)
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
	_step("pickup: a full bubble around the player, shown on the HUD state", func():
			for w in _words():
				w.queue_free()
			_player.global_position = Vector2(400, 540)
			_gs.health = 100.0
			_pickup(),
		func():
			var sh = _shield()
			if sh == null:
				return false
			_expect(is_equal_approx(sh.size, 1.0), "bubble at full size")
			_expect(sh.collision_layer == 32, "bubble on the shield layer")
			_expect(is_equal_approx(_gs.shield, 1.0), "GameState reports a full shield")
			return true, 30)

	_step("a word pressing on the bubble wears it down and cannot hurt the player", func():
			var spec = load("res://words/word_types.gd").resolve("grunt", {"speed": "220"})
			_word = _spawner.spawn_typed(Vector2(760, 540), spec, {"word": "box"}),
		func():
			var sh = _shield()
			if sh == null:
				return false
			var touching: bool = sh._touch.get_overlapping_bodies().has(_word)
			if touching and _size_when_touched < 0.0:
				_size_when_touched = sh.size
			if _size_when_touched < 0.0 or _frames < 150:
				return false
			_expect(sh.size < _size_when_touched - 0.03, "bubble shrank while pressed (%.3f -> %.3f)" % [_size_when_touched, sh.size])
			_expect(is_equal_approx(_gs.health, 100.0), "player untouched behind the bubble (health %.0f)" % _gs.health)
			_expect(_word.global_position.distance_to(_player.global_position) > 60.0, "the word is held off (%.0f px)" % _word.global_position.distance_to(_player.global_position))
			return true, 400)

	_step("a letter bullet chips the bubble by 1% and is spent", func():
			_word.queue_free()
			var sh = _shield()
			sh.refill()
			var lb: Node2D = (load("res://words/LetterBullet.tscn") as PackedScene).instantiate()
			lb.name = "TestLetter"
			_scene.get_node("Words").add_child(lb)
			lb.global_position = _player.global_position + Vector2(300, 0)
			lb.fire("k", Vector2.LEFT, 400.0),
		func():
			var lb = _scene.get_node_or_null("Words/TestLetter")
			if lb != null and not lb._dying:
				return false
			var sh = _shield()
			_expect(sh != null and absf(sh.size - 0.99) < 0.02, "bubble at 99%% after one letter (%.3f)" % (sh.size if sh else -1.0))
			_expect(is_equal_approx(_gs.health, 100.0), "the letter did not reach the player")
			return true, 120)

	_step("below 40% the bubble pops and words reach the player again", func():
			var sh = _shield()
			sh.size = 0.42
			sh._apply()
			var spec = load("res://words/word_types.gd").resolve("grunt", {"speed": "220"})
			_word = _spawner.spawn_typed(Vector2(760, 540), spec, {"word": "hut"}),
		func():
			if _shield() != null:
				return false
			_expect(is_equal_approx(_gs.shield, 0.0), "HUD state cleared on pop")
			return _gs.health < 100.0, 500)

	_step("a new pickup raises a new bubble; another refills it and never stacks", func():
			_word.queue_free()
			_pickup(),
		func():
			var sh = _shield()
			if sh == null:
				return false
			if _frames == 3:
				sh.size = 0.7
				sh._apply()
				_pickup()
			if _frames < 6:
				return false
			var shields := _player.get_children().filter(func(c): return c.has_method("take_bullet_hit"))
			_expect(shields.size() == 1, "one bubble only (%d)" % shields.size())
			_expect(is_equal_approx(_shield().size, 1.0), "second pickup refilled it")
			return true, 30)

	_step("a carried bubble comes back at the strength it had (GDD 9.3)", func():
			var sh = _shield()
			if sh:
				sh.queue_free()
			_gs.set_shield(0.0),
		func():
			if _shield() != null:
				return false
			# what a level does with a shield carried in from the last one
			_player.restore_shield(0.62)
			var sh = _shield()
			_expect(sh != null, "a bubble was raised")
			if sh == null:
				return true
			_expect(is_equal_approx(sh.fraction(), 0.62),
				"raised at the fraction it was carrying, not full (%.3f)" % sh.fraction())
			_expect(is_equal_approx(_gs.shield, 0.62), "and the HUD agrees (%.3f)" % _gs.shield)
			_expect(sh.size > sh.min_size, "above the pop threshold (size %.3f)" % sh.size)
			# a shield too weak to have survived is not resurrected
			sh.queue_free()
			_gs.set_shield(0.0)
			return true, 30)

	_step("nothing is raised for a shield the player did not have", Callable(),
		func():
			if _shield() != null:
				return false
			_player.restore_shield(0.0)
			_expect(_shield() == null, "no bubble from a zero fraction")
			return true, 30)
