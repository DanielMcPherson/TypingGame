extends Node2D
## End credits (GDD 9.4, reworked to Daniel's notes of Dec 20), played after the last
## level's airlock. The player flies a shuttle through open space: no walls.
##   1. Roll: the credits scroll up onto the screen and stop there. Nothing attacks.
##   2. Hold: the finished credits stay on screen for a few seconds.
##   3. Attack: the music changes, every word of the credits turns into the enemies'
##      font, and the words come off the screen at the player one after another, two of
##      them as mini bosses. New words follow from the edges, faster and faster, until the
##      player dies. Nothing explains it.
## The player has the standard gun and nothing else: no grenades, special weapons,
## shield or pickups. Death goes to the results screen as "THE END" with the final score.
## The roll's lines are the ones CREDITS.md says must be shown; keep the two in step.

signal phase_changed(phase: int)

enum Phase { ROLL, HOLD, ATTACK }

const SCREEN := Vector2(1920, 1080)
const MARGIN := 72.0
## The roll starts below the screen and rises at ROLL_SPEED px/s until it is in place.
const ROLL_SPEED := 75.0
## Seconds the finished credits stay still before the music changes; then the change
## of font, then the first word attacks.
const HOLD_TIME := 4.0
const TURN_DELAY := 1.0
const FLICKER_TIME := 1.2
const FIRST_ATTACK := 1.0

const TITLE_FONT := preload("res://assets/fonts/kenney_future.ttf")
const LINE_FONT := preload("res://assets/fonts/chakra_petch_medium.ttf")
## What the enemies are written in (words/Word.tscn) and the mini bosses' face.
const WORD_FONT := preload("res://assets/fonts/chakra_petch_semibold.ttf")
const MINIBOSS_FONT := preload("res://assets/fonts/russo_one.ttf")
const HEADING_COLOR := Color(1.0, 0.75, 0.3)
const LINE_COLOR := Color(0.85, 0.9, 1.0)

## [heading, lines] blocks: the title across the top, then two columns, then a footer.
const TITLE := ["TYPING GAME", ["a game by Daniel McPherson"]]
const LEFT := [
	["MADE WITH", ["Godot Engine (MIT licence)"]],
	["ART", ["Sci-fi tilesets and objects by DithArt (derived for this game)",
		"Astronaut, interface and icons by Kenney (kenney.nl), CC0"]],
	["FONTS", ["Chakra Petch, Russo One and Share Tech Mono (SIL Open Font Licence)",
		"Kenney Future (CC0)   Commodore 64 Rounded by Devin Cook"]],
]
const RIGHT := [
	["MUSIC", ["Music by Kevin MacLeod (incompetech.com), licensed under CC BY 4.0"]],
	["WORDS", ["SCOWL word lists by Kevin Atkinson (wordlist.aspell.net)"]],
	["SOUND", ["Hubert Ekvall (CC0)   Kenney (CC0)"]],
]
const FOOTER := "Full notices are under Licences in the main menu."
const COLUMNS := [500.0, 1420.0]
const COLUMN_TOP := 250.0
const HEADING_SIZE := 34
const LINE_SIZE := 24
const BLOCK_GAP := 34.0

## Credit words that attack as mini bosses (bigger, and they shed words as they are shot).
const MINIBOSSES := ["mcpherson", "godot"]
## Where in the order they come off the screen (the 15th and the 30th word).
const MINIBOSS_AT := [14, 29]

## Credit words come off the screen one after another, the gap shrinking to a floor.
const RELEASE_START := 2.6
const RELEASE_FLOOR := 1.2
const RELEASE_RAMP := 0.03  # seconds off the gap per word released

## New words from the edges, starting a little after the attack begins: a spawn every
## `interval`, shrinking from the start to the floor over time.
const EDGE_DELAY := 40.0
const EDGE_START := 2.6
const EDGE_FLOOR := 0.45
const EDGE_RAMP := 0.012  # seconds off the interval per second of attack
const MINIBOSS_EVERY := 40.0

## Music tracks: the menu's calm song for the roll, another for the attack.
const MUSIC_ROLL := 0
const MUSIC_ATTACK := 3

var phase := Phase.ROLL
var attack_time := 0.0
var rng := RandomNumberGenerator.new()

var _roll: Node2D
## The credits as single words: {label, text (what attacks, "" if it never does), centre}.
var _pieces: Array[Dictionary] = []
## Pieces still on the screen waiting to attack, in the order they will.
var _queue: Array[Dictionary] = []
var _released := 0
var _hold_left := 0.0
var _timer := 0.0
var _edge_timer := 0.0
var _miniboss_timer := 0.0

@onready var player: CharacterBody2D = $Player
@onready var spawner: Node = $WordSpawner
@onready var words: Node2D = $Words


func _ready() -> void:
	rng.randomize()
	process_physics_priority = 100  # after the player moves, so the clamp holds
	GameFlow.enter_credits()
	GameState.reset_level_stats()
	GameState.strip_loadout()
	GameState.health = GameState.max_health
	GameState.health_changed.emit(GameState.health, GameState.max_health)
	Music.play(MUSIC_ROLL)
	_dress_player()
	_build_roll()


## The player keeps typing and moving; only the astronaut is swapped for a shuttle.
func _dress_player() -> void:
	var astronaut := player.get_node_or_null("AnimatedSprite2D") as CanvasItem
	if astronaut:
		astronaut.visible = false
	var ship := Sprite2D.new()
	ship.name = "Shuttle"
	ship.texture = load("res://assets/gfx/shuttle.png")
	player.add_child(ship)
	player.move_child(ship, 0)
	player.rotation = -PI / 2.0


# --- the roll ---------------------------------------------------------------------

func _build_roll() -> void:
	_roll = Node2D.new()
	_roll.name = "Roll"
	_roll.z_index = 5
	add_child(_roll)
	var music_line := ""
	if Music.layered():
		# Ovani's layered placeholder songs are playing, not the prototype's tracks.
		music_line = "Music by Ovani Sound (ovanisound.com)"
	_add_line(TITLE[0], TITLE_FONT, 60, HEADING_COLOR, SCREEN.x * 0.5, 70.0)
	_add_line(TITLE[1][0], LINE_FONT, 32, LINE_COLOR, SCREEN.x * 0.5, 150.0)
	var bottom := 0.0
	for c in 2:
		var y := COLUMN_TOP
		for block in (LEFT if c == 0 else RIGHT):
			y = _add_block(block, COLUMNS[c], y, music_line)
		bottom = maxf(bottom, y)
	_add_line(FOOTER, LINE_FONT, LINE_SIZE, LINE_COLOR.darkened(0.25), SCREEN.x * 0.5, bottom + 10.0)
	# Everything starts just below the screen and rises into place.
	_roll.position = Vector2(0, SCREEN.y)


func _add_block(block: Array, x: float, y: float, music_line: String) -> float:
	var heading: String = block[0]
	_add_line(heading, TITLE_FONT, HEADING_SIZE, HEADING_COLOR, x, y)
	y += HEADING_SIZE * 1.5
	for line in block[1]:
		var text: String = line
		if heading == "MUSIC" and music_line != "":
			text = music_line
		_add_line(text, LINE_FONT, LINE_SIZE, LINE_COLOR, x, y)
		y += LINE_SIZE * 1.5
	return y + BLOCK_GAP


## One line of the credits, centred on x with its top at y, laid out one label per
## word so each word can later leave the screen on its own.
func _add_line(text: String, font: Font, size: int, color: Color, x: float, y: float) -> void:
	var space := font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var tokens := text.split(" ", false)
	var widths: Array[float] = []
	var total := 0.0
	for t in tokens:
		var wd := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		widths.append(wd)
		total += wd
	total += space * maxf(tokens.size() - 1, 0)
	var left := x - total * 0.5
	for i in tokens.size():
		var label := Label.new()
		label.text = tokens[i]
		var settings := LabelSettings.new()
		settings.font = font
		settings.font_size = size
		settings.font_color = color
		label.label_settings = settings
		label.position = Vector2(left, y)
		_roll.add_child(label)
		_pieces.append({"label": label, "text": "", "centre": Vector2(left + widths[i] * 0.5, y + size * 0.7)})
		left += widths[i] + space


# --- the turn ---------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_clamp_player()
	match phase:
		Phase.ROLL:
			_roll.position.y = maxf(0.0, _roll.position.y - ROLL_SPEED * delta)
			if _roll.position.y <= 0.0:
				phase = Phase.HOLD
				_hold_left = HOLD_TIME
				phase_changed.emit(phase)
		Phase.HOLD:
			_hold_left -= delta
			if _hold_left <= 0.0:
				_start_attack()
		Phase.ATTACK:
			attack_time += delta
			_timer -= delta
			if not _queue.is_empty() and _timer <= 0.0:
				_release(_queue.pop_front())
				_released += 1
				_timer = maxf(RELEASE_FLOOR, RELEASE_START - _released * RELEASE_RAMP)
			if attack_time >= EDGE_DELAY:
				_edge_timer -= delta
				_miniboss_timer -= delta
				if _edge_timer <= 0.0:
					_spawn_edge(_edge_type())
					var t := attack_time - EDGE_DELAY
					_edge_timer = maxf(EDGE_FLOOR, EDGE_START - t * EDGE_RAMP)
				if _miniboss_timer <= 0.0:
					_spawn_edge("miniboss")
					_miniboss_timer = MINIBOSS_EVERY


func _clamp_player() -> void:
	player.global_position = player.global_position.clamp(Vector2(MARGIN, MARGIN), SCREEN - Vector2(MARGIN, MARGIN))


## The music changes, the credits change their font, and they come for the player.
func _start_attack() -> void:
	phase = Phase.ATTACK
	attack_time = -(TURN_DELAY + FLICKER_TIME + FIRST_ATTACK)
	_timer = TURN_DELAY + FLICKER_TIME + FIRST_ATTACK
	_edge_timer = 0.0
	_miniboss_timer = MINIBOSS_EVERY
	Music.play(MUSIC_ATTACK)
	_choose_attackers()
	var t := create_tween()
	t.tween_interval(TURN_DELAY)
	t.tween_callback(_transform)
	phase_changed.emit(phase)


## Which pieces attack, and in what order: every word with two or more letters, once
## each (a second "by" or "kenney" just fades away). The rest fade at the change.
func _choose_attackers() -> void:
	var used := {}
	for p in _pieces:
		var t := _letters(str(p.label.text))
		if t.length() >= 2 and not used.has(t):
			used[t] = true
			p.text = t
			_queue.append(p)
	_queue.shuffle()
	# The mini bosses come once the player has had a few ordinary words.
	for i in MINIBOSSES.size():
		var name: String = MINIBOSSES[i]
		for j in _queue.size():
			if _queue[j].text == name:
				var p: Dictionary = _queue.pop_at(j)
				_queue.insert(mini(_queue.size(), MINIBOSS_AT[i]), p)
				break


## The word a credit token becomes: its longest run of letters, lower case
## ("(wordlist.aspell.net)" -> "wordlist", "Sci-fi" -> "sci", "4.0" -> "").
static func _letters(token: String) -> String:
	var best := ""
	var run := ""
	for ch in token.to_lower() + " ":
		if ch >= "a" and ch <= "z":
			run += ch
		else:
			if run.length() > best.length():
				best = run
			run = ""
	return best


## The credits flicker between their own fonts and the enemies' and settle as enemies:
## white, in the words' face, the mini bosses in theirs. Pieces that will not attack fade.
func _transform() -> void:
	var fade := create_tween().set_parallel(true)
	for p in _pieces:
		var label: Label = p.label
		if not is_instance_valid(label):
			continue
		if p.text == "":
			fade.tween_property(label, "modulate:a", 0.0, FLICKER_TIME)
			continue
		# The enemies' face at the credit's own size (32 at most), so the words keep their
		# places on the screen; a word grows to full size when it comes off the screen.
		var enemy := LabelSettings.new()
		var boss := str(p.text) in MINIBOSSES
		enemy.font = MINIBOSS_FONT if boss else WORD_FONT
		enemy.font_size = mini(label.label_settings.font_size, 32)
		enemy.font_color = Color.WHITE
		p["own"] = label.label_settings
		p["own_text"] = label.text
		p["enemy"] = enemy
	var flicks := 6
	for i in flicks + 1:
		var as_enemy := i % 2 == 0 or i == flicks
		get_tree().create_timer(FLICKER_TIME * float(i) / flicks, false, true).timeout.connect(_show_as.bind(as_enemy))


func _show_as(as_enemy: bool) -> void:
	for p in _pieces:
		if p.text == "" or not p.has("enemy"):
			continue
		var label: Label = p.label
		if not is_instance_valid(label):
			continue
		label.label_settings = p.enemy if as_enemy else p.own
		label.text = p.text if as_enemy else p.own_text
		# Keep each word centred where it was as its size changes.
		var size := label.get_minimum_size()
		label.size = size
		label.position = p.centre - size * 0.5


## A credit word leaves the screen and attacks from where it stood.
func _release(p: Dictionary) -> void:
	var label: Label = p.label
	var pos: Vector2 = p.centre + _roll.position
	if is_instance_valid(label):
		label.queue_free()
	# They start close to the player, so they walk rather than run.
	var type_name := "miniboss" if str(p.text) in MINIBOSSES else "grunt"
	var spec := WordTypes.resolve(type_name, {"speed": "slow"})
	spec["loot"] = "0"
	spawner.spawn_typed(pos, spec, {"word": p.text})


func _edge_type() -> String:
	var r := rng.randf()
	var t := maxf(attack_time - EDGE_DELAY, 0.0)
	var fast_share := clampf(0.2 + t / 300.0, 0.2, 0.6)
	if r < fast_share:
		return "fast_short"
	if r < fast_share + 0.1:
		return "shooter"
	if r < fast_share + 0.25:
		return "slow_long"
	return "grunt"


## A new word comes in from just off one edge of the screen, mostly the top.
func _spawn_edge(type_name: String) -> Node:
	var spec := WordTypes.resolve(type_name)
	spec["loot"] = "0"
	var pos: Vector2
	var edge := rng.randf()
	if edge < 0.7:
		pos = Vector2(rng.randf_range(160, SCREEN.x - 160), -50)
	elif edge < 0.85:
		pos = Vector2(-120, rng.randf_range(80, SCREEN.y * 0.6))
	else:
		pos = Vector2(SCREEN.x + 120, rng.randf_range(80, SCREEN.y * 0.6))
	return spawner.spawn_typed(pos, spec)


## Credit words still on the screen, waiting their turn (for tests and the bot).
func waiting() -> int:
	return _queue.size()
