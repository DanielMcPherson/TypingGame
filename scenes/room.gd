extends Area2D
## A room or hallway region of a level. Generated levels attach this script to
## every Area2D under Rooms/ and put them in the "rooms" group. Children:
## CollisionShape2D, SpawnLocations/Group1..9 (Marker2Ds), Triggers/t1.. (Area2Ds).
## Metadata: "camera" (scenes/level_camera.gd), "spawns" and "streams"
## (encounters/encounter_director.gd).

signal player_entered(room: Area2D)
signal player_exited(room: Area2D)


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


## World-space rectangle covered by this room's CollisionShape2D.
func bounds() -> Rect2:
	var cs := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs and cs.shape is RectangleShape2D:
		var size: Vector2 = cs.shape.size * cs.global_scale
		return Rect2(cs.global_position - size * 0.5, size)
	return Rect2(global_position, Vector2.ZERO)


func spawn_points(group_index: int) -> Array[Marker2D]:
	var out: Array[Marker2D] = []
	var group := get_node_or_null("SpawnLocations/Group%d" % group_index)
	if group:
		for child in group.get_children():
			if child is Marker2D:
				out.append(child)
	return out


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		player_entered.emit(self)
		get_tree().call_group("level_camera", "room_entered", self)


func _on_body_exited(body: Node2D) -> void:
	if body is Player:
		player_exited.emit(self)
		get_tree().call_group("level_camera", "room_exited", self)
