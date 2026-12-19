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
const PROMPTS_SCRIPT := "res://ui/prompt_director.gd"
const PICKUP_SCENE := "res://pickups/Pickup.tscn"
const DOOR_SCENE := "res://doors/Door.tscn"
const PANEL_SCENE := "res://doors/AccessPanel.tscn"
const AIRLOCK_SCRIPT := "res://doors/airlock.gd"
const NPC_SCENE := "res://npcs/Npc.tscn"
const TRIGGER_SIZE := 96.0

var warnings: PackedStringArray = []


func build(level, walls: Dictionary, classified, catalog, tileset: TileSet, level_path: String) -> Node2D:
	var root := Node2D.new()
	root.name = String(level.meta.name).validate_node_name()
	root.set_meta("level_source", level_path)
	root.set_meta("seed", level.seed_value())
	root.set_meta("start_health", float(level.meta.get("start_health", 100.0)))
	root.set_meta("music", int(level.meta.get("music", 1)))
	if bool(level.meta.get("alarm", false)):
		root.set_meta("alarm", true)
		root.set_meta("alarm_off", str(level.meta.get("alarm_off", "panel:*")))
	# Final level (GDD 9.6): the trigger that engages the self-destruct, and its clock.
	if str(level.meta.get("self_destruct", "")) != "":
		root.set_meta("self_destruct", str(level.meta.self_destruct))
		root.set_meta("countdown", float(str(level.meta.get("countdown", "240"))))
	root.set_script(load(LEVEL_SCRIPT))

	var floors_layer := _layer("Floors", tileset, 0)
	root.add_child(floors_layer)
	for cell in classified.floor_tiles:
		floors_layer.set_cell(cell, 0, classified.floor_tiles[cell], 0)

	var walls_layer := _layer("Walls", tileset, 1)
	root.add_child(walls_layer)
	for cell in classified.wall_tiles:
		walls_layer.set_cell(cell, 0, classified.wall_tiles[cell], 0)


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
				var room := _room_for(e.cell, room_nodes, e.name) if not e.props.has("room") else null
				if e.props.has("room"):
					if room_nodes.has(e.props.room):
						room = room_nodes[e.props.room].node
					else:
						warnings.append("spawn %s names unknown room %s" % [e.name, e.props.room])
				if room:
					var idx: int = clampi(e.wave, 1, 9)
					var group := room.get_node_or_null("SpawnLocations/Group%d" % idx)
					if group == null:
						group = Node2D.new()
						group.name = "Group%d" % idx
						room.get_node("SpawnLocations").add_child(group)
					var mk := _marker(e.name, e.cell, group, room)
					if e.props.has("room"):
						mk.set_meta("remote", true)  # arrival point outside the room (words come from elsewhere)
					# A marker within two cells of a wall vent: its words emerge from that vent.
					for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
						for dist in [2, 1]:
							if level.vents.has(e.cell + d * dist):
								mk.set_meta("emerge_from", _center(e.cell + d * dist))
			"trigger":
				pass  # handled as runs below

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
	var baked_prompts := []
	for pr in level.prompts:
		var d := {"name": pr.name, "text": pr.text, "show": pr.show, "hide": pr.hide}
		if pr.arrow != null:
			d["arrow"] = [pr.arrow[0], pr.arrow[1], pr.arrow[2]]
		if pr.at != null:
			d["at"] = [pr.at[0], pr.at[1]]
		baked_prompts.append(d)
	root.set_meta("prompts", baked_prompts)
	var prompt_director := Node.new()
	prompt_director.name = "PromptDirector"
	prompt_director.set_script(load(PROMPTS_SCRIPT))
	root.add_child(prompt_director)

	# Triggers: adjacent t cells form one area spanning them, so a line of t across
	# a corridor cannot be walked around. Named t1, t2, ... per room in grid order.
	for run in _cell_runs(level, "trigger"):
		var first: Vector2i = run.cells[0]
		var room := _room_for(first, room_nodes, "trigger at %s" % first)
		if room == null:
			continue
		room_nodes[room.name].triggers += 1
		_trigger_area("t%d" % room_nodes[room.name].triggers, run.cells, room)

	# Free-standing markers
	var markers := Node2D.new()
	markers.name = "Markers"
	root.add_child(markers)
	# Doors: each connected run of D cells becomes one sliding Door.
	var doors_node := Node2D.new()
	doors_node.name = "Doors"
	root.add_child(doors_node)
	var door_nodes: Array[Node2D] = []
	var door_scene: PackedScene = load(DOOR_SCENE)
	for run in _door_runs(level):
		var door: Node2D = door_scene.instantiate()
		door.set("start_open", false)
		door.set("sheet", load(catalog.sheet))
		var slab: Array = catalog.doors.get("slab", [4, 4])
		door.set("slab_tile", Vector2i(int(slab[0]), int(slab[1])))
		door.name = "Door%d" % (door_nodes.size() + 1)
		door.set("width_tiles", run.cells.size())
		door.set("orientation", 0 if run.horizontal else 1)
		var sum := Vector2.ZERO
		for c in run.cells:
			sum += _center(c)
		door.position = sum / run.cells.size()
		doors_node.add_child(door)
		door_nodes.append(door)
	# Exit airlocks: an E marker with door runs on two sides becomes a chamber.
	var door_runs := _door_runs(level)
	var airlocked_exits := {}
	for e in level.entities_of("exit"):
		if door_runs.size() < 2:
			break
		var order := door_runs.duplicate()
		order.sort_custom(func(a, b): return _run_center(a).distance_to(_center(e.cell)) < _run_center(b).distance_to(_center(e.cell)))
		var a: Dictionary = order[0]
		var b: Dictionary = order[1]
		var start := _center(players[0].cell)
		var near: Dictionary = a if _run_center(a).distance_to(start) <= _run_center(b).distance_to(start) else b
		var far: Dictionary = b if near == a else a
		var near_door: Node2D = door_nodes[door_runs.find(near)]
		var far_door: Node2D = door_nodes[door_runs.find(far)]
		var airlock := Area2D.new()
		airlock.name = "Airlock"
		airlock.set_script(load(AIRLOCK_SCRIPT))
		var chamber := Rect2(_run_center(near), Vector2.ZERO).expand(_run_center(far))
		chamber = chamber.grow_individual(CELL * 1.5 if chamber.size.x == 0 else 0.0, CELL * 1.5 if chamber.size.y == 0 else 0.0, CELL * 1.5 if chamber.size.x == 0 else 0.0, CELL * 1.5 if chamber.size.y == 0 else 0.0)
		chamber = chamber.grow(-CELL * 0.4)  # stop just short of both doors
		airlock.position = chamber.get_center()
		var cs := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = chamber.size
		cs.shape = shape
		airlock.add_child(cs)
		doors_node.add_child(airlock)
		airlock.set("near_door_path", NodePath("../" + String(near_door.name)))
		airlock.set("far_door_path", NodePath("../" + String(far_door.name)))
		if e.props.has("open_on"):
			airlock.set("open_on", str(e.props["open_on"]))
		airlocked_exits[e.cell] = true

	# Access panels: c markers, each linked to the nearest door.
	var panels_node := Node2D.new()
	panels_node.name = "Panels"
	root.add_child(panels_node)
	var panel_scene: PackedScene = load(PANEL_SCENE)
	for e in level.entities_of("doorlock"):
		var panel: Node2D = panel_scene.instantiate()
		panel.name = String(e.name).validate_node_name()
		panel.position = _center(e.cell)
		for k in e.props:
			if k == "code" or k == "code_length":
				panel.set(k, str(e.props[k]))
			elif k == "locked" or k == "locked_until":
				panel.set("locked_until", str(e.props[k]))
			elif k == "mode":
				panel.set("mode", str(e.props[k]))
			elif k == "hint":
				panel.set("locked_hint", str(e.props[k]))
			elif k == "show_code_before_use":
				panel.set(k, str(e.props[k]).to_lower() in ["true", "1", "yes"])
		panels_node.add_child(panel)
		var best: Node2D = null
		for d in door_nodes:
			if best == null or d.position.distance_to(panel.position) < best.position.distance_to(panel.position):
				best = d
		# `door=Door3` links a console to a named door instead of the nearest.
		if e.props.has("door"):
			best = null
			for d in door_nodes:
				if String(d.name) == str(e.props["door"]):
					best = d
			if best == null:
				warnings.append("panel %s: no door named %s" % [panel.name, e.props["door"]])
		if best:
			panel.set("door_path", NodePath("../../Doors/" + String(best.name)))
			# A valve console's door stands open until the code shuts it.
			if str(e.props.get("mode", "open")) == "close":
				best.set("start_open", true)
		else:
			warnings.append("panel %s has no door to unlock" % panel.name)

	var pickups := Node2D.new()
	pickups.name = "Pickups"
	root.add_child(pickups)
	var pickup_counts := {}
	var pickup_scene: PackedScene = load(PICKUP_SCENE)
	for e in level.entities:
		if e.type in ["player", "spawn", "trigger", "door", "doorlock", "npc"]:
			continue
		if e.type == "exit" and airlocked_exits.has(e.cell):
			continue
		if e.type in ["heart", "grenade", "autoaim", "flamethrower", "rifle", "shield", "freeze"]:
			var pk: Node2D = pickup_scene.instantiate()
			pk.name = _pickup_name(e, room_nodes, pickup_counts)
			match e.type:
				"heart":
					pk.set("kind", 0)
					pk.set("amount", 25.0)
				"grenade":
					pk.set("kind", 1)
					pk.set("amount", 1.0)
				"autoaim":  # `a`: auto-aim ammo, `shots=` on its entity line (the prototype gave 100)
					pk.set("kind", 2)
					pk.set("amount", float(e.props.get("shots", 100)))
				"flamethrower":  # `f`: flamethrower ammo, one per completed word (the prototype gave 50)
					pk.set("kind", 3)
					pk.set("amount", float(e.props.get("shots", 50)))
				"rifle":  # `r`: rifle ammo, one shot per six-letter burst
					pk.set("kind", 4)
					pk.set("amount", float(e.props.get("shots", 20)))
				"shield":  # `s`: a shield bubble (refills an existing one)
					pk.set("kind", 5)
					pk.set("amount", 1.0)
				"freeze":  # `z`: time freeze, `seconds=` on its entity line (GDD 7.8)
					pk.set("kind", 6)
					pk.set("amount", float(e.props.get("seconds", 5)))
			pk.position = _center(e.cell)
			pickups.add_child(pk)
			continue
		var m := _marker(e.name, e.cell, markers, null)
		m.set_meta("type", e.type)
		for k in e.props:
			m.set_meta(k, e.props[k])
		if e.type == "exit" and level.extras.has("exit_width"):
			m.set_meta("width", int(level.extras.exit_width[-1]))

	# Crewmates (n): NPC companions, options health= speed= rescued=true.
	var crew: Array[Dictionary] = level.entities_of("npc")
	if not crew.is_empty():
		var npcs := Node2D.new()
		npcs.name = "NPCs"
		npcs.z_index = 10
		root.add_child(npcs)
		var npc_scene: PackedScene = load(NPC_SCENE)
		for e in crew:
			var v: Node2D = npc_scene.instantiate()
			v.name = String(e.name).validate_node_name()
			v.position = _center(e.cell)
			if e.props.has("max_health"):
				v.set("max_health", float(e.props.max_health))
			for k in e.props:
				match k:
					"health":
						v.set("health", float(e.props[k]))
						if not e.props.has("max_health"):
							v.set("max_health", float(e.props[k]))
					"speed", "follow_distance", "rescue_range", "engage_range":
						v.set(k, float(e.props[k]))
					"rescued":
						v.set("rescued", str(e.props[k]).to_lower() in ["true", "1", "yes"])
					"doomed":
						v.set("doomed", str(e.props[k]).to_lower() in ["true", "1", "yes"])
					"doom_after":
						v.set("doom_after", float(e.props[k]))
			npcs.add_child(v)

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


## A one-shot player trigger: Area2D named tN under the room's Triggers node,
## covering the given run of cells plus a margin.
func _trigger_area(name: String, cells: Array, room: Node2D) -> Area2D:
	var lo: Vector2i = cells[0]
	var hi: Vector2i = cells[0]
	for c in cells:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	var size := Vector2(hi - lo + Vector2i.ONE) * CELL + Vector2.ONE * (TRIGGER_SIZE - CELL)
	var centre := (Vector2(lo) + Vector2(hi) + Vector2.ONE) * 0.5 * CELL
	var area := Area2D.new()
	area.name = name
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = centre - room.position
	var cs := CollisionShape2D.new()
	cs.name = "CollisionShape2D"
	var shape := RectangleShape2D.new()
	shape.size = size
	cs.shape = shape
	area.add_child(cs)
	room.get_node("Triggers").add_child(area)
	return area


## Group cells of one entity type into straight runs (horizontal preferred), in grid order.
func _cell_runs(level, type: String) -> Array[Dictionary]:
	var cells := {}
	var ordered: Array[Vector2i] = []
	for e in level.entities_of(type):
		cells[e.cell] = true
		ordered.append(e.cell)
	var runs: Array[Dictionary] = []
	var seen := {}
	for start in ordered:
		if seen.has(start):
			continue
		var horizontal: bool = cells.has(start + Vector2i.RIGHT) or cells.has(start + Vector2i.LEFT)
		var step := Vector2i.RIGHT if horizontal else Vector2i.DOWN
		var c: Vector2i = start
		while cells.has(c - step):
			c -= step
		var run: Array[Vector2i] = []
		while cells.has(c):
			run.append(c)
			seen[c] = true
			c += step
		runs.append({"cells": run, "horizontal": horizontal})
	return runs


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


## Pickup names are scoped to the room that contains them ("Room3_Grenade1"), or
## global ("Grenade1") outside every room, numbered in grid order. Spawn lines refer
## to them as pickup(Room3_Grenade1).
func _pickup_name(e: Dictionary, room_nodes: Dictionary, counts: Dictionary) -> String:
	var room_name := ""
	for name in room_nodes:
		if (room_nodes[name].rect as Rect2i).has_point(e.cell):
			room_name = String(name)
			break
	var kind: String = "AutoAim" if e.type == "autoaim" else ("TimeFreeze" if e.type == "freeze" else String(e.type).capitalize())
	var key := "%s_%s" % [room_name, kind] if not room_name.is_empty() else kind
	counts[key] = int(counts.get(key, 0)) + 1
	return "%s%d" % [key, counts[key]]


func _run_center(run: Dictionary) -> Vector2:
	var sum := Vector2.ZERO
	for c in run.cells:
		sum += _center(c)
	return sum / run.cells.size()


## Group D cells into straight runs; a run is horizontal when its cells share a row.
func _door_runs(level) -> Array[Dictionary]:
	var cells := {}
	for e in level.entities_of("door"):
		cells[e.cell] = true
	var runs: Array[Dictionary] = []
	var seen := {}
	for start in cells:
		if seen.has(start):
			continue
		var horizontal: bool = cells.has(start + Vector2i.RIGHT) or cells.has(start + Vector2i.LEFT)
		var step := Vector2i.RIGHT if horizontal else Vector2i.DOWN
		var c: Vector2i = start
		while cells.has(c - step):
			c -= step
		var run: Array[Vector2i] = []
		while cells.has(c):
			run.append(c)
			seen[c] = true
			c += step
		runs.append({"cells": run, "horizontal": horizontal})
	return runs


static func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		if c.scene_file_path.is_empty():
			_own(c, root)
