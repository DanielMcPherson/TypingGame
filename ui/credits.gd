extends Node2D
## End credits (GDD 9.4), played after the last level's airlock.
## The player flies a shuttle through open space: no walls, words chase straight.
##   1. Calm: the credits drift past for about half a minute. Nothing attacks.
##   2. The turn: the remaining names come back as attacking words, two as mini bosses.
##   3. Endless: ordinary words, faster and thicker, until the player dies.
## Death goes to the results screen as "THE END" with the final score.
## The calm roll's lines are the ones CREDITS.md says must be shown; keep the two in step.

signal phase_changed(phase: int)

enum Phase { CALM, TURN, ENDLESS }

const SCREEN := Vector2(1920, 1080)
const MARGIN := 72.0
## Calm roll speed in px/s, and the gap between blocks.
const ROLL_SPEED := 110.0
const BLOCK_GAP := 150.0

## Calm roll: a heading then its lines.
const ROLL := [
	["TYPING GAME", ["a game by Daniel McPherson"]],
	["MADE WITH", ["Godot Engine (MIT licence)"]],
	["ART", ["Sci-fi tilesets and objects by DithArt (derived for this game)",
		"Astronaut, interface and icons by Kenney (kenney.nl), CC0"]],
	["FONTS", ["Chakra Petch, Russo One and Share Tech Mono (SIL Open Font Licence)",
		"Kenney Future (CC0)   Commodore 64 Rounded by Devin Cook"]],
	["MUSIC", ["Music by Kevin MacLeod (incompetech.com), licensed under CC BY 4.0"]],
	["WORDS", ["SCOWL word lists by Kevin Atkinson (wordlist.aspell.net)"]],
	["SOUND", ["Hubert Ekvall (CC0)   Kenney (CC0)"]],
	["", ["Full notices are under Licences in the main menu."]],
]

## The turn: names that come back as words. "miniboss" ones shed words as they are shot.
const ATTACKERS := [
	["kenney", "grunt"], ["fonts", "fast_short"], ["scowl", "grunt"], ["ekvall", "grunt"],
	["godot", "miniboss"], ["chakra", "fast_short"], ["russo", "fast_short"], ["macleod", "grunt"],
	["incompetech", "slow_long"], ["atkinson", "grunt"], ["dithart", "miniboss"], ["licence", "grunt"],
]
const ATTACK_INTERVAL := 1.5

## Endless: a spawn every `interval`, shrinking from the start to the floor over time.
const ENDLESS_START := 1.7
const ENDLESS_FLOOR := 0.45
const ENDLESS_RAMP := 0.012  # seconds off the interval per second survived
const MINIBOSS_EVERY := 40.0

var phase := Phase.CALM
var endless_time := 0.0
var rng := RandomNumberGenerator.new()

var _roll: Node2D
var _roll_bottom := 0.0
var _attack_i := 0
var _timer := 0.0
var _miniboss_timer := 0.0
var _announce: Label

@onready var player: CharacterBody2D = $Player
@onready var spawner: Node = $WordSpawner
@onready var words: Node2D = $Words


func _ready() -> void:
	rng.randomize()
	process_physics_priority = 100  # after the player moves, so the clamp holds
	GameFlow.enter_credits()
	GameState.reset_level_stats()
	GameState.apply_health_floor()
	GameState.health_changed.emit(GameState.health, GameState.max_health)
	Music.play(2)
	_dress_player()
	_build_roll()
	_announce = Label.new()
	_announce.add_theme_font_override("font", load("res://assets/fonts/kenney_future.ttf"))
	_announce.add_theme_font_size_override("font_size", 56)
	_announce.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_announce.size = Vector2(SCREEN.x, 80)
	_announce.position = Vector2(0, SCREEN.y * 0.35)
	_announce.modulate.a = 0.0
	$Overlay.add_child(_announce)


## The player keeps all their controls; only the astronaut is swapped for a shuttle.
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


func _build_roll() -> void:
	_roll = Node2D.new()
	_roll.name = "Roll"
	add_child(_roll)
	var heading_font := load("res://assets/fonts/kenney_future.ttf")
	var line_font := load("res://assets/fonts/chakra_petch_medium.ttf")
	var y := 0.0
	var roll := ROLL.duplicate(true)
	if Music.layered():
		# Ovani's layered placeholder songs are playing, not the prototype's tracks.
		for block in roll:
			if block[0] == "MUSIC":
				block[1] = ["Music by Ovani Sound (ovanisound.com)"]
	for block in roll:
		# Built bottom-up, so a block's lines go in last first and its heading goes on top.
		var lines: Array = block[1].duplicate()
		lines.reverse()
		for line in lines:
			y -= _add_line(line, line_font, 30, Color(0.85, 0.9, 1.0), y)
		var heading: String = block[0]
		if heading != "":
			y -= _add_line(heading, heading_font, 44, Color(1.0, 0.75, 0.3), y)
		y -= BLOCK_GAP
	# The roll is built upwards from y=0, then placed just above the top of the screen.
	_roll_bottom = -y
	_roll.position = Vector2(0, -60.0)


func _add_line(text: String, font: Font, size: int, color: Color, y: float) -> float:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(SCREEN.x, size * 1.6)
	label.position = Vector2(0, y - size * 1.6)
	_roll.add_child(label)
	return size * 1.6


func _physics_process(delta: float) -> void:
	_clamp_player()
	match phase:
		Phase.CALM:
			_roll.position.y += ROLL_SPEED * delta
			# The last line has left the bottom of the screen.
			if _roll.position.y - _roll_bottom > SCREEN.y + 40.0:
				_roll.queue_free()
				_start_turn()
		Phase.TURN:
			_timer -= delta
			if _attack_i < ATTACKERS.size() and _timer <= 0.0:
				var a: Array = ATTACKERS[_attack_i]
				_spawn(str(a[1]), str(a[0]))
				_attack_i += 1
				_timer = ATTACK_INTERVAL
			if _attack_i >= ATTACKERS.size() and words.get_child_count() == 0:
				_start_endless()
		Phase.ENDLESS:
			endless_time += delta
			_timer -= delta
			_miniboss_timer -= delta
			if _timer <= 0.0:
				_spawn(_endless_type())
				_timer = maxf(ENDLESS_FLOOR, ENDLESS_START - endless_time * ENDLESS_RAMP)
			if _miniboss_timer <= 0.0:
				_spawn("miniboss")
				_miniboss_timer = MINIBOSS_EVERY


func _clamp_player() -> void:
	player.global_position = player.global_position.clamp(Vector2(MARGIN, MARGIN), SCREEN - Vector2(MARGIN, MARGIN))


func _start_turn() -> void:
	phase = Phase.TURN
	_timer = 2.5
	_say("...the credits are fighting back")
	phase_changed.emit(phase)


func _start_endless() -> void:
	phase = Phase.ENDLESS
	_timer = 2.0
	_miniboss_timer = MINIBOSS_EVERY
	_say("how long can you last?")
	phase_changed.emit(phase)


func _endless_type() -> String:
	var r := rng.randf()
	var fast_share := clampf(0.2 + endless_time / 300.0, 0.2, 0.6)
	if r < fast_share:
		return "fast_short"
	if r < fast_share + 0.1:
		return "shooter"
	if r < fast_share + 0.25:
		return "slow_long"
	return "grunt"


## A word comes in from just off one edge of the screen, mostly the top.
func _spawn(type_name: String, text := "") -> Node:
	var spec := WordTypes.resolve(type_name)
	var pos: Vector2
	var edge := rng.randf()
	if edge < 0.7:
		pos = Vector2(rng.randf_range(160, SCREEN.x - 160), -50)
	elif edge < 0.85:
		pos = Vector2(-120, rng.randf_range(80, SCREEN.y * 0.6))
	else:
		pos = Vector2(SCREEN.x + 120, rng.randf_range(80, SCREEN.y * 0.6))
	var extra := {}
	if text != "":
		extra["word"] = text
	return spawner.spawn_typed(pos, spec, extra)


func _say(text: String) -> void:
	_announce.text = text
	var t := create_tween()
	t.tween_property(_announce, "modulate:a", 1.0, 0.4)
	t.tween_interval(2.0)
	t.tween_property(_announce, "modulate:a", 0.0, 0.8)
