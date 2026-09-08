class_name GrenadeBlast
extends Node2D
## Grenade visual, ported from the prototype's Flash: a random flash frame that
## swells to cover the blast radius, spins, and shrinks away. Damage is applied
## by the Player when the grenade is thrown; the sound is the dying words'
## explosions, as in the prototype.

const FRAMES: Array[Texture2D] = [
	preload("res://assets/fx/flash/flash00.png"), preload("res://assets/fx/flash/flash01.png"),
	preload("res://assets/fx/flash/flash02.png"), preload("res://assets/fx/flash/flash03.png"),
	preload("res://assets/fx/flash/flash04.png"), preload("res://assets/fx/flash/flash05.png"),
	preload("res://assets/fx/flash/flash06.png"), preload("res://assets/fx/flash/flash07.png"),
	preload("res://assets/fx/flash/flash08.png"),
]

@export var radius := 448.0
@export var duration := 1.0


func _ready() -> void:
	var sprite := Sprite2D.new()
	sprite.texture = FRAMES[randi() % FRAMES.size()]
	add_child(sprite)
	# Frames are ~500 px across; the peak scale covers the blast diameter.
	var peak := radius * 2.0 / maxf(sprite.texture.get_width(), 1.0)
	sprite.scale = Vector2.ONE * 0.01
	var tween := create_tween()
	tween.tween_property(sprite, "scale", Vector2.ONE * peak, duration * 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(sprite, "rotation", randf_range(-1.0, 1.0), duration)
	tween.tween_property(sprite, "scale", Vector2.ONE * 0.01, duration * 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(sprite, "modulate:a", 0.0, duration * 0.7)
	tween.tween_callback(queue_free)
