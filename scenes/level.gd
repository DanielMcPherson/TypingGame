extends Node2D
## Root script for generated levels. Encounters are run by the EncounterDirector
## child from the rules baked into each Room's metadata.


func _ready() -> void:
	GameState.reset_level_stats()
