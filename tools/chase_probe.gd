extends SceneTree
## Headless chase probe: one short word chases the player through Level 2 while the player
## jumps between waypoints at given frames; prints the word's position, desired and real
## velocity every 20 frames so a wedge (position frozen, desired non-zero) shows up.
## godot --headless --path . --script res://tools/chase_probe.gd -- wx,wy frame:px,py [frame:px,py ...]
## e.g. -- 95,31 1:95,37 40:96,39 70:98,39 100:101,39   (the word starts in the Power approach)
var _scene: Node
var _player: Node2D
var _word: Node2D
var _f := 0
var _moves := {}
var _last := Vector2.INF
var _frozen := 0
var _words: Array = []
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	root.get_node("GameFlow").transitions_enabled = false
	_scene = (load("res://levels/level2.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	_player = _scene.get_node("Player")
	_player.set("speed", 0.0)
	# args: word x,y  then frame:x,y ... player waypoints
	var wc := a[0].split(",")
	for i in range(1, a.size()):
		var kv := a[i].split(":")
		_moves[int(kv[0])] = Vector2(float(kv[1].split(",")[0]) + 0.5, float(kv[1].split(",")[1]) + 0.5) * 64.0
	call_deferred("_spawn", Vector2(float(wc[0]) + 0.5, float(wc[1]) + 0.5) * 64.0)
func _spawn(pos: Vector2) -> void:
	for w in _scene.get_tree().get_nodes_in_group("words"):
		w.queue_free()
	var spec = load("res://words/word_types.gd").resolve("fast_short", {"speed": str(OS.get_environment("PROBE_SPEED")) if OS.has_environment("PROBE_SPEED") else "150"})
	var extra_starts := OS.get_environment("PROBE_EXTRA")  # "x,y;x,y" more words
	var starts := [pos]
	if not extra_starts.is_empty():
		for e in extra_starts.split(";"):
			var c := e.split(",")
			starts.append(Vector2(float(c[0]) + 0.5, float(c[1]) + 0.5) * 64.0)
	var texts := ["zag", "box", "fit", "hum", "rope", "sky"]
	for i in starts.size():
		var w = _scene.get_node("WordSpawner").spawn_typed(starts[i], spec, {"word": texts[i % texts.size()]})
		w.set("_wedged_total", -1000.0)  # disable the rescue so a wedge shows
		_words.append(w)
	_word = _words[0]
func _physics_process(_d: float) -> bool:
	_f += 1
	if _moves.has(_f):
		_player.global_position = _moves[_f]
		_scene.get_node("LevelCamera").global_position = _player.global_position
		print("  f%3d player -> %s" % [_f, str(Vector2i(_player.global_position / 64.0))])
	if _f % 20 == 0:
		for w in _words:
			if not is_instance_valid(w):
				continue
			var p: Vector2 = w.global_position
			var d := p.distance_to(_player.global_position)
			if OS.has_environment("PROBE_VERBOSE"):
				print("  f%3d %s %s cell %s vel %s real %s dist %.0f" % [_f, w.original, str(p.round()), str(Vector2i((p / 64.0).floor())), str(w.velocity.round()), str(w.get_real_velocity().round()), d])
			var frozen: int = w.get_meta("frozen", 0)
			var last: Vector2 = w.get_meta("last", Vector2.INF)
			frozen = frozen + 1 if last.distance_to(p) < 2.0 and w.velocity.length() > 1.0 and d > 90.0 else 0
			w.set_meta("frozen", frozen)
			w.set_meta("last", p)
			if frozen == 3:
				print("WEDGE: '%s' frozen at %s cell %s vel %s, player at %s" % [w.original, str(p.round()), str(Vector2i((p / 64.0).floor())), str(w.velocity.round()), str(Vector2i(_player.global_position / 64.0))])
				var blocked := []
				for dir in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
					if w.test_move(w.global_transform, dir * 8.0):
						blocked.append(str(dir))
				var hits := []
				for i in w.get_slide_collision_count():
					var c = w.get_slide_collision(i).get_collider()
					hits.append("%s(%s)" % [c.name, c.get_class()])
				print("       blocked: %s  last slide colliders: %s  body %s  nudge %.2f dormant %s" % [str(blocked), str(hits), str(w.body_width()), w.get("_nudge_left"), str(w.dormant)])
	if _f >= int(OS.get_environment("PROBE_FRAMES")) if OS.has_environment("PROBE_FRAMES") else 400:
		quit(0)
	return false
