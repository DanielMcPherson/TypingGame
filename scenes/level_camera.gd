extends Camera2D
## Level camera. Follows the player in hallways, sits on a room's centre while the
## player is inside it, or locks one axis for wide/tall rooms. Rooms (scenes/room.gd)
## report the player entering and leaving via the "level_camera" group, and carry
## their mode as metadata "camera": "center" | "follow" | "lockv" | "lockh".
##
## lockv keeps the vertical position on the room centre and follows the player
## horizontally (long horizontal halls, wide rooms); lockh is the transpose.
## The followed axis is clamped so the view never leaves the room.

## Time constant of the smooth-damp toward the target, in seconds. Larger is gentler.
@export var smooth_time := 0.9
## Speed cap in screen pixels per second, so long transitions become a quiet glide
## rather than a lurch. Scaled by zoom so it means the same on screen.
@export var max_speed := 640.0
## The player is always kept inside this fraction of the view (1.0 = the whole
## screen). When the glide is too slow to keep up, this bound moves the camera
## with the player instead of letting them leave the frame.
@export_range(0.3, 1.0) var keep_in_view := 0.8
## Node the camera follows (the player). Resolved relative to this camera.
@export var target_path: NodePath = ^"../Player"
## Room mode used when the player is outside every room.
@export var default_mode := "follow"
## Base zoom; a room's "zoom" metadata multiplies it (e.g. 1.5 in a narrow hallway).
@export var base_zoom := 1.0
@export var zoom_smooth_time := 0.8

var _target: Node2D
var _rooms: Array[Area2D] = []   # rooms currently containing the player, most recent last
var _velocity := Vector2.ZERO
var _shake_time := 0.0
var _shake_duration := 0.0
var _shake_magnitude := 0.0


func _ready() -> void:
	add_to_group("level_camera")
	position_smoothing_enabled = false
	_target = get_node_or_null(target_path) as Node2D
	if _target == null:
		push_warning("LevelCamera: target %s not found; camera will not move" % target_path)
	base_zoom = zoom.x
	global_position = _desired_position()
	# Room areas detect the player on the first physics steps; snap once they have.
	await get_tree().physics_frame
	await get_tree().physics_frame
	global_position = _desired_position()
	var z := base_zoom * _desired_zoom()
	zoom = Vector2(z, z)


func _process(delta: float) -> void:
	var target_zoom := base_zoom * _desired_zoom()
	var zt := 1.0 - exp(-delta / maxf(zoom_smooth_time, 0.01))
	var z := lerpf(zoom.x, target_zoom, zt)
	zoom = Vector2(z, z)
	var desired := _desired_position()
	if _target:
		# Aim inside the keep-in-view box so the glide itself keeps up with the player.
		var limit := _half_view() * keep_in_view
		var p := _target.global_position
		desired = desired.clamp(p - limit, p + limit)
	global_position = _smooth_damp(global_position, desired, delta)
	_keep_player_in_view()
	if _shake_time > 0.0:
		_shake_time = maxf(_shake_time - delta, 0.0)
		var falloff := _shake_time / _shake_duration
		offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake_magnitude * falloff
	else:
		offset = Vector2.ZERO


## Called by rooms through the "level_camera" group.
func room_entered(room: Area2D) -> void:
	_rooms.erase(room)
	_rooms.append(room)


func room_exited(room: Area2D) -> void:
	_rooms.erase(room)


## Jump straight to the player's view (a checkpoint restore moved them), once the
## rooms have noticed where they are.
func snap_to(_pos: Vector2) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	global_position = _desired_position()


func shake(duration: float, magnitude: float) -> void:
	_shake_time = duration
	_shake_duration = duration
	_shake_magnitude = magnitude


func current_room() -> Area2D:
	return _rooms.back() if not _rooms.is_empty() else null


## Hard bound: never let the player leave the central `keep_in_view` box.
func _keep_player_in_view() -> void:
	if _target == null:
		return
	var limit := _half_view() * keep_in_view
	var p := _target.global_position
	global_position = global_position.clamp(p - limit, p + limit)


## Critically damped spring toward `target` with a speed cap (Game Programming Gems 4).
## Eases in and out and never overshoots; `_velocity` carries state between frames.
func _smooth_damp(current: Vector2, target: Vector2, delta: float) -> Vector2:
	var omega := 2.0 / maxf(smooth_time, 0.0001)
	var x := omega * delta
	var decay := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change := (current - target).limit_length(max_speed / zoom.x * smooth_time)
	var clamped_target := current - change
	var temp := (_velocity + change * omega) * delta
	_velocity = (_velocity - temp * omega) * decay
	var output := clamped_target + (change + temp) * decay
	if (target - current).dot(output - target) > 0.0:  # overshoot guard
		output = target
		_velocity = Vector2.ZERO
	return output


func _desired_zoom() -> float:
	var room := current_room()
	return float(room.get_meta("zoom", 1.0)) if room else 1.0


func _desired_position() -> Vector2:
	var player_pos := _target.global_position if _target else global_position
	var room := current_room()
	var mode := default_mode
	var rect := Rect2()
	if room:
		mode = String(room.get_meta("camera", "center"))
		rect = room.bounds() if room.has_method("bounds") else Rect2()
	if room == null or rect.size == Vector2.ZERO or mode == "follow":
		return player_pos
	var centre := rect.get_center()
	match mode:
		"lockv":
			return Vector2(_clamp_axis(player_pos.x, rect.position.x, rect.end.x, _half_view().x), centre.y)
		"lockh":
			return Vector2(centre.x, _clamp_axis(player_pos.y, rect.position.y, rect.end.y, _half_view().y))
		_:
			return centre


## Keep the view inside [lo, hi] along one axis; centre it when the span is smaller than the view.
static func _clamp_axis(value: float, lo: float, hi: float, half_view: float) -> float:
	if hi - lo <= half_view * 2.0:
		return (lo + hi) * 0.5
	return clampf(value, lo + half_view, hi - half_view)


func _half_view() -> Vector2:
	return get_viewport_rect().size * 0.5 / zoom
