extends Node2D
## Scrolling starfield for the end credits: three layers moving down at different
## speeds, so the shuttle reads as flying up through space.

const SIZE := Vector2(1920, 1080)
const LAYERS := [[90, 30.0, 1.0, 0.35], [60, 80.0, 1.5, 0.6], [30, 180.0, 2.5, 0.95]]  # count, speed, size, alpha

var _stars: Array = []  # [pos, layer]


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for li in LAYERS.size():
		for i in int(LAYERS[li][0]):
			_stars.append([Vector2(rng.randf() * SIZE.x, rng.randf() * SIZE.y), li])


func _process(delta: float) -> void:
	for s in _stars:
		s[0].y += float(LAYERS[s[1]][1]) * delta
		if s[0].y > SIZE.y:
			s[0].y -= SIZE.y
	queue_redraw()


func _draw() -> void:
	for s in _stars:
		var l: Array = LAYERS[s[1]]
		var r: float = l[2]
		draw_rect(Rect2(s[0] - Vector2(r, r) * 0.5, Vector2(r, r)), Color(0.8, 0.88, 1.0, l[3]))
