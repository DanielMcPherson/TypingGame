extends CanvasLayer
## Minimal HUD: health, score and mistakes from GameState signals.

@onready var label: Label = $Label
@onready var hurt: TextureRect = $Hurt

var _last_health := -1.0
var _hurt_tween: Tween


func _ready() -> void:
	GameState.health_changed.connect(_on_health_changed)
	GameState.score_changed.connect(func(_s): _refresh())
	GameState.stats_changed.connect(func(_l, _w, _k, _m): _refresh())
	GameState.grenades_changed.connect(func(_g): _refresh())
	_refresh()


func _on_health_changed(health: float, _max_health: float) -> void:
	if _last_health >= 0.0 and health < _last_health:
		_flash_hurt()
	_last_health = health
	_refresh()


## Red vignette, as in the prototype's camera "hurt" animation (0.2 s).
func _flash_hurt() -> void:
	if _hurt_tween and _hurt_tween.is_running():
		return
	hurt.modulate.a = 0.0
	_hurt_tween = create_tween()
	_hurt_tween.tween_property(hurt, "modulate:a", 1.0, 0.05)
	_hurt_tween.tween_property(hurt, "modulate:a", 0.0, 0.15)


func _refresh() -> void:
	label.text = "Health %d   Grenades %d   Score %d   Words %d   Mistakes %d" % [
		roundi(GameState.health), GameState.grenades, GameState.score, GameState.words, GameState.mistakes]
