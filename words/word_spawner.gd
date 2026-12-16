class_name WordSpawner
extends Node
## Builds word enemies from type specs (see WordTypes) at positions or at a
## room's spawn markers, avoiding repeated starting letters among recent spawns.

@export var word_scene: PackedScene = preload("res://words/Word.tscn")
## Markers this close to the player are skipped.
@export var player_clearance := 150.0

## Starting letters of the last few spawns are avoided for variety (15 was so many that
## only the rare starters were left in a small bucket).
const RECENT := 4
const TILE := 64.0

var recent_starts: Array[String] = []
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("word_spawner")
	rng.randomize()


## Spawn one word for a resolved spec. `extra` may carry "word" (fixed text)
## and "route" (Array[Vector2] for patrols).
func spawn_typed(global_pos: Vector2, spec: Dictionary, extra: Dictionary = {}) -> Word:
	var text := str(extra.get("word", spec.get("word", "")))
	if text.is_empty():
		text = WordList.pick(WordTypes.bucket(spec), "".join(recent_starts), rng, _alive_texts())
	recent_starts.append(text[0])
	while recent_starts.size() > RECENT:
		recent_starts.pop_front()
	var kind := str(spec.get("kind", "standard"))
	if kind not in ["standard", "miniboss", "shooter", "boss"]:
		push_warning("WordSpawner: kind '%s' not implemented yet, spawning a standard word" % kind)
	var w: Word = word_scene.instantiate()
	var parent := get_tree().get_first_node_in_group("words_layer")
	if parent == null:
		parent = get_parent()
	parent.add_child(w)
	w.global_position = global_pos
	w.setup(text, WordTypes.roll_speed(spec, rng))
	w.group = str(extra.get("group", ""))
	w.loot_chance = str(spec.get("loot", "0")).to_float()
	if kind == "miniboss":
		w.make_miniboss(str(spec.get("offspring", "fast_short")))
	elif kind == "shooter":
		w.make_shooter()
	elif kind == "boss":
		w.make_boss(spec)
		return w
	_apply_behaviour(w, spec, extra)
	return w


## Offspring launch speed (the prototype's 10 px per frame) and the fan they spread over.
const OFFSPRING_LAUNCH := 600.0
const OFFSPRING_SPREAD := deg_to_rad(25.0)


## A mini boss word sheds a standard word for every letter shot off it: a word of the
## boss's `offspring` type starting with that letter. As in the prototype's BigWord the
## child is kicked on along the bullet's line of travel, away from the shooter and out
## the far side of the boss, and coasts for a second or so before it turns to chase, so
## the player can finish the boss and then deal with the brood.
func spawn_offspring(boss: Word, letter: String, travel: Vector2) -> Word:
	var spec := WordTypes.resolve(boss.offspring_type)
	var text := WordList.pick_starting_with(letter, WordTypes.bucket(spec), rng, _alive_texts())
	var dir := travel.normalized() if travel != Vector2.ZERO else Vector2.RIGHT
	dir = dir.rotated(rng.randf_range(-OFFSPRING_SPREAD, OFFSPRING_SPREAD))
	var w := spawn_typed(boss.global_position, spec, {"word": text, "group": boss.group})
	var reach := boss.body_width() * 0.5 + w.body_width() * 0.5 + 12.0
	# Start clear of the boss on its far side when that spot is free, else on the boss itself.
	var spot := boss.global_position + Vector2(dir.x * reach, dir.y * 40.0)
	if not _is_free(boss, spot, w.body_width(), 40.0):
		spot = boss.global_position
	w.global_position = spot
	w.home = w.global_position
	w.launch(dir, OFFSPRING_LAUNCH)
	get_tree().call_group("level_camera", "shake", 0.2, 3.0)
	return w


## True when a body of the given size at `pos` overlaps nothing on the World layer.
func _is_free(from: Node2D, pos: Vector2, width: float, height: float) -> bool:
	var space := from.get_world_2d().direct_space_state
	if space == null:
		return true
	var rect := RectangleShape2D.new()
	rect.size = Vector2(width, height)
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = rect
	q.transform = Transform2D(0.0, pos)
	q.collision_mask = 1
	return space.intersect_shape(q, 1).is_empty()


## Texts of every word alive in the level, so the same word is never spawned twice at once.
func _alive_texts() -> Array:
	var out := []
	for w in get_tree().get_nodes_in_group("words"):
		if is_instance_valid(w) and not w.is_queued_for_deletion():
			out.append(w.get("original"))
	return out


## Convenience for tests and simple levels.
func spawn_at(global_pos: Vector2, bucket: WordList.Bucket, spd: float) -> Word:
	var spec := WordTypes.resolve("grunt", {"speed": str(spd)})
	match bucket:
		WordList.Bucket.SHORT: spec["length"] = "short"
		WordList.Bucket.MEDIUM: spec["length"] = "medium"
		WordList.Bucket.LONG: spec["length"] = "long"
		WordList.Bucket.SINGLE: spec["length"] = "single"
	return spawn_typed(global_pos, spec)


func _apply_behaviour(w: Word, spec: Dictionary, extra: Dictionary) -> void:
	var aggro := str(spec.get("aggro", "350")).to_float()
	match str(spec.get("behaviour", "chase")):
		"guard":
			var m := GuardMover.new()
			var tiles := str(spec.get("radius", "0")).to_float()
			m.radius = tiles * TILE if tiles > 0.0 else 192.0
			m.aggro_distance = aggro
			w.set_mover(m)
		"blocker":
			var m := BlockerMover.new()
			m.ring = str(spec.get("ring", "3")).to_float() * TILE
			w.set_mover(m)
		"cross":
			var m := CrossMover.new()
			match str(spec.get("dir", "down")):
				"up": m.direction = Vector2.UP
				"left": m.direction = Vector2.LEFT
				"right": m.direction = Vector2.RIGHT
				_: m.direction = Vector2.DOWN
			m.provoke = str(spec.get("provoke", "true")).to_lower() in ["true", "1", "yes"]
			w.set_mover(m)
		"patrol":
			var m := PatrolMover.new()
			m.aggro_distance = aggro
			var route: Array[Vector2] = []
			for p in extra.get("route", []):
				route.append(p)
			m.route = route
			w.set_mover(m)
		_:
			pass  # ChaseMover from the scene
