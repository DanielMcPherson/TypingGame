extends SceneTree
## Headless check of Level 12's Core: the boss holds the mouth of the shaft (leash=0) and
## its body bars the way to the Detonator console just inside. The player is driven at
## the gap from the left, the middle and the right, in both of the first two words and
## while it is shielded; they must never reach the console. Once it flees, the way is
## open and walking down reaches the console.
## godot --headless --path . --script res://tools/test_boss_gate.gd
const CELL := 64.0
const SPEED := 260.0

var _scene: Node
var _player: CharacterBody2D
var _gs: Node
var _boss: Node
var _panel: Node
var _frames := 0
var _stage := 0
var _try := 0
var _failures := 0
var _reached := false
var _start := Vector2.ZERO
var _home := Vector2.ZERO
## Where the player starts each push: above-left, above, above-right of the gap, and
## along the floor from either side.
const STARTS := [Vector2(116, 13), Vector2(121, 12), Vector2(124, 13), Vector2(117, 15), Vector2(124, 15)]


func _initialize() -> void:
	_gs = root.get_node("GameState")
	root.get_node("GameFlow").transitions_enabled = false
	_scene = (load("res://levels/level12.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_player = _scene.get_node("Player")
	_panel = _scene.get_node("Panels/Detonator")


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: %s" % msg)


func _cell(c: Vector2) -> Vector2:
	return c * CELL + Vector2.ONE * CELL * 0.5


func _words() -> Array:
	return get_nodes_in_group("words").filter(func(w): return is_instance_valid(w) and not w.is_queued_for_deletion())


func _find_boss() -> Node:
	for w in _words():
		if w.kind == "boss" and w.group == "Core.1":
			return w
	return null


## Push the player toward the console cell for a while; true if they got onto it.
func _push() -> void:
	var goal: Vector2 = _panel.global_position + Vector2(0, CELL * 0.4)
	var to: Vector2 = goal - _player.global_position
	_player.velocity = to.normalized() * SPEED
	_player.move_and_slide()
	# Slide along the boss: a sideways wiggle so a gap at either end would be found.
	_player.velocity = Vector2(sin(_frames * 0.15) * SPEED, 0)
	_player.move_and_slide()
	if _player.global_position.y > 16.0 * CELL + 4.0:
		_reached = true


func _kill_minions() -> void:
	for w in _words():
		if w != _boss:
			w.die(null)


func _finish() -> bool:
	if _failures == 0:
		print("boss gate test OK")
		quit(0)
	else:
		push_error("boss gate test: %d failures" % _failures)
		quit(1)
	return false


func _physics_process(_delta: float) -> bool:
	_frames += 1
	_gs.health = _gs.max_health
	match _stage:
		0:
			# Into the Core: the boss wakes.
			for w in _words():
				if w.group == "Approach.1":
					w.die(null)
			_player.global_position = _cell(Vector2(110, 9))
			_boss = _find_boss()
			if _boss and not _boss.dormant and _frames > 30:
				_home = _boss.home
				_expect(absf(_home.x - _cell(Vector2(121, 15)).x) < 1.0, "the boss's home is over the gap")
				_expect(not _panel.locked, "the Detonator has no lock: the boss is the only thing in the way")
				_stage = 1
				_frames = 0
		1:
			# Let it settle on the ledge, then report its size.
			if _frames > 120:
				var size: Vector2 = _boss.get("_size")
				print("  boss '%s' body %s at %s" % [_boss.original, size, _boss.global_position])
				_expect(size.x >= 4.0 * CELL, "the boss is wider than the gap and its corners")
				_stage = 2
				_frames = 0
				_try = 0
		2, 3, 4:
			# 2: first word up; 3: shielded; 4: second word up.
			if _frames == 1:
				_player.global_position = _cell(STARTS[_try])
				_reached = false
			_push()
			if _frames >= 150:
				_expect(not _reached, "stage %d start %s: the player got past the boss to the console" % [_stage, STARTS[_try]])
				_expect(_boss.global_position.distance_to(_home) < 3.0 * CELL, "the boss stays at the gap (%s)" % _boss.global_position)
				_try += 1
				_frames = 0
				if _try >= STARTS.size():
					_try = 0
					_advance()
		5:
			# It flees; the way opens.
			if is_instance_valid(_boss) and not _boss.is_queued_for_deletion():
				_kill_minions()
				return false
			if _frames == 1 or _player.global_position == Vector2.ZERO:
				_player.global_position = _cell(Vector2(121, 13))
			_player.velocity = (_panel.global_position - _player.global_position).normalized() * SPEED
			_player.move_and_slide()
			if _panel.get("_player") != null:
				print("  ok  the way is open once it flees")
				return _finish()
			if _frames > 600:
				_expect(false, "the player could not reach the console after the boss fled (%s)" % _player.global_position)
				return _finish()
	return false


## Type the boss's current word (stage 2 -> shielded), break the shield (3 -> next word),
## type the second word (4 -> flees).
func _advance() -> void:
	var brain: Node = _boss.boss_brain
	match _stage:
		2:
			brain.absorb_completion()
			_stage = 3
		3:
			_kill_minions()
			_stage = 4
		4:
			brain.absorb_completion()
			_stage = 5
	_frames = 0
	print("  ok  stage done, boss phase %d" % brain.phase)
