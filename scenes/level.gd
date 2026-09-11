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
	# A level may start the player below full health (the tutorial, so its heart matters).
	var start_health := float(get_meta("start_health", GameState.max_health))
	if start_health < GameState.max_health:
		GameState.health = start_health
		GameState.health_changed.emit(GameState.health, GameState.max_health)
	if bool(get_meta("alarm", false)):
		var alarm := Alarm.new()
		alarm.name = "Alarm"
		alarm.off_event = str(get_meta("alarm_off", "panel:*"))
		add_child.call_deferred(alarm)
	# A crewmate rescued in an earlier level arrives with the player, at its current health.
	GameState.companion_at_level_start = GameState.companion.duplicate()
	if not GameState.companion.is_empty():
		call_deferred("_spawn_companion")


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
	npc.position = player.position + Vector2(-96, 0)
	holder.add_child(npc)
