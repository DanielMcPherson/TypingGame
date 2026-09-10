class_name ImpactSmoke
extends Sprite2D
## Bullet impact puff, ported from the prototype's ImpactEffect: a random smoke
## frame that bursts, spins and tints from dark red through blue to nothing over
## half a second, with the hit sound.

const FRAMES: Array[Texture2D] = [
	preload("res://assets/fx/smoke/blackSmoke00.png"), preload("res://assets/fx/smoke/blackSmoke01.png"),
	preload("res://assets/fx/smoke/blackSmoke02.png"), preload("res://assets/fx/smoke/blackSmoke03.png"),
	preload("res://assets/fx/smoke/blackSmoke04.png"), preload("res://assets/fx/smoke/blackSmoke05.png"),
	preload("res://assets/fx/smoke/blackSmoke06.png"), preload("res://assets/fx/smoke/blackSmoke07.png"),
	preload("res://assets/fx/smoke/blackSmoke08.png"), preload("res://assets/fx/smoke/blackSmoke20.png"),
]
const SFX := preload("res://assets/sfx/hit_word.wav")

@export var peak_scale := 0.22
@export var duration := 0.5


static func spawn(parent: Node, at: Vector2, with_sound := true) -> void:
	var s := ImpactSmoke.new()
	s.position = at
	s.set_meta("with_sound", with_sound)
	parent.add_child.call_deferred(s)


func _ready() -> void:
	texture = FRAMES[randi() % FRAMES.size()]
	z_index = 4  # Words layer 8 + word 8 = 16; smoke stays under the text at 12/13
	scale = Vector2.ONE * 0.01
	modulate = Color(0.25, 0.08, 0.08, 0.2)
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "scale", Vector2.ONE * peak_scale, duration * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "rotation_degrees", 270.0, duration)
	t.tween_property(self, "modulate", Color(0.3, 0.38, 0.77, 1.0), duration * 0.35)
	t.chain().tween_property(self, "modulate", Color(0.22, 0.09, 0.66, 1.0), duration * 0.3)
	t.chain().tween_property(self, "modulate", Color(0.24, 0.09, 0.09, 0.0), duration * 0.35)
	t.parallel().tween_property(self, "scale", Vector2.ONE * 0.01, duration * 0.35)
	t.chain().tween_callback(queue_free)
	if get_meta("with_sound", true):
		Sfx.play(SFX, -6.0)
