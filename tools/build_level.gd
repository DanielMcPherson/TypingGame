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
	var fb: Rect2i = WallDerive.floor_bounds(level).grow(2)
	var bounds := Rect2i(Vector2i(maxi(fb.position.x, 0), maxi(fb.position.y, 0)), Vector2i.ZERO).expand(fb.end)
	var classified := Classify.new()
	classified.run(level, walls, catalog, debug)

	var emit := SceneEmit.new()
	var root := emit.build(level, walls, classified, catalog, tileset, level_path)
	for w in emit.warnings:
		print("warning: %s" % w)
	var err := emit.save(root, out_path)
	if err != OK:
		root.free()
		return 1
	if debug:
		_print_encounters(root, level)
	root.free()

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


## Per-room markers, triggers and rules, so spawn lines can be checked by eye.
func _print_encounters(root: Node, level) -> void:
	print("encounters:")
	for room in root.get_node("Rooms").get_children():
		var groups := PackedStringArray()
		for g in room.get_node("SpawnLocations").get_children():
			groups.append("%s(%d)" % [g.name, g.get_child_count()])
		var triggers := PackedStringArray()
		for t in room.get_node("Triggers").get_children():
			triggers.append(t.name)
		print("  %-10s markers: %s  triggers: %s" % [room.name, " ".join(groups) if groups.size() else "-", " ".join(triggers) if triggers.size() else "-"])
		for sp in room.get_meta("spawns", []):
			print("      spawn  %s.%d = %s %s trigger=%s" % [room.name, sp.group, sp.type, sp.options, sp.trigger])
		for st in room.get_meta("streams", []):
			print("      stream %s.%d = %s %s" % [room.name, st.group, st.type, st.options])
	var names := PackedStringArray()
	for m in root.get_node("Markers").get_children():
		names.append(m.name)
	print("  markers: %s" % " ".join(names))
	var pk := PackedStringArray()
	for pnode in root.get_node("Pickups").get_children():
		pk.append(pnode.name)
	print("  pickups: %s" % " ".join(pk))
	for d in root.get_node("Doors").get_children():
		if d.get("width_tiles") != null:
			print("  door %s: %d tiles, %s" % [d.name, d.get("width_tiles"), "horizontal" if d.get("orientation") == 0 else "vertical"])
		else:
			print("  airlock %s: near %s, far %s" % [d.name, d.get("near_door_path"), d.get("far_door_path")])
	for pnl in root.get_node("Panels").get_children():
		print("  panel %s -> %s" % [pnl.name, pnl.get("door_path")])
