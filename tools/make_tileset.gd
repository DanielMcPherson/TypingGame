extends SceneTree
## Headless: build the shared TileSet resource for a catalog.
## Collision (physics layer 0, collision layer 1) goes only on wall-role tiles.
##
## godot --headless --path . --script res://tools/make_tileset.gd -- \
##     [res://tiles/catalogs/scifi_01.json] [res://tiles/scifi_01_tileset.tres]

const Catalog := preload("res://tools/lib/tile_catalog.gd")


func _initialize() -> void:
	quit(_run())


func _run() -> int:
	var args := OS.get_cmdline_user_args()
	var catalog_path := args[0] if args.size() > 0 else "res://tiles/catalogs/scifi_01.json"
	var out_path := args[1] if args.size() > 1 else "res://tiles/scifi_01_tileset.tres"
	var catalog := Catalog.new()
	if not catalog.load_json(catalog_path):
		return 1
	var tex: Texture2D = load(catalog.sheet)
	if tex == null:
		push_error("cannot load sheet %s" % catalog.sheet)
		return 1
	var img := tex.get_image()
	var ts := tile_size(catalog.tile_size)
	var src := TileSetAtlasSource.new()
	src.texture = tex
	src.texture_region_size = Vector2i(ts, ts)
	var tileset := TileSet.new()
	tileset.tile_size = Vector2i(ts, ts)
	tileset.add_physics_layer()
	tileset.set_physics_layer_collision_layer(0, 1)
	tileset.set_physics_layer_collision_mask(0, 0)
	tileset.add_source(src, 0)
	var wall_set := {}
	for t in catalog.wall_tiles():
		wall_set[t] = true
	var half := ts / 2.0
	var square := PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)])
	var created := 0
	var with_collision := 0
	for r in catalog.rows:
		for c in catalog.columns:
			var ac := Vector2i(c, r)
			if img.get_region(Rect2i(ac * ts, Vector2i(ts, ts))).is_invisible():
				continue
			src.create_tile(ac)
			created += 1
			if wall_set.has(ac):
				var td := src.get_tile_data(ac, 0)
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, square)
				with_collision += 1
	var err := ResourceSaver.save(tileset, out_path)
	if err != OK:
		push_error("save failed: %s" % error_string(err))
		return 1
	print("tileset: %d tiles created, %d with wall collision -> %s" % [created, with_collision, out_path])
	return 0


static func tile_size(v: int) -> int:
	return v if v > 0 else 64
