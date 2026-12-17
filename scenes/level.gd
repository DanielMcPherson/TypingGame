extends Node2D
## Root script for generated levels. Encounters are run by the EncounterDirector
## child from the rules baked into each Room's metadata.


func _ready() -> void:
	GameFlow.note_level(scene_file_path)  # so Try Again restarts this level, however it was launched
	GameState.reset_level_stats()
	var field := FlowField.new()
	field.name = "FlowField"
	add_child(field)
	Music.play(int(get_meta("music", 1)))
	# A level may set its own starting health (the tutorial, so its heart matters);
	# otherwise the health carried from the last level stands, never below the floor
	# (GDD 9.3). The snapshot is taken after this, so a retry reproduces it exactly.
	var start_health := float(get_meta("start_health", GameState.max_health))
	if start_health < GameState.max_health:
		GameState.health = start_health
	else:
		GameState.apply_health_floor()
	GameState.health_changed.emit(GameState.health, GameState.max_health)
	GameState.snapshot_level_start()
	# A shield carried in from the last level, or put back by a retry, needs its
	# bubble raising again; the fraction is read now because building one sets it.
	if GameState.shield > 0.0:
		call_deferred("_restore_shield", GameState.shield)
	if bool(get_meta("alarm", false)):
		var alarm := Alarm.new()
		alarm.name = "Alarm"
		alarm.off_event = str(get_meta("alarm_off", "panel:*"))
		add_child.call_deferred(alarm)
	# A crewmate rescued in an earlier level arrives with the player, at its current health.
	GameState.companion_at_level_start = GameState.companion.duplicate()
	if not GameState.companion.is_empty():
		call_deferred("_spawn_companion")
	# The final level's countdown (GDD 9.6); it also restores the checkpoint on a retry.
	if has_meta("self_destruct"):
		var sd := SelfDestruct.new()
		sd.name = "SelfDestruct"
		sd.trigger = str(get_meta("self_destruct"))
		sd.countdown = float(get_meta("countdown", 240.0))
		add_child.call_deferred(sd)


func _restore_shield(fraction: float) -> void:
	var player := get_node_or_null("Player")
	if player and player.has_method("restore_shield"):
		player.restore_shield(fraction)


func _spawn_companion() -> void:
	var player := get_node_or_null("Player") as Node2D
	if player == null:
		return
	var holder := get_node_or_null("NPCs")
	if holder == null:
		holder = Node2D.new()
		holder.name = "NPCs"
		holder.z_index = 10
		add_child(holder)
	var npc: Node2D = (load("res://npcs/Npc.tscn") as PackedScene).instantiate()
	npc.name = "Companion"
	npc.set("max_health", float(GameState.companion.get("max_health", 60.0)))
	npc.set("health", float(GameState.companion.get("health", 60.0)))
	npc.set("rescued", true)
	npc.position = player.position + _companion_offset(player.position)
	holder.add_child(npc)


## Where the companion stands at the start: a step and a half from the player, on the
## player's side of the nearest door. Every level opens just past an airlock that shuts
## behind the player, so a fixed step back would put the companion inside it.
func _companion_offset(at: Vector2) -> Vector2:
	var nearest: Node2D = null
	for d in get_tree().get_nodes_in_group("doors"):
		if d is Node2D and (nearest == null or d.global_position.distance_to(at) < nearest.global_position.distance_to(at)):
			nearest = d
	if nearest == null or nearest.global_position.distance_to(at) > 256.0:
		return Vector2(-96, 0)
	var away := at - nearest.global_position
	# Step along the axis that leads away from the door (doors are horizontal or vertical runs).
	if absf(away.x) >= absf(away.y):
		return Vector2(96.0 * signf(away.x), 0)
	return Vector2(0, 96.0 * signf(away.y))
