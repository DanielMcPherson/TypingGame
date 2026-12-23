extends SceneTree
## Playtest every level with the automated player (tools/autoplay/bot.gd) and report
## how it went: finished or not, deaths, time, damage taken, words and mistakes.
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/autoplay.gd -- \
##       [wpm=45] [accuracy=0.96] [levels=1-12] [mode=campaign|fresh] [seed=1] \
##       [tries=3] [limit=900] [style=normal] [heat=0] [out=/tmp/autoplay.json]
## Level 13 is the end credits (levels=13): the bot types until it dies.
## style: normal, pacifist, lazy or aggressive (see tools/autoplay/bot.gd).
## heat=1 adds a "heat" record to each attempt, in cells: the player's trail (a sample
## every half second), where damage was taken, where it stood still, and where the words
## it left alive were first seen. tools/py/heatmap.py draws them over the level map.
##
## campaign: one run through the game as a player would have it: health, grenades, ammo,
##   weapons and the companion carry from level to level, and a death retries the level
##   from how the player came in (the checkpoint, in Level 12), up to `tries` times.
## fresh: every level starts from a new game (full health, nothing carried), so each
##   level is measured on its own.
## `limit` is the most seconds of game time per attempt. Runs at the fixed 60 fps as fast
## as the machine allows.

var BOT: Script

var _opts := {"wpm": "45", "accuracy": "0.96", "levels": "1-12", "mode": "campaign", "seed": "1", "tries": "3", "limit": "900", "out": "", "trace": "0", "wpm_list": "", "style": "normal", "heat": "0"}
var _queue: Array[int] = []
var _flow: Node
var _gs: Node
var _scene: Node
var _bot: Node
var _attempt := 0
var _time := 0.0
var _min_health := 0.0
var _healed := 0.0
var _last_health := 0.0
var _results: Array = []
var _outcome := ""
## Heat logging (heat=1), all in cells.
var _heat_clock := 0.0
var _trail: Array = []
var _hits: Array = []
var _stalls: Array = []
var _stall_from := Vector2.INF
var _stall_time := 0.0
var _hurt := 0.0
var _first_seen := {}  # word instance id -> [cell x, cell y, word]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			_opts[kv[0]] = kv[1]
	BOT = load("res://tools/autoplay/bot.gd")
	_flow = root.get_node("GameFlow")
	_gs = root.get_node("GameState")
	_flow.transitions_enabled = false
	var spec: String = _opts.levels
	for part in spec.split(","):
		if part.contains("-"):
			var ab := part.split("-")
			for i in range(int(ab[0]), int(ab[1]) + 1):
				_queue.append(i)
		else:
			_queue.append(int(part))
	_flow.level_completed.connect(func(): _outcome = "complete")
	_flow.level_failed.connect(func(): if _outcome.is_empty(): _outcome = "died")
	_gs.new_game()
	_start(_queue[0], true)


func _start(index: int, first_attempt: bool) -> void:
	if first_attempt:
		_attempt = 0
		if _opts.mode == "fresh":
			_gs.new_game()
			_flow.checkpoint = {}
		_flow.set("_ending", false)
		_flow.current_level = index
	_attempt += 1
	_outcome = ""
	_time = 0.0
	_healed = 0.0
	if index == 13:
		_flow.in_credits = true
	_scene = (load(_level_path(index)) as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_bot = BOT.new()
	_bot.name = "AutoPlayer"
	_bot.set("wpm", float(_opts.wpm))
	_bot.set("accuracy", float(_opts.accuracy))
	_bot.set("seed", int(_opts.seed) * 100 + index * 7 + _attempt)
	_bot.set("trace", _opts.trace == "1")
	_bot.set("style", str(_opts.style))
	_scene.add_child(_bot)
	_bot.call("setup", _scene)
	_min_health = _gs.health
	_last_health = _gs.health
	_heat_clock = 0.0
	_trail = []
	_hits = []
	_stalls = []
	_stall_from = Vector2.INF
	_stall_time = 0.0
	_hurt = 0.0
	_first_seen = {}


func _player_cell() -> Vector2:
	var p := _scene.get_node_or_null("Player") as Node2D
	return p.global_position / 64.0 if p else Vector2.ZERO


func _log_heat(delta: float) -> void:
	var c := _player_cell()
	if _gs.health < _last_health:
		_hurt += _last_health - _gs.health
	# A stall: three seconds or more within half a cell of one spot.
	if _stall_from != Vector2.INF and c.distance_to(_stall_from) < 0.5:
		_stall_time += delta
	else:
		if _stall_time >= 3.0:
			_stalls.append([snappedf(_stall_from.x, 0.1), snappedf(_stall_from.y, 0.1), snappedf(_stall_time, 0.1)])
		_stall_from = c
		_stall_time = 0.0
	_heat_clock -= delta
	if _heat_clock > 0.0:
		return
	_heat_clock = 0.5
	_trail.append([snappedf(c.x, 0.1), snappedf(c.y, 0.1)])
	if _hurt > 0.0:
		_hits.append([snappedf(c.x, 0.1), snappedf(c.y, 0.1), snappedf(_hurt, 0.1)])
		_hurt = 0.0
	for w in root.get_tree().get_nodes_in_group("words"):
		if not is_instance_valid(w) or w.get("sleeping") or w.get("dormant") or w.get("kind") == "letter":
			continue
		var id := w.get_instance_id()
		if not _first_seen.has(id) and w.is_on_screen():
			var wc := (w as Node2D).global_position / 64.0
			_first_seen[id] = [snappedf(wc.x, 0.1), snappedf(wc.y, 0.1), str(w.get("original"))]


func _heat_record() -> Dictionary:
	if _hurt > 0.0:
		var c := _player_cell()
		_hits.append([snappedf(c.x, 0.1), snappedf(c.y, 0.1), snappedf(_hurt, 0.1)])
		_hurt = 0.0
	if _stall_time >= 3.0:
		_stalls.append([snappedf(_stall_from.x, 0.1), snappedf(_stall_from.y, 0.1), snappedf(_stall_time, 0.1)])
	var skipped := []
	for id in _first_seen:
		var w = instance_from_id(id)
		if w != null and is_instance_valid(w) and not w.is_queued_for_deletion() and not w.get("_dying"):
			skipped.append(_first_seen[id])
	return {"trail": _trail, "hits": _hits, "stalls": _stalls, "skipped": skipped, "end": [snappedf(_player_cell().x, 0.1), snappedf(_player_cell().y, 0.1)]}


## Level 13 is the end credits: the bot types until it dies, and "time" is how long it lasted.
func _level_path(index: int) -> String:
	return _flow.CREDITS if index == 13 else _flow.LEVELS[index]


func _physics_process(delta: float) -> bool:
	if _scene == null:
		return false
	_time += delta
	if _gs.health > _last_health:
		_healed += _gs.health - _last_health
	if _opts.heat == "1":
		_log_heat(delta)
	_last_health = _gs.health
	_min_health = minf(_min_health, _gs.health)
	if _outcome.is_empty() and _time > float(_opts.limit):
		_outcome = "timeout"
	if _outcome.is_empty():
		return false
	_finish_attempt()
	return false


func _finish_attempt() -> void:
	if _bot == null:
		quit(1)
		return
	var index: int = _flow.current_level
	var name: String = _level_path(index).get_file().get_basename()
	var r := {
		"level": name, "style": str(_opts.style), "wpm": float(_opts.wpm), "accuracy": float(_opts.accuracy), "attempt": _attempt, "outcome": _outcome, "time": snappedf(_time, 0.1),
		"damage": snappedf(_gs.damage_taken, 0.1), "healed": snappedf(_healed, 0.1),
		"min_health": snappedf(_min_health, 0.1), "health_end": snappedf(_gs.health, 0.1),
		"words": _gs.words, "keys": _gs.keys, "mistakes": _gs.mistakes,
		"grenades": _bot.get("grenades_thrown"), "pushes": _bot.get("pushes"), "retreats": _bot.get("retreats"), "left": _bot.get("left_at_seal"), "escapes": _bot.get("escapes"),
		"max_close": _bot.get("max_close"), "stand": snappedf(_bot.get("stand_time_total"), 0.1),
		"note": _bot.get("note"), "heat": _heat_record() if _opts.heat == "1" else null, "rooms": _bot.get("room_damage"), "seen": (_bot.get("seen") as Dictionary).keys(), "pos": str((_scene.get_node("Player") as Node2D).global_position / 64.0),
	}
	_results.append(r)
	print(JSON.stringify(r))
	_bot.call("release_all")
	_scene.queue_free()
	_scene = null
	var outcome := _outcome
	await process_frame
	if outcome == "died" and _attempt < int(_opts.tries):
		_flow.restart_level()  # puts the player back as they came in (or at the checkpoint)
		_flow.set("_ending", false)
		_start(index, false)
		return
	if outcome != "complete" and _opts.mode == "campaign":
		# A run that cannot finish a level stops there; carry on fresh so the rest is measured.
		_gs.new_game()
		_flow.checkpoint = {}
	_queue.pop_front()
	if _queue.is_empty():
		_done()
		return
	if _opts.mode == "campaign" and outcome == "complete":
		_gs.apply_health_floor()
	_start(_queue[0], true)


func _done() -> void:
	if not str(_opts.out).is_empty():
		var f := FileAccess.open(_opts.out, FileAccess.WRITE)
		f.store_string(JSON.stringify(_results, "  "))
	quit(0)
