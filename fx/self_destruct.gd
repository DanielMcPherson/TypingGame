class_name SelfDestruct
extends CanvasLayer
## The final level's self-destruct (GDD 9.6). Added by the level when its meta has
## `self_destruct` (the trigger that engages it, e.g. `opened(Detonator)`) and
## `countdown` (seconds, default 240).
##
## When the trigger fires: the alarm starts, the countdown shows large at the top
## of the screen and runs without pausing (the boss fight included), and a
## checkpoint is taken. At zero the station goes up with the player aboard.
##
## Checkpoint: failing anywhere after this point returns the player to this moment,
## not to the start of the level, with health, ammo, grenades, the shield, the
## companion and the full countdown as they were (GameFlow.checkpoint). On that
## retry the level is fast-forwarded: every event that had fired is marked as done
## without spawning, used consoles are put in their used state, and the player
## stands where they engaged it.

signal engaged
signal expired

@export var countdown := 240.0
## Trigger in level-file form; resolved to an encounter event.
@export var trigger := ""

var running := false
var time_left := 0.0
var _label: Label
var _sub: Label
var _flash: ColorRect
var _event := ""
var _director: Node


func _ready() -> void:
	layer = 6
	time_left = countdown
	_build_ui()
	_event = EncounterDirector.event_for(trigger, "")
	call_deferred("_hook")


func _hook() -> void:
	_director = get_tree().get_first_node_in_group("encounter_director")
	if _director:
		_director.event_fired.connect(_on_event)
	var cp: Dictionary = GameFlow.checkpoint
	if not cp.is_empty() and cp.get("level", "") == _level_path():
		_resume_from_checkpoint(cp)


func _level_path() -> String:
	var scene := get_tree().current_scene
	return scene.scene_file_path if scene else ""


func _on_event(e: String) -> void:
	if e == _event and not running:
		engage()


func engage(take_checkpoint := true) -> void:
	running = true
	time_left = countdown
	_label.visible = true
	_sub.visible = true
	var level := get_tree().current_scene
	if level and level.get_node_or_null("Alarm") == null:
		var alarm := Alarm.new()
		alarm.name = "Alarm"
		alarm.off_event = "never"
		level.add_child(alarm)
	if take_checkpoint:
		_take_checkpoint()
	engaged.emit()
	get_tree().call_group("encounter_director", "fire_event", "self_destruct")


func _take_checkpoint() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var events: Array = []
	if _director:
		events = _director.fired_events.keys()
	var companion := {}
	for n in get_tree().get_nodes_in_group("npc"):
		if is_instance_valid(n) and n.get("alive") and n.get("rescued"):
			companion = {"health": float(n.get("health")), "max_health": float(n.get("max_health"))}
	GameState.apply_health_floor()
	GameState.health_changed.emit(GameState.health, GameState.max_health)
	GameFlow.checkpoint = {
		"level": _level_path(),
		"position": player.global_position if player else Vector2.ZERO,
		"events": events,
		"state": GameState.capture(),
		"companion": companion,
	}


func _resume_from_checkpoint(cp: Dictionary) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player:
		player.global_position = cp.get("position", player.global_position)
		var cam := get_tree().get_first_node_in_group("level_camera")
		if cam and cam.has_method("snap_to"):
			cam.snap_to(player.global_position)
	for n in get_tree().get_nodes_in_group("npc"):
		if n.name == "Companion" and player:
			n.global_position = player.global_position + Vector2(-96, 0)
	for p in get_tree().get_nodes_in_group("panels"):
		if cp.get("events", []).has("opened:%s" % p.name) and p.has_method("force_open"):
			p.force_open()
	engage(false)


func _process(delta: float) -> void:
	if not running:
		return
	time_left = maxf(time_left - delta, 0.0)
	var secs := int(ceil(time_left))
	_label.text = "%d:%02d" % [secs / 60, secs % 60]
	var urgent := time_left <= 30.0
	_label.modulate = Color(1, 0.25, 0.2) if not urgent or fmod(time_left, 0.5) > 0.25 else Color(1, 0.9, 0.85)
	if time_left <= 0.0:
		running = false
		_explode()


func _explode() -> void:
	expired.emit()
	_flash.visible = true
	var t := create_tween()
	t.tween_property(_flash, "modulate:a", 1.0, 0.6)
	get_tree().call_group("level_camera", "shake", 1.5, 24.0)
	t.tween_callback(func(): GameState.damage(GameState.max_health * 100.0))


func _build_ui() -> void:
	var font: Font = load("res://assets/fonts/share_tech_mono.ttf")
	_sub = Label.new()
	_sub.text = "SELF-DESTRUCT"
	_sub.add_theme_font_override("font", font)
	_sub.add_theme_font_size_override("font_size", 28)
	_sub.add_theme_color_override("font_color", Color(1, 0.4, 0.3))
	_sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.position = Vector2(-160, 14)
	_sub.size = Vector2(320, 34)
	_sub.visible = false
	add_child(_sub)
	_label = Label.new()
	_label.text = "4:00"
	_label.add_theme_font_override("font", font)
	_label.add_theme_font_size_override("font_size", 72)
	_label.add_theme_color_override("font_outline_color", Color(0.1, 0, 0))
	_label.add_theme_constant_override("outline_size", 10)
	_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-160, 40)
	_label.size = Vector2(320, 80)
	_label.visible = false
	add_child(_label)
	_flash = ColorRect.new()
	_flash.color = Color(1, 0.95, 0.85)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.modulate = Color(1, 1, 1, 0)
	_flash.visible = false
	add_child(_flash)
