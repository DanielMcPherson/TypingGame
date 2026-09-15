extends Control
## Options: music volume, effects volume, window mode. Used both inside the
## pause menu and from the main menu, so it owns nothing but the Settings
## autoload it edits.

## Back pressed (or ESC): the owner decides what to show instead.
signal closed

@onready var music: HSlider = $Panel/VBox/Music/Slider
@onready var sfx: HSlider = $Panel/VBox/Sfx/Slider
@onready var fullscreen: CheckButton = $Panel/VBox/Fullscreen
@onready var back: Button = $Panel/VBox/Back

var _syncing := false


func _ready() -> void:
	music.value_changed.connect(func(v: float): if not _syncing: Settings.set_music_volume(v))
	sfx.value_changed.connect(func(v: float): if not _syncing: Settings.set_sfx_volume(v))
	fullscreen.toggled.connect(func(on: bool): if not _syncing: Settings.set_fullscreen(on))
	back.pressed.connect(func(): closed.emit())
	Settings.changed.connect(_sync)  # F11 while the panel is open
	_sync()


## Take the first focus, so the panel is usable from the keyboard alone.
func focus_first() -> void:
	music.grab_focus()


func _sync() -> void:
	_syncing = true  # writing the controls must not write back to Settings
	music.value = Settings.music_volume
	sfx.value = Settings.sfx_volume
	fullscreen.button_pressed = Settings.fullscreen
	_syncing = false
