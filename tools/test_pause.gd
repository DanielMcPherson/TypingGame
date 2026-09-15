extends SceneTree
## Headless test of the pause menu, ESC overload and settings (GDD 12).
## godot --headless --path . --script res://tools/test_pause.gd
##
## Like the other tools here, this script must not name game classes or
## autoloads at compile time: it compiles before the autoload globals exist.

const SETTINGS_PATH := "user://settings.cfg"

var _scene: Node
var _player: Node
var _shooter: Node
var _pause: Node      # the Pause autoload (ui/PauseMenu.tscn)
var _settings: Node   # the Settings autoload
var _flow: Node
var _steps: Array[Dictionary] = []
var _i := 0
var _frames := 0
var _failures := 0


func _initialize() -> void:
	_pause = root.get_node_or_null("Pause")
	_settings = root.get_node_or_null("Settings")
	_flow = root.get_node_or_null("GameFlow")
	if _pause == null or _settings == null or _flow == null:
		push_error("Pause/Settings/GameFlow autoloads not found; children: %s" % [root.get_children()])
		quit(1)
		return
	_flow.transitions_enabled = false  # observe the buttons without changing scene
	var ps: PackedScene = load("res://tests/shooting_test.tscn")
	_scene = ps.instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_player = _scene.get_node("Player")
	_shooter = _player.get_node("Muzzle/Shooter")
	_build_steps()


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: %s" % msg)


func _step(name: String, action: Callable, until: Callable, timeout := 120) -> void:
	_steps.append({"name": name, "action": action, "until": until, "timeout": timeout, "started": false})


func _esc() -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = KEY_ESCAPE
		ev.physical_keycode = KEY_ESCAPE
		ev.pressed = pressed
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _physics_process(_delta: float) -> bool:
	if _i >= _steps.size():
		if _failures == 0:
			print("pause test OK (%d steps)" % _steps.size())
			quit(0)
		else:
			push_error("pause test: %d failures" % _failures)
			quit(1)
		return false
	var s := _steps[_i]
	if not s.started:
		s.started = true
		_frames = 0
		if s.action.is_valid():
			s.action.call()
	_frames += 1
	if s.until.call():
		print("  ok  %s (%d frames)" % [s.name, _frames])
		_i += 1
	elif _frames > s.timeout:
		_failures += 1
		push_error("FAIL: %s timed out after %d frames" % [s.name, _frames])
		_i += 1
	return false


func _build_steps() -> void:
	_step("settle", Callable(), func(): return _frames > 4)

	# --- the ESC overload (the one design decision in this feature) ---
	_step("ESC with a target clears it and does not pause",
		func():
			_expect(_shooter.type_letter("a"), "typing 'a' claims the a-words")
			_expect(not _shooter.targets.is_empty(), "shooter has targets before ESC")
			_esc()
			_expect(_shooter.targets.is_empty(), "ESC cleared the targets")
			_expect(not _pause.is_open(), "a clearing ESC did not open the pause menu")
			_expect(not paused, "the tree is still running"),
		func(): return true)

	_step("a second, idle ESC opens the pause menu",
		func():
			_esc()
			_expect(_pause.is_open(), "pause menu open")
			_expect(paused, "the tree is paused"),
		func(): return true)

	_step("the player cannot type while paused",
		func():
			var before: int = _shooter.targets.size()
			var ev := InputEventKey.new()
			ev.keycode = KEY_A
			ev.physical_keycode = KEY_A
			ev.unicode = 97
			ev.pressed = true
			Input.parse_input_event(ev)
			Input.flush_buffered_events()
			_expect(_shooter.targets.size() == before, "no new target while paused"),
		func(): return true)

	_step("ESC in the menu resumes, and hands the keyboard back",
		func():
			_esc()
			_expect(not _pause.is_open(), "pause menu closed")
			_expect(not paused, "the tree is running again")
			_expect(_scene.get_viewport().gui_get_focus_owner() == null,
				"no Control keeps focus, or the player would stay deaf"),
		func(): return true)

	_step("typing works again after a resume",
		func():
			_esc()  # nothing to clear -> opens
			_expect(_pause.is_open(), "reopened")
			_esc()  # closes
			_expect(not _pause.is_open(), "closed again")
			var ev := InputEventKey.new()
			ev.keycode = KEY_A
			ev.physical_keycode = KEY_A
			ev.unicode = 97
			ev.pressed = true
			Input.parse_input_event(ev)
			Input.flush_buffered_events(),
		func(): return not _shooter.targets.is_empty(), 10)

	# --- menu navigation ---
	_step("Options is one step in and one step out",
		func():
			_shooter.release_all(0)
			_esc()
			_expect(_pause.is_open(), "open for the options check")
			_pause.options_button.pressed.emit()
			_expect(_pause.options.visible and not _pause.menu.visible, "options showing")
			_esc()
			_expect(_pause.options.visible == false and _pause.menu.visible, "ESC went back to the menu")
			_expect(paused, "still paused: ESC backed out of options, not the game")
			_esc()
			_expect(not paused, "the next ESC resumed"),
		func(): return true)

	_step("leaving for another scene unpauses first",
		func():
			_esc()
			_expect(paused, "paused before quitting to the menu")
			_pause.quit_button.pressed.emit()
			_expect(not _pause.is_open(), "pause menu closed on quit")
			_expect(not paused, "the tree is unpaused, or the main menu would start frozen"),
		func(): return true)

	# --- settings ---
	_step("volumes drive their buses and are remembered",
		func():
			var music := AudioServer.get_bus_index("Music")
			var sfx := AudioServer.get_bus_index("Sfx")
			_expect(music > 0 and sfx > 0, "Music and Sfx buses exist")
			_settings.set_music_volume(0.5)
			_expect(not AudioServer.is_bus_mute(music), "half volume is not muted")
			_expect(absf(AudioServer.get_bus_volume_db(music) - linear_to_db(0.5)) < 0.01,
				"music bus follows the slider")
			_settings.set_sfx_volume(0.0)
			_expect(AudioServer.is_bus_mute(sfx), "zero mutes the effects bus")
			_settings.set_fullscreen(false)
			_settings._save()
			var cfg := ConfigFile.new()
			_expect(cfg.load(SETTINGS_PATH) == OK, "settings file written")
			_expect(absf(float(cfg.get_value("audio", "music", -1.0)) - 0.5) < 0.001, "music saved")
			_expect(float(cfg.get_value("audio", "sfx", -1.0)) == 0.0, "effects saved")
			_expect(bool(cfg.get_value("window", "fullscreen", true)) == false, "window mode saved"),
		func(): return true)

	_step("a fresh read restores what was saved",
		func():
			_settings.music_volume = 1.0
			_settings.sfx_volume = 1.0
			_settings.fullscreen = true
			_settings._load()
			_expect(absf(_settings.music_volume - 0.5) < 0.001, "music volume restored")
			_expect(_settings.sfx_volume == 0.0, "effects volume restored")
			_expect(_settings.fullscreen == false, "window mode restored")
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH)),
		func(): return true)
