extends RefCounted
## Classifies each wall cell by its 8-neighbour solid pattern and chooses tiles
## from the catalog with seeded, per-cell randomness. Also picks floor tiles.

const DIRS := [
	Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
	Vector2i(-1, 0), Vector2i(1, 0),
	Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1),
]
const DIR_NAMES := ["NW", "N", "NE", "W", "E", "SW", "S", "SE"]
## Wall vent tile per tileset: the four-dot hatch, a face-strip tile (wall cell directly above floor).
const VENT_TILES := {"scifi_01": Vector2i(1, 10)}

var floor_tiles := {}    # Vector2i -> atlas Vector2i
var wall_tiles := {}     # Vector2i -> atlas Vector2i
var match_kind := {}     # Vector2i -> "exact" | "canonical" | "fallback"
var wall_keys := {}      # Vector2i -> key
var unmatched := {}      # key -> {count: int, example: Vector2i}
var canonical_used := {} # key -> {count, example, used}
var counts := {"exact": 0, "canonical": 0, "fallback": 0, "rule": 0}


func run(level, walls: Dictionary, catalog, debug: bool) -> void:
	var void_solid: bool = level.meta.void_is_solid
	var seed_value: int = level.seed_value()
	for cell in walls:
		var key := ""
		var states := {}
		for i in DIRS.size():
			var n: Vector2i = cell + DIRS[i]
			var solid: bool
			if walls.has(n):
				solid = true
				states[DIR_NAMES[i]] = "wall"
			elif level.is_floor(n):
				solid = false
				states[DIR_NAMES[i]] = "floor"
			else:
				solid = void_solid
				states[DIR_NAMES[i]] = "void"
			key += "1" if solid else "0"
		var res: Dictionary = catalog.match_rule(states)
		if res.is_empty():
			res = catalog.lookup_wall(key)
		var atlas: Vector2i
		if res.entries.is_empty():
			atlas = catalog.debug_fallback if debug else catalog.wall_fallback
			if not unmatched.has(key):
				unmatched[key] = {"count": 0, "example": cell}
			unmatched[key].count += 1
		else:
			atlas = catalog.pick(res.entries, _rng(seed_value, cell))
		wall_tiles[cell] = atlas
		wall_keys[cell] = key
		match_kind[cell] = res.match
		if res.match == "canonical":
			if not canonical_used.has(key):
				canonical_used[key] = {"count": 0, "example": cell, "used": res.key}
			canonical_used[key].count += 1
		counts[res.match] += 1
	var vent_tile: Vector2i = VENT_TILES.get(String(level.meta.catalog).get_file().get_basename(), Vector2i(-1, -1))
	for cell in level.vents:
		if vent_tile.x >= 0 and walls.has(cell):
			wall_tiles[cell] = vent_tile
	for cell in level.floor_cells:
		var group: String = level.floor_group(cell)
		var entries: Array = catalog.floors.get(group, [])
		if entries.is_empty():
			entries = catalog.floors.get("plain", [])
		floor_tiles[cell] = catalog.pick(entries, _rng(seed_value, cell))


static func _rng(seed_value: int, cell: Vector2i) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%d:%d" % [seed_value, cell.x, cell.y])
	return rng


## ASCII picture of the classification: '.' floor, '#' exact, '~' canonical,
## '=' rule, '?' fallback, ' ' void.
func ascii_report(level, walls: Dictionary, bounds: Rect2i) -> String:
	var lines := PackedStringArray()
	for y in range(bounds.position.y, bounds.end.y):
		var row := ""
		for x in range(bounds.position.x, bounds.end.x):
			var cell := Vector2i(x, y)
			if level.is_floor(cell):
				var ch: String = level.floor_cells[cell]
				row += ch if ch != "." else "."
			elif walls.has(cell):
				match match_kind[cell]:
					"exact":
						row += "#"
					"canonical":
						row += "~"
					"rule":
						row += "="
					_:
						row += "?"
			else:
				row += " "
		lines.append("%4d %s" % [y, row])
	return "\n".join(lines)


func unmatched_report() -> String:
	var lines := PackedStringArray()
	if unmatched.is_empty():
		lines.append("all wall patterns matched")
	else:
		lines.append("unmatched wall patterns (key count example):")
		for key in unmatched:
			lines.append("  %s %d %s" % [key, unmatched[key].count, unmatched[key].example])
	if not canonical_used.is_empty():
		lines.append("patterns resolved by canonical reduction (key -> used, count, example):")
		for key in canonical_used:
			var c: Dictionary = canonical_used[key]
			lines.append("  %s -> %s %d %s" % [key, c.used, c.count, c.example])
	return "\n".join(lines)
