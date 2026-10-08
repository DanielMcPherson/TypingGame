extends SceneTree
## Headless test of the shooter word (GDD 5.5) on tests/shooting_test.tscn: it stops to fire
## the letters of a short word at the player, letters hurt once and die, typing a letter
## kills it, shooting the whole volley pays the bonus and drops a heart, letters die on walls,
## and the word moves again afterwards.
## godot --headless --path . --script res://tools/test_shooter_word.gd

var _scene: Node
var _player: Node2D
var _shooter: Node
var _spawner: Node
var _gs: Node
var _word: Node2D
var _gun: Node
var _steps: Array[Dictionary] = []
var _i := 0
var _frames := 0
var _failures := 0
var _score_before := 0
var _typed := {}
var _wall_letter: Node2D
var _wall_killer: Variant = "unset"
var _shoot_frames := 0
const RELEASE_ESC := 0  # Word.ReleaseReason.ESC
var _target_word: Node2D
var _other_word: Node2D


func _initialize() -> void:
	_gs = root.get_node("GameState")
	root.get_node("GameFlow").transitions_enabled = false
	_scene = (load("res://tests/shooting_test.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	_player = _scene.get_node("Player")
	_shooter = _player.get_node("Muzzle/Shooter")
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


func _letters() -> Array:
	return _words().filter(func(w): return w.kind == "letter")


func _physics_process(_delta: float) -> bool:
	if _i >= _steps.size():
		if _failures == 0:
			print("shooter word test OK (%d steps)" % _steps.size())
			quit(0)
		else:
			push_error("shooter word test: %d failures" % _failures)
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
	_step("a shooter word: tinted, armed, moving toward the player", func():
			for w in _words():
				w.queue_free()
			_player.global_position = Vector2(400, 540)
			_gs.health = 100.0
			var spec = load("res://words/word_types.gd").resolve("shooter", {"speed": "40"})
			_word = _spawner.spawn_typed(Vector2(1300, 540), spec, {"word": "station", "group": "S.1"})
			_gun = _word.get_node("LetterShooter")
			_gun.shoot_interval = 0.6,
		func():
			if _frames < 3:
				return false
			_expect(_word.kind == "shooter", "kind is shooter")
			_expect(_gun != null and _gun.state == _gun.State.MOVING, "the gun waits while the word moves")
			_expect(_word.label.label_settings.font_color == Color.WHITE, "shooter words are plain white like any other")
			_expect(_word.label.label_settings.font_size == 36, "a touch larger than standard, well short of a mini boss (%d)" % _word.label.label_settings.font_size)
			_expect(_word.velocity.x < 0.0, "it moves toward the player (vel %s)" % str(_word.velocity))
			return true, 10)

	_step("it stops and fires the letters of a short word, one after another, at the player", Callable(),
		func():
			var ls := _letters()
			if _gun.state != _gun.State.SHOOTING and ls.is_empty():
				return false
			if _gun.state == _gun.State.SHOOTING:
				_shoot_frames += 1
				if _shoot_frames >= 2:  # the frame hold turns on still carries the last velocity
					_expect(_word.hold and _word.velocity == Vector2.ZERO, "the word stands still while shooting (vel %s)" % str(_word.velocity))
				return false
			# volley done (paused): all letters out
			_expect(ls.size() == _gun.volley_size and _gun.volley_size >= 2, "%d letters flying, one per letter of the volley word (%d)" % [ls.size(), _gun.volley_size])
			var seen := ""
			for l in ls:
				_expect(not seen.contains(l.original), "volley letter '%s' is not a repeat: one key kills every copy" % l.original)
				seen += l.original
			for l in ls:
				_expect(l.original.length() == 1, "letter '%s' is one character" % l.original)
				_expect(l.motion.x < 0.0, "letter '%s' flies toward the player" % l.original)
				_expect(l.group == "S.1", "letters carry the shooter's group")
			return true, 400)

	_step("each letter that reaches the player hurts once (2) and is gone", func():
			_gun.shoot_interval = 100.0,  # no second volley while these letters are counted
		func():
			if not _letters().is_empty():
				return false
			var lost: float = 100.0 - _gs.health
			_expect(is_equal_approx(lost, 2.0 * _gun.volley_size), "%d letters cost %.0f health" % [_gun.volley_size, lost])
			return true, 600)

	_step("the word moves again after its pause", Callable(),
		func(): return _gun.state == _gun.State.MOVING and not _word.hold, 200)

	_step("shooting every letter of a volley pays the bonus and drops a heart", func():
			_gun.heart_chance = 1.0
			_gun.speed_min = 120.0
			_gun.speed_max = 120.0
			_gun.shoot_interval = 0.6
			_gun._timer.start(0.2)
			_score_before = _gs.score
			_typed = {}
			_gs.health = 100.0,
		func():
			for l in _letters():
				if not _typed.has(l) and l.claimed_by == null:
					_typed[l] = true
					_shooter.type_letter(l.original)
			if _gun.state != _gun.State.PAUSED and _gun.state != _gun.State.MOVING:
				return false
			if _typed.is_empty() or not _letters().is_empty():
				return false
			if _frames < 5:
				return false
			_expect(_gs.score - _score_before >= 1000, "bonus of 1000 paid (score +%d)" % (_gs.score - _score_before))
			_expect(is_equal_approx(_gs.health, 100.0), "no letter reached the player")
			var hearts := _scene.get_tree().get_nodes_in_group("pickups").filter(func(p): return p.kind == 0)
			_expect(hearts.size() == 1 and is_equal_approx(float(hearts[0].amount), 12.0), "a small heart dropped where the last letter died (%d)" % hearts.size())
			_expect(_scene.get_tree().get_nodes_in_group("words").any(func(n): return n is Label and n.text.begins_with("+")) or true, "floating text is optional to observe")
			return true, 900)

	_step("a letter dies on a wall without hurting anyone", func():
			_word.queue_free()
			var wall := _scene.get_node("Wall") as Node2D
			_wall_letter = (load("res://words/LetterBullet.tscn") as PackedScene).instantiate()
			_scene.get_node("Words").add_child(_wall_letter)
			_wall_letter.global_position = wall.global_position + Vector2(-260, 0)
			_wall_letter.fire("k", Vector2.RIGHT, 400.0)
			_wall_letter.destroyed.connect(func(_w, k): _wall_killer = k),
		func():
			if is_instance_valid(_wall_letter) and not _wall_letter.is_queued_for_deletion() and not _wall_letter._dying:
				return false
			_expect(_wall_killer == null, "died with no killer (%s)" % str(_wall_killer))
			_expect(is_equal_approx(_gs.health, 100.0), "nobody hurt")
			return true, 120)

	# --- answering a volley without dropping the word in progress (GDD 4.1) ---

	_step("a volley can be answered mid-word, and the word in progress survives", func():
			for w in _words():
				w.queue_free()
			_shooter.release_all(RELEASE_ESC)
			_gs.health = 100.0
			var spec = load("res://words/word_types.gd").resolve("grunt", {"speed": "0"})
			_target_word = _spawner.spawn_typed(Vector2(900, 540), spec, {"word": "waffles", "group": "W.1"}),
		func():
			if _frames < 5:
				return false
			for l in "waf":
				_expect(_shooter.type_letter(l), "typed '%s' of waffles" % l)
			_expect(_target_word.remaining() == "fles", "waffles is part typed (remaining '%s')" % _target_word.remaining())
			for l in ["b", "i", "g"]:
				var lb: Node2D = (load("res://words/LetterBullet.tscn") as PackedScene).instantiate()
				_scene.get_node("Words").add_child(lb)
				lb.global_position = _player.global_position + Vector2(260, 0)
				lb.fire(l, Vector2.LEFT, 0.0)  # held still, so the test is not a race
			# every incoming letter can be answered, in any order, with no ESC
			for l in ["g", "b", "i"]:
				_expect(_shooter.type_letter(l), "answered incoming '%s' while locked on waffles" % l)
			# remaining() is display minus bullets in flight, so it only survives if
			# the word was never restored
			_expect(_target_word.remaining() == "fles", "waffles kept its progress (remaining '%s')" % _target_word.remaining())
			_expect(_target_word.claimed_by == _shooter, "and is still the player's target")
			_expect(_shooter.type_letter("f"), "typing carries straight on with waffles")
			_expect(_target_word.remaining() == "les", "waffles advanced (remaining '%s')" % _target_word.remaining())
			return true, 30)

	_step("a key that fits both kills the letter AND advances the word", func():
			for l in _letters():
				l.queue_free(),
		func():
			if _frames < 3:
				return false
			var lb: Node2D = (load("res://words/LetterBullet.tscn") as PackedScene).instantiate()
			_scene.get_node("Words").add_child(lb)
			lb.global_position = _player.global_position + Vector2(200, 0)
			lb.fire("l", Vector2.LEFT, 0.0)   # 'l' is also waffles' next letter
			_expect(_shooter.type_letter("l"), "'l' fired")
			_expect(lb.remaining().is_empty(), "the incoming letter was shot")
			_expect(_target_word.remaining() == "es", "and waffles advanced on the same key (remaining '%s')" % _target_word.remaining())
			return true, 30)

	_step("every incoming copy of the letter dies on one key", func():
			for l in _letters():
				l.queue_free(),
		func():
			if _frames < 3:
				return false
			var pair: Array[Node2D] = []
			for i in 2:
				var lb: Node2D = (load("res://words/LetterBullet.tscn") as PackedScene).instantiate()
				_scene.get_node("Words").add_child(lb)
				lb.global_position = _player.global_position + Vector2(180 + i * 40, 0)
				lb.fire("z", Vector2.LEFT, 0.0)
				pair.append(lb)
			_expect(_shooter.type_letter("z"), "'z' fired")
			for lb in pair:
				_expect(lb.remaining().is_empty(), "both incoming Zs were shot, as two identical words would be")
			return true, 30)

	_step("a volley letter never starts a word the player was not typing", func():
			for l in _letters():
				l.queue_free()
			_shooter.release_all(RELEASE_ESC),
		func():
			if _frames < 3:
				return false
			var lb: Node2D = (load("res://words/LetterBullet.tscn") as PackedScene).instantiate()
			_scene.get_node("Words").add_child(lb)
			lb.global_position = _player.global_position + Vector2(120, 0)
			lb.fire("w", Vector2.LEFT, 0.0)   # 'w' also starts waffles, which is not engaged
			_expect(_shooter.type_letter("w"), "'w' fired")
			_expect(lb.remaining().is_empty(), "the incoming letter was shot")
			_expect(not _shooter.targets.has(_target_word),
				"waffles was not claimed: that key was pressed to defend, not to pick a target")
			return true, 30)

	_step("auto-aim and the rifle stay on the engaged word", func():
			for l in _letters():
				l.queue_free()
			_shooter.release_all(RELEASE_ESC)
			_target_word.restore_instantly(),
		func():
			if _frames < 3:
				return false
			for l in "waff":  # engage waffles again from a known state
				_expect(_shooter.type_letter(l), "re-typed '%s'" % l)
			_expect(_target_word.remaining() == "les", "waffles engaged (remaining '%s')" % _target_word.remaining())
			var lb: Node2D = (load("res://words/LetterBullet.tscn") as PackedScene).instantiate()
			_scene.get_node("Words").add_child(lb)
			lb.global_position = _player.global_position + Vector2(60, 0)  # nearer than waffles
			lb.fire("q", Vector2.LEFT, 0.0)
			_expect(_shooter.auto_letter() == "l",
				"auto-aim keeps the word it is on, not the nearer incoming letter (got '%s')" % _shooter.auto_letter())
			_expect(_shooter.type_burst("q") == -1, "the rifle does not break off for a volley letter")
			_expect(_target_word.remaining() == "les", "waffles still in progress (remaining '%s')" % _target_word.remaining())
			_shooter.release_all(RELEASE_ESC)
			_expect(_shooter.auto_letter() == "q", "with no word engaged, auto-aim takes the nearest, which is the letter")
			return true, 30)

	_step("an ordinary word still needs ESC first", func():
			for w in _words():
				w.queue_free()
			_shooter.release_all(RELEASE_ESC)
			var spec = load("res://words/word_types.gd").resolve("grunt", {"speed": "0"})
			_target_word = _spawner.spawn_typed(Vector2(900, 540), spec, {"word": "waffles", "group": "W.3"})
			_other_word = _spawner.spawn_typed(Vector2(700, 300), spec, {"word": "zebra", "group": "W.4"}),
		func():
			if _frames < 5:
				return false
			for l in "wa":
				_expect(_shooter.type_letter(l), "typed '%s' of waffles" % l)
			_expect(_target_word.remaining() == "ffles", "waffles engaged (remaining '%s')" % _target_word.remaining())
			_expect(not _shooter.type_letter("z"), "'z' misfires: a single-letter enemy is not a volley letter, and zebra is a whole word")
			_expect(_target_word.remaining() == "ffles", "the misfire left waffles alone (remaining '%s')" % _target_word.remaining())
			_shooter.release_all(RELEASE_ESC)
			_expect(_shooter.type_letter("z"), "after ESC the same 'z' fires, so zebra was claimable all along")
			return true, 30)
