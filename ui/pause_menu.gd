extends CanvasLayer
## Pause menu, an autoload so every level has one without the level builder
## knowing about it (GDD 12).
##
## The key is ESC, shared with clear-target: the Player pauses only when ESC
## found nothing to clear, so mid-word it takes two presses and the word is
## released rather than resumed. Every letter key is gameplay, so there is no
## second key to spare.

@onready var menu: Control = $Menu
@onready var options: Control = $OptionsPanel
@onready var resume_button: Button = $Menu/Panel/VBox/Resume
@onready var options_button: Button = $Menu/Panel/VBox/Options
@onready var restart_button: Button = $Menu/Panel/VBox/Restart
@onready var quit_button: Button = $Menu/Panel/VBox/Quit


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # the whole point: it runs while the tree is paused
	visible = false
	resume_button.pressed.connect(close)
	options_button.pressed.connect(_show_options)
	restart_button.pressed.connect(func(): _leave(GameFlow.restart_level))
	quit_button.pressed.connect(func(): _leave(GameFlow.main_menu))
	options.closed.connect(_show_menu)


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		# ESC backs out one step: options -> menu -> play.
		if options.visible:
			_show_menu()
		else:
			close()
		get_viewport().set_input_as_handled()


func is_open() -> bool:
	return visible


func open() -> void:
	if visible:
		return
	visible = true
	get_tree().paused = true
	_show_menu()


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	# The Player ignores keys while a Control holds focus, so hand it back.
	get_viewport().gui_release_focus()


## Leaving for another scene: unpause first, or the new scene starts frozen.
func _leave(action: Callable) -> void:
	close()
	action.call()


func _show_menu() -> void:
	menu.visible = true
	options.visible = false
	resume_button.grab_focus()


func _show_options() -> void:
	menu.visible = false
	options.visible = true
	options.focus_first()
