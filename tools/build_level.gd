extends SceneTree
## Headless level builder: .level shape file -> baked .tscn with DithArt tiles.
##
## godot --headless --path . --script res://tools/build_level.gd -- \
##     res://levels/tutorial.level [res://levels/tutorial.tscn] [--debug]
##
## --debug: unmatched wall patterns get the loud debug tile, and the classified
## grid is printed ('#' exact match, '~' canonical match, '?' fallback).

const LevelFile := preload("res://tools/lib/level_file.gd")
const WallDerive := preload("res://tools/lib/wall_derive.gd")
const Catalog := preload("res://tools/lib/tile_catalog.gd")
const Classify := preload("res://tools/lib/classify.gd")
const SceneEmit := preload("res://tools/lib/scene_emit.gd")


func _initialize() -> void:
	quit(_run())


func _run() -> int:
	var args := OS.get_cmdline_user_args()
	var debug := "--debug" in args
	var positional := []
	for a in args:
		if not a.begins_with("--"):
			positional.append(a)
	if positional.is_empty():
		push_error("usage: build_level.gd -- <level file> [out.tscn] [--debug]")
		return 2
	var level_path: String = positional[0]
	var out_path: String = positional[1] if positional.size() > 1 else level_path.get_basename() + ".tscn"

	var level := LevelFile.new()
	if not level.parse_file(level_path):
		for e in level.errors:
			push_error("level: %s" % e)
		return 1
	for w in level.warnings:
		print("warning: %s" % w)

	var catalog := Catalog.new()
	if not catalog.load_json(level.meta.catalog):
		return 1
	var tileset: TileSet = load(level.meta.tileset)
	if tileset == null:
		push_error("cannot load tileset %s (run tools/make_tileset.gd first)" % level.meta.tileset)
		return 1

	var walls: Dictionary = WallDerive.derive(level)
	var bounds: Rect2i = WallDerive.bounds(level, walls)
	var classified := Classify.new()
	classified.run(level, walls, catalog, debug)

	var emit := SceneEmit.new()
	var root := emit.build(level, walls, classified, catalog, tileset, level_path)
	for w in emit.warnings:
		print("warning: %s" % w)
	var err := emit.save(root, out_path)
	root.free()
	if err != OK:
		return 1

	print("%s: %d floor, %d wall cells (exact %d, canonical %d, rule %d, fallback %d), %d rooms, %d entities -> %s" % [
		level.meta.name, level.floor_cells.size(), walls.size(), classified.counts.exact,
		classified.counts.canonical, classified.counts.rule, classified.counts.fallback,
		level.rooms.size(), level.entities.size(), out_path])
	if debug:
		print(classified.ascii_report(level, walls, bounds))
		print(classified.unmatched_report())
	elif not classified.unmatched.is_empty():
		print(classified.unmatched_report())
	return 0
