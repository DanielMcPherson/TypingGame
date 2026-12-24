extends Node
## Watch the automated player (res://autoplay/bot.gd) play a level, in the real game.
##
## Start it from the level select's "Bot" row, or with options:
##   web build:  index.html?bot=lazy&level=9  or  index.html#bot=lazy&level=9
##   short form: index.html#lazy-9, #pacifist-11, #normal-credits, #lazy-9-70 (70 wpm).
##               Use the short form on a claude.ai page: it passes only a plain #name
##               to the game, never a query string.
##   desktop:    typing.x86_64 -- bot=lazy level=9
##   editor:     godot --path . -- bot=lazy level=9
## Options:
##   bot       normal, pacifist, lazy or aggressive (see autoplay/bot.gd); none for no bot
##   level     tutorial or 0, 1 to 12, credits or 13 (default 1)
##   wpm       typing speed (default 50)
##   accuracy  chance each key is right (default 0.96)
##   speed     game speed, 0.5 to 3 (default 1)
##   seed      the bot's random seed (default 1)
## Every level starts as a new game, as the level select does. When the level ends the
## usual results screen shows, and the bot plays on into whatever is chosen there (Next
## Level, Retry). Going back to the main menu stops it.

const BOT_PATH := "res://autoplay/bot.gd"
const STYLES: Array[String] = ["normal", "pacifist", "lazy", "aggressive"]

## The playing style while watching; empty when no bot plays.
var style := ""
var wpm := 50.0
var accuracy := 0.96
var speed := 1.0
var seed := 1

var _scene: Node = null
var _bot: Node = null
var _runs := 0
var _layer: CanvasLayer
var _label: Label


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 90
	add_child(_layer)
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_label.offset_top = 14.0
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 26)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 8)
	_label.visible = false
	_layer.add_child(_label)
	var opts := read_options()
	if STYLES.has(str(opts.get("bot", ""))):
		_start_from.call_deferred(opts)


## Options from the page address (web) and the command line (after `--`).
static func read_options() -> Dictionary:
	var out := {}
	var parts: Array[String] = []
	for a in OS.get_cmdline_user_args():
		parts.append(a.trim_prefix("--"))
	for a in OS.get_cmdline_args():
		if a.begins_with("--bot=") or a.begins_with("--level="):
			parts.append(a.trim_prefix("--"))
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("window.location.search.substring(1) + '&' + window.location.hash.substring(1)", true)
		if q is String:
			parts.append_array(parse_query(q))
	for p in parts:
		var kv := p.split("=", true, 1)
		if kv.size() == 2:
			out[kv[0].strip_edges().to_lower()] = kv[1].strip_edges().to_lower()
	return out


## Options from a page address's query and hash: "bot=lazy&level=9", or the short form
## "lazy-9" / "normal-credits-70" (style-level[-wpm]).
static func parse_query(q: String) -> Array[String]:
	var parts: Array[String] = []
	for p in q.split("&", false):
		p = p.uri_decode()
		var short := p.split("-")
		if not p.contains("=") and short.size() >= 2 and STYLES.has(short[0].to_lower()):
			parts.append("bot=" + short[0])
			parts.append("level=" + short[1])
			if short.size() >= 3:
				parts.append("wpm=" + short[2])
		else:
			parts.append(p)
	return parts


## Level index from a level option: tutorial or 0, 1..12, credits or 13.
static func level_index(v: String) -> int:
	if v == "tutorial":
		return 0
	if v == "credits":
		return 13
	if v.begins_with("level"):
		v = v.substr(5)
	return clampi(int(v), 0, 13) if v.is_valid_int() else 1


func _start_from(opts: Dictionary) -> void:
	wpm = clampf(float(opts.get("wpm", "50")), 10.0, 200.0)
	accuracy = clampf(float(opts.get("accuracy", "0.96")), 0.5, 1.0)
	speed = clampf(float(opts.get("speed", "1")), 0.5, 3.0)
	seed = int(opts.get("seed", "1"))
	start(str(opts.bot), level_index(str(opts.get("level", "1"))))


## Start a level as a new game with a bot playing it (style "" or "none": no bot).
## Index 13 (past the last level) is the end credits.
func start(bot_style: String, index: int) -> void:
	style = bot_style if STYLES.has(bot_style) else ""
	_runs = 0
	Engine.time_scale = speed if style != "" else 1.0
	GameState.new_game()
	GameFlow.checkpoint = {}
	if index >= GameFlow.LEVELS.size():
		GameFlow.play_credits()
	else:
		GameFlow.start_level(index)


func stop() -> void:
	style = ""
	_label.visible = false
	Engine.time_scale = 1.0


func _process(_delta: float) -> void:
	var cur := get_tree().current_scene
	if cur == _scene:
		if _bot != null and not is_instance_valid(_bot):
			_bot = null
		return
	_scene = cur
	_bot = null
	if style == "" or cur == null:
		return
	if cur.scene_file_path == GameFlow.MAIN_MENU and _runs > 0:
		stop()
		return
	var player := cur.get_node_or_null("Player")
	if player == null:
		_label.visible = false  # results screen and the like: wait for the next level
		return
	_bot = (load(BOT_PATH) as Script).new()
	_bot.name = "WatchedBot"
	_bot.set("style", style)
	_bot.set("wpm", wpm)
	_bot.set("accuracy", accuracy)
	_bot.set("seed", seed * 100 + GameFlow.current_level * 7 + _runs)
	cur.add_child(_bot)
	_bot.call("setup", cur)
	_bot.tree_exiting.connect(_bot.release_all)  # let go of the movement keys with the level
	_runs += 1
	var where := "End credits" if GameFlow.in_credits or cur.scene_file_path == GameFlow.CREDITS \
		else ("Tutorial" if GameFlow.current_level == 0 else "Level %d" % GameFlow.current_level)
	_label.text = "%s bot playing  |  %s  |  %d wpm" % [style.capitalize(), where, int(wpm)] + ("  |  %sx speed" % str(speed) if speed != 1.0 else "")
	_label.visible = true
