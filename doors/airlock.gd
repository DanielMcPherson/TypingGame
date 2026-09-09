class_name Airlock
extends Area2D
## Level exit: a chamber between two doors. The player walks in freely; once they
## are a tile past the near door it seals behind them (anything else caught inside
## dies), the far door opens, and the level completes when the player walks through
## the far door (or after a timeout, so a stalled player still finishes).
## Placed by the level builder when an exit marker sits between two door runs.

signal sealed
signal completed

@export var near_door_path: NodePath
@export var far_door_path: NodePath
## How far past the near door the player must be before it seals (px).
@export var seal_depth := 80.0
## Wait this long after the player is deep enough for a companion to follow.
## Wait this long for a companion to follow (only when a companion is in the level).
@export var companion_grace := 0.3
@export var beat_after_seal := 0.2
## Complete anyway this long after the far door opens.
@export var walkout_timeout := 4.0

var _near: Node2D
var _far: Node2D
var _player: Node2D
var _sealing := false
var _far_open := false
var _done := false
var _axis := Vector2.DOWN
var _span := 0.0


func _ready() -> void:
	add_to_group("airlocks")
	collision_layer = 0
	collision_mask = 2
	_near = get_node_or_null(near_door_path)
	_far = get_node_or_null(far_door_path)
	if _near and _far:
		var d := _far.global_position - _near.global_position
		_span = d.length()
		_axis = d.normalized()
	body_entered.connect(func(b): if b.is_in_group("player"): _player = b)
	body_exited.connect(func(b): if b == _player and not _sealing: _player = null)


## Distance the player has travelled from the near door toward the far door.
func _progress() -> float:
	if _player == null or _near == null:
		return 0.0
	return (_player.global_position - _near.global_position).dot(_axis)


func _physics_process(_delta: float) -> void:
	if _done or _player == null:
		return
	if not _sealing:
		if _near and _near.get("is_open") and _progress() >= seal_depth:
			_sealing = true
			_seal_and_open()
	elif _far_open and _progress() >= _span:
		_complete()


func _seal_and_open() -> void:
	if get_tree().get_first_node_in_group("companion") != null:
		await get_tree().create_timer(companion_grace).timeout
	for body in get_overlapping_bodies():
		if body.is_in_group("words") and body.has_method("die"):
			body.die(null)
	if _near:
		_near.close()
		await _near.closed
	sealed.emit()
	await get_tree().create_timer(beat_after_seal).timeout
	if _far:
		_far.open()
		await _far.opened
	_far_open = true
	get_tree().create_timer(walkout_timeout).timeout.connect(_complete)


func _complete() -> void:
	if _done:
		return
	_done = true
	if _player and _player.has_method("set_controls_enabled"):
		_player.set_controls_enabled(false)
	completed.emit()
	GameFlow.level_complete()
