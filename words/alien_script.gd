class_name AlienScript
extends Node2D
## Shifting alien writing, drawn in code (no font, so nothing to license): each glyph
## is two to four strokes on a small lattice, picked from a seed. Used by the final
## boss while it is shielded (GDD 5.9: "its text turns to shifting alien script that
## cannot be typed at all"). Glyphs mutate one at a time and the whole line trembles,
## as the prototype's AlienLabel did with its BBCode shake.

## Height of a glyph in pixels; width follows.
@export var glyph_height := 64.0
@export var color := Color(0.62, 1.0, 0.78)
## Seconds between one glyph changing into another (randomised x0.5..x1.5).
@export var mutate_every := 0.12
## Pixels of tremble.
@export var shake := 2.5

var _seeds: Array[int] = []
var _clock := 0.0
var _next := 0.1
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


## Show `count` glyphs; the line is centred on this node.
func set_count(count: int) -> void:
	_seeds.clear()
	for i in maxi(count, 1):
		_seeds.append(_rng.randi())
	queue_redraw()


func glyph_width() -> float:
	return glyph_height * 0.62


func line_size() -> Vector2:
	return Vector2(glyph_width() * _seeds.size(), glyph_height)


func _process(delta: float) -> void:
	if not visible or _seeds.is_empty():
		return
	_clock += delta
	if _clock >= _next:
		_clock = 0.0
		_next = mutate_every * _rng.randf_range(0.5, 1.5)
		_seeds[_rng.randi() % _seeds.size()] = _rng.randi()
	queue_redraw()


func _draw() -> void:
	var size := line_size()
	var gw := glyph_width()
	var origin := -size * 0.5
	var width := maxf(glyph_height / 11.0, 2.0)
	for i in _seeds.size():
		var jitter := Vector2(_rng.randf_range(-shake, shake), _rng.randf_range(-shake, shake))
		var cell := Rect2(origin + Vector2(gw * i + gw * 0.14, glyph_height * 0.1) + jitter,
				Vector2(gw * 0.72, glyph_height * 0.8))
		_draw_glyph(_seeds[i], cell, width)


## One glyph: strokes between points of a 3 x 4 lattice in `cell`, plus now and then a
## ring or a dot, all from `seed` so the same seed always draws the same glyph.
func _draw_glyph(seed: int, cell: Rect2, width: float) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = seed
	var pts: Array[Vector2] = []
	for row in 4:
		for col in 3:
			pts.append(cell.position + Vector2(cell.size.x * col / 2.0, cell.size.y * row / 3.0))
	var glow := Color(color, 0.25)
	var strokes := g.randi_range(2, 4)
	# A spine keeps every glyph from reading as scattered marks.
	var spine_col := g.randi_range(0, 2)
	_stroke(pts[spine_col], pts[9 + g.randi_range(0, 2)], width, glow)
	for s in strokes:
		var a := pts[g.randi() % pts.size()]
		var b := pts[g.randi() % pts.size()]
		if a.distance_to(b) < cell.size.x * 0.4:
			b = pts[(g.randi() + 5) % pts.size()]
		_stroke(a, b, width, glow)
	match g.randi() % 4:
		0:
			var c := pts[g.randi() % pts.size()]
			draw_arc(c, cell.size.x * 0.22, 0.0, TAU, 16, glow, width * 2.2)
			draw_arc(c, cell.size.x * 0.22, 0.0, TAU, 16, color, width)
		1:
			draw_circle(pts[g.randi() % pts.size()], width * 1.3, color)
		_:
			pass


func _stroke(a: Vector2, b: Vector2, width: float, glow: Color) -> void:
	draw_line(a, b, glow, width * 2.4)
	draw_line(a, b, color, width)
