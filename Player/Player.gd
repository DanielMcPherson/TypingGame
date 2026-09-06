class_name Player
extends CharacterBody2D

## Movement speed in pixels per second.
@export var speed := 300.0
## Set false while a panel or menu owns the keyboard.
@export var typing_enabled := true

@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
@onready var shooter: Shooter = $Muzzle/Shooter
@onready var shoot_sfx: AudioStreamPlayer = $ShootSfx
@onready var misfire_sfx: AudioStreamPlayer = $MisfireSfx

var _hurt_tween: Tween


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	add_to_group("player")
	shooter.fired.connect(_on_fired)
	shooter.misfired.connect(_on_misfired)


func _physics_process(_delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down").normalized()
	var aim := _nearest_target()
	if aim:
		rotation = (aim.global_position - global_position).angle()
	elif direction != Vector2.ZERO:
		rotation = direction.angle()
	velocity = direction * speed
	move_and_slide()


func _unhandled_key_input(event: InputEvent) -> void:
	if not typing_enabled or get_viewport().gui_get_focus_owner() != null:
		return
	if event.is_action_pressed("ui_cancel"):
		shooter.release_all(Word.ReleaseReason.ESC)
		get_viewport().set_input_as_handled()
		return
	var letter := Shooter.letter_from_event(event)
	if letter.is_empty():
		return
	GameState.record_keypress()
	if shooter.type_letter(letter):
		get_viewport().set_input_as_handled()


func take_damage(amount: float) -> void:
	GameState.damage(amount)
	if _hurt_tween and _hurt_tween.is_running():
		return
	animated_sprite_2d.modulate = Color(1.0, 0.35, 0.35)
	_hurt_tween = create_tween()
	_hurt_tween.tween_property(animated_sprite_2d, "modulate", Color.WHITE, 0.25)


func _nearest_target() -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for w in shooter.targets:
		if not is_instance_valid(w):
			continue
		var d := global_position.distance_squared_to(w.global_position)
		if d < best_d:
			best_d = d
			best = w
	return best


func _on_fired(_word: Node, _letter: String, _bullet: Node) -> void:
	shoot_sfx.play()


func _on_misfired(_letter: String) -> void:
	misfire_sfx.play()
