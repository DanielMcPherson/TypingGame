extends CanvasLayer
## Minimal HUD: health, score and mistakes from GameState signals.

@onready var label: Label = $Label


func _ready() -> void:
	GameState.health_changed.connect(func(_h, _m): _refresh())
	GameState.score_changed.connect(func(_s): _refresh())
	GameState.stats_changed.connect(func(_l, _w, _k, _m): _refresh())
	_refresh()


func _refresh() -> void:
	label.text = "Health %d   Score %d   Words %d   Mistakes %d" % [
		roundi(GameState.health), GameState.score, GameState.words, GameState.mistakes]
