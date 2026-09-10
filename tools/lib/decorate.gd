extends RefCounted
## Room decoration: hand-placed [props] lines (single props or compound *features*
## such as a bench with equipment, a row of tanks, a lounge set) and, optionally,
## per-room decor kits that place such features tidily along the walls. Nothing is
## ever dropped in the middle of a room; obstacles are intentional arrangements.
## Deterministic: every roll is seeded from the level seed, room name, cell and slot.
##
## Placement record: {id, cell (top-left, absolute), size (footprint cells),
## variant, flip, name, room, source: "hand"|"kit", kind, run_len, slot}

const PropCatalog := preload("res://tools/lib/prop_catalog.gd")

const DEFAULT_RATES := {"corner": 0.6, "wall_n": 0.7, "wall_side": 0.4, "wall_s": 0.2, "floor": 0.0, "wall_decal": 0.0}
const WALL_SLOTS := ["wall_n", "wall_side", "wall_s"]
const FEATURE_GAP := 2  # free cells between features along a wall
const DIRS4 := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

var warnings: PackedStringArray = []
var errors: PackedStringArray = []
var placements: Array[Dictionary] = []
var signs: Array[Dictionary] = []  # {room, cell (top-left), word, digits}
var _kits := {}
var _features := {}
var _rates := DEFAULT_RATES.duplicate()
var _solid: Dictionary = {}      # cell -> placement (footprint cells of solids)
var _decal: Dictionary = {}      # cell -> true (decal footprints, so decals do not stack)
var _blocked: Dictionary = {}    # cell -> true (entity keep-clear, nodecor, door approaches)


func load_kits(path: String) -> bool:
	var data = _json(path)
	if data == null:
		warnings.append("no kits file %s; rooms with decor= get nothing" % path)
		return false
	_kits = data.get("kits", {})
	for k in data.get("defaults", {}).get("rates", {}):
		_rates[k] = float(data.defaults.rates[k])
	return true


func load_features(path: String) -> bool:
	var data = _json(path)
	if data == null:
		warnings.append("no features file %s" % path)
		return false
	_features = data.get("features", {})
	return true


static func _json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var data = JSON.parse_string(f.get_as_text())
	return data if typeof(data) == TYPE_DICTIONARY else null


func run(level, walls: Dictionary, catalog) -> void:
	_build_blocked(level)
	# Hand placements first: they reserve their cells; signs then take a free corner.
	for pr in level.props:
		var room: Dictionary = level.room_named(pr.room) if not pr.room.is_empty() else {}
		var palette: String = _palette_for(room)
		var id: String = PropCatalog.resolve_palette(pr.id, palette)
		var n: int = maxi(maxi(pr.w, pr.h), 1)
		if _features.has(pr.id) or _features.has(id):
			var rng := _rng(level, room, pr.cell, "hand")
			var fname: String = pr.id if _features.has(pr.id) else id
			if _place_feature(level, fname, pr.cell, n, palette, pr.room, "hand", rng, catalog, true) == 0:
				warnings.append("feature %s at %s could not be placed (walls, entities or other props in the way)" % [pr.id, pr.cell])
			continue
		if not catalog.has(id):
			warnings.append("prop '%s' (%s) is not in the catalog or features; skipped" % [pr.id, id])
			continue
		var rec := _record(id, pr.cell, catalog, pr.variant, pr.flip, pr.name, pr.room, "hand", "hand")
		if catalog.is_run(id):
			rec.run_len = n
			rec.size = Vector2i(n, 1) if catalog.run_axis(id) == "h" else Vector2i(1, n)
		if not _place(level, rec, true):
			warnings.append("prop %s at %s overlaps a wall, an entity or another prop; skipped" % [id, pr.cell])
	_place_signs(level)
	# Kits.
	for room in level.rooms:
		var kit_name: String = str(room.get("decor", ""))
		if kit_name.is_empty():
			continue
		if not _kits.has(kit_name):
			warnings.append("room %s asks for unknown decor kit '%s'" % [room.name, kit_name])
			continue
		_scatter(level, room, _kits[kit_name], catalog)
	var unreachable := _unreachable(level)
	if not unreachable.is_empty():
		errors.append("props block the way to: %s" % ", ".join(unreachable))


func solid_cells() -> Dictionary:
	return _solid


# ---------------------------------------------------------------- keep-clear

func _build_blocked(level) -> void:
	for e in level.entities:
		var radius_x := 2 if e.type in ["spawn", "player", "victim"] else 1
		for dy in range(-1, 2):
			for dx in range(-radius_x, radius_x + 1):
				_blocked[e.cell + Vector2i(dx, dy)] = true
		if e.type == "door":
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					_blocked[e.cell + Vector2i(dx, dy)] = true
	for nd in level.nodecor:
		var r: Rect2i = nd.rect
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				_blocked[Vector2i(x, y)] = true


## `sign="AREA 03"`: a 2x2 floor sign (word tiles over digit tiles) against the room's
## top or bottom wall, corners preferred, wherever furniture and entities leave room.
func _place_signs(level) -> void:
	for room in level.rooms:
		var text: String = str(room.get("sign", "")).strip_edges()
		if text.is_empty():
			continue
		var parts := text.split(" ", false)
		var word := parts[0].to_upper()
		var digits := parts[1] if parts.size() > 1 else ""
		var rect: Rect2i = room.rect
		# Corners first, then anywhere along the top wall, then the bottom wall.
		var candidates: Array[Vector2i] = [rect.position + Vector2i(1, 0), Vector2i(rect.end.x - 3, rect.position.y),
			Vector2i(rect.position.x + 1, rect.end.y - 2), rect.end - Vector2i(3, 2)]
		for x in range(rect.position.x, rect.end.x - 1):
			candidates.append(Vector2i(x, rect.position.y))
		for x in range(rect.position.x, rect.end.x - 1):
			candidates.append(Vector2i(x, rect.end.y - 2))
		var placed := false
		for c in candidates:
			var ok := true
			for dy in 2:
				for dx in 2:
					var cell: Vector2i = c + Vector2i(dx, dy)
					if not level.is_floor(cell) or _blocked.has(cell) or _decal.has(cell) or _solid.has(cell):
						ok = false
			if ok:
				for dy in 2:
					for dx in 2:
						_decal[c + Vector2i(dx, dy)] = true
						_blocked[c + Vector2i(dx, dy)] = true
				signs.append({"room": room.name, "cell": c, "word": word, "digits": digits})
				placed = true
				break
		if not placed:
			warnings.append("room %s: no free corner for sign \"%s\"" % [room.name, text])


# ---------------------------------------------------------------- placement

func _record(id: String, cell: Vector2i, catalog, variant: String, flip: bool, name: String, room: String, source: String, slot: String) -> Dictionary:
	return {"id": id, "cell": cell, "size": catalog.footprint(id), "variant": variant, "flip": flip,
		"name": name, "room": room, "source": source, "kind": catalog.kind(id), "run_len": 1, "slot": slot}


func _cells_of(rec: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var size: Vector2i = rec.size
	for dy in size.y:
		for dx in size.x:
			out.append(rec.cell + Vector2i(dx, dy))
	return out


## True when every footprint cell is legal for this record's kind. Hand placements
## may sit inside keep-clear rings but never on an entity cell.
func _fits(level, rec: Dictionary, hand: bool) -> bool:
	for c in _cells_of(rec):
		if rec.kind == "wall":
			if level.is_floor(c) or _decal.has(c):
				return false
			continue
		if not level.is_floor(c):
			return false
		if rec.kind == "solid":
			if _solid.has(c) or (_blocked.has(c) and not hand):
				return false
			if hand and _entity_at(level, c):
				return false
		elif rec.kind == "decal":
			if rec.slot == "surface":
				if not _solid.has(c) or _decal.has(c):
					return false
			elif _solid.has(c) or _decal.has(c) or (_blocked.has(c) and not hand):
				return false
	return true


func _entity_at(level, c: Vector2i) -> bool:
	for e in level.entities:
		if e.cell == c:
			return true
	return false


func _place(level, rec: Dictionary, hand: bool) -> bool:
	if not _fits(level, rec, hand):
		return false
	for c in _cells_of(rec):
		if rec.kind == "solid":
			_solid[c] = rec
		else:
			_decal[c] = true
	placements.append(rec)
	return true


## Expand a feature at `cell` with run length n. Returns the number of records placed.
## The whole feature is checked first so a partial arrangement is never left behind.
func _place_feature(level, fname: String, cell: Vector2i, n: int, palette: String, room: String, source: String, rng: RandomNumberGenerator, catalog, hand: bool) -> int:
	var f: Dictionary = _features[fname]
	var axis: String = str(f.get("axis", "h"))
	var step := Vector2i.RIGHT if axis == "h" else Vector2i.DOWN
	n = maxi(n, int(f.get("min_w", 1)))
	var recs: Array[Dictionary] = []
	var surface: Array[Dictionary] = []
	var slot := "feature"
	if f.has("fixed"):
		for piece in f.fixed:
			var id: String = PropCatalog.resolve_palette(String(piece[0]), palette)
			if not catalog.has(id):
				warnings.append("feature %s uses unknown prop %s" % [fname, id])
				return 0
			recs.append(_record(id, cell + Vector2i(int(piece[2]), int(piece[3])), catalog, String(piece[1]), false, "", room, source, slot))
	elif f.has("stack"):
		for i in n:
			for j in f.stack.size():
				var piece: Array = f.stack[j]
				var id: String = PropCatalog.resolve_palette(String(piece[0]), palette)
				if not catalog.has(id):
					warnings.append("feature %s uses unknown prop %s" % [fname, id])
					return 0
				var variant := String(piece[1])
				if variant.is_empty():
					var vs: Array = catalog.variants(id)
					variant = String(vs[(i + rng.randi() % vs.size()) % vs.size()]) if vs.size() > 1 else ""
				recs.append(_record(id, cell + step * i + Vector2i.DOWN * j, catalog, variant, false, "", room, source, slot))
	elif f.has("run_pool"):
		var pool: Array = f.run_pool
		var start_v := rng.randi()
		for i in n:
			var id: String = PropCatalog.resolve_palette(String(pool[(start_v + i) % pool.size()]), palette)
			if not catalog.has(id):
				warnings.append("feature %s uses unknown prop %s" % [fname, id])
				return 0
			var vs: Array = catalog.variants(id)
			var variant := String(vs[(start_v + i) % vs.size()]) if vs.size() > 1 else ""
			recs.append(_record(id, cell + step * i, catalog, variant, false, "", room, source, slot))
	elif f.has("run"):
		var run_id: String = PropCatalog.resolve_palette(String(f.run), palette)
		if not catalog.has(run_id) or not catalog.is_run(run_id):
			warnings.append("feature %s: %s is not a run prop" % [fname, run_id])
			return 0
		var first := 0
		var last := n
		if f.has("start"):
			var sid: String = PropCatalog.resolve_palette(String(f.start[0]), palette)
			recs.append(_record(sid, cell, catalog, String(f.start[1]), false, "", room, source, slot))
			first = 1
		if f.has("end"):
			var eid: String = PropCatalog.resolve_palette(String(f.end[0]), palette)
			recs.append(_record(eid, cell + step * (n - 1), catalog, String(f.end[1]), false, "", room, source, slot))
			last = n - 1
		if last - first >= 1:
			var rec := _record(run_id, cell + step * first, catalog, "", false, "", room, source, slot)
			rec.run_len = last - first
			rec.size = Vector2i(rec.run_len, 1) if axis == "h" else Vector2i(1, rec.run_len)
			recs.append(rec)
		if f.has("surface"):
			var every := maxi(int(f.get("surface_every", 1)), 1)
			var items: Array = f.surface
			for i in range(first, last, every):
				var sid: String = PropCatalog.resolve_palette(String(items[(i / every) % items.size()]), palette)
				if catalog.has(sid):
					surface.append(_record(sid, cell + step * i, catalog, "", false, "", room, source, "surface"))
	else:
		warnings.append("feature %s has no form (fixed/stack/run_pool/run)" % fname)
		return 0
	# All or nothing.
	var claimed := {}
	for rec in recs:
		if not _fits(level, rec, hand):
			return 0
		for c in _cells_of(rec):
			if claimed.has(c):
				return 0
			claimed[c] = true
	for rec in recs:
		_place(level, rec, hand)
	for s in surface:
		_place(level, s, hand)
	return recs.size()


# ---------------------------------------------------------------- kits

func _palette_for(room: Dictionary) -> String:
	if room.is_empty():
		return "dark"
	var p: String = str(room.get("palette", ""))
	if not p.is_empty():
		return p
	var kit: Dictionary = _kits.get(str(room.get("decor", "")), {})
	return str(kit.get("palette", "dark"))


func _rng(level, room: Dictionary, cell: Vector2i, slot: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%s:%d:%d:%s" % [level.seed_value(), str(room.get("name", "")), cell.x, cell.y, slot])
	return rng


func _pick_weighted(entries: Array, rng: RandomNumberGenerator) -> Array:
	var total := 0.0
	for e in entries:
		total += float(e[1])
	var roll := rng.randf() * total
	for e in entries:
		roll -= float(e[1])
		if roll <= 0.0:
			return e
	return entries[-1]


## Kits place features along walls with gaps between them, plus single props in
## corners. Floor and wall decals only where the kit lists them (damaged levels
## later); early levels stay clean.
func _scatter(level, room: Dictionary, kit: Dictionary, catalog) -> void:
	var rect: Rect2i = room.rect
	var density: float = float(room.get("density", -1.0))
	if density < 0.0:
		density = float(kit.get("density", 0.5))
	var palette := _palette_for(room)
	var rates: Dictionary = kit.get("rates", {})
	var corner_entries: Array = kit.get("corner", [])
	if not corner_entries.is_empty():
		var rate: float = density * float(rates.get("corner", _rates.corner))
		for cell in _corner_cells(level, rect):
			var rng := _rng(level, room, cell, "corner")
			if rng.randf() >= rate:
				continue
			var entry: Array = _pick_weighted(corner_entries, rng)
			var id: String = PropCatalog.resolve_palette(String(entry[0]), palette)
			var opts: Dictionary = entry[2] if entry.size() > 2 else {}
			if _features.has(id):
				var w := int(opts.get("w", 2))
				_place_feature(level, id, _anchor_corner(cell, _feature_size(id, w), rect), w, palette, room.name, "kit", rng, catalog, false)
				continue
			if not catalog.has(id) or catalog.get_def(id).get("pickup_like", false):
				continue
			var rec := _record(id, cell, catalog, _variant_for(catalog, id, cell, rect, opts, rng), false, "", room.name, "kit", "corner")
			rec.cell = _anchor_corner(cell, rec.size, rect)
			_place(level, rec, false)
	for slot in WALL_SLOTS:
		var entries: Array = kit.get(slot, [])
		if entries.is_empty():
			continue
		var rate: float = density * float(rates.get(slot, _rates.get(slot, 0.3)))
		for line in _wall_lines(level, rect, slot):
			var cells: Array = line.cells
			var i := 0
			while i < cells.size():
				var cell: Vector2i = cells[i]
				var rng := _rng(level, room, cell, slot)
				if rng.randf() >= rate:
					i += 1
					continue
				var entry: Array = _pick_weighted(entries, rng)
				var fname: String = PropCatalog.resolve_palette(String(entry[0]), palette)
				var opts: Dictionary = entry[2] if entry.size() > 2 else {}
				var wopt = opts.get("w", 3)
				var wmin: int = int(wopt[0]) if typeof(wopt) == TYPE_ARRAY else int(wopt)
				var wmax: int = int(wopt[1]) if typeof(wopt) == TYPE_ARRAY else wmin
				var want := wmin + (rng.randi() % (wmax - wmin + 1) if wmax > wmin else 0)
				var avail := 0
				while i + avail < cells.size() and cells[i + avail] == cell + line.step * avail:
					avail += 1
				var n := mini(want, avail)
				var placed := 0
				if _features.has(fname):
					if n >= int(_features[fname].get("min_w", 1)):
						placed = _place_feature(level, fname, cell, n, palette, room.name, "kit", rng, catalog, false)
				elif catalog.has(fname) and not catalog.get_def(fname).get("pickup_like", false):
					var rec := _record(fname, cell, catalog, _variant_for(catalog, fname, cell, rect, opts, rng), false, "", room.name, "kit", slot)
					if _place(level, rec, false):
						placed = 1
						n = maxi(rec.size.x if line.step.x != 0 else rec.size.y, 1)
				i += (n + FEATURE_GAP) if placed > 0 else 1
	var floor_entries: Array = kit.get("floor", [])
	if not floor_entries.is_empty():
		var rate: float = density * float(rates.get("floor", _rates.floor))
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var cell := Vector2i(x, y)
				if not level.is_floor(cell):
					continue
				var rng := _rng(level, room, cell, "floor")
				if rng.randf() >= rate:
					continue
				var entry: Array = _pick_weighted(floor_entries, rng)
				var id: String = PropCatalog.resolve_palette(String(entry[0]), palette)
				if catalog.has(id) and not catalog.get_def(id).get("pickup_like", false):
					_place(level, _record(id, cell, catalog, "", false, "", room.name, "kit", "floor"), false)
	var wall_entries: Array = kit.get("wall_decal", [])
	if not wall_entries.is_empty():
		var rate: float = density * float(rates.get("wall_decal", _rates.wall_decal))
		for x in range(rect.position.x, rect.end.x):
			var cell := Vector2i(x, rect.position.y - 1)
			if level.is_floor(cell) or not level.is_floor(cell + Vector2i.DOWN):
				continue
			var rng := _rng(level, room, cell, "wall_decal")
			if rng.randf() >= rate:
				continue
			var entry: Array = _pick_weighted(wall_entries, rng)
			var id: String = PropCatalog.resolve_palette(String(entry[0]), palette)
			if catalog.has(id):
				_place(level, _record(id, cell, catalog, "", false, "", room.name, "kit", "wall_decal"), false)


func _feature_size(fname: String, n: int) -> Vector2i:
	var f: Dictionary = _features[fname]
	if f.has("fixed"):
		var w := 1
		var h := 1
		for piece in f.fixed:
			w = maxi(w, int(piece[2]) + 1)
			h = maxi(h, int(piece[3]) + 1)
		return Vector2i(w, h)
	var n2 := maxi(n, int(f.get("min_w", 1)))
	var depth: int = f.stack.size() if f.has("stack") else 1
	return Vector2i(n2, depth) if str(f.get("axis", "h")) == "h" else Vector2i(1, n2)


## Side-aware variant: opts like {"left": "L", "right": "R"} pick variants whose key
## starts with that prefix for the wall the cell touches; {"var": "N"} fixes one.
func _variant_for(catalog, id: String, cell: Vector2i, rect: Rect2i, opts: Dictionary, rng: RandomNumberGenerator) -> String:
	if opts.has("var"):
		return String(opts.var)
	var side := ""
	if cell.x == rect.position.x:
		side = "left"
	elif cell.x == rect.end.x - 1:
		side = "right"
	elif cell.y == rect.position.y:
		side = "top"
	elif cell.y == rect.end.y - 1:
		side = "bottom"
	if not side.is_empty() and opts.has(side):
		var cands: Array = catalog.variants_with_prefix(id, String(opts[side]))
		if not cands.is_empty():
			return String(cands[rng.randi() % cands.size()])
	return ""


func _anchor_corner(cell: Vector2i, size: Vector2i, rect: Rect2i) -> Vector2i:
	var c := cell
	if cell.x == rect.end.x - 1:
		c.x = cell.x - size.x + 1
	if cell.y == rect.end.y - 1:
		c.y = cell.y - size.y + 1
	return c


func _corner_cells(level, rect: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var openings := _openings(level, rect)
	var x0 := rect.position.x
	var x1 := rect.end.x - 1
	var y0 := rect.position.y
	var y1 := rect.end.y - 1
	for c in [Vector2i(x0, y0), Vector2i(x1, y0), Vector2i(x0, y1), Vector2i(x1, y1)]:
		var wall_x: bool = not level.is_floor(c + (Vector2i.LEFT if c.x == x0 else Vector2i.RIGHT))
		var wall_y: bool = not level.is_floor(c + (Vector2i.UP if c.y == y0 else Vector2i.DOWN))
		if wall_x and wall_y and level.is_floor(c) and not _near_opening(c, openings) and not _blocked.has(c):
			out.append(c)
	return out


## Runs of free wall-hugging cells for a slot, each as {cells, step}. Cells next to
## an opening (doorway, corridor mouth), blocked or already used are excluded, which
## splits a wall into several lines.
func _wall_lines(level, rect: Rect2i, slot: String) -> Array[Dictionary]:
	var openings := _openings(level, rect)
	var x0 := rect.position.x
	var x1 := rect.end.x - 1
	var y0 := rect.position.y
	var y1 := rect.end.y - 1
	var sequences: Array = []
	match slot:
		"wall_n":
			sequences.append({"cells": range(x0 + 1, x1).map(func(x): return Vector2i(x, y0)), "step": Vector2i.RIGHT, "outward": Vector2i.UP})
		"wall_s":
			sequences.append({"cells": range(x0 + 1, x1).map(func(x): return Vector2i(x, y1)), "step": Vector2i.RIGHT, "outward": Vector2i.DOWN})
		"wall_side":
			sequences.append({"cells": range(y0 + 1, y1).map(func(y): return Vector2i(x0, y)), "step": Vector2i.DOWN, "outward": Vector2i.LEFT})
			sequences.append({"cells": range(y0 + 1, y1).map(func(y): return Vector2i(x1, y)), "step": Vector2i.DOWN, "outward": Vector2i.RIGHT})
	var out: Array[Dictionary] = []
	for seq in sequences:
		var line: Array = []
		for c in seq.cells:
			var ok: bool = level.is_floor(c) and not level.is_floor(c + seq.outward) and not _near_opening(c, openings) and not _blocked.has(c) and not _solid.has(c)
			if ok:
				line.append(c)
			elif not line.is_empty():
				out.append({"cells": line, "step": seq.step})
				line = []
		if not line.is_empty():
			out.append({"cells": line, "step": seq.step})
	return out


## Floor cells in the one-cell ring around the room interior: doorways and corridor mouths.
func _openings(level, rect: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var ring := rect.grow(1)
	for y in range(ring.position.y, ring.end.y):
		for x in range(ring.position.x, ring.end.x):
			var c := Vector2i(x, y)
			if not rect.has_point(c) and level.is_floor(c):
				out.append(c)
	return out


func _near_opening(c: Vector2i, openings: Array[Vector2i]) -> bool:
	for o in openings:
		if absi(o.x - c.x) <= 1 and absi(o.y - c.y) <= 1:
			return true
	return false


# ---------------------------------------------------------------- reachability

func _unreachable(level) -> PackedStringArray:
	var players: Array = level.entities_of("player")
	if players.is_empty():
		return PackedStringArray()
	var start: Vector2i = players[0].cell
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d in DIRS4:
			var n: Vector2i = c + d
			if seen.has(n) or not level.is_floor(n) or _solid.has(n):
				continue
			seen[n] = true
			queue.append(n)
	var out := PackedStringArray()
	for e in level.entities:
		if not seen.has(e.cell):
			out.append("%s@%s" % [e.name, e.cell])
	return out
