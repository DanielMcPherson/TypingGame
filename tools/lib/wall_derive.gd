extends RefCounted
## Derives the wall cells around a level's floor: every non-floor cell within
## the per-side band (wall_top cells above floor, wall_bottom below, wall_left,
## wall_right), plus forced '#' cells.


static func derive(level) -> Dictionary:
	var walls := {}
	var top: int = int(level.meta.wall_top)
	var bottom: int = int(level.meta.wall_bottom)
	var left: int = int(level.meta.wall_left)
	var right: int = int(level.meta.wall_right)
	for cell in level.floor_cells:
		for dy in range(-top, bottom + 1):
			for dx in range(-left, right + 1):
				var n: Vector2i = cell + Vector2i(dx, dy)
				if not level.is_floor(n):
					walls[n] = true
	for cell in level.forced_walls:
		walls[cell] = true
	return walls


static func bounds(level, walls: Dictionary) -> Rect2i:
	var r := Rect2i()
	var first := true
	for cell in walls:
		if first:
			r = Rect2i(cell, Vector2i.ONE)
			first = false
		else:
			r = r.expand(cell)
	for cell in level.floor_cells:
		r = r.expand(cell)
	return r
