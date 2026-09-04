extends SceneTree
## Runs a scene for a few frames with a real window and saves a screenshot of
## what the player sees. Needs a display (not --headless).
## godot --path . --script res://tools/screenshot_scene.gd -- res://levels/tutorial.tscn /abs/out.png [frames] [--player x,y]
## --player teleports the Player node to world position x,y before the first frame.

var _out := ""
var _frames := 30
var _count := 0
var _scene: Node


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
	_scene = ps.instantiate()
	if not player_pos.is_empty():
		var p := player_pos.split(",")
		var player := _scene.get_node_or_null("Player") as Node2D
		if player:
			player.position = Vector2(float(p[0]), float(p[1]))
	root.add_child(_scene)


func _process(_delta: float) -> bool:
	_count += 1
	if _count == _frames:
		var img := root.get_texture().get_image()
		var err := img.save_png(_out)
		print("screenshot %s (%dx%d): %s" % [_out, img.get_width(), img.get_height(), error_string(err)])
		quit(0 if err == OK else 1)
	return false
