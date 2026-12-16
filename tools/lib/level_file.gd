extends RefCounted
## Parser for .level shape files. See tools/README.md for the format:
## [meta] key = value lines; [rooms] `A = Name camera=...` (label mapping) or
## `Name = x y w h` (explicit rect); [grid] ... [end] ASCII rows (row 0 at the
## top, one char per tile) where '.' is floor, '#', '+', '-', '|' are walls, and
## an uppercase letter at two opposite outer wall corners brackets a room;
## [entities], [types], [spawns], [streams], [props] (hand-placed decoration and
## `nodecor` keep-clear rectangles; rooms carry `decor=<kit>` for automatic decoration).

const FLOOR_FEATURES := {"H": "hazard", "V": "vent", "G": "grate"}
const WALL_GLYPHS := "#+-|"
## Uppercase letters usable as room labels (P E D H V G are entity/feature chars).
const ROOM_LETTERS := "ABCFIJKLMNOQRSTUWXYZ"
const ENTITY_CHARS := {
	"P": "player", "E": "exit", "D": "door", "c": "doorlock",
	"h": "heart", "g": "grenade", "a": "autoaim", "f": "flamethrower", "r": "rifle", "s": "shield", "t": "trigger", "n": "npc",
	"z": "freeze",
}
const ROOM_TOKENS := ["camera", "zoom", "decor", "density", "palette", "sign"]

var meta := {
	"name": "Level", "seed": 1, "void_is_solid": true, "wall_margin": 16, "start_health": 100.0, "music": 1,
	"camera_zoom": 1.0, "catalog": "res://tiles/catalogs/scifi_01.json",
	"tileset": "res://tiles/scifi_01_tileset.tres",
	"props_catalog": "res://props/catalogs/scifi_props.json", "kits": "res://props/kits.json",
	"features": "res://props/features.json",
	"alarm": false, "alarm_off": "panel:*",
}
var rooms: Array[Dictionary] = []      # {name, rect: Rect2i, fill, camera, label, zoom, decor, density, palette, sign}
var _labels := {}                      # letter -> Array[Vector2i] corner cells seen in the grid
var _label_rooms := {}                 # letter -> {name, camera, fill} from [rooms]
var floor_cells := {}                  # Vector2i -> char
var forced_walls := {}                 # Vector2i -> true
var vents := {}                        # Vector2i -> true: wall cells drawn with the vent tile (words pour out below)
var entities: Array[Dictionary] = []   # {type, name, cell: Vector2i, wave: int, props: Dictionary}
var extras := {}                       # non-positional [entities] lines, e.g. exit_width
var local_types := {}                  # [types]: name -> {key: value}
var spawns: Array[Dictionary] = []     # [spawns]: {room, group, type, options, trigger}
var prompts: Array[Dictionary] = []    # [prompts]: {name, text, show, hide, arrow: Vector2i|null}
var streams: Array[Dictionary] = []    # [streams]: same shape
var props: Array[Dictionary] = []      # [props]: {room, id, x, y, w, h, variant, name, flip, cell: Vector2i (absolute)}
var nodecor: Array[Dictionary] = []    # [props] nodecor lines: {room, x, y, w, h, rect: Rect2i (absolute)}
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
				_unique_names()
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
			"props":
				_parse_prop_line(stripped)
			_:
				warnings.append("line outside a known section ignored: %s" % stripped)
	height = row
	_rooms_from_labels()
	_resolve_props()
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
		"seed", "wall_margin", "music":
			meta[key] = int(value)
		"wall_thickness", "wall_top", "wall_bottom", "wall_left", "wall_right":
			warnings.append("meta '%s' is obsolete: everything not floor is wall mass now (see wall_margin)" % key)
		"camera_zoom", "start_health":
			meta[key] = float(value)
		"void_is_solid", "alarm":
			meta[key] = value.to_lower() in ["true", "1", "yes"]
		_:
			meta[key] = value


func _parse_room(line: String) -> void:
	var parts := _strip_comment(line).split("=", true, 1)
	if parts.size() != 2:
		warnings.append("bad room line: %s" % line)
		return
	var tokens := _tokens(parts[1].strip_edges())
	var lhs := parts[0].strip_edges()
	if lhs.length() == 1 and ROOM_LETTERS.contains(lhs) and tokens.size() >= 1 and not tokens[0].is_valid_int():
		# `A = Room1 camera=lockv`: names the room bracketed by letter A in the grid.
		var info := _room_defaults()
		info.name = tokens[0]
		for t in tokens.slice(1):
			if not _apply_room_token(info, t):
				warnings.append("unknown room token '%s' in: %s" % [t, line])
		_label_rooms[lhs] = info
		return
	if tokens.size() < 4:
		warnings.append("room needs `A = Name [camera=..]` or `Name = x y w h [nofill] [camera=..]`: %s" % line)
		return
	var room := _room_defaults()
	room.name = lhs
	room.rect = Rect2i(int(tokens[0]), int(tokens[1]), int(tokens[2]), int(tokens[3]))
	for t in tokens.slice(4):
		if not _apply_room_token(room, t):
			warnings.append("unknown room token '%s' in: %s" % [t, line])
	rooms.append(room)


static func _room_defaults() -> Dictionary:
	return {"name": "", "rect": Rect2i(), "fill": true, "camera": "center", "label": "", "zoom": 1.0,
		"decor": "", "density": -1.0, "palette": "", "sign": ""}


## `camera=lockv`, `zoom=1.2`, `decor=lab`, `density=0.4`, `palette=dark`, `sign="AREA 03"`, `nofill`.
static func _apply_room_token(room: Dictionary, t: String) -> bool:
	if t == "nofill":
		room.fill = false
		return true
	if t == "fill":
		room.fill = true
		return true
	var kv := t.split("=", true, 1)
	if kv.size() != 2 or not ROOM_TOKENS.has(kv[0]):
		return false
	var v := kv[1].trim_prefix("\"").trim_suffix("\"")
	match kv[0]:
		"zoom": room.zoom = v.to_float()
		"density": room.density = v.to_float()
		_: room[kv[0]] = v
	return true


## Split on spaces, keeping double-quoted runs (with their quotes) together.
static func _tokens(s: String) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	var in_q := false
	for i in s.length():
		var ch := s[i]
		if ch == "\"":
			in_q = not in_q
			cur += ch
		elif ch == " " and not in_q:
			if not cur.is_empty():
				out.append(cur)
			cur = ""
		else:
			cur += ch
	if not cur.is_empty():
		out.append(cur)
	return out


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
		if ch == "v":
			forced_walls[cell] = true
			vents[cell] = true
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
		var info: Dictionary = _label_rooms.get(letter, _room_defaults())
		var room := info.duplicate()
		if room.name.is_empty():
			room.name = "Room" + letter
		room.rect = Rect2i(lo, size)
		room.label = letter
		rooms.append(room)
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


## `c Name x y key=value` adds an entity; `ExistingName key=value ...` (e.g.
## `Doorlock message="..." name=Lockdown`) sets options on a grid entity, renaming it
## with name=; anything else is a level-wide extra (`exit_width 3`).
func _parse_entity_line(line: String, counters: Dictionary) -> void:
	var tokens := _tokens(_strip_comment(line))
	if tokens.size() < 2:
		return
	var head := tokens[0]
	var target := _entity_named(head)
	if not target.is_empty():
		for t in tokens.slice(1):
			var kv := t.split("=", true, 1)
			if kv.size() != 2:
				warnings.append("bad option '%s' in: %s" % [t, line])
				continue
			var v := kv[1].trim_prefix("\"").trim_suffix("\"")
			if kv[0] == "name":
				target.name = v.replace("/", "_")
			else:
				target.props[kv[0]] = v
		return
	if head.length() == 1 and (ENTITY_CHARS.has(head) or (head >= "1" and head <= "9")):
		if tokens.size() < 4:
			warnings.append("entity line needs char name x y: %s" % line)
			return
		var cell := Vector2i(int(tokens[2]), int(tokens[3]))
		if not is_floor(cell):
			warnings.append("entity %s at %s is not on floor" % [tokens[1], cell])
		_add_entity_from_char(head, cell, counters, tokens[1])
		entities[-1].explicit = true  # written back as a line, not a grid glyph (may share a cell)
		var props := {}
		for t in tokens.slice(4):
			var kv := t.split("=", true, 1)
			if kv.size() == 2:
				props[kv[0]] = kv[1].trim_prefix("\"").trim_suffix("\"")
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


## `Room: prop x y [w=N] [h=N] [var=NN] [name=Node] [flip]` (x,y relative to the room
## interior; -1 is the wall row/column), `prop x y ...` (absolute cells), or
## `Room: nodecor x y w h` to keep the kit scatter out of a rectangle.
func _parse_prop_line(line: String) -> void:
	var text := _strip_comment(line)
	var room := ""
	var colon := text.find(":")
	if colon > 0 and not text.substr(0, colon).contains(" "):
		room = text.substr(0, colon).strip_edges()
		text = text.substr(colon + 1).strip_edges()
	var tokens := _tokens(text)
	if tokens.size() < 3 or not tokens[1].is_valid_int() or not tokens[2].is_valid_int():
		warnings.append("prop line needs `[Room:] prop x y ...`: %s" % line)
		return
	if tokens[0] == "nodecor":
		if tokens.size() < 5:
			warnings.append("nodecor needs x y w h: %s" % line)
			return
		nodecor.append({"room": room, "x": int(tokens[1]), "y": int(tokens[2]), "w": int(tokens[3]), "h": int(tokens[4]), "rect": Rect2i()})
		return
	var entry := {"room": room, "id": tokens[0], "x": int(tokens[1]), "y": int(tokens[2]), "w": 1, "h": 1,
		"variant": "", "name": "", "flip": false, "cell": Vector2i.ZERO, "source": "hand"}
	for t in tokens.slice(3):
		if t == "flip":
			entry.flip = true
			continue
		var kv := t.split("=", true, 1)
		if kv.size() != 2:
			warnings.append("bad prop option '%s' in: %s" % [t, line])
			continue
		match kv[0]:
			"w": entry.w = int(kv[1])
			"h": entry.h = int(kv[1])
			"var": entry.variant = kv[1]
			"name": entry.name = kv[1]
			_: warnings.append("unknown prop option '%s' in: %s" % [kv[0], line])
	props.append(entry)


func room_named(name: String) -> Dictionary:
	for r in rooms:
		if r.name == name:
			return r
	return {}


## Room-relative prop and nodecor coordinates become absolute cells once rooms are known.
func _resolve_props() -> void:
	var keep: Array[Dictionary] = []
	for pr in props:
		var origin := Vector2i.ZERO
		if not pr.room.is_empty():
			var r := room_named(pr.room)
			if r.is_empty():
				warnings.append("prop %s names unknown room %s" % [pr.id, pr.room])
				continue
			origin = (r.rect as Rect2i).position
		pr.cell = origin + Vector2i(pr.x, pr.y)
		keep.append(pr)
	props = keep
	var keep_nd: Array[Dictionary] = []
	for nd in nodecor:
		var origin := Vector2i.ZERO
		if not nd.room.is_empty():
			var r := room_named(nd.room)
			if r.is_empty():
				warnings.append("nodecor names unknown room %s" % nd.room)
				continue
			origin = (r.rect as Rect2i).position
		nd.rect = Rect2i(origin + Vector2i(nd.x, nd.y), Vector2i(nd.w, nd.h))
		keep_nd.append(nd)
	nodecor = keep_nd


func _entity_named(name: String) -> Dictionary:
	for e in entities:
		if e.name == name:
			return e
	return {}


## Grid entities of a singular type share a name ("Doorlock"); with several of them
## the copies are numbered (Doorlock, Doorlock2, ...) so events can tell them apart.
func _unique_names() -> void:
	var seen := {}
	for e in entities:
		var base: String = e.name
		if seen.has(base):
			seen[base] += 1
			e.name = "%s%d" % [base, seen[base]]
		else:
			seen[base] = 1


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
