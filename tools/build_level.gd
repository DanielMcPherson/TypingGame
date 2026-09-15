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
const PropCatalog := preload("res://tools/lib/prop_catalog.gd")
const Decorate := preload("res://tools/lib/decorate.gd")
const PropEmit := preload("res://tools/lib/prop_emit.gd")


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

	# Decoration: hand-placed [props] plus per-room decor kits.
	var prop_catalog := PropCatalog.new()
	var decorate := Decorate.new()
	var have_props := prop_catalog.load_json(level.meta.props_catalog)
	if not have_props:
		for e in prop_catalog.errors:
			print("warning: %s" % e)
	else:
		decorate.load_kits(level.meta.kits)
		decorate.load_features(level.meta.features)
		decorate.run(level, walls, prop_catalog)
		for w in decorate.warnings:
			print("warning: %s" % w)
		for w in _marker_clearance_warnings(level, decorate.solid_cells()):
			print("warning: %s" % w)
		if not decorate.errors.is_empty():
			for e in decorate.errors:
				push_error("decor: %s" % e)
			return 1

	var emit := SceneEmit.new()
	var root := emit.build(level, walls, classified, catalog, tileset, level_path)
	for w in emit.warnings:
		print("warning: %s" % w)
	var prop_emit := PropEmit.new()
	if have_props:
		prop_emit.emit(root, decorate.placements, prop_catalog, level.seed_value())
		prop_emit.emit_signs(root, decorate.signs, tileset, catalog)
		SceneEmit._own(root, root)
		for w in prop_emit.warnings:
			print("warning: %s" % w)
	var err := emit.save(root, out_path)
	if err != OK:
		root.free()
		return 1
	if debug:
		_print_encounters(root, level)
		_print_props(root)
	root.free()

	print("%s: %d floor, %d wall cells (exact %d, canonical %d, rule %d, fallback %d), %d rooms, %d entities, %d props (%d solid, %d decal, %d wall, %d surface) -> %s" % [
		level.meta.name, level.floor_cells.size(), walls.size(), classified.counts.exact,
		classified.counts.canonical, classified.counts.rule, classified.counts.fallback,
		level.rooms.size(), level.entities.size(), decorate.placements.size(), prop_emit.counts.solid,
		prop_emit.counts.decal, prop_emit.counts.wall, prop_emit.counts.surface, out_path])
	if debug:
		print(classified.ascii_report(level, walls, bounds))
		print(classified.unmatched_report())
	elif not classified.unmatched.is_empty():
		print(classified.unmatched_report())
	return 0


## Words are as wide as their text: a marker whose group spawns medium or long words
## needs two free cells on either side (short and single-letter words one), or the
## words spawn inside the wall or the furniture next to it.
func _marker_clearance_warnings(level, solids: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var types = load("res://words/word_types.gd")
	for e in level.entities:
		if e.type != "spawn":
			continue
		var length := "any"
		for r in level.rooms:
			if r.rect.has_point(e.cell):
				for sp in level.spawns + level.streams:
					if sp.room == r.name and int(sp.group) == int(e.wave):
						length = str(types.resolve(str(sp.type), sp.options, level.local_types).get("length", "any"))
				break
		var need := 1 if length in ["short", "single"] else 2
		var free := 0
		while free < need and level.is_floor(e.cell + Vector2i(free + 1, 0)) and not solids.has(e.cell + Vector2i(free + 1, 0)) \
				and level.is_floor(e.cell - Vector2i(free + 1, 0)) and not solids.has(e.cell - Vector2i(free + 1, 0)):
			free += 1
		if free < need:
			out.append("spawn marker %s at %s has only %d free cell(s) to each side; its %s words will not fit there" % [e.name, str(e.cell), free, length])
	return out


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


## Props per room and group, so kit output can be checked by eye.
func _print_props(root: Node) -> void:
	var props := root.get_node_or_null("Props")
	if props == null:
		return
	print("props:")
	for group in props.get_children():
		var by_room := {}
		for p in group.get_children():
			var room := String(p.name).get_slice("_", 0) if String(p.name).contains("_") else "-"
			if not by_room.has(room):
				by_room[room] = PackedStringArray()
			by_room[room].append("%s@%s" % [p.get_meta("prop", "?"), p.get_meta("cell", "?")])
		for room in by_room:
			print("  %-10s %-10s %s" % [group.name, room, " ".join(by_room[room])])
