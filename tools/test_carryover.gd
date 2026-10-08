extends SceneTree
## Headless test of carry-over between levels and the level-start snapshot (GDD 7, 9.3):
## health, grenades, ammo and the shield survive an airlock; a retry puts the player back
## exactly as they entered, with nothing found during the attempt kept; health is floored
## on arrival and on retry alike; a level may still set its own starting health; and
## quitting to the menu ends the run.
## godot --headless --path . --script res://tools/test_carryover.gd
##
## Like the other tools here, this must not name game classes or autoloads at compile
## time: it is compiled before the autoload globals exist.

const AUTO_AIM := 1  # GameState.Weapon.AUTO_AIM
const RIFLE := 3     # GameState.Weapon.RIFLE

var _gs: Node
var _flow: Node
var _steps: Array[Dictionary] = []
var _i := 0
var _frames := 0
var _failures := 0
var _level: Node


func _initialize() -> void:
	_gs = root.get_node_or_null("GameState")
	_flow = root.get_node_or_null("GameFlow")
	if _gs == null or _flow == null:
		push_error("GameState/GameFlow autoloads not found")
		quit(1)
		return
	_flow.transitions_enabled = false
	_build_steps()


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: %s" % msg)


func _step(name: String, action: Callable, until: Callable, timeout := 120) -> void:
	_steps.append({"name": name, "action": action, "until": until, "timeout": timeout, "started": false})


## A bare level root: running its _ready is what a level arrival does to GameState.
func _arrive(start_health := 0.0) -> void:
	if _level and is_instance_valid(_level):
		_level.free()
	_level = Node2D.new()
	if start_health > 0.0:
		_level.set_meta("start_health", start_health)
	_level.set_script(load("res://scenes/level.gd"))
	root.add_child(_level)


func _physics_process(_delta: float) -> bool:
	if _i >= _steps.size():
		if _failures == 0:
			print("carryover test OK (%d steps)" % _steps.size())
			quit(0)
		else:
			push_error("carryover test: %d failures" % _failures)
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
	_step("health, grenades, ammo and the shield survive an airlock", func():
			_gs.new_game()
			_gs.health = 62.0
			_gs.grenades = 4
			_gs.shield = 0.8
			_gs.ammo[AUTO_AIM] = 50
			_arrive(),
		func():
			_expect(is_equal_approx(_gs.health, 62.0), "health carried (%.1f)" % _gs.health)
			_expect(_gs.grenades == 4, "grenades carried (%d)" % _gs.grenades)
			_expect(is_equal_approx(_gs.shield, 0.8), "shield carried (%.2f)" % _gs.shield)
			_expect(int(_gs.ammo[AUTO_AIM]) == 50, "ammo carried (%d)" % int(_gs.ammo[AUTO_AIM]))
			return true)

	_step("a retry puts back the level's starting state, and keeps nothing found in it", func():
			# play badly: spend the ammo, lose the shield, take damage, find loot
			_gs.ammo[AUTO_AIM] = 10
			_gs.ammo[RIFLE] = 20
			_gs.grenades = 6
			_gs.shield = 0.0
			_gs.health = 9.0
			_flow.restart_level()
			_arrive(),
		func():
			_expect(is_equal_approx(_gs.health, 62.0), "health back to the level's start (%.1f)" % _gs.health)
			_expect(_gs.grenades == 4, "the two grenades found in the level are gone (%d)" % _gs.grenades)
			_expect(is_equal_approx(_gs.shield, 0.8), "the shield is back as it was (%.2f)" % _gs.shield)
			_expect(int(_gs.ammo[AUTO_AIM]) == 50, "spent ammo restored (%d)" % int(_gs.ammo[AUTO_AIM]))
			_expect(int(_gs.ammo[RIFLE]) == 0, "rifle ammo found in the level is gone (%d)" % int(_gs.ammo[RIFLE]))
			return true)

	_step("arriving badly hurt is floored, so no level is unwinnable", func():
			_gs.health = 5.0
			_arrive(),
		func():
			_expect(is_equal_approx(_gs.health, _gs.max_health / 3.0),
				"health floored to a third on arrival (%.2f)" % _gs.health)
			return true)

	_step("and a retry gives the floor back, not the five percent", func():
			_gs.health = 1.0
			_flow.restart_level()
			_arrive(),
		func():
			_expect(is_equal_approx(_gs.health, _gs.max_health / 3.0),
				"the floor is what was snapshotted (%.2f)" % _gs.health)
			return true)

	_step("dying on purpose gains nothing: the floor applies on arrival too", func():
			_gs.health = 90.0
			_arrive(),
		func():
			_expect(is_equal_approx(_gs.health, 90.0), "arriving healthy is untouched by the floor (%.1f)" % _gs.health)
			return true)

	_step("a level may still set its own starting health", func():
			_gs.health = 100.0
			_arrive(75.0),
		func():
			_expect(is_equal_approx(_gs.health, 75.0), "the tutorial's start_health wins (%.1f)" % _gs.health)
			_gs.health = 20.0
			_flow.restart_level()
			_arrive(75.0)
			_expect(is_equal_approx(_gs.health, 75.0), "and a retry reproduces it (%.1f)" % _gs.health)
			return true)

	_step("quitting to the menu ends the run", func():
			_gs.grenades = 5
			_gs.ammo[AUTO_AIM] = 40
			_gs.shield = 0.5
			_gs.health = 30.0
			_gs.score = 1234
			_flow.main_menu(),
		func():
			_expect(_gs.grenades == 0, "grenades cleared (%d)" % _gs.grenades)
			_expect(int(_gs.ammo[AUTO_AIM]) == 0, "ammo cleared (%d)" % int(_gs.ammo[AUTO_AIM]))
			_expect(is_equal_approx(_gs.shield, 0.0), "shield cleared (%.2f)" % _gs.shield)
			_expect(is_equal_approx(_gs.health, _gs.max_health), "health full (%.1f)" % _gs.health)
			_expect(_gs.score == 0, "score cleared (%d)" % _gs.score)
			_expect(_gs.companion.is_empty(), "no companion carried into a new run")
			return true)
