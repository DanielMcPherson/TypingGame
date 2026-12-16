class_name BlockerMover
extends Node
## Blocker word (GDD 5.4): not trying to reach the player, trying to be in the way.
## It holds a ring at `ring` pixels from the player and only asks where on that ring
## it wants to be: wherever the player is heading. Standing still, the player gives
## it no preferred point, so it drifts slowly round them; moving, it slides round the
## arc and settles into the path ahead. Too far away, it closes in; already touching,
## it stays put. It travels round the ring, never through the player.

@export var ring := 192.0
## Radians per second it drifts round a player who stands still.
@export var idle_drift := 0.35
## How far ahead along the arc it aims each step (radians).
@export var arc_step := 0.7

var _drift_dir := 1.0


func _ready() -> void:
	_drift_dir = 1.0 if randf() < 0.5 else -1.0


func desired_velocity(word: CharacterBody2D, _delta: float) -> Vector2:
	var player := FlowField.prey_for(word)
	if player == null:
		return Vector2.ZERO
	var speed: float = word.get("speed")
	var rel := word.global_position - player.global_position
	var dist := rel.length()
	# Far off: close the distance like a chaser until the ring is re-established.
	if dist > ring * 1.8:
		return FlowField.steer(word, word.global_position, player.global_position, word.body_width()) * speed
	var a_word := rel.angle()
	var heading := Vector2.ZERO
	if player is CharacterBody2D:
		heading = (player as CharacterBody2D).velocity
	var a_target: float
	if heading.length() > 20.0:
		a_target = heading.angle()
	else:
		a_target = a_word + _drift_dir * arc_step
		speed *= idle_drift / arc_step * 2.0
	var delta_a := wrapf(a_target - a_word, -PI, PI)
	var step := signf(delta_a) * minf(absf(delta_a), arc_step)
	var r := lerpf(dist, ring, 0.5)
	var goal := player.global_position + Vector2.RIGHT.rotated(a_word + step) * r
	var to := goal - word.global_position
	if to.length() < 4.0:
		return Vector2.ZERO
	return to.normalized() * minf(speed, to.length() * 6.0)
