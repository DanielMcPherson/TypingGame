extends RefCounted
## Tile catalog: maps wall neighbour patterns and floor groups to weighted
## DithArt atlas tiles. Loaded from tiles/catalogs/<theme>.json (see
## tools/py/mine_catalog.py for how the draft is produced).
##
## Keys are 8-char bit strings in the order NW N NE W E SW S SE, '1' = solid.
## Entries are {tile: Vector2i, w: float}.

var sheet := ""
var tile_size := 64
var columns := 8
var rows := 24
var walls := {}          # key -> Array[Dictionary]
var floors := {}         # group -> Array[Dictionary]
var shadows := {}        # key -> Array[Dictionary]
var doors := {}          # raw dictionary from JSON
var vent_wall := Vector2i(-1, -1)  # face-strip hatch tile for `v` cells, (-1,-1) if the set has none
var sign_words := {}     # WORD -> Array[Vector2i] (two tiles wide)
var sign_digits := {}    # "0".."9" -> Vector2i
var rules: Array = []    # [{name, conditions: {dir: state}, use: key}] evaluated before lookup
var wall_fallback := Vector2i.ZERO
var debug_fallback := Vector2i(3, 14)


func load_json(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("catalog: cannot open %s" % path)
		return false
	var data: Variant = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		push_error("catalog: %s is not a JSON object" % path)
		return false
	sheet = data.get("sheet", "")
	tile_size = int(data.get("tile_size", 64))
	columns = int(data.get("columns", 8))
	rows = int(data.get("rows", 24))
	for key in data.get("walls", {}):
		walls[key] = _entries(data["walls"][key])
	for group in data.get("floors", {}):
		floors[group] = _entries(data["floors"][group])
	for key in data.get("shadows", {}):
		shadows[key] = _entries(data["shadows"][key])
	doors = data.get("doors", {})
	if data.get("vent_wall") != null:
		vent_wall = _vec(data["vent_wall"])
	var sign_data: Dictionary = data.get("signs", {})
	for word in sign_data.get("words", {}):
		var tiles: Array[Vector2i] = []
		for t in sign_data["words"][word]:
			tiles.append(_vec(t))
		sign_words[word] = tiles
	for d in sign_data.get("digits", {}):
		sign_digits[d] = _vec(sign_data["digits"][d])
	for r in data.get("rules", []):
		var conds := {}
		for k in r:
			if k in ["N", "S", "E", "W", "NE", "NW", "SE", "SW"]:
				conds[k] = r[k]
		rules.append({"name": r.get("name", ""), "conditions": conds, "use": r.get("use", "")})
	wall_fallback = _vec(data.get("wall_fallback", [0, 0]))
	debug_fallback = _vec(data.get("debug_fallback", [3, 14]))
	return true


static func _vec(arr: Variant) -> Vector2i:
	return Vector2i(int(arr[0]), int(arr[1]))


static func _entries(arr: Variant) -> Array:
	var out := []
	for e in arr:
		out.append({"tile": _vec(e["tile"]), "w": float(e.get("w", 1.0))})
	return out


## Every atlas tile that has a wall role (gets collision in the TileSet).
func wall_tiles() -> Array[Vector2i]:
	var seen := {}
	for key in walls:
		for e in walls[key]:
			seen[e.tile] = true
	seen[wall_fallback] = true
	var out: Array[Vector2i] = []
	for t in seen:
		out.append(t)
	return out


## Reduce a full 8-bit key to its blob-47 canonical form: a corner bit only
## matters when both adjacent edges are solid.
static func canonical(key: String) -> String:
	var n := key[1] == "1"
	var w := key[3] == "1"
	var e := key[4] == "1"
	var s := key[6] == "1"
	var out := ""
	out += "1" if (key[0] == "1" and n and w) else "0"
	out += key[1]
	out += "1" if (key[2] == "1" and n and e) else "0"
	out += key[3]
	out += key[4]
	out += "1" if (key[5] == "1" and s and w) else "0"
	out += key[6]
	out += "1" if (key[7] == "1" and s and e) else "0"
	return out


## Rules run before pattern lookup. `states` maps direction name -> "floor",
## "wall" or "void". A condition value may be a state or "notvoid"/"solid".
## Returns the walls key to use, or "" when no rule applies.
func match_rule(states: Dictionary) -> Dictionary:
	for r in rules:
		var ok := true
		for dir in r.conditions:
			var want: String = r.conditions[dir]
			var have: String = states.get(dir, "void")
			match want:
				"notvoid":
					ok = have != "void"
				"solid":
					ok = have != "floor"
				_:
					ok = have == want
			if not ok:
				break
		if ok and walls.has(r.use):
			return {"entries": walls[r.use], "match": "rule", "key": r.use, "rule": r.name}
	return {}


## Returns {entries: Array, match: "exact"|"canonical"|"fallback", key: String}.
func lookup_wall(key: String) -> Dictionary:
	if walls.has(key):
		return {"entries": walls[key], "match": "exact", "key": key}
	var c := canonical(key)
	if walls.has(c):
		return {"entries": walls[c], "match": "canonical", "key": c}
	return {"entries": [], "match": "fallback", "key": key}


func pick(entries: Array, rng: RandomNumberGenerator) -> Vector2i:
	if entries.is_empty():
		return wall_fallback
	var total := 0.0
	for e in entries:
		total += e.w
	var r := rng.randf() * total
	for e in entries:
		r -= e.w
		if r <= 0.0:
			return e.tile
	return entries[-1].tile
