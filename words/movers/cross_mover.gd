class_name CrossMover
extends Node
## Crossing and falling words (GDD 5.8): words with somewhere else to be. They move
## on a fixed line (`direction`) at the word's speed, ignoring the player, and leave
## the far side: once they cannot get any further (a wall, the end of the room) they
## fade away. Provoked -- hit without being killed -- one turns and chases (the open
## question in GDD 5.8, answered yes here; `provoke=false` on the type turns it off).

@export var direction := Vector2.DOWN
@export var provoke := true

var _chasing := false
var _last := INF
var _still := 0.0
var _leaving := false


func desired_velocity(word: CharacterBody2D, delta: float) -> Vector2:
	if _leaving:
		return Vector2.ZERO
	var speed: float = word.get("speed")
	if provoke and not _chasing and word.get("was_hit"):
		_chasing = true
	if _chasing:
		var player := FlowField.prey_for(word)
		if player:
			return FlowField.steer(word, word.global_position, player.global_position, word.body_width()) * speed
	# Stuck against the far wall (or anything else) for a moment: it has arrived.
	var progress := word.global_position.dot(direction)
	if _last != INF and progress - _last < speed * delta * 0.25:
		_still += delta
		if _still > 0.6 and not word.get("claimed_by"):
			_leave(word)
	else:
		_still = 0.0
	_last = progress
	return direction * speed


func _leave(word: Node2D) -> void:
	_leaving = true
	var t := word.create_tween()
	t.tween_property(word, "modulate:a", 0.0, 0.4)
	t.tween_callback(word.queue_free)
