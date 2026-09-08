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
## Fixed code; empty picks a medium word from the word list.
@export var code := ""
@export var reset_delay := 0.9
## Show the code on the console screen before the player steps up. The screen text
## is small, so it only becomes readable up close, as in the prototype; set false to
## show dashes until the panel is active.
@export var show_code_before_use := true

var typed := ""
var accepting := false
var opened := false
var _player: Node2D
var _first_input_sent := false
var _door: Node
var _pulse_tween: Tween

@onready var area: Area2D = $Area2D
@onready var console: Sprite2D = $Console
@onready var screen_code: Label = $Screen/ScreenCode
@onready var screen_input: Label = $Screen/ScreenInput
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
		code = WordList.pick(WordList.Bucket.MEDIUM, "", rng)
	_door = get_node_or_null(door_path)
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)
	prompt.text = code
	deactivate()


func activate() -> void:
	if opened:
		return
	accepting = true
	typed = ""
	ui.visible = true
	ui.global_position = _readout_position()
	right_answer.visible = false
	wrong_answer.visible = false
	_refresh()
	_start_pulse()
	if _player and _player.has_method("enter_panel"):
		_player.enter_panel(self)
	player_arrived.emit(self)


func deactivate() -> void:
	accepting = false
	typed = ""
	ui.visible = false
	_stop_pulse()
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
	screen_input.text = "OPEN"
	if _door and _door.has_method("open"):
		_door.open()
	unlocked.emit(self)
	get_tree().call_group("encounter_director", "fire_event", "opened:%s" % name)
	get_tree().create_timer(1.2).timeout.connect(deactivate)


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
	if _door is Node2D:
		return (_door as Node2D).global_position + Vector2(0, 96)
	return global_position + Vector2(0, 112)


func _refresh() -> void:
	input_label.text = typed
	screen_input.text = "OPEN" if opened else typed
	var reveal := accepting or opened or show_code_before_use
	screen_code.text = code if reveal else "-".repeat(code.length())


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


func _on_body_exited(body: Node2D) -> void:
	if body == _player:
		deactivate()
		_player = null
