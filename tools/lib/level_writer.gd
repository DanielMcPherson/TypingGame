extends RefCounted
## Writes a LevelData back out as a canonical, human-readable .level file: a dense
## map with '.' floors, '#' walls, entity characters, and each room bracketed by
## its letter at two outer wall corners, followed by the data sections.

const LevelFile := preload("res://tools/lib/level_file.gd")

const ENTITY_CHARS := {
	"player": "P", "exit": "E", "door": "D", "doorlock": "c",
	"heart": "h", "grenade": "g", "trigger": "t",
}


static func write(level, walls: Dictionary, bounds: Rect2i, header: PackedStringArray) -> String:
	var out := PackedStringArray()
	for h in header:
		out.append(h)
	if not header.is_empty():
		out.append("")

	out.append("[meta]")
	for key in ["name", "seed", "wall_margin", "void_is_solid", "camera_zoom", "start_health", "catalog", "tileset"]:
		if key == "start_health" and is_equal_approx(float(level.meta.get(key, 100.0)), 100.0):
			continue
		if level.meta.has(key):
			out.append("%s = %s" % [key, str(level.meta[key]).to_lower() if key == "void_is_solid" else str(level.meta[key])])
	out.append("")

	# Assign letters to rooms that were declared by rectangle.
	var used := {}
	for r in level.rooms:
		if not str(r.get("label", "")).is_empty():
			used[r.label] = true
	for r in level.rooms:
		if str(r.get("label", "")).is_empty():
			for letter in LevelFile.ROOM_LETTERS:
				if not used.has(letter):
					r.label = letter
					used[letter] = true
					break
	# The map: floors, plus a one-cell '#' outline for readability. Everything that
	# is not floor is wall mass in the build, so the outline is only a drawing aid.
	var grid := {}
	for cell in level.floor_cells:
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var n: Vector2i = cell + Vector2i(dx, dy)
				if not level.is_floor(n):
					grid[n] = "#"
	for cell in level.floor_cells:
		var ch: String = level.floor_cells[cell]
		grid[cell] = ch if LevelFile.FLOOR_FEATURES.has(ch) else "."
	for e in level.entities:
		var ch: String = str(e.wave) if e.type == "spawn" else ENTITY_CHARS.get(e.type, "")
		if not ch.is_empty():
			grid[e.cell] = ch
	# Rooms bracketed by corner letters where both outer corners are wall cells;
	# rooms that abut other floor (a hallway opening straight into a room) keep
	# an explicit rectangle line instead.
	var by_rect: Array = []
	for r in level.rooms:
		var rect: Rect2i = r.rect
		var tl: Vector2i = rect.position - Vector2i.ONE
		var br: Vector2i = rect.end  # end is exclusive, i.e. the outer bottom-right wall cell
		if grid.get(tl, " ") != "#" or grid.get(br, " ") != "#":
			by_rect.append(r)
			continue
		grid[tl] = r.label
		grid[br] = r.label
		bounds = bounds.expand(tl).expand(br + Vector2i.ONE)

	out.append("[rooms]")
	out.append("# letter = Name [camera=center|follow|lockv|lockh] [nofill]: the letter marks the room's")
	out.append("# two outer wall corners in the map. Name = x y w h [..] for rooms that abut other floor.")
	# Letter rooms first (sorted by letter), then rectangle rooms, so reformatting is stable.
	var ordered: Array = level.rooms.filter(func(r): return not by_rect.has(r))
	ordered.sort_custom(func(a, b): return a.label < b.label)
	ordered.append_array(by_rect)
	for r in ordered:
		var tokens := PackedStringArray()
		if by_rect.has(r):
			var rect: Rect2i = r.rect
			tokens = PackedStringArray([r.name, "=", str(rect.position.x), str(rect.position.y), str(rect.size.x), str(rect.size.y)])
		else:
			tokens = PackedStringArray([r.label, "=", r.name])
		if r.camera != "center":
			tokens.append("camera=%s" % r.camera)
		if not is_equal_approx(float(r.get("zoom", 1.0)), 1.0):
			tokens.append("zoom=%s" % str(r.zoom))
		if not r.fill:
			tokens.append("nofill")
		out.append(" ".join(tokens))
	out.append("")

	out.append("[grid]")
	out.append("# . floor   P player  E exit  D door  c computer  h heart  g grenade  t trigger")
	out.append("# 1-9 spawn group  H/V/G hazard/vent/grate floor  A.. room corners")
	out.append("# Everything that is not floor is wall; the # outline is only a drawing aid.")
	for y in range(bounds.position.y, bounds.end.y):
		var row := ""
		for x in range(bounds.position.x, bounds.end.x):
			row += grid.get(Vector2i(x, y), " ")
		out.append(row.rstrip(" "))
	out.append("[end]")
	out.append("")

	if not level.extras.is_empty() or _has_overflow(level):
		out.append("[entities]")
		for key in level.extras:
			out.append("%s %s" % [key, " ".join(level.extras[key])])
		out.append("")
	if not level.local_types.is_empty():
		out.append("[types]")
		for name in level.local_types:
			out.append("%s = %s" % [name, _kv(level.local_types[name])])
		out.append("")
	if not level.prompts.is_empty():
		out.append("[prompts]")
		out.append("# name = \"text\" show=<trigger> [hide=<trigger>] [at=x,y] [arrow=x,y[,up|down|left|right]]")
		for pr in level.prompts:
			var line := "%s = \"%s\" show=%s" % [pr.name, pr.text, pr.show]
			if not str(pr.hide).is_empty():
				line += " hide=%s" % pr.hide
			if pr.at != null:
				line += " at=%d,%d" % [pr.at[0], pr.at[1]]
			if pr.arrow != null:
				line += " arrow=%d,%d" % [pr.arrow[0], pr.arrow[1]]
				if str(pr.arrow[2]) != "down":
					line += ",%s" % pr.arrow[2]
			out.append(line)
		out.append("")
	for section in [["spawns", level.spawns], ["streams", level.streams]]:
		if section[1].is_empty():
			continue
		out.append("[%s]" % section[0])
		for sp in section[1]:
			var line := "%s.%d = %s" % [sp.room, sp.group, sp.type]
			var opts := _kv(sp.options)
			if not opts.is_empty():
				line += " " + opts
			if section[0] == "spawns":
				line += " trigger=%s" % sp.trigger
			out.append(line)
		out.append("")
	return "\n".join(out)


static func _kv(d: Dictionary) -> String:
	var parts := PackedStringArray()
	for k in d:
		parts.append("%s=%s" % [k, d[k]])
	return " ".join(parts)


static func _has_overflow(_level) -> bool:
	return false
