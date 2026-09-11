class_name WordSpawner
extends Node
## Builds word enemies from type specs (see WordTypes) at positions or at a
## room's spawn markers, avoiding repeated starting letters among recent spawns.

@export var word_scene: PackedScene = preload("res://words/Word.tscn")
## Markers this close to the player are skipped.
@export var player_clearance := 150.0

const RECENT := 15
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
	if kind != "standard":
		push_warning("WordSpawner: kind '%s' not implemented yet, spawning a standard word" % kind)
	var w: Word = word_scene.instantiate()
	var parent := get_tree().get_first_node_in_group("words_layer")
	if parent == null:
		parent = get_parent()
	parent.add_child(w)
	w.global_position = global_pos
	w.setup(text, WordTypes.roll_speed(spec, rng))
	w.group = str(extra.get("group", ""))
	_apply_behaviour(w, spec, extra)
	return w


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
