class_name PromptDirector
extends Node
## Tutorial prompts, driven by encounter events. Rules are baked by the level
## builder into the root's "prompts" metadata: {name, text, show, hide, at, arrow}.
## Prompts are world-space text placed where they are relevant (as in the
## prototype), not HUD text that follows the player. An arrow (fx/arrow.gd)
## marks the prompt's target cell while it is visible.

const FONT := preload("res://assets/fonts/kenney_future.ttf")
const TILE := 64.0

var rules: Array[Dictionary] = []
var _active: Array[Dictionary] = []
var _labels := {}   # rule name -> Node2D holding the label
var _arrows := {}   # rule name -> arrow node


func _ready() -> void:
	var root := get_parent()
	for raw in root.get_meta("prompts", []):
		var d: Dictionary = raw
		var hide_raw := str(d.get("hide", ""))
		rules.append({
			"name": str(d.get("name", "")), "text": str(d.get("text", "")),
			"show": EncounterDirector.event_for(str(d.get("show", "start")), ""),
			"hide": EncounterDirector.event_for(hide_raw, "") if not hide_raw.is_empty() else "",
			"at": d.get("at", null), "arrow": d.get("arrow", null),
		})
	var director := root.get_node_or_null("EncounterDirector")
	if director:
		director.event_fired.connect(_on_event)


## Text of the most recently shown prompt ("" when none).
func current_text() -> String:
	for i in range(_active.size() - 1, -1, -1):
		if not str(_active[i].text).is_empty():
			return _active[i].text
	return ""


func _on_event(event: String) -> void:
	for r in rules:
		if r.hide == event:
			_hide(r)
	for r in rules:
		if r.show == event:
			_show(r)


func _show(r: Dictionary) -> void:
	if _active.has(r):
		return
	_active.append(r)
	if r.arrow != null and not _arrows.has(r.name):
		var spec: Array = r.arrow
		var at := _cell_center(int(spec[0]), int(spec[1]))
		var dir := str(spec[2]) if spec.size() > 2 else "down"
		_arrows[r.name] = TutorialArrow.spawn(get_parent(), at, dir)
	if not str(r.text).is_empty() and not _labels.has(r.name):
		var pos := _text_position(r)
		_labels[r.name] = _make_label(str(r.text), pos)


func _hide(r: Dictionary) -> void:
	_active.erase(r)
	for store in [_arrows, _labels]:
		if store.has(r.name):
			var n: Node = store[r.name]
			store.erase(r.name)
			if is_instance_valid(n):
				n.queue_free()


func _cell_center(x: int, y: int) -> Vector2:
	return Vector2(x + 0.5, y + 0.5) * TILE


## Explicit `at`, else 1.5 tiles beyond the arrow's target on the arrow's side,
## else the player's position.
func _text_position(r: Dictionary) -> Vector2:
	if r.at != null:
		return _cell_center(int(r.at[0]), int(r.at[1]))
	if r.arrow != null:
		var spec: Array = r.arrow
		var dir: Vector2 = TutorialArrow.DIRS.get(str(spec[2]) if spec.size() > 2 else "down", Vector2.DOWN)
		return _cell_center(int(spec[0]), int(spec[1])) - dir * TILE * 2.2
	var player := get_tree().get_first_node_in_group("player") as Node2D
	return player.global_position + Vector2(0, -120) if player else Vector2.ZERO


func _make_label(text: String, world_pos: Vector2) -> Node2D:
	var holder := Node2D.new()
	holder.name = "Prompt"
	holder.position = world_pos
	holder.z_index = 15
	var label := Label.new()
	label.text = text
	label.size = Vector2(1400, 60)
	label.position = Vector2(-700, -30)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", 8)
	holder.add_child(label)
	get_parent().add_child.call_deferred(holder)
	return holder
