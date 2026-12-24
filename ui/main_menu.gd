extends CanvasLayer
## Temporary main menu.

@onready var play: Button = $VBox/Play
@onready var level_select: Button = $VBox/LevelSelect
@onready var options_button: Button = $VBox/Options
@onready var credits: Button = $VBox/Credits
@onready var licences: Button = $VBox/Licences
@onready var quit: Button = $VBox/Quit
@onready var options: Control = $OptionsPanel


func _ready() -> void:
	Music.play(0)
	play.pressed.connect(func(): GameFlow.start_level(0))
	level_select.pressed.connect(_show_levels)
	options_button.pressed.connect(_show_options)
	credits.pressed.connect(GameFlow.play_credits)
	licences.pressed.connect(GameFlow.show_licences)
	quit.pressed.connect(func(): get_tree().quit())
	options.closed.connect(_show_menu)
	_build_levels()
	_show_menu()


func _unhandled_key_input(event: InputEvent) -> void:
	if (options.visible or _levels.visible) and event.is_action_pressed("ui_cancel"):
		_show_menu()
		get_viewport().set_input_as_handled()


func _show_menu() -> void:
	$VBox.visible = true
	options.visible = false
	_levels.visible = false
	play.grab_focus()


func _show_options() -> void:
	$VBox.visible = false
	options.visible = true
	options.focus_first()


# --- level select (temporary, for testing) -----------------------------------------
## Jumps straight to any level, or to the end credits, as a new game: full health and
## nothing carried (no grenades, weapons or crewmate from earlier levels).

var _levels: VBoxContainer
var _first_level: Button
## The bot that plays the chosen level ("" for you).
var _bot_style := ""


func _build_levels() -> void:
	var font: Font = load("res://assets/fonts/kenney_future.ttf")
	_levels = VBoxContainer.new()
	_levels.name = "Levels"
	_levels.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_levels.offset_left = -420.0
	_levels.offset_right = 420.0
	_levels.offset_top = -330.0
	_levels.offset_bottom = 330.0
	_levels.alignment = BoxContainer.ALIGNMENT_CENTER
	_levels.add_theme_constant_override("separation", 24)
	add_child(_levels)
	var title := Label.new()
	title.text = "LEVEL SELECT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", font)
	title.add_theme_font_size_override("font_size", 48)
	_levels.add_child(title)
	var note := Label.new()
	note.text = "For testing: each starts as a new game, with nothing carried. Pick a bot to watch it play"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 20)
	note.modulate = Color(1, 1, 1, 0.7)
	_levels.add_child(note)
	# Watch a bot play instead (BotWatch): pick a style, then a level.
	var bots := HBoxContainer.new()
	bots.name = "Bots"
	bots.alignment = BoxContainer.ALIGNMENT_CENTER
	bots.add_theme_constant_override("separation", 10)
	_levels.add_child(bots)
	var bl := Label.new()
	bl.text = "Bot:"
	bl.add_theme_font_override("font", font)
	bl.add_theme_font_size_override("font_size", 22)
	bots.add_child(bl)
	var group := ButtonGroup.new()
	for st in ["none", "normal", "pacifist", "lazy", "aggressive"]:
		var t := Button.new()
		t.name = "Bot" + st.capitalize()
		t.text = st.capitalize()
		t.toggle_mode = true
		t.button_group = group
		t.button_pressed = st == "none"
		t.custom_minimum_size = Vector2(0, 52)
		t.add_theme_font_override("font", font)
		t.add_theme_font_size_override("font_size", 18)
		t.toggled.connect(func(on: bool): if on: _bot_style = "" if st == "none" else st)
		bots.add_child(t)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	_levels.add_child(grid)
	var names: Array[String] = []
	for i in GameFlow.LEVELS.size():
		names.append("Tutorial" if i == 0 else "Level %d" % i)
	names.append("Credits")
	for i in names.size():
		var b := Button.new()
		b.name = names[i].replace(" ", "")
		b.text = names[i]
		b.custom_minimum_size = Vector2(190, 64)
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(_jump.bind(i))
		grid.add_child(b)
		if i == 0:
			_first_level = b
	var back := Button.new()
	back.name = "Back"
	back.text = "Back"
	back.custom_minimum_size = Vector2(0, 64)
	back.add_theme_font_override("font", font)
	back.add_theme_font_size_override("font_size", 26)
	back.pressed.connect(_show_menu)
	_levels.add_child(back)
	_levels.visible = false


func _show_levels() -> void:
	$VBox.visible = false
	options.visible = false
	_levels.visible = true
	_first_level.grab_focus()


## Index past the last level is the end credits. With a bot chosen, it plays the level.
func _jump(index: int) -> void:
	BotWatch.speed = 1.0
	BotWatch.start(_bot_style, index)
