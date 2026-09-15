extends SceneTree
## Runs a scene for a few frames with a real window and saves a screenshot of
## what the player sees. Needs a display (not --headless).
## godot --path . --script res://tools/screenshot_scene.gd -- res://levels/tutorial.tscn /abs/out.png [frames] [--player x,y]
## --player teleports the Player node to world position x,y before the first frame.
## --grenade throws a grenade 20 frames before the capture; --hurt deals 10 damage 4 frames before;
## --type abc types those letters 12 frames before the capture (bullets in flight).
## --touch spawns a stationary word on the player at frame 5 (electricity / self-destruct).
## --unlock types the first access panel's code 40 frames before the capture (door opening).
## --wrong types two correct letters then a wrong one at the first panel 20 frames before the capture.
## --event <name> fires an encounter event (e.g. cleared:Room1.1) 30 frames before the capture.
## --airlock unlocks the first panel at frame 20 and walks the player into the airlock at frame 40.

var _out := ""
var _frames := 30
var _count := 0
var _scene: Node
var _grenade := false
var _hurt := false
var _type := ""
var _touch := false
var _unlock := false
var _wrong := false
var _event := ""
var _airlock := false


func _initialize() -> void:
	var all_args := OS.get_cmdline_user_args()
	var args := PackedStringArray()
	var player_pos := ""
	var i := 0
	while i < all_args.size():
		if all_args[i] == "--player" and i + 1 < all_args.size():
			player_pos = all_args[i + 1]
			i += 2
			continue
		if all_args[i] == "--grenade":
			_grenade = true
			i += 1
			continue
		if all_args[i] == "--hurt":
			_hurt = true
			i += 1
			continue
		if all_args[i] == "--airlock":
			_airlock = true
			i += 1
			continue
		if all_args[i] == "--event" and i + 1 < all_args.size():
			_event = all_args[i + 1]
			i += 2
			continue
		if all_args[i] == "--wrong":
			_wrong = true
			i += 1
			continue
		if all_args[i] == "--unlock":
			_unlock = true
			i += 1
			continue
		if all_args[i] == "--touch":
			_touch = true
			i += 1
			continue
		if all_args[i] == "--type" and i + 1 < all_args.size():
			_type = all_args[i + 1]
			i += 2
			continue
		args.append(all_args[i])
		i += 1
	if args.size() < 2:
		push_error("usage: screenshot_scene.gd -- <scene.tscn> <out.png> [frames]")
		quit(2)
		return
	_out = args[1]
	if args.size() > 2:
		_frames = int(args[2])
	var ps: PackedScene = load(args[0])
	if ps == null:
		quit(1)
		return
	# Do not steal keyboard focus, or the screen, from whatever the user is
	# doing while this runs (the game's default window mode is fullscreen).
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	_scene = ps.instantiate()
	if not player_pos.is_empty():
		var p := player_pos.split(",")
		var player := _scene.get_node_or_null("Player") as Node2D
		if player:
			player.position = Vector2(float(p[0]), float(p[1]))
	root.add_child(_scene)
	current_scene = _scene  # so GameFlow scene changes replace it, as in the game


func _process(_delta: float) -> bool:
	_count += 1
	var player := _scene.get_node_or_null("Player")
	if _grenade and _count == _frames - 20 and player:
		root.get_node("GameState").add_grenades(1)
		player.use_grenade()
	if _airlock and _count == 20:
		var panel = get_first_node_in_group("panels")
		if panel:
			panel.accepting = true
			for ch in panel.code:
				panel.type_letter(ch)
	if _airlock and _count == 40 and player:
		var lock = get_first_node_in_group("airlocks")
		if lock:
			player.global_position = lock.global_position
	if not _event.is_empty() and _count == _frames - 30:
		var director = _scene.get_node_or_null("EncounterDirector")
		if director:
			director.fire_event(_event)
	if _wrong and _count == _frames - 20:
		var panel = get_first_node_in_group("panels")
		if panel:
			panel.accepting = true
			panel.type_letter(panel.code[0])
			panel.type_letter(panel.code[1])
			panel.type_letter("z" if panel.code[2] != "z" else "q")
	if _unlock and _count == _frames - 40:
		var panel = get_first_node_in_group("panels")
		if panel:
			panel.accepting = true
			for ch in panel.code:
				panel.type_letter(ch)
	if _touch and _count == 5 and player:
		var w: Node = (load("res://words/Word.tscn") as PackedScene).instantiate()
		_scene.add_child(w)
		w.global_position = player.global_position + Vector2(24, 0)
		w.setup("touch", 0.0)
		w.mover = null
	if not _type.is_empty() and _count == _frames - 6 and player:
		var letters := _type
		if letters == "auto":  # first letter of the nearest word
			var best: Node2D = null
			for w in get_nodes_in_group("words"):
				if best == null or w.global_position.distance_to(player.global_position) < best.global_position.distance_to(player.global_position):
					best = w
			letters = best.original.substr(0, 1) if best else ""
		for ch in letters:
			player.get_node("Muzzle/Shooter").type_letter(ch)
	if _hurt and _count == _frames - 4:
		root.get_node("GameState").damage(10.0)
	if _count == _frames:
		var img := root.get_texture().get_image()
		var err := img.save_png(_out)
		print("screenshot %s (%dx%d): %s" % [_out, img.get_width(), img.get_height(), error_string(err)])
		quit(0 if err == OK else 1)
	return false
