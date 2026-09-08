extends RefCounted
## Derives the wall cells for a level the way the DithArt sets are meant to be
## used: everything that is not floor is wall mass. Walls fill the floor's
## bounding box expanded by `wall_margin` tiles (about half a screen, so the
## player never sees past the mass), plus any forced '#' cells.


static func derive(level) -> Dictionary:
	var walls := {}
	if level.floor_cells.is_empty():
		return walls
	var margin: int = int(level.meta.get("wall_margin", 16))
	var r := floor_bounds(level).grow(margin)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var cell := Vector2i(x, y)
			if not level.is_floor(cell):
				walls[cell] = true
	for cell in level.forced_walls:
		if not level.is_floor(cell):
			walls[cell] = true
	return walls


static func floor_bounds(level) -> Rect2i:
	var r := Rect2i()
	var first := true
	for cell in level.floor_cells:
		if first:
			r = Rect2i(cell, Vector2i.ONE)
			first = false
		else:
			r = r.expand(cell).expand(cell + Vector2i.ONE)
	return r


## Bounds of everything placed (Rect2i.expand aligns the far edge *to* a point,
## so expand to each cell's far corner as well).
static func bounds(level, walls: Dictionary) -> Rect2i:
	var r := Rect2i()
	var first := true
	for cell in walls:
		if first:
			r = Rect2i(cell, Vector2i.ONE)
			first = false
		else:
			r = r.expand(cell).expand(cell + Vector2i.ONE)
	for cell in level.floor_cells:
		r = r.expand(cell).expand(cell + Vector2i.ONE)
	return r
