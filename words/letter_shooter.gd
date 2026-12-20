extends Node
## The shooter word's gun (GDD 5.5, the prototype's LetterShooter). Added to a word by
## Word.make_shooter(). The word moves for a while, stops, fires the letters of a short
## word at the player one after another, waits a moment, then moves again. Each letter is
## a LetterBullet. Shooting every letter of a volley pays a bonus, shows it floating up,
## and sometimes drops a small heart, as in the prototype.

## Seconds of movement between volleys (randomised -0.5..+1.0).
@export var shoot_interval := 2.0
## Seconds the word stands still after a volley (randomised +-0.5).
@export var pause_time := 1.0
## Seconds between the letters of a volley.
@export var letter_gap := 0.1
@export var speed_min := 200.0
@export var speed_max := 420.0
@export var bonus_score := 1000
@export var heart_chance := 0.4
@export var heart_amount := 12.0

const LETTER_SCENE := preload("res://words/LetterBullet.tscn")
const PICKUP_SCENE := preload("res://pickups/Pickup.tscn")
const SHOT_SFX := preload("res://assets/sfx/letter_shot.wav")

enum State { MOVING, SHOOTING, PAUSED }

var word: Node2D
var state: int = State.MOVING
var volley_size := 0
var _letters_left := ""
var _speed := 300.0
var _alive: Array[Node] = []
var _shot_by_player := 0
var _timer: Timer
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	word = get_parent()
	_rng.randomize()
	_timer = Timer.new()
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(_on_timer)
	_start_moving()


func _start_moving() -> void:
	state = State.MOVING
	word.set("hold", false)
	_timer.start(_rng.randf_range(shoot_interval - 0.5, shoot_interval + 1.0))


func _on_timer() -> void:
	if Word.is_frozen():
		_timer.start(0.2)
		return
	match state:
		State.MOVING:
			if word.get("dormant") or word.get("emerging") or not word.is_on_screen():
				_timer.start(0.5)  # nothing to shoot at yet
				return
			_begin_volley()
		State.SHOOTING:
			_fire_next_letter()
		State.PAUSED:
			_start_moving()


func _begin_volley() -> void:
	state = State.SHOOTING
	word.set("hold", true)
	_letters_left = _pick_volley_word()
	volley_size = _letters_left.length()
	_alive = []
	_shot_by_player = 0
	_speed = _rng.randf_range(speed_min, speed_max)
	_fire_next_letter()


## A volley never repeats a letter. Typing one key kills every projectile it fits,
## so firing "dodge" would lose both Ds to the first keystroke -- which is exactly
## the moment the player is under pressure and least able to absorb a surprise.
func _pick_volley_word() -> String:
	for _attempt in 8:
		var w := WordList.pick(WordList.Bucket.SHORT, "", _rng)
		if _has_unique_letters(w):
			return w
	# Nothing clean came up: fall back to the unique letters of the last pick, in order.
	var seen := ""
	for c in WordList.pick(WordList.Bucket.SHORT, "", _rng):
		if not seen.contains(c):
			seen += c
	return seen


static func _has_unique_letters(w: String) -> bool:
	var seen := ""
	for c in w:
		if seen.contains(c):
			return false
		seen += c
	return true


func _fire_next_letter() -> void:
	if _letters_left.is_empty():
		state = State.PAUSED
		_timer.start(_rng.randf_range(pause_time - 0.5, pause_time + 0.5))
		return
	var letter := _letters_left[0]
	_letters_left = _letters_left.substr(1)
	var target: Node2D = FlowField.prey_for(word)
	if target:
		var dir := (target.global_position - word.global_position).normalized()
		var lb: Node2D = LETTER_SCENE.instantiate()
		word.get_parent().add_child(lb)
		lb.global_position = word.global_position + dir * (word.body_width() * 0.5 + 24.0)
		lb.group = word.group
		lb.fire(letter, dir, _speed)
		lb.destroyed.connect(_on_letter_gone)
		_alive.append(lb)
		Sfx.play(SHOT_SFX, -18.0)
	_timer.start(letter_gap)


## A letter shot down by the player counts toward the volley bonus (the crewmate's
## shooter does not count, as in the prototype where only the player shot).
func _on_letter_gone(letter: Node, killer: Node) -> void:
	if killer == null or killer.get("counts_for_stats") != true:
		return
	_shot_by_player += 1
	if _shot_by_player == volley_size:
		_award_bonus(letter.global_position)


func _award_bonus(at: Vector2) -> void:
	GameState.add_score(bonus_score)
	FadingText.spawn(word.get_parent(), at, "+ %d" % bonus_score)
	if _rng.randf() < heart_chance:
		var heart: Node2D = PICKUP_SCENE.instantiate()
		heart.kind = 0
		heart.amount = heart_amount
		word.get_parent().add_child(heart)
		heart.global_position = at
