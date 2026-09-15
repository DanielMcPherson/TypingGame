class_name Door
extends Node2D
## A sliding door built from DithArt tiles: slabs inside a dark frame, split into
## two halves that slide apart into the walls. Blocks bodies and bullets (World
## layer) while closed. Placed by the level builder over a run of `D` cells;
## `width_tiles`, `orientation`, `sheet` and `slab_tile` come from that run and
## the level's tile catalog, so the door wears its own tileset's art (the
## station's orange slab, the medbay's glass, the alien and organic membranes).

signal opened
signal closed

# Uses Godot's global Orientation enum: HORIZONTAL = the door line runs along x and
# the halves slide left/right into the walls; VERTICAL = along y, sliding up/down.

const TILE := 64.0
const DEFAULT_SHEET := preload("res://LevelArt/DithArt/SciFiTileset/texture/upscaled/scifi_tileset_01_64x64.png")
const FRAME_COLOR := Color(0.14, 0.16, 0.2)
const OPEN_SFX := preload("res://assets/sfx/door.ogg")

## The tileset sheet and the atlas cell of the door slab; the builder sets both from
## the level's catalog. Left at the defaults, a hand-placed door keeps the station art.
@export var sheet: Texture2D = DEFAULT_SHEET
@export var slab_tile := Vector2i(4, 4)
@export var width_tiles := 3
@export var orientation: Orientation = HORIZONTAL
@export var start_open := false
@export var slide_time := 0.7

var is_open := false
var _left: Node2D
var _right: Node2D
var _body: StaticBody2D
var _travel := Vector2.ZERO


func _ready() -> void:
	add_to_group("doors")
	_build()
	if start_open:
		is_open = true
		_left.position = -_travel
		_right.position = _travel
		_body.get_child(0).set_deferred("disabled", true)


func open() -> void:
	if is_open:
		return
	is_open = true
	Sfx.play(OPEN_SFX, -6.0)
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(_left, "position", -_travel, slide_time)
	t.tween_property(_right, "position", _travel, slide_time)
	_body.get_child(0).set_deferred("disabled", true)
	t.chain().tween_callback(func(): opened.emit())


func close() -> void:
	if not is_open:
		return
	is_open = false
	Sfx.play(OPEN_SFX, -6.0)
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(_left, "position", Vector2.ZERO, slide_time)
	t.tween_property(_right, "position", Vector2.ZERO, slide_time)
	t.chain().tween_callback(func():
		_body.get_child(0).set_deferred("disabled", false)
		closed.emit())


## Doorway rectangle in local space (centred on this node).
func doorway_rect() -> Rect2:
	var size := Vector2(width_tiles * TILE, TILE) if orientation == HORIZONTAL else Vector2(TILE, width_tiles * TILE)
	return Rect2(-size * 0.5, size)


func _build() -> void:
	var rect := doorway_rect()
	# Invisible clip mask over the doorway: open halves vanish into the walls and the
	# hazard-stripe threshold shows through the open door.
	var frame := Polygon2D.new()
	frame.name = "Frame"
	frame.color = FRAME_COLOR
	frame.polygon = PackedVector2Array([rect.position, rect.position + Vector2(rect.size.x, 0), rect.end, rect.position + Vector2(0, rect.size.y)])
	frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	add_child(frame)
	_left = Node2D.new()
	_left.name = "LeftSlab"
	_right = Node2D.new()
	_right.name = "RightSlab"
	frame.add_child(_left)
	frame.add_child(_right)
	var n := width_tiles
	var half := ceili(n / 2.0)
	var along := Vector2.RIGHT if orientation == HORIZONTAL else Vector2.DOWN
	var origin := rect.position + Vector2(TILE, TILE) * 0.5
	for i in n:
		var cell_pos := origin + along * (i * TILE)
		if i < half:
			_left.add_child(_slab(cell_pos))
		if i >= n - half:
			_right.add_child(_slab(cell_pos))
	_travel = along * (half * TILE)
	# Blocking body on the World layer so words and bullets treat it as wall.
	_body = StaticBody2D.new()
	_body.name = "Body"
	_body.collision_layer = 1
	_body.collision_mask = 0
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	cs.shape = shape
	_body.add_child(cs)
	add_child(_body)


func _slab(at: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = sheet if sheet else DEFAULT_SHEET
	s.region_enabled = true
	s.region_rect = Rect2(Vector2(slab_tile) * TILE, Vector2(TILE, TILE))
	s.position = at
	return s
