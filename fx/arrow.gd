class_name TutorialArrow
extends Sprite2D
## A blinking, bobbing arrow pointing at a spot from one side, ported from the
## prototype's Arrow scene (its arrowUp sprite with the 2 s blink).

const TEXTURE := preload("res://assets/ui/arrow_up.png")
const DIRS := {"up": Vector2.UP, "down": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT}

@export var hover := 72.0


## `direction` is the way the arrow points ("down" points at `at` from above).
## Deferred add: prompt events can fire while a word is leaving the tree, when
## the parent refuses add_child. The parent is the level root at the origin.
static func spawn(parent: Node, at: Vector2, direction := "down") -> TutorialArrow:
	var a := TutorialArrow.new()
	var dir: Vector2 = DIRS.get(direction, Vector2.DOWN)
	a.position = at - dir * a.hover
	a.rotation = dir.angle() + PI / 2.0  # texture points up
	parent.add_child.call_deferred(a)
	return a


func _ready() -> void:
	texture = TEXTURE
	z_index = 15
	var dir := Vector2.UP.rotated(rotation)
	var bob := create_tween().set_loops()
	bob.tween_property(self, "position", position + dir * 10.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	bob.tween_property(self, "position", position, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var blink := create_tween().set_loops()
	blink.tween_property(self, "modulate:a", 0.0, 0.5).set_delay(0.5)
	blink.tween_property(self, "modulate:a", 1.0, 0.5)
	blink.tween_interval(0.5)
