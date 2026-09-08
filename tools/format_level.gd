extends SceneTree
## Rewrite a .level file as a canonical, readable map (see tools/lib/level_writer.gd).
## godot --headless --path . --script res://tools/format_level.gd -- res://levels/x.level [out.level]

const LevelFile := preload("res://tools/lib/level_file.gd")
const WallDerive := preload("res://tools/lib/wall_derive.gd")
const Writer := preload("res://tools/lib/level_writer.gd")


func _initialize() -> void:
	quit(_run())


func _run() -> int:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("usage: format_level.gd -- <level file> [out]")
		return 2
	var path: String = args[0]
	var out_path: String = args[1] if args.size() > 1 else path
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("cannot open %s" % path)
		return 1
	var text := f.get_as_text()
	var header := PackedStringArray()
	for line in text.split("\n"):
		if line.begins_with("#"):
			header.append(line)
		else:
			break
	var level := LevelFile.new()
	if not level.parse_text(text):
		for e in level.errors:
			push_error(e)
		return 1
	for w in level.warnings:
		print("warning: %s" % w)
	var walls: Dictionary = WallDerive.derive(level)
	# The picture always starts at the origin so cell coordinates survive a rewrite.
	var fb: Rect2i = WallDerive.floor_bounds(level).grow(1)
	var bounds := Rect2i(Vector2i.ZERO, fb.end)
	var result := Writer.write(level, walls, bounds, header)
	var o := FileAccess.open(out_path, FileAccess.WRITE)
	o.store_string(result + "\n")
	print("formatted %s -> %s (%d rooms, %d floor cells)" % [path, out_path, level.rooms.size(), level.floor_cells.size()])
	return 0
