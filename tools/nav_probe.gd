extends SceneTree
## Headless probe: spawn a word at a cell and watch whether it reaches the player.
## godot --headless --path . --script res://tools/nav_probe.gd -- res://levels/x.tscn wx,wy px,py [len] [frames]
var _scene: Node
var _player: Node2D
var _word: Node2D
var _frames := 0
var _max := 600
var _last := Vector2.ZERO
var _start_dist := 0.0

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	root.get_node("GameFlow").transitions_enabled = false
	_scene = (load(a[0]) as PackedScene).instantiate()
	root.add_child(_scene)
	_player = _scene.get_node("Player")
	var wc := a[1].split(","); var pc := a[2].split(",")
	var n := int(a[3]) if a.size() > 3 else 10
	if a.size() > 4: _max = int(a[4])
	_player.global_position = Vector2(float(pc[0]) + 0.5, float(pc[1]) + 0.5) * 64.0
	_player.set("speed", 0.0)
	call_deferred("_spawn", Vector2(float(wc[0]) + 0.5, float(wc[1]) + 0.5) * 64.0, n)

func _spawn(pos: Vector2, n: int) -> void:
	for w in _scene.get_tree().get_nodes_in_group("words"):
		w.queue_free()
	var spawner = _scene.get_node("WordSpawner")
	var spec = load("res://words/word_types.gd").resolve("grunt", {"speed": "100"})
	var text := ""
	for i in n: text += "m"
	_word = spawner.spawn_typed(pos, spec, {"word": text})
	_start_dist = pos.distance_to(_player.global_position)
	print("word '%s' width %.0f class %d at cell %s, player at %s" % [text, _word.body_width(), load("res://navigation/flow_field.gd").class_for(_word.body_width()), str(Vector2i(pos / 64.0)), str(Vector2i(_player.global_position / 64.0))])

func _physics_process(_d: float) -> bool:
	if _word == null or not is_instance_valid(_word):
		return false
	_frames += 1
	var p: Vector2 = _word.global_position
	if _frames % 30 == 0:
		var field = _scene.get_node("FlowField")
		var c = Vector2i((p / 64.0).floor())
		print("  f%4d pos %s cell %s dist %.0f vel %s los %s desired %s" % [_frames, str(p.round()), str(c), p.distance_to(_player.global_position), str(_word.velocity.round()), str(field.has_line_of_sight(p, _player.global_position, _word.body_width())), str(field.direction_at(p, _word.body_width()).snapped(Vector2(0.01, 0.01)))])
	var gs = root.get_node("GameState")
	if gs.health < 100.0:
		print("CONTACT in %d frames at %s (dist %.0f)" % [_frames, str(p.round()), p.distance_to(_player.global_position)])
		quit(0)
	if _frames % 60 == 0 and p.distance_to(_player.global_position) < 90.0:
		print("  near but no contact: touching=%s hurt=%s" % [str(_word._touching.size()), str(_word.hurtbox.monitoring)])
	elif _frames >= _max:
		print("STUCK: dist %.0f (started %.0f)" % [p.distance_to(_player.global_position), _start_dist])
		quit(1)
	return false
