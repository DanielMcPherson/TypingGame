extends SceneTree
## Headless check of the music: with Ovani's player and songs present (both kept out of
## git, see autoload/music.gd) the layered music plays and its intensity follows the words
## on screen; without them it falls back to the prototype tracks.
## godot --headless --path . --script res://tools/test_music.gd

var _music: Node
var _scene: Node
var _frames := 0
var _failures := 0
var _stage := 0


func _initialize() -> void:
	_music = root.get_node("Music")
	root.get_node("GameFlow").transitions_enabled = false
	_scene = (load("res://ui/Credits.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: %s" % msg)


func _process(_delta: float) -> bool:
	_frames += 1
	root.get_node("GameState").health = 100.0
	if not _music.layered():
		print("  ok  no Ovani player or songs here: the prototype track plays (layered music not tested)")
		_expect(_music.current == _scene.MUSIC_ROLL, "the credits' calm prototype track plays while they roll")
		return _finish()
	if _stage == 0 and _frames == 30:
		_expect(_music.intensity < 0.05, "calm with no words on screen (%.2f)" % _music.intensity)
		# The credits' attack music, as when they turn on the player.
		_music.play(_scene.MUSIC_ATTACK)
		var spawner := _scene.get_node("WordSpawner")
		for i in 8:
			var w: Node = spawner.spawn_typed(Vector2(300 + i * 160, 300), (load("res://words/word_types.gd") as Script).call("resolve", "grunt"))
			w.set("speed", 0.0)
		_stage = 1
		_frames = 0
	elif _stage == 1 and (_music.intensity > 0.9 or _frames == 1200):
		_expect(_music.words_on_screen() >= 8, "eight words on screen (%d)" % _music.words_on_screen())
		_expect(_music.intensity > 0.9, "full intensity with eight words on screen (%.2f)" % _music.intensity)
		print("  ok  layered music: intensity %.2f with %d words on screen" % [_music.intensity, _music.words_on_screen()])
		return _finish()
	return false


func _finish() -> bool:
	if _failures == 0:
		print("music test OK")
		quit(0)
	else:
		push_error("music test: %d failures" % _failures)
		quit(1)
	return true
