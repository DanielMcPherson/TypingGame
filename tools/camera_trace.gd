extends SceneTree
## Headless: trace LevelCamera motion after teleporting the player between two
## points, to judge transition speed and smoothness without a display.
## godot --headless --path . --script res://tools/camera_trace.gd -- res://levels/tutorial.tscn x1,y1 x2,y2 [x3,y3 ...] [--seconds s] [--walk px_per_s]
## Without --walk the player teleports to the last point; with it the player walks the points in order.
## Note: the headless viewport is square (1920x1920), so vertical bounds are looser than in the 1920x1080 game window.

var _scene: Node
var _player: Node2D
var _cam: Camera2D
var _points: Array[Vector2] = []
var _to := Vector2.ZERO
var _t := 0.0
var _phase := 0
var _duration := 3.0
var _last := Vector2.ZERO
var _next_log := 0.0
var _peak := 0.0
var _walk := 0.0
var _max_off := Vector2.ZERO


func _initialize() -> void:
	var a := PackedStringArray()
	var raw := OS.get_cmdline_user_args()
	var i := 0
	while i < raw.size():
		if raw[i] == "--walk" and i + 1 < raw.size():
			_walk = float(raw[i + 1])
			i += 2
			continue
		if raw[i] == "--seconds" and i + 1 < raw.size():
			_duration = float(raw[i + 1])
			i += 2
			continue
		a.append(raw[i])
		i += 1
	if a.size() < 3:
		push_error("usage: camera_trace.gd -- <scene> x1,y1 x2,y2 [seconds]")
		quit(2)
		return
	_scene = (load(a[0]) as PackedScene).instantiate()
	_player = _scene.get_node("Player")
	_cam = _scene.get_node("LevelCamera")
	for k in range(1, a.size()):
		var xy := a[k].split(",")
		_points.append(Vector2(float(xy[0]), float(xy[1])))
	_player.position = _points[0]
	_points.remove_at(0)
	_to = _points[-1]
	root.add_child(_scene)


func _process(delta: float) -> bool:
	_t += delta
	if _phase == 0 and _t > 1.0:
		if _walk <= 0.0:
			_player.position = _to
		_phase = 1
		_t = 0.0
		_last = _cam.global_position
		print("viewport %s, keep-in-view half box %s" % [_cam.get_viewport_rect().size, _cam.get_viewport_rect().size * 0.5 / _cam.zoom * _cam.keep_in_view])
		print("start; camera at %s, room %s%s" % [_cam.global_position.round(), _cam.current_room().name if _cam.current_room() else "none", " (walking %.0f px/s)" % _walk if _walk > 0 else " (teleport)"])
		print("   t   cam_x  cam_y  speed  player_dx player_dy room")
	elif _phase == 1:
		if _walk > 0.0 and not _points.is_empty():
			_player.position = _player.position.move_toward(_points[0], _walk * delta)
			if _player.position.distance_to(_points[0]) < 1.0 and _points.size() > 1:
				_points.remove_at(0)
		var v := (_cam.global_position - _last).length() / maxf(delta, 0.0001)
		_peak = maxf(_peak, v)
		_last = _cam.global_position
		var off := _player.global_position - _cam.global_position
		_max_off = Vector2(maxf(_max_off.x, absf(off.x)), maxf(_max_off.y, absf(off.y)))
		if _t >= _next_log:
			print("%5.2f %6.0f %6.0f %6.0f %8.0f %8.0f  %s" % [_t, _cam.global_position.x, _cam.global_position.y, v, off.x, off.y, _cam.current_room().name if _cam.current_room() else "-"])
			_next_log += 0.2
		if _t > _duration:
			print("peak camera speed %.0f px/s; max player offset from centre %s (view half-size 960x540)" % [_peak, _max_off.round()])
			quit(0)
	return false
