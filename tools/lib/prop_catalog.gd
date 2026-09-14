extends RefCounted
## Loads props/catalogs/*.json (written by tools/py/mine_props.py): prop ids with
## kind (solid | decal | wall), size/footprint in cells, variants (each a list of
## animation frame paths), fps, and optional run pieces for desks.

var props := {}
var scale := 2
var errors: PackedStringArray = []


func load_json(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		errors.append("cannot open prop catalog %s" % path)
		return false
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY or not data.has("props"):
		errors.append("prop catalog %s is not a catalog" % path)
		return false
	props = data.props
	scale = int(data.get("scale", 2))
	return true


func has(id: String) -> bool:
	return props.has(id)


func get_def(id: String) -> Dictionary:
	return props.get(id, {})


## `desk_{p}` with palette "dark" -> `desk_dark`; ids without a placeholder pass through.
static func resolve_palette(id: String, palette: String) -> String:
	return id.replace("{p}", palette if not palette.is_empty() else "dark")


func kind(id: String) -> String:
	return String(get_def(id).get("kind", "solid"))


func size(id: String) -> Vector2i:
	var s: Array = get_def(id).get("size", [1, 1])
	return Vector2i(int(s[0]), int(s[1]))


func footprint(id: String) -> Vector2i:
	var s: Array = get_def(id).get("footprint", get_def(id).get("size", [1, 1]))
	return Vector2i(int(s[0]), int(s[1]))


## Convex outline of the drawn pixels (source px, image coordinates; empty when unknown).
func hull(id: String) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in get_def(id).get("hull", []):
		out.append(Vector2(float(q[0]), float(q[1])))
	return out


func fps(id: String) -> float:
	return float(get_def(id).get("fps", 6))


func is_run(id: String) -> bool:
	return get_def(id).has("run")


func run_axis(id: String) -> String:
	return String(get_def(id).get("run", {}).get("axis", "h"))


func variants(id: String) -> Array:
	return get_def(id).get("variants", {}).keys()


## Frame paths for one variant; "" or an unknown variant picks with the RNG.
func frames(id: String, variant: String, rng: RandomNumberGenerator) -> Array:
	var vs: Dictionary = get_def(id).get("variants", {})
	if vs.is_empty():
		return []
	var key := variant
	if key.is_empty() or not vs.has(key):
		var keys := vs.keys()
		key = keys[rng.randi() % keys.size()] if keys.size() > 1 else keys[0]
	return vs[key]


## Variant keys that start with a prefix (e.g. "L" for left-facing plants).
func variants_with_prefix(id: String, prefix: String) -> Array:
	var out := []
	for k in variants(id):
		if String(k).begins_with(prefix):
			out.append(k)
	return out


## Piece paths for a run of n cells: start, mid..., end (or single for n == 1).
func run_pieces(id: String, n: int) -> Array:
	var r: Dictionary = get_def(id).get("run", {})
	if r.is_empty():
		return []
	if n <= 1:
		return [r.get("single", r.get("start"))]
	var out := [r.get("start")]
	for i in range(n - 2):
		out.append(r.get("mid", r.get("start")))
	out.append(r.get("end", r.get("start")))
	return out
