class_name WordSpawner
extends Node
## Spawns word enemies at positions or at a room's spawn markers, avoiding
## repeated starting letters among recent spawns.

@export var word_scene: PackedScene = preload("res://words/Word.tscn")
@export var default_bucket: WordList.Bucket = WordList.Bucket.ANY
@export var speed_min := 60.0
@export var speed_max := 140.0
## Markers this close to the player are skipped.
@export var player_clearance := 150.0

const RECENT := 15

var recent_starts: Array[String] = []
var rng := RandomNumberGenerator.new()


func spawn_at(global_pos: Vector2, bucket: WordList.Bucket, spd: float) -> Word:
	var text := WordList.pick(bucket, "".join(recent_starts), rng)
	recent_starts.append(text[0])
	while recent_starts.size() > RECENT:
		recent_starts.pop_front()
	var w: Word = word_scene.instantiate()
	var parent := get_tree().get_first_node_in_group("words_layer")
	if parent == null:
		parent = get_parent()
	parent.add_child(w)
	w.global_position = global_pos
	w.setup(text, spd)
	return w


func spawn_wave(room: Area2D, wave: int) -> Array[Word]:
	var out: Array[Word] = []
	var player := get_tree().get_first_node_in_group("player") as Node2D
	for marker in room.spawn_points(wave):
		var pos: Vector2 = marker.global_position
		if player and player.global_position.distance_to(pos) < player_clearance:
			continue
		out.append(spawn_at(pos, default_bucket, rng.randf_range(speed_min, speed_max)))
	return out
