extends SceneTree
## Headless: write a contact-sheet scene for visually checking a catalog.
## Section A: every atlas tile with its "col:row gid" label.
## Section B: one 3x3 context block per wall key (candidate in the centre, fill
## on solid neighbours, plain floor on open ones), alternates to the right.
##
## godot --headless --path . --script res://tools/make_contact_sheet.gd -- \
##     [res://tiles/catalogs/scifi_01.json] [res://tiles/scifi_01_tileset.tres] [res://tiles/scifi_01_contact.tscn]

const Catalog := preload("res://tools/lib/tile_catalog.gd")
const CELL := 64
const BLOCKS_PER_ROW := 6


func _initialize() -> void:
	quit(_run())


func _run() -> int:
	var args := OS.get_cmdline_user_args()
	var catalog_path := args[0] if args.size() > 0 else "res://tiles/catalogs/scifi_01.json"
	var tileset_path := args[1] if args.size() > 1 else "res://tiles/scifi_01_tileset.tres"
	var out_path := args[2] if args.size() > 2 else "res://tiles/scifi_01_contact.tscn"
	var catalog := Catalog.new()
	if not catalog.load_json(catalog_path):
		return 1
	var tileset: TileSet = load(tileset_path)
	if tileset == null:
		push_error("cannot load %s" % tileset_path)
		return 1

	var root := Node2D.new()
	root.name = "ContactSheet"
	var labels := Node2D.new()
	labels.name = "Labels"

	# Section A: the sheet with labels, tiles spaced 2 cells apart.
	var sheet := TileMapLayer.new()
	sheet.name = "Sheet"
	sheet.tile_set = tileset
	var src := tileset.get_source(0) as TileSetAtlasSource
	for r in catalog.rows:
		for c in catalog.columns:
			var ac := Vector2i(c, r)
			if not src.has_tile(ac):
				continue
			var pos := Vector2i(c * 2, r * 2)
			sheet.set_cell(pos, 0, ac, 0)
			_label(labels, "%d:%d g%d" % [c, r, r * catalog.columns + c + 1], Vector2(pos) * CELL + Vector2(0, CELL))
	root.add_child(sheet)

	# Section B: context blocks, starting to the right of the sheet.
	var ctx := TileMapLayer.new()
	ctx.name = "Contexts"
	ctx.tile_set = tileset
	var fill: Vector2i = catalog.wall_fallback
	var plain: Vector2i = catalog.floors.get("plain", [{"tile": Vector2i(0, 14)}])[0].tile
	var origin := Vector2i(catalog.columns * 2 + 4, 0)
	var keys := catalog.walls.keys()
	keys.sort()
	var block := 0
	var dirs := [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]
	for key in keys:
		var entries: Array = catalog.walls[key]
		var bx := origin.x + (block % BLOCKS_PER_ROW) * (4 * (entries.size() + 1) if entries.size() > 1 else 5)
		var by := origin.y + (block / BLOCKS_PER_ROW) * 6
		# Blocks with alternates are wider; use a simpler fixed stride and accept overlap-free layout by row.
		bx = origin.x + (block % BLOCKS_PER_ROW) * 14
		for i in entries.size():
			var centre := Vector2i(bx + 1 + i * 4, by + 1)
			for d in 8:
				var n: Vector2i = centre + dirs[d]
				ctx.set_cell(n, 0, fill if key[d] == "1" else plain, 0)
			ctx.set_cell(centre, 0, entries[i].tile, 0)
			_label(labels, "g%d w%.2f" % [entries[i].tile.y * catalog.columns + entries[i].tile.x + 1, entries[i].w],
				Vector2(centre + Vector2i(-1, 2)) * CELL)
		_label(labels, key, Vector2(bx, by + 3) * CELL + Vector2(0, 20))
		block += 1
	root.add_child(ctx)
	root.add_child(labels)

	var cam := Camera2D.new()
	cam.name = "Camera2D"
	cam.position = Vector2(origin) * CELL + Vector2(800, 400)
	root.add_child(cam)

	_own(root, root)
	var ps := PackedScene.new()
	var ok := ps.pack(root) == OK and ResourceSaver.save(ps, out_path) == OK
	root.free()
	if not ok:
		push_error("could not save %s" % out_path)
		return 1
	print("contact sheet: %d wall keys -> %s" % [keys.size(), out_path])
	return 0


static func _label(parent: Node, text: String, pos: Vector2) -> void:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", 14)
	parent.add_child(l)


static func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		_own(c, root)
