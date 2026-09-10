class_name Victim
extends CharacterBody2D
## A survivor found too late: lies wounded on the floor, words that touch it
## finish it off. No behaviour beyond taking damage and dying; it exists to show
## that other people are on the station and that the words kill them.
## Fires "died:<name>" on the encounter director when it dies.

@export var health := 5.0
## Seconds between the fatal hit and death, so the player sees the struggle.
@export var death_delay := 1.2

var alive := true
var _dying := false
var _hurt_left := 0.0

@onready var sprite: Sprite2D = $Sprite
@onready var blood: Sprite2D = $Blood


func _ready() -> void:
	add_to_group("npc")


func _process(delta: float) -> void:
	if _dying:
		# Struggle: red flicker until death.
		sprite.modulate = Color("d83a3a") if fmod(_hurt_left, 0.2) < 0.1 else Color.WHITE
		_hurt_left += delta
		if _hurt_left >= death_delay:
			_dying = false
			die()
		return
	if _hurt_left > 0.0:
		_hurt_left -= delta
		if _hurt_left <= 0.0:
			sprite.modulate = Color.WHITE if alive else Color(0.45, 0.45, 0.5)


func take_damage(amount: float) -> void:
	if not alive or _dying:
		return
	health -= amount
	sprite.modulate = Color("d83a3a")
	_hurt_left = 0.15
	if health <= 0.0:
		_dying = true
		_hurt_left = 0.0


func die() -> void:
	if not alive:
		return
	alive = false
	health = 0.0
	# Stop being an obstacle; stay on the floor as a body.
	collision_layer = 0
	collision_mask = 0
	var t := create_tween()
	t.tween_property(sprite, "modulate", Color(0.45, 0.45, 0.5), 0.6)
	t.parallel().tween_property(blood, "scale", blood.scale * 1.35, 0.8)
	get_tree().call_group("encounter_director", "fire_event", "died:%s" % name)
