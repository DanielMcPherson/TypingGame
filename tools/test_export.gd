extends SceneTree
## Headless check that every export preset ships the files the game reads at run time
## that Godot does not export by itself (they are not resources): the word type presets
## (words/types.cfg), the licence texts. Without words/types.cfg every word is an
## ordinary chaser, so the web build had no mini bosses, guards or final boss.
## godot --headless --path . --script res://tools/test_export.gd
const NEEDED := ["res://words/types.cfg", "res://words/SCOWL_COPYRIGHT.txt", "res://assets/fonts/russo_one_OFL.txt"]


func _initialize() -> void:
	var cfg := ConfigFile.new()
	var failures := 0
	if cfg.load("res://export_presets.cfg") != OK:
		push_error("FAIL: cannot read export_presets.cfg")
		quit(1)
		return
	for section in cfg.get_sections():
		if not section.begins_with("preset.") or section.ends_with(".options"):
			continue
		var name := str(cfg.get_value(section, "name"))
		var filters := str(cfg.get_value(section, "include_filter", "")).split(",", false)
		for path in NEEDED:
			var rel: String = str(path).trim_prefix("res://")
			var ok := false
			for f in filters:
				if rel.match(f.strip_edges()) or rel.get_file().match(f.strip_edges()):
					ok = true
			if not ok:
				failures += 1
				push_error("FAIL: preset %s does not include %s" % [name, rel])
	if failures == 0:
		print("export test OK")
		quit(0)
	else:
		quit(1)
