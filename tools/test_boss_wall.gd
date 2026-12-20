extends SceneTree
## Headless check: a boss standing against a wall or in a corner sheds its brood onto
## the floor, never into the void behind the wall (where nobody can reach it and the
## shield would never break, leaving Level 12's Detonator console locked), and its
## shield breaks once the brood is dead.
## godot --headless --path . --script res://tools/test_boss_wall.gd
const CELL := 64.0

var _scene: Node
var _player: Node2D
var _field: Node
var _boss: Node
var _frames := 0
var _stage := 0
var _corner := 0
var _failures := 0
var _gs: Node
const CORNERS := [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1), Vector2i(0, -1)]


func _initialize() -> void:
	_gs = root.get_node("GameState")
	root.get_node("GameFlow").transitions_enabled = false
	_scene = (load("res://levels/level12.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_player = _scene.get_node("Player")


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: %s" % msg)


func _words() -> Array:
	return get_nodes_in_group("words").filter(func(w): return is_instance_valid(w) and not w.is_queued_for_deletion())


## The walkable cell of the Core furthest toward `corner` from the Core's centre.
func _corner_cell(corner: Vector2i) -> Vector2i:
	var walk: Dictionary = _field.walkable
	var c := Vector2i(floori(_boss.home.x / CELL), floori(_boss.home.y / CELL))
	for _i in 40:
		var n := c + corner
		if walk.has(n):
			c = n
		elif walk.has(c + Vector2i(corner.x, 0)):
			c += Vector2i(corner.x, 0)
		elif walk.has(c + Vector2i(0, corner.y)):
			c += Vector2i(0, corner.y)
		else:
			break
	return c


func _physics_process(_delta: float) -> bool:
	_frames += 1
	_gs.health = _gs.max_health
	match _stage:
		0:
			# Walk into the Core so the boss appears.
			var core: Node2D = null
			for r in get_nodes_in_group("rooms"):
				if r.name == "Core":
					core = r
			_field = _scene.get_node("FlowField")
			var panel := _scene.get_node("Panels/Detonator") as Node2D
			_player.global_position = panel.global_position + Vector2(-3 * CELL, 0)
			_stage = 1
			_frames = 0
		1:
			for w in _words():
				if w.kind == "boss":
					_boss = w
			if _boss and _frames > 30:
				_stage = 2
			elif _frames > 600:
				_expect(false, "the boss never appeared")
				return _finish()
		2:
			for w in _words():
				if w != _boss:
					w.die(null)
			var corner: Vector2i = CORNERS[_corner]
			var c := _corner_cell(corner)
			var pos := (Vector2(c) + Vector2.ONE * 0.5) * CELL
			_boss.global_position = pos
			_boss.home = pos
			var brain: Node = _boss.boss_brain
			brain.phase = brain.Phase.VULNERABLE
			_boss.shielded = false
			brain.flee_after = 0
			brain.cycle = 0
			brain.absorb_completion()
			_stage = 3
			_frames = 0
		3:
			if _frames in [1, 5, 15, 30]:
				for m in _boss.boss_brain.minions:
					if is_instance_valid(m):
						print("   f%d %s %s" % [_frames, m.original, Vector2i(floori(m.global_position.x / CELL), floori(m.global_position.y / CELL))])
			if _frames < 45:
				return false
			var brain: Node = _boss.boss_brain
			var off := []
			for m in brain.minions:
				if is_instance_valid(m) and not _field.walkable.has(Vector2i(floori(m.global_position.x / CELL), floori(m.global_position.y / CELL))):
					var mc := Vector2i(floori(m.global_position.x / CELL), floori(m.global_position.y / CELL))
					var floors := _scene.get_node("Floors") as TileMapLayer
					off.append("%s@%s floor=%s boss=%s" % [m.original, mc, floors.get_cell_source_id(mc) != -1, Vector2i(floori(_boss.global_position.x / CELL), floori(_boss.global_position.y / CELL))])
			_expect(off.is_empty(), "corner %s: brood off the floor: %s" % [CORNERS[_corner], off])
			for m in brain.minions.duplicate():
				if is_instance_valid(m) and not off.has(m.original):
					m.die(null)
			_stage = 4
			_frames = 0
		4:
			if not _boss.shielded:
				print("  ok  corner %s: brood on the floor, shield broke after %d frames" % [CORNERS[_corner], _frames])
				_corner += 1
				if _corner >= CORNERS.size():
					return _finish()
				_stage = 2
			elif _frames > 300:
				_expect(false, "corner %s: the shield never broke" % [CORNERS[_corner]])
				return _finish()
	return false


func _finish() -> bool:
	if _failures == 0:
		print("boss wall test OK")
		quit(0)
	else:
		push_error("boss wall test: %d failures" % _failures)
		quit(1)
	return false
