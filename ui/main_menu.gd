extends CanvasLayer
## Temporary main menu.

@onready var play: Button = $VBox/Play
@onready var quit: Button = $VBox/Quit


func _ready() -> void:
	Music.play(0)
	play.pressed.connect(func(): GameFlow.start_level(0))
	quit.pressed.connect(func(): get_tree().quit())
	play.grab_focus()
