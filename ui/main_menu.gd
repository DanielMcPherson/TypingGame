extends CanvasLayer
## Temporary main menu.

@onready var play: Button = $VBox/Play
@onready var options_button: Button = $VBox/Options
@onready var credits: Button = $VBox/Credits
@onready var licences: Button = $VBox/Licences
@onready var quit: Button = $VBox/Quit
@onready var options: Control = $OptionsPanel


func _ready() -> void:
	Music.play(0)
	play.pressed.connect(func(): GameFlow.start_level(0))
	options_button.pressed.connect(_show_options)
	credits.pressed.connect(GameFlow.play_credits)
	licences.pressed.connect(GameFlow.show_licences)
	quit.pressed.connect(func(): get_tree().quit())
	options.closed.connect(_show_menu)
	_show_menu()


func _unhandled_key_input(event: InputEvent) -> void:
	if options.visible and event.is_action_pressed("ui_cancel"):
		_show_menu()
		get_viewport().set_input_as_handled()


func _show_menu() -> void:
	$VBox.visible = true
	options.visible = false
	play.grab_focus()


func _show_options() -> void:
	$VBox.visible = false
	options.visible = true
	options.focus_first()
