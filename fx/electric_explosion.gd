class_name ElectricExplosion
extends Node2D
## One-shot electric burst where a word blew itself up on the player, ported
## from the prototype's ElectricExplosion scene (12 frames at 10 fps + explode.ogg).

const SFX := preload("res://assets/sfx/explode.ogg")

@export var effect_scale := 0.75


static func spawn(parent: Node, at: Vector2) -> void:
	var fx := ElectricExplosion.new()
	parent.add_child(fx)
	fx.global_position = at


func _ready() -> void:
	z_index = 12
	var sprite := AnimatedSprite2D.new()
	var sf := SpriteFrames.new()
	sf.add_animation("explode")
	sf.set_animation_speed("explode", 10.0)
	sf.set_animation_loop("explode", false)
	var files := DirAccess.get_files_at("res://assets/fx/eexplode")
	var names: Array = []
	for f in files:
		if f.ends_with(".png"):
			names.append(f)
	names.sort()
	for f in names:
		sf.add_frame("explode", load("res://assets/fx/eexplode".path_join(f)))
	sf.remove_animation("default")
	sprite.sprite_frames = sf
	sprite.scale = Vector2.ONE * effect_scale
	add_child(sprite)
	sprite.animation_finished.connect(queue_free)
	sprite.play("explode")
	Sfx.play(SFX, -2.0)
	get_tree().call_group("level_camera", "shake", 0.5, 10.0)
