extends Node2D
## Root script for generated levels. Encounters are run by the EncounterDirector
## child from the rules baked into each Room's metadata.


func _ready() -> void:
	GameState.reset_level_stats()
	# A level may start the player below full health (the tutorial, so its heart matters).
	var start_health := float(get_meta("start_health", GameState.max_health))
	if start_health < GameState.max_health:
		GameState.health = start_health
		GameState.health_changed.emit(GameState.health, GameState.max_health)
