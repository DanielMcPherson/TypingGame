extends CanvasLayer
## Licences screen (main menu): the full notices the game must carry. Godot's own
## licence, the SCOWL word list notice, the fonts' Open Font Licence, and the
## attribution lines from CREDITS.md.

const FILES := [
	["SCOWL word lists", "res://words/SCOWL_COPYRIGHT.txt"],
	["Chakra Petch", "res://assets/fonts/chakra_petch_OFL.txt"],
	["Russo One", "res://assets/fonts/russo_one_OFL.txt"],
	["Share Tech Mono", "res://assets/fonts/share_tech_mono_OFL.txt"],
]

@onready var text: Label = $Scroll/Text
@onready var back: Button = $Back


func _ready() -> void:
	var parts: Array[String] = []
	parts.append("MUSIC\nMusic by Kevin MacLeod (incompetech.com), licensed under Creative Commons Attribution 4.0 (CC BY 4.0).")
	parts.append("ART\nSci-fi tilesets and objects by DithArt, used under the DithArt asset licence; the game's tiles are derived from them.\nAstronaut, interface, icons, fonts and sounds by Kenney (kenney.nl), CC0.\nSounds by Hubert Ekvall, CC0.")
	parts.append("GODOT ENGINE\nThis game uses Godot Engine, available under the following license:\n\n" + Engine.get_license_text())
	for f in FILES:
		var body := FileAccess.get_file_as_string(f[1])
		if body != "":
			parts.append(str(f[0]).to_upper() + "\n" + body)
	text.text = "\n\n\n".join(parts)
	back.pressed.connect(GameFlow.main_menu)
	back.grab_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		GameFlow.main_menu()
	elif event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up"):
		var step := 120 if event.is_action_pressed("ui_down") else -120
		$Scroll.scroll_vertical += step
		get_viewport().set_input_as_handled()
