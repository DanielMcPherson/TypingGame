extends SceneTree
## Headless check of BotWatch (autoload/bot_watch.gd): it reads bot and level from a page
## address (query, #key=value and the short #lazy-9 form), and starting a level with a bot
## puts the bot in that level, where it plays it (keys pressed, the player moves).
## The level select's Bot row picks the style.
## godot --headless --fixed-fps 60 --path . --script res://tools/test_bot_watch.gd

var _failures := 0
var _frames := 0
var _stage := 0
var _start := Vector2.ZERO
var _keys := 0
var bw: Node


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: %s" % msg)


func _opts(q: String) -> Dictionary:
	var out := {}
	for p in bw.parse_query(q):
		var kv: PackedStringArray = str(p).split("=", true, 1)
		if kv.size() == 2:
			out[kv[0]] = kv[1]
	return out


func _initialize() -> void:
	bw = root.get_node("BotWatch")
	var o: Dictionary = _opts("bot=lazy&level=9")
	_expect(o.get("bot") == "lazy" and o.get("level") == "9", "query form: %s" % str(o))
	o = _opts("&lazy-9")
	_expect(o.get("bot") == "lazy" and o.get("level") == "9", "short form: %s" % str(o))
	o = _opts("normal-credits-70")
	_expect(o.get("bot") == "normal" and o.get("level") == "credits" and o.get("wpm") == "70", "short form with wpm: %s" % str(o))
	o = _opts("costs-emea")
	_expect(not o.has("bot"), "another hash is not a bot: %s" % str(o))
	_expect(bw.level_index("tutorial") == 0 and bw.level_index("credits") == 13, "named levels")
	_expect(bw.level_index("level9") == 9 and bw.level_index("12") == 12, "numbered levels")
	# The level select's Bot row sets the style its level buttons start with.
	var menu: Node = (load("res://ui/MainMenu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	var lazy: Button = menu.find_child("BotLazy", true, false)
	_expect(lazy != null, "the level select has a Bot row")
	if lazy:
		lazy.button_pressed = true
		_expect(menu.get("_bot_style") == "lazy", "picking Lazy sets the style")
	menu.queue_free()
	await process_frame
	bw.wpm = 60.0
	bw.start("normal", 1)


func _process(_delta: float) -> bool:
	_frames += 1
	var scene := current_scene
	match _stage:
		0:
			if scene != null and scene.get_node_or_null("Player") != null and scene.get_node_or_null("WatchedBot") != null:
				_start = (scene.get_node("Player") as Node2D).global_position
				_stage = 1
				_frames = 0
			elif _frames > 600:
				_expect(false, "a bot joined Level 1")
				return _finish()
		1:
			if _frames > 900:
				var gs := root.get_node("GameState")
				var moved := (scene.get_node("Player") as Node2D).global_position.distance_to(_start)
				_expect(moved > 64.0, "the watched bot walked (%.0f px)" % moved)
				_expect(int(gs.keys) > 0, "the watched bot typed (%d keys)" % int(gs.keys))
				bw.stop()
				return _finish()
	return false


func _finish() -> bool:
	if _failures == 0:
		print("bot watch test OK")
		quit(0)
	else:
		push_error("bot watch test: %d failures" % _failures)
		quit(1)
	return true
