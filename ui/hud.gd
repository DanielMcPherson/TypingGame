extends CanvasLayer
## HUD laid out as in the prototype: score bottom-left, health bar bottom-right,
## weapon top-left (hidden until there is more than one weapon), grenades below it
## (hidden until the player has one). Glass panels are semi-transparent.

@onready var score_label: Label = $Score/HBox/Value
@onready var health_bar: TextureProgressBar = $Health/HBox/Bar
@onready var grenades_panel: Control = $Grenades
@onready var grenades_label: Label = $Grenades/HBox/Value
@onready var weapon_panel: Control = $Weapon
@onready var hurt: TextureRect = $Hurt

var _last_health := -1.0
var _hurt_tween: Tween


func _ready() -> void:
	GameState.health_changed.connect(_on_health_changed)
	GameState.score_changed.connect(func(s): score_label.text = str(s))
	GameState.grenades_changed.connect(_on_grenades_changed)
	score_label.text = str(GameState.score)
	health_bar.max_value = GameState.max_health
	health_bar.value = GameState.health
	_on_grenades_changed(GameState.grenades)
	weapon_panel.visible = false  # until a second weapon exists


func _on_health_changed(health: float, max_health: float) -> void:
	health_bar.max_value = max_health
	health_bar.value = health
	if _last_health >= 0.0 and health < _last_health:
		_flash_hurt()
	_last_health = health


func _on_grenades_changed(count: int) -> void:
	grenades_label.text = str(count)
	if count > 0:
		grenades_panel.visible = true


## Red vignette, as in the prototype's camera "hurt" animation (0.2 s).
func _flash_hurt() -> void:
	if _hurt_tween and _hurt_tween.is_running():
		return
	hurt.modulate.a = 0.0
	_hurt_tween = create_tween()
	_hurt_tween.tween_property(hurt, "modulate:a", 1.0, 0.05)
	_hurt_tween.tween_property(hurt, "modulate:a", 0.0, 0.15)
