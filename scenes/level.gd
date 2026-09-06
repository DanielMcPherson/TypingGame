extends Node2D
## Root script for generated levels. Until encounter configuration exists in the
## level files, each room spawns its Wave1 words the first time the player enters.

var _spawned := {}

@onready var spawner: WordSpawner = get_node_or_null("WordSpawner")


func _ready() -> void:
	GameState.reset_level_stats()
	for room in get_tree().get_nodes_in_group("rooms"):
		if room.has_signal("player_entered"):
			room.player_entered.connect(_on_room_entered)


func _on_room_entered(room: Area2D) -> void:
	if spawner == null or _spawned.has(room):
		return
	_spawned[room] = true
	# Called from an Area2D signal during the physics flush; adding bodies must wait.
	spawner.spawn_wave.call_deferred(room, 1)
