class_name ChaseMover
extends Node
## Movement component: head for the player at the word's speed. Straight when the
## way is clear; along the level's flow field (FlowField) around walls and props.

## Stop this close to the player (0 = never stop; contact does the damage).
@export var stop_distance := 0.0


func desired_velocity(word: CharacterBody2D, _delta: float) -> Vector2:
	var player := word.get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return Vector2.ZERO
	var to := player.global_position - word.global_position
	if to.length() <= stop_distance:
		return Vector2.ZERO
	return FlowField.steer(word, word.global_position, player.global_position, word.body_width()) * word.get("speed")
