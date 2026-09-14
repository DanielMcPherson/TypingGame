extends RefCounted
## Emits decoration placements (see decorate.gd) into a built level scene:
##   Props (nearest filtering)
##     Decals      z 2  floor decals: blood, debris, trays, items
##     WallDecals  z 2  drawn on wall cells: blood/damage on walls
##     Solids      z 7  furniture with a StaticBody2D on the World layer (blocks player, words, bullets)
##     Surface     z 7  decals drawn on top of furniture (keyboards on desks)
## The Props node carries `preview` metadata ([path, x, y, flip] per sprite) so
## tools/py/render_preview.py can draw props without parsing sprite nodes.

const CELL := 64
## Letter tiles in the SciFi tileset (atlas coords): words are two tiles wide, digits one.
const SIGN_WORDS := {"AREA": [Vector2i(6, 18), Vector2i(7, 18)], "CARGO": [Vector2i(4, 21), Vector2i(5, 21)], "DECK": [Vector2i(6, 21), Vector2i(7, 21)]}
const SIGN_DIGITS := {"0": Vector2i(0, 19), "1": Vector2i(1, 19), "2": Vector2i(2, 19), "3": Vector2i(3, 19), "4": Vector2i(4, 19),
	"5": Vector2i(5, 19), "6": Vector2i(6, 19), "7": Vector2i(7, 19), "8": Vector2i(0, 20), "9": Vector2i(1, 20)}

var warnings: PackedStringArray = []
var counts := {"solid": 0, "decal": 0, "wall": 0, "surface": 0}


## Floor signs as a TileMapLayer over the floors (same tileset), so they stay editable.
func emit_signs(root: Node2D, signs: Array, tileset: TileSet) -> void:
	if signs.is_empty():
		return
	var layer := TileMapLayer.new()
	layer.name = "Signs"
	layer.tile_set = tileset
	layer.z_index = 0
	var floors := root.get_node_or_null("Floors")
	root.add_child(layer)
	if floors:
		root.move_child(layer, floors.get_index() + 1)
	for sg in signs:
		var cell: Vector2i = sg.cell
		var word: Array = SIGN_WORDS.get(sg.word, [])
		if word.is_empty():
			warnings.append("sign word %s has no tiles in this tileset" % sg.word)
			continue
		layer.set_cell(cell, 0, word[0], 0)
		layer.set_cell(cell + Vector2i.RIGHT, 0, word[1], 0)
		var digits: String = sg.digits
		for i in mini(digits.length(), 2):
			var d: String = digits[i]
			if SIGN_DIGITS.has(d):
				layer.set_cell(cell + Vector2i(i, 1), 0, SIGN_DIGITS[d], 0)
		counts["sign"] = int(counts.get("sign", 0)) + 1


func emit(root: Node2D, placements: Array, catalog, seed_value: int) -> Node2D:
	var props := Node2D.new()
	props.name = "Props"
	props.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(props)
	var groups := {}
	for g in [["Decals", 2], ["WallDecals", 2], ["Solids", 7], ["Surface", 7]]:
		var n := Node2D.new()
		n.name = g[0]
		n.z_index = g[1]
		props.add_child(n)
		groups[g[0]] = n
	var names := {}
	var preview := []
	var scale := float(catalog.scale)
	for rec in placements:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%d:%d:%d:prop" % [seed_value, rec.cell.x, rec.cell.y])
		var id: String = rec.id
		var name := _name(rec, names)
		var footprint := Rect2(Vector2(rec.cell) * CELL, Vector2(rec.size) * CELL)
		var centre := footprint.get_center()
		var pieces: Array = []  # each: {frames: Array[String], pos: Vector2}
		if catalog.is_run(id) and rec.run_len > 1:
			var paths: Array = catalog.run_pieces(id, rec.run_len)
			var axis: String = catalog.run_axis(id)
			for i in paths.size():
				var cell: Vector2i = rec.cell + (Vector2i(i, 0) if axis == "h" else Vector2i(0, i))
				pieces.append({"frames": [paths[i]], "pos": Vector2(cell) * CELL + Vector2.ONE * CELL * 0.5})
		else:
			var frames: Array = catalog.frames(id, rec.variant, rng)
			if frames.is_empty():
				warnings.append("prop %s has no frames" % id)
				continue
			var img_size := Vector2(catalog.size(id)) * CELL
			var pos := centre
			if str(catalog.get_def(id).get("anchor", "")) == "bottom":
				pos.y = footprint.end.y - img_size.y * 0.5
			pieces.append({"frames": frames, "pos": pos})
		var parent_name := "Decals"
		match rec.kind:
			"solid": parent_name = "Solids"
			"wall": parent_name = "WallDecals"
			_: parent_name = "Surface" if rec.slot == "surface" else "Decals"
		var node: Node2D
		if rec.kind == "solid":
			var body := StaticBody2D.new()
			body.collision_layer = 1
			body.collision_mask = 0
			body.position = centre
			var cs := CollisionShape2D.new()
			cs.name = "CollisionShape2D"
			var hull: PackedVector2Array = catalog.hull(id)
			if pieces.size() == 1 and hull.size() >= 3:
				# Collide with what is drawn, not the whole footprint: the sprite's convex
				# outline, placed where the sprite is drawn relative to the body.
				var img_size := Vector2(catalog.size(id)) * CELL
				var top_left: Vector2 = pieces[0].pos - centre - img_size * 0.5
				var poly := ConvexPolygonShape2D.new()
				var pts := PackedVector2Array()
				for q in hull:
					pts.append(top_left + q * scale)
				poly.points = pts
				cs.shape = poly
			else:
				var shape := RectangleShape2D.new()
				shape.size = footprint.size - Vector2.ONE * 6.0
				cs.shape = shape
			body.add_child(cs)
			node = body
		else:
			node = Node2D.new()
			node.position = centre
		node.name = name
		node.set_meta("prop", id)
		node.set_meta("cell", rec.cell)
		node.set_meta("source", rec.source)
		if not str(rec.variant).is_empty():
			node.set_meta("variant", rec.variant)
		groups[parent_name].add_child(node)
		for i in pieces.size():
			var piece: Dictionary = pieces[i]
			var sprite := _sprite(piece.frames, catalog.fps(id), rng)
			sprite.name = "Sprite" if pieces.size() == 1 else "Sprite%d" % (i + 1)
			sprite.position = piece.pos - centre
			sprite.scale = Vector2.ONE * scale
			if rec.flip:
				sprite.flip_h = true
			node.add_child(sprite)
			preview.append([piece.frames[0], piece.pos.x, piece.pos.y, rec.flip])
		counts[rec.kind if rec.slot != "surface" else "surface"] += 1
	props.set_meta("preview", preview)
	return props


func _sprite(frames: Array, fps: float, rng: RandomNumberGenerator) -> Node2D:
	if frames.size() == 1:
		var s := Sprite2D.new()
		s.texture = load(frames[0])
		return s
	var a := AnimatedSprite2D.new()
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	sf.add_animation("default")
	sf.set_animation_speed("default", fps)
	sf.set_animation_loop("default", true)
	for f in frames:
		sf.add_frame("default", load(f))
	a.sprite_frames = sf
	a.animation = "default"
	a.autoplay = "default"
	a.frame = rng.randi() % frames.size()
	return a


## Lab_Tank1, Lab_DeskDark2, or Tank1 outside every room; name= overrides.
static func _name(rec: Dictionary, names: Dictionary) -> String:
	if not str(rec.name).is_empty():
		return String(rec.name).validate_node_name()
	var id_pascal := ""
	for part in String(rec.id).split("_", false):
		id_pascal += part.capitalize()
	var key := "%s_%s" % [rec.room, id_pascal] if not str(rec.room).is_empty() else id_pascal
	names[key] = int(names.get(key, 0)) + 1
	return ("%s%d" % [key, names[key]]).validate_node_name()
