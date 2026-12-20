extends SceneTree
## Headless test of the final boss (GDD 5.9, words/boss_brain.gd) on
## tests/shooting_test.tscn: a cycle of word -> minions -> shield; untargetable while
## shielded; the shield breaks only when the brood is dead; smaller each cycle and a
## more broken shield; the last word kills it; `flee_after` makes it run and raise
## "fled:<group>"; `start` resumes a fight part way through.
## godot --headless --path . --script res://tools/test_boss.gd
## (No compile-time references to game classes; see test_shooting.gd.)

var _scene: Node
var _player: Node2D
var _shooter: Node
var _spawner: Node
var _boss: Node2D
var _steps: Array[Dictionary] = []
var _i := 0
var _frames := 0
var _failures := 0
var _boss_died := false
var _events: Array[String] = []
var _sizes: Array[int] = []


class FakeDirector extends Node:
	var events: Array[String]
	func fire_event(e: String) -> void:
		events.append(e)


func _initialize() -> void:
	root.get_node("GameFlow").transitions_enabled = false
	_scene = (load("res://tests/shooting_test.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	_player = _scene.get_node("Player")
	_player.set("max_health", 100000.0)
	root.get_node("GameState").health = 100000.0
	_shooter = _player.get_node("Muzzle/Shooter")
	_spawner = load("res://words/word_spawner.gd").new()
	_spawner.name = "WordSpawner"
	_scene.add_child(_spawner)
	var d := FakeDirector.new()
	d.events = _events
	d.add_to_group("encounter_director")
	_scene.add_child(d)
	_build_steps()


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: %s" % msg)


func _step(name: String, action: Callable, until: Callable, timeout := 120) -> void:
	_steps.append({"name": name, "action": action, "until": until, "timeout": timeout, "started": false})


func _words() -> Array:
	return _scene.get_tree().get_nodes_in_group("words").filter(func(w): return is_instance_valid(w) and not w.is_queued_for_deletion() and not w.get("_dying"))


func _brood() -> Array:
	return _words().filter(func(w): return w != _boss and w.kind != "letter")


func _physics_process(_delta: float) -> bool:
	if _i >= _steps.size():
		if _failures == 0:
			print("boss test OK (%d steps)" % _steps.size())
			quit(0)
		else:
			push_error("boss test: %d failures" % _failures)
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


func _spawn_boss(overrides: Dictionary) -> void:
	for w in _words():
		w.queue_free()
	_boss_died = false
	overrides["speed"] = "0"
	var spec = load("res://words/word_types.gd").resolve("boss", overrides)
	_boss = _spawner.spawn_typed(Vector2(900, 300), spec, {"group": "Core.1"})
	_boss.destroyed.connect(func(_w, _k): _boss_died = true)


## Type the boss's next letter whenever the last bullet has landed; true once its
## word is gone (it shielded, fled or died).
func _type_boss() -> bool:
	if _boss_died or not is_instance_valid(_boss) or _boss.shielded:
		return true
	if _boss.in_flight.is_empty() and not _boss.remaining().is_empty():
		_shooter.type_letter(_boss.remaining()[0])
	return false


func _kill_brood() -> void:
	for w in _brood():
		w.die(null)


func _build_steps() -> void:
	_step("the boss: kind boss, huge, grenade-proof, saying its first word", func():
			_player.global_position = Vector2(300, 300)
			_spawn_boss({"cycles": "3", "say": "hunger/decay/ruin", "minions": "grunt*2/grunt+fast_short", "shoot_from": "9"}),
		func():
			if _frames < 3:
				return false
			_expect(_boss.kind == "boss", "kind is boss")
			_expect(_boss.grenade_immune, "grenade immune")
			_expect(_boss.original == "hunger", "first word from say=: '%s'" % _boss.original)
			_sizes.append(_boss.label.label_settings.font_size)
			_expect(_sizes[0] >= 100, "drawn very large (%d px)" % _sizes[0])
			_expect(not _boss.shielded and _boss.can_be_claimed_by(_shooter), "vulnerable and targetable")
			return true, 10)

	_step("typing the word sheds the minions and raises the shield with alien script", func(): pass,
		func():
			if not _type_boss():
				return false
			if _frames < 3:
				return false
			_expect(not _boss_died, "the boss lives on")
			_expect(_boss.shielded, "shielded")
			_expect(not _boss.can_be_claimed_by(_shooter), "untargetable while shielded")
			_expect(not _boss.label.visible and _boss.get_node("AlienScript").visible, "text has turned to alien script")
			var sh: Sprite2D = _boss.get_node("BossShield")
			_expect(sh.visible and sh.texture.resource_path.ends_with("shield_100.png"), "whole shield up (%s)" % sh.texture.resource_path)
			_expect(_brood().size() == 2, "two minions (got %d)" % _brood().size())
			for w in _brood():
				_expect(w.group == "Core.1", "minion belongs to the boss's group")
			_expect(_boss.original == "decay", "next word already chosen: '%s'" % _boss.original)
			_shooter.type_letter("d")
			_expect(_boss.claimed_by == null and _boss.in_flight.is_empty(), "a 'd' never goes to the shielded boss")
			if _shooter.has_method("release_all"):
				_shooter.release_all(0)
			return true, 600)

	_step("the shield holds while any minion lives", func():
			var b := _brood()
			if not b.is_empty():
				b[0].die(null),
		func():
			if _frames < 90:
				_expect(_boss.shielded, "still shielded with a minion alive")
				return false
			return true, 100)

	_step("killing the last minion fractures the shield: a smaller, new word", func():
			_kill_brood(),
		func():
			if _boss.shielded:
				return false
			_expect(_boss.label.visible and not _boss.get_node("AlienScript").visible, "English again")
			_expect(_boss.original == "decay", "the new word: '%s'" % _boss.original)
			_sizes.append(_boss.label.label_settings.font_size)
			_expect(_sizes[1] < _sizes[0], "smaller (%d < %d)" % [_sizes[1], _sizes[0]])
			_expect(_boss.can_be_claimed_by(_shooter), "targetable again")
			return true, 120)

	_step("the second word brings a more broken shield", func(): pass,
		func():
			if not _type_boss():
				return false
			if _frames < 3:
				return false
			var sh: Sprite2D = _boss.get_node("BossShield")
			_expect(sh.texture.resource_path.ends_with("shield_10.png"), "nearly gone before the last word (%s)" % sh.texture.resource_path)
			_expect(_brood().size() == 2, "grunt and fast_short (got %d)" % _brood().size())
			return true, 600)

	_step("the last word kills it", func():
			_kill_brood(),
		func():
			if _boss.shielded:
				return false
			if not _type_boss():
				return false
			if not _boss_died:
				return false
			_expect(_brood().is_empty(), "no brood from the last word")
			return true, 600)

	_step("flee_after: typed once in act one, it runs and raises fled:Core.1", func():
			_events.clear()
			_spawn_boss({"cycles": "5", "flee_after": "1", "shoot_from": "9"}),
		func():
			if not _type_boss():
				return false
			if not _events.has("fled:Core.1"):
				return false
			_expect(_brood().is_empty(), "no minions when it flees")
			_expect(not _boss_died, "it fled, it did not die")
			return true, 900)

	_step("start=2 resumes act two smaller than act one began", func():
			_spawn_boss({"cycles": "5", "start": "2", "shoot_from": "9"}),
		func():
			if _frames < 3:
				return false
			var size: int = _boss.label.label_settings.font_size
			_expect(size < _sizes[0] and size > 52, "middle size (%d)" % size)
			_expect(_boss.boss_brain.cycle == 2, "at cycle 2")
			return true, 10)
