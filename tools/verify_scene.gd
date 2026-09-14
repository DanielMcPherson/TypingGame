extends SceneTree
## Headless checks for a built level scene.
## godot --headless --path . --script res://tools/verify_scene.gd -- res://levels/tutorial.tscn


func _initialize() -> void:
	quit(_run())


func _run() -> int:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("usage: verify_scene.gd -- <scene.tscn>")
		return 2
	var ps: PackedScene = load(args[0])
	if ps == null:
		push_error("cannot load %s" % args[0])
		return 1
	var root := ps.instantiate()
	var failures := PackedStringArray()

	var player := root.get_node_or_null("Player")
	if player == null:
		failures.append("no Player node")
	var cam := root.get_node_or_null("LevelCamera") as Camera2D
	if cam == null:
		failures.append("no LevelCamera node")
	elif cam.get_script() == null:
		failures.append("LevelCamera has no script")

	if root.get_script() == null:
		failures.append("root has no level script")
	for required in ["Words", "Projectiles", "WordSpawner", "HUD", "Rooms", "EncounterDirector"]:
		if root.get_node_or_null(required) == null:
			failures.append("missing %s node" % required)
	var floors := root.get_node_or_null("Floors") as TileMapLayer
	var walls := root.get_node_or_null("Walls") as TileMapLayer
	if floors == null or walls == null:
		failures.append("missing Floors/Walls TileMapLayer")
	else:
		var floor_cells := floors.get_used_cells()
		var wall_cells := walls.get_used_cells()
		print("Floors: %d cells, Walls: %d cells" % [floor_cells.size(), wall_cells.size()])
		var no_collision := 0
		for c in wall_cells:
			var td := walls.get_cell_tile_data(c)
			if td == null or td.get_collision_polygons_count(0) == 0:
				no_collision += 1
		if no_collision > 0:
			failures.append("%d wall cells have no collision polygon" % no_collision)
		var wall_atlas := {}
		for c in wall_cells:
			wall_atlas[walls.get_cell_atlas_coords(c)] = true
		var floor_with_wall_tile := 0
		var overlap := 0
		for c in floor_cells:
			if wall_atlas.has(floors.get_cell_atlas_coords(c)):
				floor_with_wall_tile += 1
			if walls.get_cell_source_id(c) != -1:
				overlap += 1
		if floor_with_wall_tile > 0:
			failures.append("%d floor cells use a wall tile" % floor_with_wall_tile)
		if overlap > 0:
			failures.append("%d cells are both floor and wall" % overlap)

	var rooms := root.get_node_or_null("Rooms")
	var spawn_count := 0
	if rooms:
		for room in rooms.get_children():
			var cs := room.get_node_or_null("CollisionShape2D") as CollisionShape2D
			if cs == null or not (cs.shape is RectangleShape2D):
				failures.append("room %s has no rectangle shape" % room.name)
				continue
			var rect := Rect2(room.position - cs.shape.size * 0.5, cs.shape.size)
			for group in room.get_node("SpawnLocations").get_children():
				for m in group.get_children():
					spawn_count += 1
					if not rect.has_point(room.position + m.position) and not m.get_meta("remote", false):
						failures.append("spawn %s/%s lies outside its room" % [room.name, m.name])
		print("Rooms: %d, spawn markers: %d" % [rooms.get_child_count(), spawn_count])
	var props := root.get_node_or_null("Props")
	if props:
		var solids := props.get_node_or_null("Solids")
		var solid_rects: Array[Rect2] = []
		var counts := {}
		for group in props.get_children():
			counts[group.name] = group.get_child_count()
			for p in group.get_children():
				var has_sprite := false
				for c in p.get_children():
					if c is Sprite2D and (c as Sprite2D).texture != null:
						has_sprite = true
					elif c is AnimatedSprite2D and (c as AnimatedSprite2D).sprite_frames != null and (c as AnimatedSprite2D).sprite_frames.get_frame_count("default") > 0:
						has_sprite = true
				if not has_sprite:
					failures.append("prop %s/%s has no textured sprite" % [group.name, p.name])
				if group == solids:
					var body := p as StaticBody2D
					var cs := p.get_node_or_null("CollisionShape2D") as CollisionShape2D
					if body == null or cs == null or not (cs.shape is RectangleShape2D or cs.shape is ConvexPolygonShape2D):
						failures.append("solid prop %s has no rectangle or polygon body" % p.name)
						continue
					if body.collision_layer != 1:
						failures.append("solid prop %s is not on the World layer" % p.name)
					if cs.shape is RectangleShape2D:
						solid_rects.append(Rect2(p.position - cs.shape.size * 0.5, cs.shape.size))
					else:
						var pts: PackedVector2Array = (cs.shape as ConvexPolygonShape2D).points
						var r := Rect2(p.position + pts[0], Vector2.ZERO)
						for q in pts:
							r = r.expand(p.position + q)
						solid_rects.append(r)
		# Nothing that must be reachable may sit inside furniture.
		var points := {}
		if player:
			points["Player"] = player.position
		if rooms:
			for room in rooms.get_children():
				for group in room.get_node("SpawnLocations").get_children():
					for m in group.get_children():
						points["%s/%s" % [room.name, m.name]] = room.position + m.position
		for holder in ["Pickups", "Panels", "Markers"]:
			var h := root.get_node_or_null(holder)
			if h:
				for n in h.get_children():
					points["%s/%s" % [holder, n.name]] = (n as Node2D).position
		for key in points:
			for r in solid_rects:
				if r.has_point(points[key]):
					failures.append("%s sits inside a solid prop" % key)
					break
		print("Props: %s" % str(counts))
	var airlock := root.get_node_or_null("Doors/Airlock")
	if airlock:
		print("Airlock: near %s, far %s" % [airlock.get("near_door_path"), airlock.get("far_door_path")])
	var markers := root.get_node_or_null("Markers")
	if markers:
		var names := PackedStringArray()
		for m in markers.get_children():
			names.append("%s(%s)" % [m.name, m.get_meta("type", "?")])
		print("Markers: %s" % ", ".join(names))

	root.free()
	if failures.is_empty():
		print("verify OK: %s" % args[0])
		return 0
	for f in failures:
		push_error("verify: %s" % f)
	return 1
