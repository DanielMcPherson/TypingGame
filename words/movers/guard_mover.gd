class_name GuardMover
extends Node
## Wander around the spawn point until the player comes close or the word is
## hit, then chase.

## Wander radius in pixels.
@export var radius := 192.0
## Chase when the player is closer than this.
@export var aggro_distance := 350.0
@export var wander_speed_factor := 0.5

var _target := Vector2.INF
var _chasing := false


func desired_velocity(word: CharacterBody2D, _delta: float) -> Vector2:
	var player := word.get_tree().get_first_node_in_group("player") as Node2D
	var home: Vector2 = word.get("home")
	if not _chasing and player:
		if word.get("was_hit") or player.global_position.distance_to(word.global_position) < aggro_distance:
			_chasing = true
	if _chasing and player:
		return FlowField.steer(word, word.global_position, player.global_position, word.body_width()) * word.get("speed")
	if _target == Vector2.INF or word.global_position.distance_to(_target) < 8.0:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		_target = home + Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf_range(0.0, radius)
	return (_target - word.global_position).normalized() * word.get("speed") * wander_speed_factor
