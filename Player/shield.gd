class_name PlayerShield
extends StaticBody2D
## The prototype's Shield (GDD 7.6): a bubble around the player that words cannot cross.
## It wears down by contact, 5% of its size per second per touching word and 1% per
## letter bullet, stepping through the prototype's ten shield frames and flashing red on
## each hit, and pops below 40%. One bubble at a time; a second pickup refills it. Made
## and owned by Player.add_shield(). Physics layer 32 is the shield: words and letters
## carry it in their masks, the crewmate does not and walks through.

const LAYER := 32
const FRAMES: Array[Texture2D] = [
	preload("res://assets/gfx/shield/shield_10.png"), preload("res://assets/gfx/shield/shield_20.png"),
	preload("res://assets/gfx/shield/shield_30.png"), preload("res://assets/gfx/shield/shield_40.png"),
	preload("res://assets/gfx/shield/shield_50.png"), preload("res://assets/gfx/shield/shield_60.png"),
	preload("res://assets/gfx/shield/shield_70.png"), preload("res://assets/gfx/shield/shield_80.png"),
	preload("res://assets/gfx/shield/shield_90.png"), preload("res://assets/gfx/shield/shield_100.png"),
]
const HIT_SFX := preload("res://assets/sfx/hit_word.wav")
## Contact: the player's own hurt zap, softer, at the player's rate (every 0.35 s).
const CONTACT_SFX := preload("res://assets/sfx/zap.wav")
const CONTACT_DB := -16.0
const CONTACT_INTERVAL := 0.35
const POP_SFX := preload("res://assets/sfx/explode.ogg")

## Bubble radius at full size (the prototype's circle).
@export var radius := 72.0
## Size lost per second per word pressing on the bubble.
@export var drain_per_word := 0.05
## Size lost per letter bullet.
@export var letter_hit_cost := 0.01
## Below this size the bubble pops.
@export var min_size := 0.4
## Sprite scale at full size (the frames are 768 px; this makes the ring match the body).
@export var sprite_scale := 0.19

var size := 1.0
var _shape: CircleShape2D
var _touch_shape: CircleShape2D
var _sprite: Sprite2D
var _touch: Area2D
var _flash: Tween
var _contact_cooldown := 0.0


func _ready() -> void:
	collision_layer = LAYER
	collision_mask = 0
	_shape = CircleShape2D.new()
	var cs := CollisionShape2D.new()
	cs.shape = _shape
	add_child(cs)
	_sprite = Sprite2D.new()
	_sprite.modulate = Color(1, 1, 1, 0.2)
	_sprite.z_index = 9
	add_child(_sprite)
	_touch = Area2D.new()
	_touch.collision_layer = 0
	_touch.collision_mask = 8  # words
	_touch_shape = CircleShape2D.new()
	var tcs := CollisionShape2D.new()
	tcs.shape = _touch_shape
	_touch.add_child(tcs)
	add_child(_touch)
	_apply()


func refill() -> void:
	size = 1.0
	_apply()


## Raise the bubble at a given HUD fraction rather than full: a shield carried in
## from the last level, or put back by a retry (GDD 9.3). The inverse of fraction().
func set_fraction(f: float) -> void:
	size = min_size + clampf(f, 0.0, 1.0) * (1.0 - min_size)
	_apply()


## Words pressing on the bubble wear it down (letters are handled by take_bullet_hit).
## As in the prototype, the ring keeps pulsing red for as long as anything is pressing.
func _physics_process(delta: float) -> void:
	var pressing := 0
	for b in _touch.get_overlapping_bodies():
		if b.is_in_group("words") and not b.get("dormant") and b.get("kind") != "letter" and not b.get("_dying"):
			pressing += 1
	_contact_cooldown = maxf(_contact_cooldown - delta, 0.0)
	if pressing > 0:
		take_damage(drain_per_word * pressing * delta)
		if _contact_cooldown == 0.0:
			_contact_cooldown = CONTACT_INTERVAL
			Sfx.play(CONTACT_SFX, CONTACT_DB)


func take_damage(amount: float) -> void:
	size -= amount
	_flash_hit()
	if size < min_size:
		pop()
		return
	_apply()


## A letter bullet struck the bubble.
func take_bullet_hit() -> void:
	Sfx.play(HIT_SFX, -14.0)
	get_tree().call_group("level_camera", "shake", 0.1, 1.0)
	take_damage(letter_hit_cost)


func pop() -> void:
	Sfx.play(POP_SFX, -6.0)
	GameState.set_shield(0.0)
	queue_free()


## Fraction shown on the HUD: 1 at full size, 0 at the pop.
func fraction() -> float:
	return clampf((size - min_size) / (1.0 - min_size), 0.0, 1.0)


func _apply() -> void:
	_shape.radius = radius * size
	_touch_shape.radius = radius * size + 6.0
	_sprite.scale = Vector2.ONE * sprite_scale * size
	_sprite.texture = FRAMES[clampi(int(floor(fraction() * 9.999)), 0, 9)]
	GameState.set_shield(fraction())


## The prototype's damage animation: white to bright red, dark red, orange and back over
## a second; restarted whenever it is not running, so continuous contact reads as a pulse.
func _flash_hit() -> void:
	if _flash and _flash.is_running():
		return
	_flash = create_tween()
	_flash.tween_property(_sprite, "modulate", Color(0.95, 0.06, 0.06, 0.94), 0.2)
	_flash.tween_property(_sprite, "modulate", Color(0.41, 0.0, 0.0, 0.89), 0.6)
	_flash.tween_property(_sprite, "modulate", Color(0.91, 0.44, 0.09, 0.58), 0.1)
	_flash.tween_property(_sprite, "modulate", Color(1, 1, 1, 0.2), 0.1)
