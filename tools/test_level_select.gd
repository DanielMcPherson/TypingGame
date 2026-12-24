extends SceneTree
## Headless check of the main menu's temporary level select: it lists the tutorial,
## Levels 1 to 12 and the end credits, and each button starts that scene as a new game
## (nothing carried, no checkpoint).
## godot --headless --path . --script res://tools/test_level_select.gd

var _failures := 0


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: %s" % msg)


func _initialize() -> void:
	var flow := root.get_node("GameFlow")
	var gs := root.get_node("GameState")
	flow.transitions_enabled = false
	var menu: Node = (load("res://ui/MainMenu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	(menu.get_node("VBox/LevelSelect") as Button).pressed.emit()
	var levels: Control = menu.get_node("Levels")
	_expect(levels.visible and not (menu.get_node("VBox") as Control).visible, "the level select replaces the menu")
	var buttons := levels.find_children("*", "Button", true, false).filter(func(b): return b.name != "Back" and not str(b.name).begins_with("Bot"))
	_expect(buttons.size() == flow.LEVELS.size() + 1, "a button per level plus the credits (%d)" % buttons.size())
	for i in buttons.size():
		gs.grenades = 3
		gs.score = 500
		flow.checkpoint = {"level": "x"}
		(buttons[i] as Button).pressed.emit()
		var want: String = flow.CREDITS if i == flow.LEVELS.size() else flow.LEVELS[i]
		_expect(flow.last_scene == want, "%s opens %s (got %s)" % [buttons[i].text, want, flow.last_scene])
		_expect(gs.grenades == 0 and gs.score == 0, "%s starts a new game" % buttons[i].text)
		_expect(flow.checkpoint.is_empty(), "%s clears the checkpoint" % buttons[i].text)
		if i < flow.LEVELS.size():
			_expect(flow.current_level == i, "%s sets the current level" % buttons[i].text)
	(levels.get_node("Back") as Button).pressed.emit()
	_expect((menu.get_node("VBox") as Control).visible and not levels.visible, "Back returns to the menu")
	if _failures == 0:
		print("level select test OK (%d buttons)" % buttons.size())
		quit(0)
	else:
		push_error("level select test: %d failures" % _failures)
		quit(1)
