class_name Alarm
extends CanvasLayer
## Station alarm: a slow red pulse over the screen and a looping siren. Started by
## the level when its meta `alarm` is true; stops on the encounter event named by
## `off_event` ("panel:*" means the first console the player uses).

@export var off_event := "panel:*"
@export var pulse_period := 1.6
@export var max_alpha := 0.22

var running := false
var _t := 0.0
var _overlay: ColorRect
var _player: AudioStreamPlayer


func _ready() -> void:
	layer = 5
	_overlay = ColorRect.new()
	_overlay.color = Color(1, 0.12, 0.08, 1.0)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.modulate = Color(1, 1, 1, 0.0)
	add_child(_overlay)
	_player = AudioStreamPlayer.new()
	_player.stream = load("res://assets/sfx/alarm.wav")
	_player.volume_db = -14.0
	_player.bus = "Master"
	add_child(_player)
	_player.finished.connect(func(): if running: _player.play())
	for d in get_tree().get_nodes_in_group("encounter_director"):
		if d.has_signal("event_fired"):
			d.event_fired.connect(_on_event)
	start()


func start() -> void:
	running = true
	_t = 0.0
	if not _player.playing:
		_player.play()


func stop() -> void:
	if not running:
		return
	running = false
	_player.stop()
	var t := create_tween()
	t.tween_property(_overlay, "modulate:a", 0.0, 0.5)


func _process(delta: float) -> void:
	if not running:
		return
	_t += delta
	var phase := 0.5 - 0.5 * cos(_t * TAU / pulse_period)
	_overlay.modulate.a = max_alpha * phase


func _on_event(event: String) -> void:
	if not running:
		return
	if event == off_event or (off_event.ends_with("*") and event.begins_with(off_event.trim_suffix("*"))):
		stop()
