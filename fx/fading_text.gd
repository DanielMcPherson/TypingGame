class_name FadingText
extends Label
## A short text that floats up and fades out (the prototype's FadingText, used for the
## shooter volley bonus). Spawn with FadingText.spawn(parent, position, "+ 1000").

const FONT := preload("res://assets/fonts/chakra_petch_medium.ttf")


static func spawn(parent: Node, at: Vector2, text_value: String, duration := 1.2) -> FadingText:
	var t := FadingText.new()
	t.text = text_value
	t.label_settings = LabelSettings.new()
	t.label_settings.font = FONT
	t.label_settings.font_size = 30
	t.label_settings.font_color = Color(1.0, 0.95, 0.6)
	t.z_index = 20
	parent.add_child(t)
	t.size = t.get_minimum_size()
	t.global_position = at - t.size * 0.5
	var tween := t.create_tween()
	tween.tween_property(t, "position:y", t.position.y - 48.0, duration)
	tween.parallel().tween_property(t, "modulate:a", 0.0, duration).set_ease(Tween.EASE_IN)
	tween.tween_callback(t.queue_free)
	return t
