class_name AccessPanel
extends Node2D
## Door-lock console, ported from the prototype's DoorLock: stand on the lit
## floor plate to type the door code (no backspace; a mistake shows "Input
## Incorrect!" and resets after a moment). Success opens the linked door. Words
## still hurt the player while typing. The console's own tiny display echoes the
## code and the input; the glass panel above shows them readably.
## Events: "panel:<name>" on the first keystroke, "opened:<name>" when unlocked.

signal player_arrived(panel: AccessPanel)
signal input_received(panel: AccessPanel)
signal unlocked(panel: AccessPanel)

const SCORE_DOOR := 25
const HACK_SFX := [
	preload("res://assets/sfx/hack_01.wav"), preload("res://assets/sfx/hack_02.wav"),
	preload("res://assets/sfx/hack_03.wav"), preload("res://assets/sfx/hack_04.wav"),
]
const WRONG_SFX := preload("res://assets/sfx/fail.wav")
const RIGHT_SFX := preload("res://assets/sfx/unlock.ogg")
## Console lights cycle while the player types, as in the prototype.
const PULSE_COLORS := [Color.WHITE, Color(0.75, 1.0, 0.75), Color(0.8, 0.85, 1.0), Color(1.0, 0.85, 1.0), Color(1.0, 0.85, 0.8), Color(0.8, 1.0, 0.95)]

## Door this panel unlocks (set by the level builder).
@export var door_path: NodePath
## Fixed code; empty picks a word from the word list, of `code_length`.
@export var code := ""
## "medium" (the default) or "long": a long code makes the player buy room to type it
## (the Pump Hall and the Long Hallway consoles, GDD 9.2).
@export var code_length := "medium"
@export var reset_delay := 0.9
## Show the code on the console screen before the player steps up. The screen text
## is small, so it only becomes readable up close, as in the prototype; set false to
## show dashes until the panel is active.
@export var show_code_before_use := true
## Trigger (level-file form, e.g. `fled(Core.1)`) before which the console is dead:
## dark, "LOCKED", deaf to typing. Empty = live from the start. The final boss guards
## the self-destruct console this way (GDD 9.6).
@export var locked_until := ""
## Shown on the console's readout while it is locked and the player stands at it, so a
## dead console says what it is waiting for (Level 12: the creature guards it).
@export var locked_hint := ""
## "open" (the default): the code opens the linked door. "close": the linked door
## stands open from the start and the code shuts it -- the valve console of Level 4,
## which stops words pouring through a bulkhead. Words caught in the doorway die.
@export var mode := "open"

var locked := false

var typed := ""
var accepting := false
var opened := false
var _player: Node2D
var _first_input_sent := false
var _door: Node
var _pulse_tween: Tween
var _glow: Sprite2D
var _idle_tween: Tween
## Idle glow colour: amber, so the console reads apart from the grey and cyan monitors.
const GLOW_COLOR := Color(1.0, 0.72, 0.25)

@onready var area: Area2D = $Area2D
@onready var console: Sprite2D = $Console
@onready var screen_code: Label = $Screen/ScreenCode
@onready var screen_input: Label = $Screen/ScreenInput
var _cursor_on := true
var _blink := 0.0
@onready var ui: Node2D = $UI
@onready var prompt: Label = $UI/Prompt
@onready var input_label: Label = $UI/Input
@onready var right_answer: Node2D = $UI/RightAnswer
@onready var wrong_answer: Control = $UI/WrongAnswer


func _ready() -> void:
	add_to_group("panels")
	if code.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var bucket := WordList.Bucket.LONG if code_length == "long" else WordList.Bucket.MEDIUM
		code = WordList.pick(bucket, "", rng)
	_door = get_node_or_null(door_path)
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)
	prompt.text = code
	_build_glow()
	if mode == "close" and _door and not _door.get("is_open") and _door.has_method("open"):
		_door.call_deferred("open")  # a hand-placed valve whose door was not built open
	if not locked_until.is_empty():
		locked = true
		# Several triggers may be given, joined by "|": any one of them unlocks it
		# (Level 12: the boss flees, or its group is gone however that happened).
		var events := []
		for t in locked_until.split("|", false):
			events.append(EncounterDirector.event_for(t.strip_edges(), ""))
		var director := get_tree().get_first_node_in_group("encounter_director")
		if director:
			director.event_fired.connect(func(e): if events.has(e): unlock_console())
		else:
			call_deferred("_connect_lock", events)
	deactivate()


func _connect_lock(events: Array) -> void:
	var director := get_tree().get_first_node_in_group("encounter_director")
	if director:
		director.event_fired.connect(func(e): if events.has(e): unlock_console())


## The lock's event has happened: the console comes alive (and takes a player
## already standing on its plate).
func unlock_console() -> void:
	if not locked:
		return
	locked = false
	_start_idle()
	_refresh()
	if _player != null:
		activate()


## Put the console in its used state without anyone typing (checkpoint restore).
func force_open() -> void:
	locked = false
	opened = true
	accepting = false
	if _door:
		if mode == "close" and _door.has_method("close"):
			_door.close()
		elif _door.has_method("open"):
			_door.open()
	deactivate()


## A soft amber halo behind the console and a slow breathing pulse on the screen
## and the halo, so the console stands out among the room's other equipment.
func _build_glow() -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color(GLOW_COLOR, 0.9))
	grad.set_color(1, Color(GLOW_COLOR, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 1.0)
	tex.width = 128
	tex.height = 128
	_glow = Sprite2D.new()
	_glow.name = "Glow"
	_glow.texture = tex
	_glow.position = console.position + Vector2(0, 8)
	_glow.scale = Vector2(2.2, 1.6)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	_glow.modulate = Color(1, 1, 1, 0.35)
	add_child(_glow)
	move_child(_glow, 0)  # behind the console sprite
	_start_idle()


func _start_idle() -> void:
	if locked:
		if _glow:
			_glow.modulate.a = 0.1
		return
	if _idle_tween:
		_idle_tween.kill()
	_idle_tween = create_tween().set_loops()
	_idle_tween.tween_property(_glow, "modulate:a", 0.6, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_idle_tween.parallel().tween_property(screen_code, "modulate", Color(1.4, 1.2, 1.0), 0.9)
	_idle_tween.tween_property(_glow, "modulate:a", 0.28, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_idle_tween.parallel().tween_property(screen_code, "modulate", Color.WHITE, 0.9)


func _stop_idle() -> void:
	if _idle_tween:
		_idle_tween.kill()
		_idle_tween = null
	if _glow:
		_glow.modulate.a = 0.5
	screen_code.modulate = Color.WHITE


func activate() -> void:
	if opened or locked:
		return
	prompt.text = code
	accepting = true
	typed = ""
	ui.visible = true
	ui.global_position = _readout_position()
	right_answer.visible = false
	wrong_answer.visible = false
	_refresh()
	_stop_idle()
	_start_pulse()
	if _player and _player.has_method("enter_panel"):
		_player.enter_panel(self)
	player_arrived.emit(self)


func deactivate() -> void:
	accepting = false
	typed = ""
	ui.visible = false
	_stop_pulse()
	if _glow and not opened:
		_start_idle()
	elif _glow and opened:
		_glow.modulate.a = 0.15  # used up: the console goes quiet
	if _player and _player.has_method("leave_panel"):
		_player.leave_panel(self)
	_refresh()


## Letter typed while active (a-z). Returns true if it advanced the code.
func type_letter(letter: String) -> bool:
	if not accepting:
		return false
	typed += letter
	Sfx.play(HACK_SFX[randi() % HACK_SFX.size()], -8.0)
	_refresh()
	input_received.emit(self)
	if not _first_input_sent:
		_first_input_sent = true
		get_tree().call_group("encounter_director", "fire_event", "panel:%s" % name)
	if typed == code:
		_unlock()
		return true
	if not code.begins_with(typed):
		_wrong()
		return false
	return true


func _unlock() -> void:
	opened = true
	accepting = false
	right_answer.visible = true
	Sfx.play(RIGHT_SFX, -4.0)
	GameState.add_score(SCORE_DOOR)
	GameState.record_word()
	screen_input.text = "SHUT" if mode == "close" else "OPEN"
	if mode == "close":
		_shut_door()
	elif _door and _door.has_method("open"):
		_door.open()
	unlocked.emit(self)
	get_tree().call_group("encounter_director", "fire_event", "opened:%s" % name)
	get_tree().create_timer(1.2).timeout.connect(deactivate)


## Valve: close the linked door, and anything standing in its doorway is crushed.
func _shut_door() -> void:
	if _door == null or not _door.has_method("close"):
		return
	_door.close()
	var r: Rect2 = _door.doorway_rect().grow(8.0)
	r.position += (_door as Node2D).global_position
	for w in get_tree().get_nodes_in_group("words"):
		if is_instance_valid(w) and w.has_method("rect") and r.intersects(w.rect()) and not w.get("_dying"):
			w.die(null)


func _wrong() -> void:
	accepting = false
	wrong_answer.visible = true
	GameState.record_mistake()
	Sfx.play(WRONG_SFX, -6.0)
	get_tree().create_timer(reset_delay).timeout.connect(func():
		typed = ""
		wrong_answer.visible = false
		if not opened and _player != null:
			accepting = true
		_refresh())


## The readout sits in front of the linked door, as in the prototype: out of the
## fight and visually tied to what the code opens. Falls back to below the console.
func _readout_position() -> Vector2:
	if not (_door is Node2D):
		return global_position + Vector2(0, 112)
	# In front of the door on the side facing the console (a horizontal door offsets
	# vertically, a vertical one horizontally), and never over the console itself.
	var d: Vector2 = (_door as Node2D).global_position
	var to_panel := global_position - d
	var horizontal: bool = _door.get("orientation") == 0 if _door.get("orientation") != null else absf(to_panel.y) >= absf(to_panel.x)
	var frame: NinePatchRect = ui.get_node("NinePatchRect")
	var half_h := (frame.offset_bottom - frame.offset_top) * 0.5
	var half_w := (frame.offset_right - frame.offset_left) * 0.5
	var pos := d
	if horizontal:
		pos.y += signf(to_panel.y if to_panel.y != 0 else 1.0) * (half_h + 56.0)
	else:
		pos.x += signf(to_panel.x if to_panel.x != 0 else 1.0) * (half_w + 120.0)
	# Keep the console (and the player at it) visible: move past it if the frame would cover it.
	var frame_rect := Rect2(pos - Vector2(half_w, half_h), Vector2(half_w, half_h) * 2.0).grow(40.0)
	if frame_rect.has_point(global_position):
		if horizontal:
			pos.y = global_position.y + signf(to_panel.y if to_panel.y != 0 else 1.0) * (half_h + 96.0)
		else:
			pos.x = global_position.x + signf(to_panel.x if to_panel.x != 0 else 1.0) * (half_w + 96.0)
	return pos


func _refresh() -> void:
	# Terminal look: monospace font, blinking underscore cursor while accepting
	# (a space when off, so the centred text never shifts).
	var cursor := ""
	if accepting and not opened:
		cursor = "_" if _cursor_on else " "
	input_label.text = typed + cursor
	if locked:
		screen_code.text = "LOCKED"
		screen_input.text = ""
		return
	screen_input.text = ("SHUT" if mode == "close" else "OPEN") if opened else typed
	var reveal := accepting or opened or show_code_before_use
	screen_code.text = code if reveal else "-".repeat(code.length())


func _process(delta: float) -> void:
	if not accepting or opened:
		return
	_blink += delta
	if _blink >= 0.45:
		_blink = 0.0
		_cursor_on = not _cursor_on
		_refresh()


func _start_pulse() -> void:
	_stop_pulse()
	_pulse_tween = create_tween().set_loops()
	for c in PULSE_COLORS:
		_pulse_tween.tween_property(console, "modulate", c, 0.5)


func _stop_pulse() -> void:
	if _pulse_tween:
		_pulse_tween.kill()
		_pulse_tween = null
	console.modulate = Color.WHITE


func _unhandled_key_input(event: InputEvent) -> void:
	if not accepting:
		return
	if event.is_action_pressed("ui_cancel"):
		deactivate()
		get_viewport().set_input_as_handled()
		return
	var letter := Shooter.letter_from_event(event)
	if letter.is_empty():
		return
	type_letter(letter)
	get_viewport().set_input_as_handled()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and not opened:
		_player = body
		activate()
		if locked and not locked_hint.is_empty():
			prompt.text = locked_hint
			input_label.text = ""
			right_answer.visible = false
			wrong_answer.visible = false
			ui.global_position = _readout_position()
			ui.visible = true


func _on_body_exited(body: Node2D) -> void:
	if body == _player:
		deactivate()
		_player = null
