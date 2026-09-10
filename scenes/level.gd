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
