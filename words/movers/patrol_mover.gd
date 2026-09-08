class_name PatrolMover
extends Node
## Walk a route of points in a loop until the player comes close or the word is
## hit, then chase. The route is the spawn group's markers, in order.

@export var aggro_distance := 300.0

var route: Array[Vector2] = []
var _index := 0
var _chasing := false


func desired_velocity(word: CharacterBody2D, _delta: float) -> Vector2:
	var player := word.get_tree().get_first_node_in_group("player") as Node2D
	if not _chasing and player:
		if word.get("was_hit") or player.global_position.distance_to(word.global_position) < aggro_distance:
			_chasing = true
	if _chasing and player:
		return (player.global_position - word.global_position).normalized() * word.get("speed")
	if route.is_empty():
		return Vector2.ZERO
	var target := route[_index]
	if word.global_position.distance_to(target) < 8.0:
		_index = (_index + 1) % route.size()
		target = route[_index]
	return (target - word.global_position).normalized() * word.get("speed")
