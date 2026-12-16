class_name Player
extends CharacterBody2D

## Movement speed in pixels per second.
@export var speed := 300.0
## Set false while a panel or menu owns the keyboard.
@export var typing_enabled := true
## Grenade: every word within this radius is destroyed.
@export var grenade_radius := 576.0
## Seconds between grenades, so excited keystrokes do not waste them.
@export var grenade_cooldown := 1.0

const BLAST_SCENE := preload("res://weapons/grenade_blast.gd")
## Prototype weapon sounds: plasma pistol clips for auto-aim shots, reload clips on a switch.
const AUTO_SFX := [
	preload("res://assets/sfx/plasma_pistol_01.wav"), preload("res://assets/sfx/plasma_pistol_02.wav"),
	preload("res://assets/sfx/plasma_pistol_03.wav"), preload("res://assets/sfx/plasma_pistol_04.wav"),
	preload("res://assets/sfx/plasma_pistol_05.wav"), preload("res://assets/sfx/plasma_pistol_06.wav"),
]
const RELOAD_SFX := {
	GameState.Weapon.STANDARD: preload("res://assets/sfx/weapon_reload_01.wav"),
	GameState.Weapon.AUTO_AIM: preload("res://assets/sfx/weapon_reload_06.wav"),
	GameState.Weapon.FLAMETHROWER: preload("res://assets/sfx/weapon_reload_09.wav"),
	GameState.Weapon.RIFLE: preload("res://assets/sfx/weapon_reload_03.wav"),
}
## Prototype heavy blaster boom clips, one per rifle burst (the retro laser clips read as
## a pew, not a rifle report).
const RIFLE_SFX := [
	preload("res://assets/sfx/rifle_boom_01.wav"), preload("res://assets/sfx/rifle_boom_02.wav"),
	preload("res://assets/sfx/rifle_boom_03.wav"), preload("res://assets/sfx/rifle_boom_04.wav"),
	preload("res://assets/sfx/rifle_boom_05.wav"), preload("res://assets/sfx/rifle_boom_06.wav"),
	preload("res://assets/sfx/rifle_boom_07.wav"), preload("res://assets/sfx/rifle_boom_08.wav"),
]
## Laser sight length when there is no target to point at.
const SIGHT_IDLE_LENGTH := 220.0
## The shield bubble (PlayerShield), or null.
var _shield: PlayerShield = null
## Prototype fireball shot clips (blaster boom zap).
const FLAME_SFX := [
	preload("res://assets/sfx/blaster_zap_01.wav"), preload("res://assets/sfx/blaster_zap_02.wav"),
	preload("res://assets/sfx/blaster_zap_03.wav"), preload("res://assets/sfx/blaster_zap_04.wav"),
	preload("res://assets/sfx/blaster_zap_05.wav"), preload("res://assets/sfx/blaster_zap_06.wav"),
]

@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
@onready var shooter: Shooter = $Muzzle/Shooter
@onready var shoot_sfx: AudioStreamPlayer = $ShootSfx
@onready var misfire_sfx: AudioStreamPlayer = $MisfireSfx
@onready var hurt_sfx: AudioStreamPlayer = $HurtSfx
@onready var electricity: Node = get_node_or_null("Electricity")
@onready var muzzle_flash: Sprite2D = $Muzzle/Flash
## The prototype's weapon tips: a small spinning orb (auto-aim) or a flame (flamethrower)
## at the gun tip while that weapon is selected. weapon -> AnimatedSprite2D.
var _weapon_tips := {}

var _flash_timer: SceneTreeTimer

var _grenade_ready := true
var _hurt_cooldown := 0.0
var _panel: Node2D = null
var _controls_enabled := true


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	add_to_group("player")
	shooter.fired.connect(_on_fired)
	shooter.misfired.connect(_on_misfired)
	GameState.weapon_changed.connect(_on_weapon_changed)
	_weapon_tips[GameState.Weapon.AUTO_AIM] = _make_orb_tip()
	_weapon_tips[GameState.Weapon.FLAMETHROWER] = _make_flame_tip()
	_weapon_tips[GameState.Weapon.RIFLE] = _make_sight_tip()
	_show_weapon_tip(GameState.weapon)


func _physics_process(delta: float) -> void:
	if _hurt_cooldown > 0.0:
		_hurt_cooldown = maxf(_hurt_cooldown - delta, 0.0)
		if _hurt_cooldown == 0.0:
			animated_sprite_2d.modulate = Color.WHITE
	var direction := Vector2.ZERO
	if _controls_enabled and not Word.is_frozen():  # time freeze holds the player too (GDD 7.8)
		direction = Input.get_vector("move_left", "move_right", "move_up", "move_down").normalized()
	var aim := _nearest_target()
	if _weapon_tips.has(GameState.Weapon.RIFLE) and _weapon_tips[GameState.Weapon.RIFLE].visible:
		_update_sight(aim)
	if _panel:
		rotation = (_panel.global_position + Vector2(0, -48) - global_position).angle()
	elif aim:
		rotation = (aim.global_position - global_position).angle()
	elif direction != Vector2.ZERO:
		rotation = direction.angle()
	velocity = direction * speed
	move_and_slide()


func _unhandled_key_input(event: InputEvent) -> void:
	if not typing_enabled or not _controls_enabled or get_viewport().gui_get_focus_owner() != null:
		return
	if event.is_action_pressed("ui_cancel"):
		# ESC does double duty (GDD 3, 12): it clears the current target, and
		# opens the pause menu when there was no target to clear. Mid-word that
		# means two presses, and the word is released rather than resumed.
		if not shooter.release_all(Word.ReleaseReason.ESC):
			Pause.open()
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER):
		use_grenade()
		get_viewport().set_input_as_handled()
		return
	if key and key.pressed and not key.echo and key.keycode == KEY_TAB:
		GameState.next_weapon()
		get_viewport().set_input_as_handled()
		return
	var letter := Shooter.letter_from_event(event)
	if letter.is_empty():
		return
	GameState.record_keypress()
	if GameState.weapon == GameState.Weapon.AUTO_AIM and GameState.has_ammo(GameState.weapon):
		# Auto-aim: any letter key fires the right letter at the nearest word, one shot each.
		if shooter.type_auto():
			GameState.use_shot()
		get_viewport().set_input_as_handled()
		return
	if GameState.weapon == GameState.Weapon.FLAMETHROWER and GameState.has_ammo(GameState.weapon):
		# Flamethrower: normal typing with fireballs; the word charges the shot when it blows.
		if shooter.type_flame(letter):
			get_viewport().set_input_as_handled()
		return
	if GameState.weapon == GameState.Weapon.RIFLE and GameState.has_ammo(GameState.weapon):
		# Rifle: a burst of six at one word per key; a reflex key for a letter the burst
		# already covers is swallowed. One shot per burst.
		if shooter.type_burst(letter) == 1:
			GameState.use_shot()
		get_viewport().set_input_as_handled()
		return
	if shooter.type_letter(letter):
		get_viewport().set_input_as_handled()


## Damage feedback is rate-limited because contact damage arrives every frame.
func take_damage(amount: float) -> void:
	GameState.damage(amount)
	if _hurt_cooldown > 0.0:
		return
	_hurt_cooldown = 0.35
	hurt_sfx.play()
	if electricity:
		electricity.zap_player()
	get_tree().call_group("level_camera", "shake", 0.15, 3.0)
	# Stay red for as long as damage keeps arriving (prototype colour d83a3a).
	animated_sprite_2d.modulate = Color("d83a3a")


## Movement and typing lock (airlock sequence, cutscenes).
func set_controls_enabled(enabled: bool) -> void:
	_controls_enabled = enabled
	if not enabled:
		velocity = Vector2.ZERO
		shooter.release_all(Word.ReleaseReason.ESC)


## Standing at an access panel: letters go to the panel, not the gun.
func enter_panel(panel: Node2D) -> void:
	_panel = panel
	typing_enabled = false
	shooter.release_all(Word.ReleaseReason.ESC)
	animated_sprite_2d.play("typing")


func leave_panel(panel: Node2D) -> void:
	if _panel != panel:
		return
	_panel = null
	typing_enabled = true
	animated_sprite_2d.play("default")


## A word blew itself up on the player: the prototype's sparking aura on top of the damage.
func shock() -> void:
	ElectricAura.spawn(self)


## Shield pickup: one bubble at a time; picking up another refills it (GDD 7.6).
func add_shield() -> void:
	if _shield and is_instance_valid(_shield):
		_shield.refill()
		return
	_shield = PlayerShield.new()
	_shield.name = "Shield"
	add_child(_shield)


## Put back a bubble the player was already carrying, at the strength it had.
func restore_shield(fraction: float) -> void:
	if fraction <= 0.0:
		return
	add_shield()
	_shield.set_fraction(fraction)


func has_shield() -> bool:
	return _shield != null and is_instance_valid(_shield)


## Throw a grenade: destroy every word within grenade_radius. Returns true if thrown.
func use_grenade() -> bool:
	if not _grenade_ready or not GameState.use_grenade():
		return false
	_grenade_ready = false
	get_tree().create_timer(grenade_cooldown).timeout.connect(func(): _grenade_ready = true)
	var blast := Node2D.new()
	blast.set_script(BLAST_SCENE)
	blast.set("radius", grenade_radius)
	blast.z_index = 12
	get_parent().add_child(blast)
	blast.global_position = global_position
	for w in get_tree().get_nodes_in_group("words"):
		if is_instance_valid(w) and not w.get("grenade_immune") and w.global_position.distance_to(global_position) <= grenade_radius:
			GameState.add_score(GameState.SCORE_WORD)
			GameState.record_word()
			w.die(self)
	get_tree().call_group("level_camera", "shake", 0.5, 12.0)
	return true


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


## Weapon switch: the prototype's reload clip for the weapon taken up (only once a
## second weapon exists, so the first level stays quiet) and the tip on the gun.
func _on_weapon_changed(weapon: int, _reason: String) -> void:
	_show_weapon_tip(weapon)
	if not GameState.weapons_seen:
		return
	Sfx.play(RELOAD_SFX.get(weapon, RELOAD_SFX[GameState.Weapon.STANDARD]), -6.0)


func _show_weapon_tip(weapon: int) -> void:
	for w in _weapon_tips:
		_weapon_tips[w].visible = w == weapon


## The prototype's AutoAimTip: its 16 spinning-orb frames at 22 fps, shrunk to a dot
## on the muzzle. Built in code so the scene stays free of 16 texture references.
func _make_orb_tip() -> AnimatedSprite2D:
	var paths: Array[String] = []
	for i in 16:
		paths.append("res://assets/gfx/orb/orb__%03d.png" % i)
	return _make_tip("OrbTip", paths, 22.0, 0.03, Vector2(6, 3), 0.0)


## The prototype's FlameTip: five flame frames at 10 fps, pointing along the barrel.
func _make_flame_tip() -> AnimatedSprite2D:
	var paths: Array[String] = []
	for i in range(1, 6):
		paths.append("res://assets/gfx/flametip/%d.png" % i)
	return _make_tip("FlameTip", paths, 10.0, 0.6, Vector2(16, 5), PI / 2.0)


## Rifle laser sight: a thin red line from the muzzle along the aim, ending in a dot on
## the target (or a short way ahead). Drawn in code; no art needed.
func _make_sight_tip() -> Node2D:
	var sight := Node2D.new()
	sight.name = "SightTip"
	sight.position = Vector2(10, 3)  # from the barrel tip, on the barrel line
	sight.z_index = 1
	sight.visible = false
	var line := Line2D.new()
	line.name = "Line"
	line.width = 2.0
	line.default_color = Color(1.0, 0.2, 0.2, 0.7)
	line.points = PackedVector2Array([Vector2.ZERO, Vector2(SIGHT_IDLE_LENGTH, 0)])
	sight.add_child(line)
	var dot := Line2D.new()
	dot.name = "Dot"
	dot.width = 6.0
	dot.default_color = Color(1.0, 0.25, 0.25, 0.95)
	dot.begin_cap_mode = Line2D.LINE_CAP_ROUND
	dot.end_cap_mode = Line2D.LINE_CAP_ROUND
	dot.points = PackedVector2Array([Vector2(SIGHT_IDLE_LENGTH - 1, 0), Vector2(SIGHT_IDLE_LENGTH, 0)])
	sight.add_child(dot)
	$Muzzle.add_child(sight)
	return sight


func _update_sight(aim: Node2D) -> void:
	var sight: Node2D = _weapon_tips[GameState.Weapon.RIFLE]
	var length := SIGHT_IDLE_LENGTH
	if aim:
		length = maxf(sight.global_position.distance_to(aim.global_position), 20.0)
	(sight.get_node("Line") as Line2D).points = PackedVector2Array([Vector2.ZERO, Vector2(length, 0)])
	(sight.get_node("Dot") as Line2D).points = PackedVector2Array([Vector2(length - 1, 0), Vector2(length, 0)])


func _make_tip(tip_name: String, paths: Array[String], fps: float, tip_scale: float, pos: Vector2, rot: float) -> AnimatedSprite2D:
	var frames := SpriteFrames.new()
	frames.set_animation_speed("default", fps)
	frames.set_animation_loop("default", true)
	for p in paths:
		frames.add_frame("default", load(p))
	var tip := AnimatedSprite2D.new()
	tip.name = tip_name
	tip.sprite_frames = frames
	tip.scale = Vector2.ONE * tip_scale
	tip.position = pos
	tip.rotation = rot
	tip.z_index = 1
	tip.visible = false
	$Muzzle.add_child(tip)
	tip.play("default")
	return tip


func _on_fired(_word: Node, _letter: String, _bullet: Node) -> void:
	if GameState.weapon == GameState.Weapon.AUTO_AIM:
		Sfx.play(AUTO_SFX[randi() % AUTO_SFX.size()], -10.0)
	elif GameState.weapon == GameState.Weapon.FLAMETHROWER:
		Sfx.play(FLAME_SFX[randi() % FLAME_SFX.size()], -10.0)
	elif GameState.weapon == GameState.Weapon.RIFLE:
		Sfx.play(RIFLE_SFX[randi() % RIFLE_SFX.size()], -9.0)
	else:
		shoot_sfx.play()
	muzzle_flash.visible = true
	muzzle_flash.rotation = PI / 2.0 + randf_range(-0.15, 0.15)
	_flash_timer = get_tree().create_timer(0.12)
	_flash_timer.timeout.connect(func(): muzzle_flash.visible = false)


func _on_misfired(_letter: String) -> void:
	misfire_sfx.play()
