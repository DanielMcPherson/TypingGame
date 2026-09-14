class_name FlowField
extends Node
## Grid flow field toward the player and every living crewmate (words chase whoever
## is nearest by path) for word navigation. Cheap enough for
## hundreds of words: one breadth-first search over the level's floor cells
## whenever the player changes cell (or every `refresh_interval`), then each word
## samples a smoothed direction at its position. Words with a clear straight line
## to the player ignore the field and chase directly, so open rooms feel as before.
##
## Walkable = floor cells minus closed doors minus solid props. Words are as wide as
## their text but less than a cell tall, so each cell has a *horizontal clearance*
## (free cells to the nearest wall on its left and right) and there is one distance
## field per width class: a word only routes through cells it fits in, centred, and
## never cuts a corner. Words too wide for an opening do not use it. The field's goal
## is every cell from which the body would touch the player, so a wide word can still
## reach a player standing against a wall. Created by the level script at runtime; movers find it through the
## "flow_field" group.

const CELL := 64.0
const DIRS4 := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const DIRS8 := [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]

@export var refresh_interval := 0.2

const MAX_CLASS := 3   # width classes 0..3: bodies up to 1, 3, 5 and 7 cells wide

var walkable := {}     # Vector2i -> true
var clearance := {}    # Vector2i -> int: free cells on each side of this cell before the nearest blocked cell
var dist_by_class: Array[Dictionary] = [{}, {}, {}, {}]  # per class: Vector2i -> BFS steps to the nearest player/crewmate (for words)
## Per class: true when its goals are the nearest cells the body fits in rather than
## cells touching the attractor (the attractor stands where the body cannot fit); a
## word at such a goal waits there.
var fallback_goals: Array[bool] = [false, false, false, false]
var player_dist: Dictionary = {}                     # Vector2i -> BFS steps to the player only (for crewmates following)
var _attractors: Array[Vector2i] = []   # cells of the player and living NPCs the field flows toward
var _clock := 0.0
var _doors: Array[Node] = []


static func find(from: Node) -> FlowField:
	return from.get_tree().get_first_node_in_group("flow_field") as FlowField


## Unit direction a chaser at `from` should take toward `to`: straight when the
## line is clear, along the field otherwise. At a goal cell the last stretch is
## straight; with no route at all (the target is somewhere this body cannot fit) the
## chaser holds still where it is rather than pushing into a wall. No field: straight.
static func steer(from_node: Node, from: Vector2, to: Vector2, width := 64.0) -> Vector2:
	var field := find(from_node)
	var straight := (to - from).normalized()
	if field == null or field.has_line_of_sight(from, to, width):
		return straight
	var d := field.direction_at(from, width)
	if d != Vector2.ZERO:
		return d
	return straight if field.at_goal(from, width) else Vector2.ZERO


## Unit direction for a crewmate at `from` following the player at `to`: straight when
## its body has a clear line, else along the player-only field (the shared prey field
## would put the crewmate itself at distance zero and give it nothing to follow).
static func steer_to_player(from_node: Node, from: Vector2, to: Vector2, width := 40.0) -> Vector2:
	var field := find(from_node)
	var straight := (to - from).normalized()
	if field == null or field.has_line_of_sight(from, to, width):
		return straight
	var d := field.direction_in(field.player_dist, from, true)
	return d if d != Vector2.ZERO else straight


## Who a word chases: whoever is shooting it (the body owning the shooter that has
## claimed it), else the nearest player or living crewmate.
static func prey_for(word: Node) -> Node2D:
	var shooter: Node = word.get("claimed_by")
	if shooter != null and is_instance_valid(shooter):
		var n: Node = shooter
		while n != null:
			if n is Node2D and (n.is_in_group("player") or (n.is_in_group("npc") and n.get("alive") != false)):
				return n
			n = n.get_parent()
	return nearest_prey(word, word.global_position)


## The player or living crewmate nearest to `pos`: what a chasing word goes for.
static func nearest_prey(from_node: Node, pos: Vector2) -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for n in prey(from_node):
		var d := pos.distance_to(n.global_position)
		if d < best_d:
			best_d = d
			best = n
	return best


static func prey(from_node: Node) -> Array[Node2D]:
	var out: Array[Node2D] = []
	var tree := from_node.get_tree()
	if tree == null:
		return out
	for p in tree.get_nodes_in_group("player"):
		if p is Node2D:
			out.append(p)
	for n in tree.get_nodes_in_group("npc"):
		if n is Node2D and n.get("alive") != false:
			out.append(n)
	return out


## Width class for a body: 0 fits one cell, 1 needs three (a corridor), 2 five, 3 seven.
static func class_for(width: float) -> int:
	return clampi(ceili((width - CELL) / (2.0 * CELL)), 0, MAX_CLASS)


func _ready() -> void:
	add_to_group("flow_field")
	call_deferred("rebuild_walkable")


static func cell_of(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / CELL), floori(pos.y / CELL))


## Floor cells minus closed doors and solid props. Called once the level is built
## and again whenever a door opens or closes.
func rebuild_walkable() -> void:
	walkable.clear()
	var level := get_parent()
	var floors := level.get_node_or_null("Floors") as TileMapLayer
	if floors == null:
		return
	for c in floors.get_used_cells():
		walkable[c] = true
	var solids := level.get_node_or_null("Props/Solids")
	if solids:
		for body in solids.get_children():
			var cs := body.get_node_or_null("CollisionShape2D") as CollisionShape2D
			if cs == null:
				continue
			var pos: Vector2 = (body as Node2D).global_position
			var lo: Vector2i
			var hi: Vector2i
			if cs.shape is RectangleShape2D:
				var half: Vector2 = (cs.shape as RectangleShape2D).size * 0.5
				lo = cell_of(pos - half + Vector2.ONE * 4.0)
				hi = cell_of(pos + half - Vector2.ONE * 4.0)
			elif cs.shape is ConvexPolygonShape2D:
				# Block every cell the outline reaches into (its bounding box).
				var pts: PackedVector2Array = (cs.shape as ConvexPolygonShape2D).points
				if pts.is_empty():
					continue
				var r := Rect2(pts[0], Vector2.ZERO)
				for q in pts:
					r = r.expand(q)
				lo = cell_of(pos + r.position + Vector2.ONE * 4.0)
				hi = cell_of(pos + r.end - Vector2.ONE * 4.0)
			else:
				continue
			for y in range(lo.y, hi.y + 1):
				for x in range(lo.x, hi.x + 1):
					walkable.erase(Vector2i(x, y))
	var doors := level.get_node_or_null("Doors")
	if doors:
		for d in doors.get_children():
			if d.get("width_tiles") == null:
				continue
			if not _doors.has(d):
				_doors.append(d)
				if d.has_signal("opened"):
					d.opened.connect(rebuild_walkable)
				if d.has_signal("closed"):
					d.closed.connect(rebuild_walkable)
			if d.get("is_open"):
				continue
			for c in _door_cells(d):
				walkable.erase(c)
	_compute_clearance()
	_attractors = []  # force a recompute


## Free cells to the left and to the right of a cell (the smaller of the two), capped
## at MAX_CLASS. A body of class k centred on a cell needs clearance >= k there; its
## height is under a cell, so nothing above or below matters.
func _compute_clearance() -> void:
	clearance.clear()
	for c in walkable:
		var k := 0
		while k < MAX_CLASS and walkable.has(c + Vector2i(k + 1, 0)) and walkable.has(c - Vector2i(k + 1, 0)):
			k += 1
		clearance[c] = k


func _door_cells(door: Node2D) -> Array[Vector2i]:
	var n: int = door.get("width_tiles")
	var horizontal: bool = door.get("orientation") == 0
	var along := Vector2(CELL, 0) if horizontal else Vector2(0, CELL)
	var start: Vector2 = door.global_position - along * (n - 1) * 0.5
	var out: Array[Vector2i] = []
	for i in n:
		out.append(cell_of(start + along * i))
	return out


func _physics_process(delta: float) -> void:
	_clock -= delta
	if walkable.is_empty():
		return
	var cells: Array[Vector2i] = []
	for n in prey(self):
		var c := cell_of(n.global_position)
		if not cells.has(c):
			cells.append(c)
	if cells.is_empty():
		return
	if cells != _attractors or _clock <= 0.0:
		_attractors = cells
		_clock = refresh_interval
		_compute(cells)
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player:
			player_dist = _bfs(_touch_seeds([cell_of(player.global_position)], 0), 0)


## Breadth-first distances from every attractor cell (player and crewmates) at once,
## one field per width class: class k only expands through cells with clearance >= k.
## Every cell on the attractor's row from which a body of that class touches it and
## fits is a goal, so words come as close as they fit even when the
## attractor stands against a wall. A word following the field therefore reaches
## whoever is nearest by path.
## When no cell touching the attractor fits a class (the player is in a corridor
## narrower than the word), the field instead ranks every cell the body fits in by
## its walking distance to the attractor, so each wide word descends to the closest
## fitting spot it can reach (the mouth of the corridor) and waits there instead of
## pressing into a wall.
func _compute(starts: Array[Vector2i]) -> void:
	for k in range(MAX_CLASS + 1):
		var seeds := _touch_seeds(starts, k)
		fallback_goals[k] = false
		if seeds.is_empty() and k > 0:
			dist_by_class[k] = _fallback_field(k)
			fallback_goals[k] = true
		else:
			dist_by_class[k] = _bfs(seeds, k)


## Cells on each start's row from which a body of class k overlaps the start cell and
## fits (a word is under a cell tall, so a row above or below does not touch). The
## start cell itself counts only if the body fits there, or the field would pull a
## wide word into a cell it wedges in.
func _touch_seeds(starts: Array[Vector2i], k: int) -> Array[Vector2i]:
	var seeds: Array[Vector2i] = []
	for start in starts:
		var s := start
		if not walkable.has(s):
			for d in DIRS8:
				if walkable.has(s + d):
					s = s + d
					break
		for dx in range(-k, k + 1):
			var g := s + Vector2i(dx, 0)
			if walkable.has(g) and int(clearance.get(g, 0)) >= k and not seeds.has(g):
				seeds.append(g)
	return seeds


## Distance field for class k when nothing near the attractor fits it: every fitting
## cell starts at its class-0 walking distance to the attractor (computed first in
## _compute) and the values spread outward through fitting cells (a bucketed Dijkstra
## with unit steps). Following it downhill leads to the nearest reachable fitting cell.
func _fallback_field(k: int) -> Dictionary:
	var base: Dictionary = dist_by_class[0]
	var dist := {}
	var buckets := {}
	var max_d := 0
	for c in base:
		if int(clearance.get(c, 0)) >= k:
			var d: int = base[c]
			dist[c] = d
			if not buckets.has(d):
				buckets[d] = []
			buckets[d].append(c)
			max_d = maxi(max_d, d)
	var d := 0
	while d <= max_d:
		for c in buckets.get(d, []):
			if int(dist[c]) != d:
				continue
			for dir in DIRS4:
				var n: Vector2i = c + dir
				if walkable.has(n) and int(clearance.get(n, 0)) >= k and int(dist.get(n, 1 << 30)) > d + 1:
					dist[n] = d + 1
					if not buckets.has(d + 1):
						buckets[d + 1] = []
					buckets[d + 1].append(n)
					max_d = maxi(max_d, d + 1)
		d += 1
	return dist


## True when `pos` is a goal cell of its class where the body touches the attractor
## (never at a fallback goal, where the word is waiting).
func at_goal(pos: Vector2, width := 64.0) -> bool:
	var k := class_for(width)
	return not fallback_goals[k] and int(dist_by_class[k].get(cell_of(pos), -1)) == 0


## BFS steps from the given seed cells over walkable cells with clearance >= k.
func _bfs(seeds: Array[Vector2i], k: int) -> Dictionary:
	var dist := {}
	var queue: Array[Vector2i] = []
	for s in seeds:
		dist[s] = 0
		queue.append(s)
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		var dc: int = dist[c]
		for d in DIRS4:
			var n: Vector2i = c + d
			if walkable.has(n) and not dist.has(n) and int(clearance.get(n, 0)) >= k:
				dist[n] = dc + 1
				queue.append(n)
	return dist


## Direction a word of `width` at `pos` should move: toward the centre of the best
## downhill neighbour of its cell in its width class. Class 0 may move diagonally
## (never cutting a corner); wider bodies move orthogonally, centre to centre, so
## they stay clear of walls. A word standing where it does not fit heads for the
## nearest cell it does.
func direction_at(pos: Vector2, width := 64.0) -> Vector2:
	var k := class_for(width)
	var d := direction_in(dist_by_class[k], pos, k == 0)
	if d == Vector2.ZERO and not dist_by_class[k].has(cell_of(pos)):
		var target := nearest_passable_centre(pos, width)
		return (target - pos).normalized() if target != pos else Vector2.ZERO
	return d


## Downhill direction in a distance field: toward the centre of the best lower
## neighbour of the cell at `pos` (diagonals only when allowed and not cutting a corner).
func direction_in(dist: Dictionary, pos: Vector2, diagonals: bool) -> Vector2:
	if dist.is_empty():
		return Vector2.ZERO
	var c := cell_of(pos)
	if not dist.has(c):
		# Off the field: head for the nearest cell on it.
		var best_n := c
		var best_d := INF
		for d in DIRS8:
			var n: Vector2i = c + d
			if dist.has(n):
				var dd := pos.distance_to(_centre(n))
				if dd < best_d:
					best_d = dd
					best_n = n
		return (_centre(best_n) - pos).normalized() if best_n != c else Vector2.ZERO
	var dc: int = dist[c]
	if dc == 0:
		return Vector2.ZERO
	var best := c
	var best_dist := dc
	for d in (DIRS8 if diagonals else DIRS4):
		var n: Vector2i = c + d
		if not dist.has(n) or dist[n] >= best_dist:
			continue
		if d.x != 0 and d.y != 0 and not (walkable.has(c + Vector2i(d.x, 0)) and walkable.has(c + Vector2i(0, d.y))):
			continue
		best = n
		best_dist = dist[n]
	if best == c:
		return Vector2.ZERO
	return (_centre(best) - pos).normalized()


## Centre of the nearest cell (within two cells) that a body of `width` fits in and
## that is on its distance field; `pos` itself when there is none.
func nearest_passable_centre(pos: Vector2, width := 64.0) -> Vector2:
	var k := class_for(width)
	var dist: Dictionary = dist_by_class[k]
	var c := cell_of(pos)
	var best := Vector2.INF
	var best_d := INF
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var n := c + Vector2i(dx, dy)
			if dist.has(n):
				var dd := pos.distance_to(_centre(n))
				if dd < best_d:
					best_d = dd
					best = _centre(n)
	return best if best != Vector2.INF else pos


static func _centre(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2.ONE * 0.5) * CELL


## True when a body of `width` can slide straight from `from` to `to`: the centre
## line and both edges (offset half the width to either side) cross only walkable
## cells, sampled every quarter cell.
func has_line_of_sight(from: Vector2, to: Vector2, width := 0.0) -> bool:
	if walkable.is_empty():
		return true
	var length := from.distance_to(to)
	var steps := maxi(int(length / (CELL * 0.25)), 1)
	var side := Vector2.ZERO
	if width > 0.0 and length > 0.0:
		side = (to - from).orthogonal().normalized() * (width * 0.5 - 2.0)
	for i in range(steps + 1):
		var p := from.lerp(to, float(i) / steps)
		if not walkable.has(cell_of(p)):
			return false
		if side != Vector2.ZERO and (not walkable.has(cell_of(p + side)) or not walkable.has(cell_of(p - side))):
			return false
	return true
