extends Node
## Score, statistics and player health for the current level. Holds no node
## references; the HUD and others listen to the signals.

signal score_changed(score: int)
signal health_changed(health: float, max_health: float)
signal stats_changed(letters: int, words: int, keys: int, mistakes: int)
signal player_died

const SCORE_LETTER := 1
const SCORE_WORD := 10

var score := 0
var max_health := 100.0
var health := 100.0
var letters := 0
var words := 0
var keys := 0
var mistakes := 0
var _dead := false


func add_score(points: int) -> void:
	score += points
	score_changed.emit(score)


func record_keypress() -> void:
	keys += 1
	_emit_stats()


func record_letter() -> void:
	letters += 1
	_emit_stats()


func record_word() -> void:
	words += 1
	_emit_stats()


func record_mistake() -> void:
	mistakes += 1
	_emit_stats()


func damage(amount: float) -> void:
	if _dead:
		return
	health = maxf(0.0, health - amount)
	health_changed.emit(health, max_health)
	if health <= 0.0:
		_dead = true
		player_died.emit()


func heal(amount: float) -> void:
	health = minf(max_health, health + amount)
	health_changed.emit(health, max_health)


func reset_level_stats() -> void:
	letters = 0
	words = 0
	keys = 0
	mistakes = 0
	health = max_health
	_dead = false
	_emit_stats()
	health_changed.emit(health, max_health)
	score_changed.emit(score)


func _emit_stats() -> void:
	stats_changed.emit(letters, words, keys, mistakes)
