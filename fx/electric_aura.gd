class_name ElectricAura
extends AnimatedSprite2D
## The prototype's ElectricAura: a one-shot sparking burst played on the player when a
## word blows itself up on them. Twelve frames at 8 fps, then gone.
## Spawn with ElectricAura.spawn(player).

const FRAME_COUNT := 12
const FPS := 8.0
const SCALE := 0.3


static func spawn(parent: Node) -> ElectricAura:
	var aura := ElectricAura.new()
	aura.name = "ElectricAura"
	var frames := SpriteFrames.new()
	frames.set_animation_speed("default", FPS)
	frames.set_animation_loop("default", false)
	for i in range(1, FRAME_COUNT + 1):
		frames.add_frame("default", load("res://assets/fx/aura/aura_%02d.png" % i))
	aura.sprite_frames = frames
	aura.scale = Vector2.ONE * SCALE
	aura.z_index = 11
	parent.add_child(aura)
	aura.animation_finished.connect(aura.queue_free)
	aura.play("default")
	return aura
