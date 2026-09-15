extends Node
## Player settings: window mode and the two volumes, applied at startup and
## remembered in user://settings.cfg. Fullscreen is the default until the
## player says otherwise (GDD 12).

const PATH := "user://settings.cfg"
const MUSIC_BUS := "Music"
const SFX_BUS := "Sfx"
## Seconds after the last change before the file is written, so dragging a
## slider does not write once per frame.
const SAVE_DELAY := 0.5

## Any setting changed; the options panel redraws itself from this.
signal changed

## Volumes are linear 0..1, as the sliders show them.
var music_volume := 1.0
var sfx_volume := 1.0
var fullscreen := true

var _save_queued := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # settings still work while paused
	_load()
	_apply_bus(MUSIC_BUS, music_volume)
	_apply_bus(SFX_BUS, sfx_volume)
	_apply_window()


## F11 toggles fullscreen anywhere, so a player who lands in the wrong window
## mode is never stuck hunting for the menu. Letter keys are all gameplay.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_F11:
		set_fullscreen(not fullscreen)
		get_viewport().set_input_as_handled()


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_apply_bus(MUSIC_BUS, music_volume)
	_queue_save()
	changed.emit()


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_apply_bus(SFX_BUS, sfx_volume)
	_queue_save()
	changed.emit()


func set_fullscreen(value: bool) -> void:
	fullscreen = value
	_apply_window()
	_queue_save()
	changed.emit()


func _apply_bus(bus_name: String, volume: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	# Silence is muted rather than driven to -inf dB, which some drivers dislike.
	AudioServer.set_bus_mute(idx, volume <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(volume, 0.001)))


func _apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return  # test tools and the level builder run without a window
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return  # first run: the defaults above stand
	music_volume = clampf(float(cfg.get_value("audio", "music", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)
	fullscreen = bool(cfg.get_value("window", "fullscreen", fullscreen))


func _queue_save() -> void:
	if _save_queued:
		return
	_save_queued = true
	# process_always, so the save still lands while the pause menu holds the tree.
	var timer := get_tree().create_timer(SAVE_DELAY, true)
	timer.timeout.connect(_save)


func _save() -> void:
	_save_queued = false
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("window", "fullscreen", fullscreen)
	cfg.save(PATH)
