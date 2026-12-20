class_name TimeFreeze
extends CanvasLayer
## Time freeze (GDD 7.8): the moment the player steps on the pickup every word and
## every letter in flight stops -- and so does the player, who can still type. A pale
## blue wash and a draining bar show how long is left. Word.frozen_until is the clock.

var duration := 5.0
var _left := 0.0
var _wash: ColorRect
var _bar: ColorRect


static func start(tree: SceneTree, seconds: float) -> void:
	Word.frozen_until = Time.get_ticks_msec() + int(seconds * 1000.0)
	var scene := tree.current_scene
	if scene == null:
		return
	var old := scene.get_node_or_null("TimeFreeze")
	if old:
		old.queue_free()
	var tf := TimeFreeze.new()
	tf.name = "TimeFreeze"
	tf.duration = seconds
	scene.add_child(tf)


func _ready() -> void:
	layer = 4
	_left = duration
	_wash = ColorRect.new()
	_wash.color = Color(0.45, 0.75, 1.0, 0.16)
	_wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wash)
	_bar = ColorRect.new()
	_bar.color = Color(0.6, 0.9, 1.0, 0.8)
	_bar.position = Vector2(760, 1040)
	_bar.size = Vector2(400, 10)
	add_child(_bar)


func _process(delta: float) -> void:
	_left -= delta
	_bar.size.x = 400.0 * clampf(_left / duration, 0.0, 1.0)
	if _left <= 0.0 or not Word.is_frozen():
		queue_free()
