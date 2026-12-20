class_name EncounterDirector
extends Node
## Runs a level's encounters from the spawn/stream rules the builder baked into
## each Room node's metadata ("spawns", "streams"; see tools/README.md).
##
## Events are strings: "start", "enter:Room2", "exit:Room2", "trigger:Room2.t1",
## "hit:Room2.1", "cleared:Room2.1", "pickup:Grenade1", "panel:Doorlock", "rescued:Npc1", "died:Npc1".
## Other systems raise events with
##   get_tree().call_group("encounter_director", "fire_event", "pickup:Grenade1")

signal group_spawned(key: String, words: Array)
signal event_fired(event: String)

var rules: Array[Dictionary] = []
var streams: Array[Dictionary] = []
var alive := {}        # group key -> Array of live words
var spawned := {}      # group key -> total spawned
var inside := {}       # room name -> bool
var fired_events := {}

var _spawner: Node
var _local_types := {}
var _rooms := {}


func _ready() -> void:
	add_to_group("encounter_director")
	var root := get_parent()
	_spawner = root.get_node_or_null("WordSpawner") if root else null
	if _spawner == null:
		_spawner = get_tree().get_first_node_in_group("word_spawner")
	_local_types = root.get_meta("word_types", {}) if root else {}
	for room in get_tree().get_nodes_in_group("rooms"):
		_rooms[room.name] = room
		room.player_entered.connect(func(r): inside[r.name] = true; fire_event("enter:%s" % r.name))
		room.player_exited.connect(func(r): inside[r.name] = false; fire_event("exit:%s" % r.name))
		for rule in room.get_meta("spawns", []):
			rules.append(_make_rule(room, rule))
		for st in room.get_meta("streams", []):
			streams.append(_make_stream(room, st))
		_add_default_rules(room)
		var triggers := room.get_node_or_null("Triggers")
		if triggers:
			for area in triggers.get_children():
				if area is Area2D:
					area.body_entered.connect(_on_trigger_body.bind(room.name, area.name))
	# A retry from the final level's checkpoint skips everything before it.
	var cp: Dictionary = GameFlow.checkpoint
	if root and not cp.is_empty() and cp.get("level", "") == root.scene_file_path:
		call_deferred("fast_forward", cp.get("events", []))
	call_deferred("_spawn_staged")
	call_deferred("fire_event", "start")


## Staged rules put their words in the room at level start, dormant; the rule's
## event wakes them instead of spawning. The player finds words already there.
func _spawn_staged() -> void:
	for rule in rules:
		if (rule.staged or rule.sleeping) and not rule.fired:
			_spawn_rule(rule, true)


## Checkpoint restore (SelfDestruct): mark every event in `events` as already
## fired, so nothing they would spawn appears again, and clear away the staged
## words of rules they had woken. The world after the checkpoint is left to run.
func fast_forward(events: Array) -> void:
	for e in events:
		fired_events[e] = true
		for rule in rules:
			if rule.event == e and not rule.fired:
				rule.fired = true
				for w in rule.words:
					if is_instance_valid(w):
						w.queue_free()
				rule.words = []
	# Rooms the player had already entered: their streams stay quiet unless the
	# player goes back in.
	for st in streams:
		if events.has("enter:%s" % st.room.name):
			st.clock = 0.0


func fire_event(event: String) -> void:
	if fired_events.has(event):
		return
	fired_events[event] = true
	event_fired.emit(event)
	# Pickups are named Room_TypeN: taking any of a room's pickups also raises looted:Room.
	if event.begins_with("pickup:") and event.contains("_"):
		fire_event.call_deferred("looted:" + event.substr(7).get_slice("_", 0))
	for rule in rules:
		if not rule.fired and rule.event == event:
			rule.fired = true
			# Events often arrive from Area2D signals during the physics flush, when
			# bodies cannot be added; always spawn on the next idle frame.
			if rule.staged or rule.sleeping:
				if rule.delay > 0.0:
					get_tree().create_timer(rule.delay).timeout.connect(_wake_rule.bind(rule))
				else:
					_wake_rule.call_deferred(rule)
			elif rule.delay > 0.0:
				get_tree().create_timer(rule.delay).timeout.connect(_spawn_rule.bind(rule))
			else:
				_spawn_rule.call_deferred(rule)


func _process(delta: float) -> void:
	for st in streams:
		if not inside.get(st.room.name, false):
			continue
		if st.total > 0 and spawned.get(st.key, 0) >= st.total:
			continue
		if not st.stop.is_empty() and fired_events.has(st.stop):
			continue
		if not st.start.is_empty() and not fired_events.has(st.start):
			continue
		st.clock += delta
		if st.clock < st.every:
			continue
		if alive.get(st.key, []).size() >= st.max:
			continue
		st.clock = randf_range(-st.jitter, st.jitter) * st.every
		var markers: Array = st.room.spawn_points(st.group)
		var player := get_tree().get_first_node_in_group("player") as Node2D
		var usable := []
		for m in markers:
			if player == null or player.global_position.distance_to(m.global_position) > 200.0:
				usable.append(m)
		if usable.is_empty():
			continue
		var m: Marker2D = usable[randi() % usable.size()]
		var extra := {}
		if m.has_meta("emerge_from"):
			extra["emerge_from"] = m.get_meta("emerge_from")
		_spawn_one(st.key, m.global_position, st.spec, extra)


# --- internals ----------------------------------------------------------------

func _make_rule(room: Node, raw: Dictionary) -> Dictionary:
	var options: Dictionary = raw.get("options", {})
	var spec := WordTypes.resolve(str(raw.get("type", "grunt")), options, _local_types)
	var sleeping := str(options.get("sleeping", "false")).to_lower() in ["true", "1", "yes"]
	# Sleepers ignore the default `enter`: only a trigger named on the line wakes them.
	var trigger := str(raw.get("trigger", "enter"))
	if sleeping and trigger == "enter":
		trigger = "never"
	return {
		"room": room, "group": int(raw.get("group", 1)),
		"key": "%s.%d" % [room.name, int(raw.get("group", 1))],
		"spec": spec, "event": event_for(trigger, room.name),
		"delay": str(options.get("delay", "0")).to_float(),
		"staged": str(options.get("staged", "false")).to_lower() in ["true", "1", "yes"],
		"words": [],
		"count": int(str(options.get("count", "0"))),
		"word": str(options.get("word", "")),
		# Sleeping words (GDD 5.7) are placed at level start like staged words but do
		# not wake on sight; their trigger (default never) wakes them all at once.
		"sleeping": str(options.get("sleeping", "false")).to_lower() in ["true", "1", "yes"],
		# A phrase (GDD 3, 9.5): one word per marker, read left to right then top to
		# bottom; underscores stand for spaces (`phrase=go_back`).
		"phrase": str(options.get("phrase", "")).replace("_", " ").split(" ", false),
		"fired": false,
	}


func _make_stream(room: Node, raw: Dictionary) -> Dictionary:
	var options: Dictionary = raw.get("options", {})
	return {
		"room": room, "group": int(raw.get("group", 1)),
		"key": "%s.%d" % [room.name, int(raw.get("group", 1))],
		"spec": WordTypes.resolve(str(raw.get("type", "grunt")), options, _local_types),
		"every": maxf(str(options.get("every", "2")).to_float(), 0.1),
		"max": int(str(options.get("max", "6"))),
		"total": int(str(options.get("total", "0"))),
		# Ragged packs (GDD 5.8): each gap is `every` give or take this fraction.
		"jitter": clampf(str(options.get("jitter", "0")).to_float(), 0.0, 0.95),
		# A stream can be turned off for good (`stop=opened(Valve)`, GDD 9.4's valve).
		"stop": event_for(str(options.get("stop")), room.name) if options.has("stop") else "",
		# ...and held back until an event (`start=looted(LootRoom)`, the Long Hallway's trap).
		"start": event_for(str(options.get("start")), room.name) if options.has("start") else "",
		"clock": 0.0,
	}


## Groups that have markers but no rule: a grunt per marker when the player enters.
func _add_default_rules(room: Node) -> void:
	var covered := {}
	for r in rules:
		if r.room == room:
			covered[r.group] = true
	for st in streams:
		if st.room == room:
			covered[st.group] = true
	var locations := room.get_node_or_null("SpawnLocations")
	if locations == null:
		return
	for g in locations.get_children():
		var n := String(g.name)
		if n.begins_with("Group") and g.get_child_count() > 0:
			var idx := n.substr(5).to_int()
			if not covered.has(idx):
				rules.append(_make_rule(room, {"group": idx, "type": "grunt", "trigger": "enter", "options": {}}))


## Trigger text from a level file -> event string. `room_name` resolves bare
## `enter`/`exit`; prompts use the explicit enter(Room)/exit(Room) forms.
static func event_for(trigger: String, room_name: String) -> String:
	var t := trigger.strip_edges()
	if t == "start" or t == "self_destruct" or t == "never":
		return t
	if t == "enter" or t == "exit":
		return "%s:%s" % [t, room_name]
	var m := RegEx.create_from_string("^(hit|cleared|pickup|panel|opened|enter|exit|died|rescued|fled|looted)\\((.+)\\)$").search(t)
	if m:
		return "%s:%s" % [m.get_string(1), m.get_string(2).strip_edges()]
	if t.contains(".t"):
		return "trigger:%s" % t
	push_warning("EncounterDirector: unknown trigger '%s' (%s)" % [trigger, room_name])
	return "never"


func _on_trigger_body(body: Node2D, room_name: String, area_name: String) -> void:
	if body.is_in_group("player"):
		fire_event("trigger:%s.%s" % [room_name, area_name])


func _wake_rule(rule: Dictionary) -> void:
	for w in rule.words:
		if is_instance_valid(w) and w.has_method("wake"):
			w.wake()
	rule.words = []


func _spawn_rule(rule: Dictionary, dormant := false) -> void:
	if _spawner == null:
		push_error("EncounterDirector: no WordSpawner in the level")
		return
	var markers: Array = rule.room.spawn_points(rule.group)
	if markers.is_empty():
		push_warning("EncounterDirector: %s has no markers" % rule.key)
		return
	var route: Array = []
	for m in markers:
		route.append(m.global_position)
	if rule.count > 0 and rule.count < markers.size():
		markers = markers.duplicate()
		markers.shuffle()
		markers = markers.slice(0, rule.count)
	if not rule.phrase.is_empty():
		markers = markers.duplicate()
		markers.sort_custom(func(a, b): return a.global_position.y < b.global_position.y - 32.0 or (absf(a.global_position.y - b.global_position.y) <= 32.0 and a.global_position.x < b.global_position.x))
		markers = markers.slice(0, rule.phrase.size())
	var words := []
	var index := 0
	for m in markers:
		var extra := {"route": route}
		if m.has_meta("emerge_from"):
			extra["emerge_from"] = m.get_meta("emerge_from")
		if not rule.word.is_empty():
			extra["word"] = rule.word
		if index < rule.phrase.size():
			extra["word"] = str(rule.phrase[index]).to_lower()
		index += 1
		var w := _spawn_one(rule.key, m.global_position, rule.spec, extra)
		if rule.sleeping and w.has_method("sleep"):
			w.sleep()
		elif dormant and w.has_method("set_dormant"):
			w.set_dormant(true)
		words.append(w)
	if dormant:
		rule.words = words
	group_spawned.emit(rule.key, words)


func _spawn_one(key: String, pos: Vector2, spec: Dictionary, extra: Dictionary) -> Node:
	extra["group"] = key
	var w: Node = _spawner.spawn_typed(pos, spec, extra)
	if extra.has("emerge_from") and w.has_method("emerge_from"):
		w.emerge_from(extra.emerge_from, pos)
	if not alive.has(key):
		alive[key] = []
	alive[key].append(w)
	spawned[key] = spawned.get(key, 0) + 1
	w.letter_removed.connect(func(_w, _l, _d): fire_event("hit:%s" % key))
	w.destroyed.connect(func(word, _k): _on_word_gone(key, word))
	w.tree_exiting.connect(func(): _on_word_gone(key, w))
	return w


func _on_word_gone(key: String, word: Node) -> void:
	if not alive.has(key) or not alive[key].has(word):
		return
	alive[key].erase(word)
	if alive[key].is_empty():
		fire_event("cleared:%s" % key)
