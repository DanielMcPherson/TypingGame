class_name WordList
extends RefCounted
## The word list, bucketed by length. Loaded once from words.json.

enum Bucket { SHORT, MEDIUM, LONG, ANY, SINGLE }

const PATH := "res://words/words.json"
static var _buckets := {}


static func _load() -> void:
	if not _buckets.is_empty():
		return
	_buckets = {Bucket.SHORT: [], Bucket.MEDIUM: [], Bucket.LONG: [], Bucket.ANY: []}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		push_error("WordList: cannot open %s" % PATH)
		_buckets[Bucket.ANY].append("word")
		return
	var data: Variant = JSON.parse_string(f.get_as_text())
	for w in data:
		var s := String(w).to_lower()
		if s.is_empty():
			continue
		_buckets[Bucket.ANY].append(s)
		if s.length() < 5:
			_buckets[Bucket.SHORT].append(s)
		elif s.length() < 10:
			_buckets[Bucket.MEDIUM].append(s)
		else:
			_buckets[Bucket.LONG].append(s)


## Pick a word that is not in `avoid_words` (texts already alive in the level),
## preferring one whose first letter is not in `avoid_starts`.
static func pick(bucket: Bucket, avoid_starts: String, rng: RandomNumberGenerator, avoid_words: Array = []) -> String:
	if bucket == Bucket.SINGLE:
		for _attempt in 40:
			var c := char(rng.randi_range(97, 122))
			if not avoid_words.has(c):
				return c
		return char(rng.randi_range(97, 122))
	_load()
	var pool: Array = _buckets.get(bucket, _buckets[Bucket.ANY])
	if pool.is_empty():
		pool = _buckets[Bucket.ANY]
	var fallback := ""
	for _attempt in 60:
		var w: String = pool[rng.randi() % pool.size()]
		if avoid_words.has(w):
			continue
		if not avoid_starts.contains(w[0]):
			return w
		if fallback.is_empty():
			fallback = w
	return fallback if not fallback.is_empty() else pool[rng.randi() % pool.size()]


## A word of `bucket` starting with `letter` (any length if the bucket has none, the
## letter itself if the list has none), avoiding texts already alive.
static func pick_starting_with(letter: String, bucket: Bucket, rng: RandomNumberGenerator, avoid_words: Array = []) -> String:
	_load()
	var l := letter.to_lower()
	for pool in [_buckets.get(bucket, _buckets[Bucket.ANY]), _buckets[Bucket.ANY]]:
		var matches: Array = pool.filter(func(w): return w.begins_with(l) and not avoid_words.has(w))
		if matches.is_empty():
			matches = pool.filter(func(w): return w.begins_with(l))
		if not matches.is_empty():
			return matches[rng.randi() % matches.size()]
	return l


static func count(bucket: Bucket) -> int:
	_load()
	return _buckets.get(bucket, []).size()
