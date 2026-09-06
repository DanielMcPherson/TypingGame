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


## Pick a word, preferring one whose first letter is not in `avoid_starts`.
static func pick(bucket: Bucket, avoid_starts: String, rng: RandomNumberGenerator) -> String:
	if bucket == Bucket.SINGLE:
		return char(rng.randi_range(97, 122))
	_load()
	var pool: Array = _buckets.get(bucket, _buckets[Bucket.ANY])
	if pool.is_empty():
		pool = _buckets[Bucket.ANY]
	for _attempt in 40:
		var w: String = pool[rng.randi() % pool.size()]
		if not avoid_starts.contains(w[0]):
			return w
	return pool[rng.randi() % pool.size()]


static func count(bucket: Bucket) -> int:
	_load()
	return _buckets.get(bucket, []).size()
