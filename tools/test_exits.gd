extends SceneTree
## Headless check that every level in the game can be finished and that a companion
## carried into it starts beside the player:
##  - the exit airlock's near door has a console linked to it, or opens on an event;
##  - every other shut door has a console, except the opening airlock behind the player;
##  - a carried-over companion stands on the player's side of the nearest door, not
##    inside the airlock that shuts behind the player at the start.
## godot --headless --path . --script res://tools/test_exits.gd
const CELL := 64.0
## Doors this close to the player's start are the opening airlock, shut behind them.
const OPENING_RADIUS := 6.0 * CELL

var _levels: Array = []
var _i := 0
var _frames := 0
var _scene: Node
var _failures := 0
var _gs: Node


func _initialize() -> void:
	_gs = root.get_node("GameState")
	root.get_node("GameFlow").transitions_enabled = false
	_levels = root.get_node("GameFlow").LEVELS.duplicate()


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: %s" % msg)


func _physics_process(_delta: float) -> bool:
	if _scene == null:
		if _i >= _levels.size():
			if _failures == 0:
				print("exits test OK (%d levels)" % _levels.size())
				quit(0)
			else:
				push_error("exits test: %d failures" % _failures)
				quit(1)
			return false
		_gs.companion = {"health": 100.0, "max_health": 150.0}
		_scene = (load(_levels[_i]) as PackedScene).instantiate()
		root.add_child(_scene)
		current_scene = _scene
		_frames = 0
		return false
	_frames += 1
	if _frames < 6:
		return false
	_check(_levels[_i].get_file().get_basename())
	_scene.queue_free()
	_scene = null
	_gs.companion = {}
	_i += 1
	return false


func _check(level: String) -> void:
	var player := _scene.get_node("Player") as Node2D
	var doors := _scene.get_node_or_null("Doors")
	var panelled := {}
	var panels := _scene.get_node_or_null("Panels")
	if panels:
		for p in panels.get_children():
			var d := p.get_node_or_null(p.get("door_path"))
			if d:
				panelled[d] = true
	# A console locked until an event must also open when its guard's group is gone
	# however that happened, so no run can end at a console that never unlocks.
	if panels:
		for p in panels.get_children():
			var lu := str(p.get("locked_until"))
			if not lu.is_empty():
				_expect(lu.contains("cleared("), "%s: %s is locked until %s with no cleared() fallback" % [level, p.name, lu])
	var far_doors := {}
	var airlocks := 0
	if doors:
		for a in doors.get_children():
			if not a is Area2D:
				continue
			airlocks += 1
			var near := a.get_node_or_null(a.get("near_door_path"))
			far_doors[a.get_node_or_null(a.get("far_door_path"))] = true
			far_doors[near] = true  # checked just below
			_expect(near != null and (panelled.has(near) or (a.get("open_on") != null and not str(a.get("open_on")).is_empty())),
				"%s: the exit airlock's near door has no console and no open_on" % level)
	_expect(airlocks == 1, "%s: one exit airlock (%d)" % [level, airlocks])
	var nearest: Node2D = null
	if doors:
		for d in doors.get_children():
			if d is Area2D:
				continue
			var dist := (d as Node2D).global_position.distance_to(player.global_position)
			if nearest == null or dist < nearest.global_position.distance_to(player.global_position):
				nearest = d
			if d.get("start_open") or panelled.has(d) or far_doors.has(d) or dist <= OPENING_RADIUS:
				continue
			_expect(false, "%s: %s is shut with no console to open it" % [level, d.name])
	var companion := _scene.get_node_or_null("NPCs/Companion") as Node2D
	_expect(companion != null, "%s: the companion arrived" % level)
	if companion and nearest:
		var horizontal := int(nearest.get("orientation")) == 0
		var axis := Vector2.DOWN if horizontal else Vector2.RIGHT
		var side_p := signf((player.global_position - nearest.global_position).dot(axis))
		var side_c := signf((companion.global_position - nearest.global_position).dot(axis))
		_expect(side_p == side_c and absf((companion.global_position - nearest.global_position).dot(axis)) > CELL * 0.75,
			"%s: the companion starts on the player's side of %s (player %s, companion %s, door %s)" % [level, nearest.name, player.global_position, companion.global_position, nearest.global_position])
	print("  ok  %s" % level)
