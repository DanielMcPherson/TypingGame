extends RefCounted
## Parser for .level shape files. See levels/*.level for the format:
## [meta] key = value lines, [rooms] name = x y w h, [grid] ... [end] ASCII
## rows (row 0 at the top, one char per tile), [entities] overflow lines.

const FLOOR_FEATURES := {"H": "hazard", "V": "vent", "G": "grate"}
const ENTITY_CHARS := {
	"P": "player", "E": "exit", "D": "door", "c": "doorlock",
	"h": "heart", "g": "grenade", "t": "trigger",
}

var meta := {
	"name": "Level", "seed": 1, "void_is_solid": true,
	"wall_top": 2, "wall_bottom": 1, "wall_left": 1, "wall_right": 1,
	"camera_zoom": 1.0, "catalog": "res://tiles/catalogs/scifi_01.json",
	"tileset": "res://tiles/scifi_01_tileset.tres",
}
var rooms: Array[Dictionary] = []      # {name: String, rect: Rect2i, fill: bool, camera: String}
var floor_cells := {}                  # Vector2i -> char
var forced_walls := {}                 # Vector2i -> true
var entities: Array[Dictionary] = []   # {type, name, cell: Vector2i, wave: int, props: Dictionary}
var extras := {}                       # non-positional [entities] lines, e.g. exit_width
var warnings: PackedStringArray = []
var errors: PackedStringArray = []
var width := 0
var height := 0


func is_floor(cell: Vector2i) -> bool:
	return floor_cells.has(cell)


func floor_group(cell: Vector2i) -> String:
	return FLOOR_FEATURES.get(floor_cells.get(cell, "."), "plain")


func seed_value() -> int:
	return int(meta.seed)


func parse_file(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		errors.append("cannot open %s" % path)
		return false
	return parse_text(f.get_as_text())


func parse_text(text: String) -> bool:
	var section := ""
	var row := 0
	var in_grid := false
	var counters := {}
	for raw_line in text.split("\n"):
		var line: String = raw_line.trim_suffix("\r")
		if in_grid:
			if line.strip_edges() == "[end]":
				in_grid = false
				continue
			if line.begins_with("# "):
				continue
			_parse_grid_row(line, row, counters)
			row += 1
			continue
		var stripped := line.strip_edges()
		if stripped.is_empty() or stripped.begins_with("#"):
			continue
		if stripped.begins_with("[") and stripped.ends_with("]"):
			section = stripped.substr(1, stripped.length() - 2)
			if section == "grid":
				in_grid = true
			continue
		match section:
			"meta":
				_parse_meta(stripped)
			"rooms":
				_parse_room(stripped)
			"entities":
				_parse_entity_line(stripped, counters)
			_:
				warnings.append("line outside a known section ignored: %s" % stripped)
	height = row
	for r in rooms:
		if not r.fill:
			continue
		var rect: Rect2i = r.rect
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var cell := Vector2i(x, y)
				if not floor_cells.has(cell):
					floor_cells[cell] = "."
					forced_walls.erase(cell)
		width = max(width, rect.end.x)
		height = max(height, rect.end.y)
	if floor_cells.is_empty():
		errors.append("grid has no floor cells")
	if not _has_entity("player"):
		errors.append("grid has no player start (P)")
	return errors.is_empty()


func _strip_comment(s: String) -> String:
	var i := s.find("#")
	return (s if i < 0 else s.substr(0, i)).strip_edges()


func _parse_meta(line: String) -> void:
	var parts := _strip_comment(line).split("=", true, 1)
	if parts.size() != 2:
		warnings.append("bad meta line: %s" % line)
		return
	var key := parts[0].strip_edges()
	var value := parts[1].strip_edges()
	match key:
		"seed", "wall_top", "wall_bottom", "wall_left", "wall_right":
			meta[key] = int(value)
		"wall_thickness":
			for side in ["wall_top", "wall_bottom", "wall_left", "wall_right"]:
				meta[side] = int(value)
		"camera_zoom":
			meta[key] = float(value)
		"void_is_solid":
			meta[key] = value.to_lower() in ["true", "1", "yes"]
		_:
			meta[key] = value


func _parse_room(line: String) -> void:
	var parts := _strip_comment(line).split("=", true, 1)
	if parts.size() != 2:
		warnings.append("bad room line: %s" % line)
		return
	var tokens := parts[1].strip_edges().split(" ", false)
	if tokens.size() < 4:
		warnings.append("room needs x y w h [nofill] [camera=center|follow|lockv]: %s" % line)
		return
	var room := {
		"name": parts[0].strip_edges(),
		"rect": Rect2i(int(tokens[0]), int(tokens[1]), int(tokens[2]), int(tokens[3])),
		"fill": true, "camera": "center",
	}
	for t in tokens.slice(4):
		if t == "nofill":
			room.fill = false
		elif t == "fill":
			room.fill = true
		elif t.begins_with("camera="):
			room.camera = t.substr(7)
		else:
			warnings.append("unknown room token '%s' in: %s" % [t, line])
	rooms.append(room)


func _parse_grid_row(line: String, row: int, counters: Dictionary) -> void:
	width = max(width, line.length())
	for x in line.length():
		var ch := line[x]
		var cell := Vector2i(x, row)
		match ch:
			" ":
				pass
			"#":
				forced_walls[cell] = true
			_:
				floor_cells[cell] = ch
				_add_entity_from_char(ch, cell, counters, "")


func _add_entity_from_char(ch: String, cell: Vector2i, counters: Dictionary, name_hint: String) -> void:
	var type := ""
	var wave := 0
	if ENTITY_CHARS.has(ch):
		type = ENTITY_CHARS[ch]
	elif ch >= "1" and ch <= "9":
		type = "spawn"
		wave = int(ch)
	else:
		return
	counters[type] = int(counters.get(type, 0)) + 1
	var name := name_hint
	if name.is_empty():
		name = type.capitalize() if type in ["player", "exit", "doorlock"] else "%s%d" % [type.capitalize(), counters[type]]
	entities.append({"type": type, "name": name.replace("/", "_"), "cell": cell, "wave": wave, "props": {}})


func _parse_entity_line(line: String, counters: Dictionary) -> void:
	var tokens := _strip_comment(line).split(" ", false)
	if tokens.size() < 2:
		return
	var head := tokens[0]
	if head.length() == 1 and (ENTITY_CHARS.has(head) or (head >= "1" and head <= "9")):
		if tokens.size() < 4:
			warnings.append("entity line needs char name x y: %s" % line)
			return
		var cell := Vector2i(int(tokens[2]), int(tokens[3]))
		if not is_floor(cell):
			warnings.append("entity %s at %s is not on floor" % [tokens[1], cell])
		_add_entity_from_char(head, cell, counters, tokens[1])
		var props := {}
		for t in tokens.slice(4):
			var kv := t.split("=", true, 1)
			if kv.size() == 2:
				props[kv[0]] = kv[1]
		entities[-1].props = props
	else:
		extras[head] = tokens.slice(1)


func _has_entity(type: String) -> bool:
	for e in entities:
		if e.type == type:
			return true
	return false


func entities_of(type: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in entities:
		if e.type == type:
			out.append(e)
	return out
