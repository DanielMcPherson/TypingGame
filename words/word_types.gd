class_name WordTypes
extends RefCounted
## Word type presets (words/types.cfg) plus per-level overrides, resolved into
## a flat spec dictionary the spawner can build a word from.

const PATH := "res://words/types.cfg"
const DEFAULTS := {
	"kind": "standard", "length": "any", "speed": "medium", "behaviour": "chase",
	"radius": "0", "aggro": "350",
}
## Speed bands in pixels per second (min, max).
const BANDS := {
	"slow": [40.0, 60.0], "medium": [75.0, 110.0], "fast": [130.0, 180.0], "insane": [220.0, 300.0],
}

static var _presets := {}


static func _load() -> void:
	if not _presets.is_empty():
		return
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		# Without the presets every word is an ordinary chaser: no mini bosses, guards,
		# shooters or final boss. An export must list this file in its include filter
		# (export_presets.cfg); tools/test_export.gd checks that it does.
		push_error("WordTypes: cannot load %s; only built-in defaults available" % PATH)
	for section in cfg.get_sections():
		var d := {}
		for key in cfg.get_section_keys(section):
			d[key] = str(cfg.get_value(section, key))
		_presets[section] = d
	if not _presets.has("grunt"):
		_presets["grunt"] = {}


## Resolve a type name with inline overrides and optional level-local types.
static func resolve(type_name: String, overrides: Dictionary = {}, local_types: Dictionary = {}) -> Dictionary:
	_load()
	var spec := DEFAULTS.duplicate()
	if _presets.has(type_name):
		spec.merge(_presets[type_name], true)
	if local_types.has(type_name):
		spec.merge(local_types[type_name], true)
	if not _presets.has(type_name) and not local_types.has(type_name):
		push_warning("WordTypes: unknown type '%s', using grunt defaults" % type_name)
	for k in overrides:
		spec[str(k)] = str(overrides[k])
	spec["type"] = type_name
	return spec


static func bucket(spec: Dictionary) -> WordList.Bucket:
	match str(spec.get("length", "any")):
		"short": return WordList.Bucket.SHORT
		"medium": return WordList.Bucket.MEDIUM
		"long": return WordList.Bucket.LONG
		"single": return WordList.Bucket.SINGLE
		_: return WordList.Bucket.ANY


## A concrete speed for this spec; "mixed" rolls slow/medium/fast at 50/40/10.
static func roll_speed(spec: Dictionary, rng: RandomNumberGenerator) -> float:
	var band := str(spec.get("speed", "medium"))
	if band == "mixed":
		var r := rng.randf()
		band = "slow" if r < 0.5 else ("medium" if r < 0.9 else "fast")
	if band.is_valid_float():
		return band.to_float()
	var range: Array = BANDS.get(band, BANDS["medium"])
	return rng.randf_range(range[0], range[1])
