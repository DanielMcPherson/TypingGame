extends CanvasLayer
## HUD laid out as in the prototype: score bottom-left, health bar bottom-right,
## weapon with ammo count top-left (hidden until a second weapon is picked up), grenades
## top-right (hidden until the player has one), shield bar above health while a bubble
## exists. Glass panels are semi-transparent.

@onready var score_label: Label = $Score/HBox/Value
@onready var health_bar: TextureProgressBar = $Health/HBox/Bar
@onready var grenades_panel: Control = $Grenades
@onready var grenades_label: Label = $Grenades/HBox/Value
@onready var weapon_panel: Control = $Weapon
@onready var weapon_icon: TextureRect = $Weapon/HBox/Icon
@onready var weapon_count: Label = $Weapon/HBox/Value
@onready var weapon_hint: Label = $Weapon/Hint
@onready var hurt: TextureRect = $Hurt
@onready var shield_panel: Control = $Shield
@onready var shield_bar: TextureProgressBar = $Shield/HBox/Bar

const WEAPON_ICONS := {
	GameState.Weapon.STANDARD: preload("res://assets/gfx/gun_icon.png"),
	GameState.Weapon.AUTO_AIM: preload("res://assets/gfx/tazer_icon.png"),
	GameState.Weapon.FLAMETHROWER: preload("res://assets/gfx/flamethrower_icon.png"),
	GameState.Weapon.RIFLE: preload("res://assets/gfx/rifle.png"),
}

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
	GameState.shield_changed.connect(_on_shield_changed)
	_on_shield_changed(GameState.shield)
	GameState.weapon_changed.connect(_on_weapon_changed)
	GameState.ammo_changed.connect(func(_w, _a): _update_weapon())
	_update_weapon()


func _on_health_changed(health: float, max_health: float) -> void:
	health_bar.max_value = max_health
	health_bar.value = health
	if _last_health >= 0.0 and health < _last_health:
		_flash_hurt()
	_last_health = health


## Shield bubble: a cyan bar above the health bar, shown only while a bubble exists.
func _on_shield_changed(fraction: float) -> void:
	shield_bar.value = fraction
	shield_panel.visible = fraction > 0.0


func _on_grenades_changed(count: int) -> void:
	grenades_label.text = str(count)
	if count > 0:
		grenades_panel.visible = true
	elif GameFlow.in_credits:
		grenades_panel.visible = false  # none in the credits, and none to come


## Weapon panel as in the prototype: hidden until a second weapon has been picked up,
## then the current weapon's icon with its ammo count (none for the standard gun),
## red when empty. The Tab hint appears on a pickup and goes away at the first switch.
func _on_weapon_changed(_weapon: int, reason: String) -> void:
	if reason == "pickup" and GameState.enabled_weapons().size() > 1 and not _hint_dismissed:
		weapon_hint.visible = true
	elif reason == "switch":
		_hint_dismissed = true
		weapon_hint.visible = false
	_update_weapon()


func _update_weapon() -> void:
	weapon_panel.visible = GameState.weapons_seen
	if not weapon_panel.visible:
		return
	var w: int = GameState.weapon
	weapon_icon.texture = WEAPON_ICONS.get(w, WEAPON_ICONS[GameState.Weapon.STANDARD])
	if w == GameState.Weapon.STANDARD:
		weapon_count.text = ""
		weapon_panel.self_modulate = Color.WHITE
	else:
		var shots := int(GameState.ammo.get(w, 0))
		weapon_count.text = str(shots)
		weapon_panel.self_modulate = Color.WHITE if shots > 0 else Color(1, 0.3, 0.3)


var _hint_dismissed := false


## Red vignette, as in the prototype's camera "hurt" animation (0.2 s).
func _flash_hurt() -> void:
	if _hurt_tween and _hurt_tween.is_running():
		return
	hurt.modulate.a = 0.0
	_hurt_tween = create_tween()
	_hurt_tween.tween_property(hurt, "modulate:a", 1.0, 0.05)
	_hurt_tween.tween_property(hurt, "modulate:a", 0.0, 0.15)
