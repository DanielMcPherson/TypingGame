extends RefCounted
## Builds the level scene tree from classified tiles and level data, then packs
## and saves it as a .tscn that can be opened and edited in the editor.

const CELL := 64
const PLAYER_SCENE := "res://Player/Player.tscn"
const ROOM_SCRIPT := "res://scenes/room.gd"
const CAMERA_SCRIPT := "res://scenes/level_camera.gd"
const LEVEL_SCRIPT := "res://scenes/level.gd"
const SPAWNER_SCRIPT := "res://words/word_spawner.gd"
const HUD_SCENE := "res://ui/HUD.tscn"
const DIRECTOR_SCRIPT := "res://encounters/encounter_director.gd"
const PICKUP_SCENE := "res://pickups/Pickup.tscn"
const TRIGGER_SIZE := 96.0

var warnings: PackedStringArray = []


func build(level, walls: Dictionary, classified, catalog, tileset: TileSet, level_path: String) -> Node2D:
	var root := Node2D.new()
	root.name = String(level.meta.name).validate_node_name()
	root.set_meta("level_source", level_path)
	root.set_meta("seed", level.seed_value())
	root.set_script(load(LEVEL_SCRIPT))

	var floors_layer := _layer("Floors", tileset, 0)
	root.add_child(floors_layer)
	for cell in classified.floor_tiles:
		floors_layer.set_cell(cell, 0, classified.floor_tiles[cell], 0)

	var walls_layer := _layer("Walls", tileset, 1)
	root.add_child(walls_layer)
	for cell in classified.wall_tiles:
		walls_layer.set_cell(cell, 0, classified.wall_tiles[cell], 0)

	var doors: Array[Dictionary] = level.entities_of("door")
	if not doors.is_empty():
		var doors_layer := _layer("Doors", tileset, 2)
		doors_layer.collision_enabled = false
		root.add_child(doors_layer)
		_place_doors(level, walls, catalog, doors, doors_layer)

	# Player + camera
	var players: Array[Dictionary] = level.entities_of("player")
	var player_scene: PackedScene = load(PLAYER_SCENE)
	var player: Node2D = player_scene.instantiate()
	player.name = "Player"
	player.position = _center(players[0].cell)
	player.z_index = 10
	root.add_child(player)
	var cam := Camera2D.new()
	cam.name = "LevelCamera"
	cam.set_script(load(CAMERA_SCRIPT))
	cam.set("target_path", NodePath("../Player"))
	var z: float = float(level.meta.camera_zoom)
	cam.zoom = Vector2(z, z)
	cam.position = player.position
	root.add_child(cam)

	# Rooms
	var rooms := Node2D.new()
	rooms.name = "Rooms"
	root.add_child(rooms)
	var room_nodes := {}
	var room_script: Script = load(ROOM_SCRIPT)
	for r in level.rooms:
		var area := Area2D.new()
		area.name = String(r.name).validate_node_name()
		area.set_script(room_script)
		area.collision_layer = 0
		area.collision_mask = 2
		area.set_meta("camera", r.camera)
		if not is_equal_approx(float(r.get("zoom", 1.0)), 1.0):
			area.set_meta("zoom", float(r.zoom))
		area.add_to_group("rooms", true)
		var rect: Rect2i = r.rect
		area.position = Vector2(rect.position) * CELL + Vector2(rect.size) * CELL * 0.5
		var cs := CollisionShape2D.new()
		cs.name = "CollisionShape2D"
		var shape := RectangleShape2D.new()
		shape.size = Vector2(rect.size) * CELL
		cs.shape = shape
		area.add_child(cs)
		var sl := Node2D.new()
		sl.name = "SpawnLocations"
		area.add_child(sl)
		var triggers := Node2D.new()
		triggers.name = "Triggers"
		area.add_child(triggers)
		rooms.add_child(area)
		room_nodes[area.name] = {"node": area, "rect": rect, "triggers": 0}
		# Encounter rules for this room, baked as editable metadata.
		var room_spawns := []
		for sp in level.spawns:
			if sp.room == area.name:
				room_spawns.append(sp.duplicate(true))
		var room_streams := []
		for st in level.streams:
			if st.room == area.name:
				room_streams.append(st.duplicate(true))
		area.set_meta("spawns", room_spawns)
		area.set_meta("streams", room_streams)
	if not level.local_types.is_empty():
		root.set_meta("word_types", level.local_types.duplicate(true))
	for sp in level.spawns + level.streams:
		if not room_nodes.has(sp.room):
			warnings.append("encounter line for unknown room '%s'" % sp.room)

	for e in level.entities:
		match e.type:
			"spawn":
				var room := _room_for(e.cell, room_nodes, e.name)
				if room:
					var idx: int = clampi(e.wave, 1, 9)
					var group := room.get_node_or_null("SpawnLocations/Group%d" % idx)
					if group == null:
						group = Node2D.new()
						group.name = "Group%d" % idx
						room.get_node("SpawnLocations").add_child(group)
					_marker(e.name, e.cell, group, room)
			"trigger":
				var room := _room_for(e.cell, room_nodes, e.name)
				if room:
					room_nodes[room.name].triggers += 1
					_trigger_area("t%d" % room_nodes[room.name].triggers, e.cell, room)

	# Runtime containers and services
	var words_layer := Node2D.new()
	words_layer.name = "Words"
	words_layer.add_to_group("words_layer", true)
	words_layer.z_index = 8
	root.add_child(words_layer)
	var projectiles := Node2D.new()
	projectiles.name = "Projectiles"
	projectiles.add_to_group("projectiles", true)
	projectiles.z_index = 9
	root.add_child(projectiles)
	var spawner := Node.new()
	spawner.name = "WordSpawner"
	spawner.set_script(load(SPAWNER_SCRIPT))
	root.add_child(spawner)
	var hud: Node = (load(HUD_SCENE) as PackedScene).instantiate()
	hud.name = "HUD"
	root.add_child(hud)
	var director := Node.new()
	director.name = "EncounterDirector"
	director.set_script(load(DIRECTOR_SCRIPT))
	root.add_child(director)

	# Free-standing markers
	var markers := Node2D.new()
	markers.name = "Markers"
	root.add_child(markers)
	var pickups := Node2D.new()
	pickups.name = "Pickups"
	root.add_child(pickups)
	var pickup_scene: PackedScene = load(PICKUP_SCENE)
	for e in level.entities:
		if e.type in ["player", "spawn", "trigger"]:
			continue
		if e.type in ["heart", "grenade"]:
			var pk: Node2D = pickup_scene.instantiate()
			pk.name = String(e.name).validate_node_name()
			pk.set("kind", 0 if e.type == "heart" else 1)
			pk.set("amount", 25.0 if e.type == "heart" else 1.0)
			pk.position = _center(e.cell)
			pickups.add_child(pk)
			continue
		var m := _marker(e.name, e.cell, markers, null)
		m.set_meta("type", e.type)
		for k in e.props:
			m.set_meta(k, e.props[k])
		if e.type == "exit" and level.extras.has("exit_width"):
			m.set_meta("width", int(level.extras.exit_width[-1]))

	_own(root, root)
	return root


func save(root: Node, out_path: String) -> Error:
	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return err
	err = ResourceSaver.save(ps, out_path)
	if err != OK:
		push_error("save failed: %s" % error_string(err))
	return err


static func _layer(name: String, tileset: TileSet, z: int) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = name
	layer.tile_set = tileset
	layer.z_index = z
	return layer


static func _center(cell: Vector2i) -> Vector2:
	return Vector2(cell) * CELL + Vector2(CELL, CELL) * 0.5


func _marker(name: String, cell: Vector2i, parent: Node, room: Node2D) -> Marker2D:
	var m := Marker2D.new()
	m.name = String(name).validate_node_name()
	m.gizmo_extents = 20.0
	var world := _center(cell)
	m.position = world - room.position if room else world
	parent.add_child(m)
	return m


## A one-shot player trigger: Area2D named tN under the room's Triggers node.
func _trigger_area(name: String, cell: Vector2i, room: Node2D) -> Area2D:
	var area := Area2D.new()
	area.name = name
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = _center(cell) - room.position
	var cs := CollisionShape2D.new()
	cs.name = "CollisionShape2D"
	var shape := RectangleShape2D.new()
	shape.size = Vector2(TRIGGER_SIZE, TRIGGER_SIZE)
	cs.shape = shape
	area.add_child(cs)
	room.get_node("Triggers").add_child(area)
	return area


func _room_for(cell: Vector2i, room_nodes: Dictionary, label: String) -> Node2D:
	if room_nodes.is_empty():
		warnings.append("%s: no rooms defined; marker skipped" % label)
		return null
	var best: Node2D = null
	var best_d := INF
	for name in room_nodes:
		var rect: Rect2i = room_nodes[name].rect
		if rect.has_point(cell):
			return room_nodes[name].node
		var c := Vector2(rect.get_center())
		var d := c.distance_squared_to(Vector2(cell))
		if d < best_d:
			best_d = d
			best = room_nodes[name].node
	warnings.append("%s at %s is outside every room; attached to nearest (%s)" % [label, cell, best.name])
	return best


func _place_doors(level, walls: Dictionary, catalog, doors: Array[Dictionary], layer: TileMapLayer) -> void:
	# Horizontal doorways (walls to the W and E of the run) get door art when the
	# catalog defines it; everything else keeps only its marker.
	var h1: Dictionary = catalog.doors.get("h1", {})
	if h1.is_empty():
		return
	var top := Vector2i(int(h1.top[0]), int(h1.top[1]))
	var bottom := Vector2i(int(h1.bottom[0]), int(h1.bottom[1]))
	for e in doors:
		var c: Vector2i = e.cell
		var horizontal := walls.has(c + Vector2i.LEFT) and walls.has(c + Vector2i.RIGHT)
		if not horizontal:
			continue
		var upper: bool = level.is_floor(c + Vector2i.UP) and level.floor_cells[c + Vector2i.UP] == "D"
		layer.set_cell(c, 0, bottom if upper else top, 0)


static func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		if c.scene_file_path.is_empty():
			_own(c, root)
