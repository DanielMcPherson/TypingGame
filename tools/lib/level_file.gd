extends RefCounted
## Parser for .level shape files. See tools/README.md for the format:
## [meta] key = value lines; [rooms] `A = Name camera=...` (label mapping) or
## `Name = x y w h` (explicit rect); [grid] ... [end] ASCII rows (row 0 at the
## top, one char per tile) where '.' is floor, '#', '+', '-', '|' are walls, and
## an uppercase letter at two opposite outer wall corners brackets a room;
## [entities], [types], [spawns], [streams].

const FLOOR_FEATURES := {"H": "hazard", "V": "vent", "G": "grate"}
const WALL_GLYPHS := "#+-|"
## Uppercase letters usable as room labels (P E D H V G are entity/feature chars).
const ROOM_LETTERS := "ABCFIJKLMNOQRSTUWXYZ"
const ENTITY_CHARS := {
	"P": "player", "E": "exit", "D": "door", "c": "doorlock",
	"h": "heart", "g": "grenade", "t": "trigger",
}

var meta := {
	"name": "Level", "seed": 1, "void_is_solid": true, "wall_margin": 16, "start_health": 100.0,
	"camera_zoom": 1.0, "catalog": "res://tiles/catalogs/scifi_01.json",
	"tileset": "res://tiles/scifi_01_tileset.tres",
}
var rooms: Array[Dictionary] = []      # {name: String, rect: Rect2i, fill: bool, camera: String, label: String}
var _labels := {}                      # letter -> Array[Vector2i] corner cells seen in the grid
var _label_rooms := {}                 # letter -> {name, camera, fill} from [rooms]
var floor_cells := {}                  # Vector2i -> char
var forced_walls := {}                 # Vector2i -> true
var entities: Array[Dictionary] = []   # {type, name, cell: Vector2i, wave: int, props: Dictionary}
var extras := {}                       # non-positional [entities] lines, e.g. exit_width
var local_types := {}                  # [types]: name -> {key: value}
var spawns: Array[Dictionary] = []     # [spawns]: {room, group, type, options, trigger}
var prompts: Array[Dictionary] = []    # [prompts]: {name, text, show, hide, arrow: Vector2i|null}
var streams: Array[Dictionary] = []    # [streams]: same shape
var warnings: PackedStringArray = []
var errors: PackedStringArray = []
var width := 0
var height := 0


func is_floor(cell: Vector2i) -> bool:
	return floor_cells.has(cell)


func floor_group(cell: Vector2i) -> String:
	var ch: String = floor_cells.get(cell, ".")
	if ch == "D":
		return "hazard"  # door thresholds get the hazard stripes, as in the artist's examples
	if ch == "c":
		return "glow"  # the access-panel standing spot is a lit floor plate
	return FLOOR_FEATURES.get(ch, "plain")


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
			"types":
				_parse_type_line(stripped)
			"spawns":
				_parse_encounter_line(stripped, spawns)
			"streams":
				_parse_encounter_line(stripped, streams)
			"prompts":
				_parse_prompt_line(stripped)
			_:
				warnings.append("line outside a known section ignored: %s" % stripped)
	height = row
	_rooms_from_labels()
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
	var in_quotes := false
	for i in s.length():
		if s[i] == "\"":
			in_quotes = not in_quotes
		elif s[i] == "#" and not in_quotes:
			return s.substr(0, i).strip_edges()
	return s.strip_edges()


func _parse_meta(line: String) -> void:
	var parts := _strip_comment(line).split("=", true, 1)
	if parts.size() != 2:
		warnings.append("bad meta line: %s" % line)
		return
	var key := parts[0].strip_edges()
	var value := parts[1].strip_edges()
	match key:
		"seed", "wall_margin":
			meta[key] = int(value)
		"wall_thickness", "wall_top", "wall_bottom", "wall_left", "wall_right":
			warnings.append("meta '%s' is obsolete: everything not floor is wall mass now (see wall_margin)" % key)
		"camera_zoom", "start_health":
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
	var lhs := parts[0].strip_edges()
	if lhs.length() == 1 and ROOM_LETTERS.contains(lhs) and tokens.size() >= 1 and not tokens[0].is_valid_int():
		# `A = Room1 camera=lockv`: names the room bracketed by letter A in the grid.
		var info := {"name": tokens[0], "camera": "center", "fill": true, "zoom": 1.0}
		for t in tokens.slice(1):
			if t == "nofill":
				info.fill = false
			elif t.begins_with("camera="):
				info.camera = t.substr(7)
			elif t.begins_with("zoom="):
				info.zoom = t.substr(5).to_float()
			else:
				warnings.append("unknown room token '%s' in: %s" % [t, line])
		_label_rooms[lhs] = info
		return
	if tokens.size() < 4:
		warnings.append("room needs `A = Name [camera=..]` or `Name = x y w h [nofill] [camera=..]`: %s" % line)
		return
	var room := {
		"name": lhs,
		"rect": Rect2i(int(tokens[0]), int(tokens[1]), int(tokens[2]), int(tokens[3])),
		"fill": true, "camera": "center", "label": "", "zoom": 1.0,
	}
	for t in tokens.slice(4):
		if t == "nofill":
			room.fill = false
		elif t == "fill":
			room.fill = true
		elif t.begins_with("camera="):
			room.camera = t.substr(7)
		elif t.begins_with("zoom="):
			room.zoom = t.substr(5).to_float()
		else:
			warnings.append("unknown room token '%s' in: %s" % [t, line])
	rooms.append(room)


func _parse_grid_row(line: String, row: int, counters: Dictionary) -> void:
	width = max(width, line.length())
	for x in line.length():
		var ch := line[x]
		var cell := Vector2i(x, row)
		if ch == " ":
			continue
		if WALL_GLYPHS.contains(ch):
			forced_walls[cell] = true
			continue
		if ROOM_LETTERS.contains(ch):
			forced_walls[cell] = true
			if not _labels.has(ch):
				_labels[ch] = []
			_labels[ch].append(cell)
			continue
		floor_cells[cell] = ch
		_add_entity_from_char(ch, cell, counters, "")


## A room letter at two opposite outer wall corners brackets the room interior.
func _rooms_from_labels() -> void:
	var letters := _labels.keys()
	letters.sort()
	for letter in letters:
		var cells: Array = _labels[letter]
		if cells.size() != 2:
			warnings.append("room label %s must appear exactly twice (found %d)" % [letter, cells.size()])
			continue
		var lo := Vector2i(mini(cells[0].x, cells[1].x), mini(cells[0].y, cells[1].y)) + Vector2i.ONE
		var hi := Vector2i(maxi(cells[0].x, cells[1].x), maxi(cells[0].y, cells[1].y)) - Vector2i.ONE
		var size := hi - lo + Vector2i.ONE
		if size.x <= 0 or size.y <= 0:
			warnings.append("room label %s brackets an empty area" % letter)
			continue
		var info: Dictionary = _label_rooms.get(letter, {"name": "Room" + letter, "camera": "center", "fill": true, "zoom": 1.0})
		rooms.append({"name": info.name, "rect": Rect2i(lo, size), "fill": info.fill, "camera": info.camera, "label": letter, "zoom": info.get("zoom", 1.0)})
	for letter in _label_rooms:
		if not _labels.has(letter):
			warnings.append("[rooms] names label %s but the grid has no %s corners" % [letter, letter])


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


## `name = key=value ...`
func _parse_type_line(line: String) -> void:
	var parts := _strip_comment(line).split("=", true, 1)
	if parts.size() != 2:
		warnings.append("bad type line: %s" % line)
		return
	var d := {}
	for t in parts[1].strip_edges().split(" ", false):
		var kv := t.split("=", true, 1)
		if kv.size() == 2:
			d[kv[0]] = kv[1]
	local_types[parts[0].strip_edges()] = d


## `Room.N = type key=value ... trigger=...`
func _parse_encounter_line(line: String, into: Array[Dictionary]) -> void:
	var parts := _strip_comment(line).split("=", true, 1)
	if parts.size() != 2:
		warnings.append("bad encounter line: %s" % line)
		return
	var lhs := parts[0].strip_edges().split(".")
	if lhs.size() != 2 or not lhs[1].is_valid_int():
		warnings.append("encounter group must be Room.N: %s" % line)
		return
	var tokens := parts[1].strip_edges().split(" ", false)
	if tokens.is_empty():
		warnings.append("encounter line needs a type: %s" % line)
		return
	var entry := {"room": lhs[0], "group": lhs[1].to_int(), "type": tokens[0], "options": {}, "trigger": "enter"}
	for t in tokens.slice(1):
		var kv := t.split("=", true, 1)
		if kv.size() != 2:
			warnings.append("bad option '%s' in: %s" % [t, line])
			continue
		if kv[0] == "trigger":
			entry.trigger = kv[1]
		else:
			entry.options[kv[0]] = kv[1]
	into.append(entry)


## `name = "text" show=<trigger> [hide=<trigger>] [arrow=x,y]`
func _parse_prompt_line(line: String) -> void:
	var parts := _strip_comment(line).split("=", true, 1)
	if parts.size() != 2:
		warnings.append("bad prompt line: %s" % line)
		return
	var m := RegEx.create_from_string("^\\s*\"([^\"]*)\"\\s*(.*)$").search(parts[1])
	if m == null:
		warnings.append("prompt text must be in double quotes: %s" % line)
		return
	var entry := {"name": parts[0].strip_edges(), "text": m.get_string(1), "show": "start", "hide": "", "arrow": null, "at": null}
	for t in m.get_string(2).split(" ", false):
		var kv := t.split("=", true, 1)
		if kv.size() != 2:
			warnings.append("bad prompt option '%s' in: %s" % [t, line])
			continue
		match kv[0]:
			"show": entry.show = kv[1]
			"hide": entry.hide = kv[1]
			"arrow":
				var xy := kv[1].split(",")
				if xy.size() >= 2:
					entry.arrow = [xy[0].to_int(), xy[1].to_int(), xy[2] if xy.size() > 2 else "down"]
			"at":
				var xy := kv[1].split(",")
				if xy.size() == 2:
					entry.at = [xy[0].to_int(), xy[1].to_int()]
			_: warnings.append("unknown prompt option '%s' in: %s" % [kv[0], line])
	prompts.append(entry)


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
