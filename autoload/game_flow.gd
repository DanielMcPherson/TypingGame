extends Node
## Level list and scene transitions: main menu -> level -> results -> next.
## Tests set `transitions_enabled = false` to observe the signals without scene changes.

signal level_completed
signal level_failed

const MAIN_MENU := "res://ui/MainMenu.tscn"
const RESULTS := "res://ui/LevelComplete.tscn"
## End credits (GDD 9.4): played instead of the results screen after the last level.
const CREDITS := "res://ui/Credits.tscn"
const LICENCES := "res://ui/Licences.tscn"
const LEVELS: Array[String] = [
	"res://levels/tutorial.tscn",
	"res://levels/level1.tscn",
	"res://levels/level2.tscn",
	# Drafts from docs/LEVEL_PLAN.md (claude/levels-and-boss). Each opens on a copy of the
	# previous level's last room: `python3 tools/py/opening.py check`.
	"res://levels/level3.tscn",
	"res://levels/level4.tscn",
	"res://levels/level5.tscn",
	"res://levels/level6.tscn",
	"res://levels/level7.tscn",
	"res://levels/level8.tscn",
	"res://levels/level9.tscn",
	"res://levels/level10.tscn",
	"res://levels/level11.tscn",
	"res://levels/level12.tscn",
]

var current_level := 0
var transitions_enabled := true
## "complete" or "failed"; read by the results screen.
var last_outcome := ""
var _ending := false
## True while the end credits run: a death there is the end of the game, not a failure.
var in_credits := false
## The final level's checkpoint (GDD 9.6), taken by SelfDestruct when the player
## engages it: {level, position, events, state, companion}. Empty when there is none.
var checkpoint: Dictionary = {}


func _ready() -> void:
	GameState.player_died.connect(_on_player_died)


func start_level(index: int) -> void:
	in_credits = false
	current_level = clampi(index, 0, LEVELS.size() - 1)
	if not checkpoint.is_empty() and checkpoint.get("level", "") != LEVELS[current_level]:
		checkpoint = {}
	_ending = false
	_go(LEVELS[current_level])


## A level scene reports itself when it starts, so restart/next work even when the
## scene was run directly rather than through start_level.
func note_level(path: String) -> void:
	var i := LEVELS.find(path)
	if i >= 0:
		current_level = i


## Try Again, and the retry after a death: the player goes back in exactly as they
## came out of the airlock last time (GDD 9.3).
func restart_level() -> void:
	if in_credits:
		GameState.health = GameState.max_health
		play_credits()
		return
	if not checkpoint.is_empty() and checkpoint.get("level", "") == LEVELS[current_level]:
		# Back to the moment the self-destruct was engaged, not the level start.
		GameState.companion = (checkpoint.get("companion", {}) as Dictionary).duplicate()
		GameState.restore_from(checkpoint.get("state", {}))
		_ending = false
		_go(LEVELS[current_level])
		return
	GameState.companion = GameState.companion_at_level_start.duplicate()
	GameState.restore_level_start()
	start_level(current_level)


func has_next_level() -> bool:
	return current_level + 1 < LEVELS.size()


func next_level() -> void:
	if has_next_level():
		start_level(current_level + 1)


## Leaving for the menu ends the run: health, ammo, grenades and the shield all
## carry between levels, so none of it may survive into the next game.
func main_menu() -> void:
	_ending = false
	in_credits = false
	checkpoint = {}
	GameState.new_game()
	_go(MAIN_MENU)


## Called by the exit airlock once the player is sealed in and the far door has opened.
func level_complete() -> void:
	if _ending:
		return
	_ending = true
	last_outcome = "complete"
	checkpoint = {}
	GameState.companion = _living_companion()
	level_completed.emit()
	_go(RESULTS if has_next_level() else CREDITS)


## The rescued crewmate that made it through this level, to carry into the next.
func _living_companion() -> Dictionary:
	for n in get_tree().get_nodes_in_group("npc"):
		if is_instance_valid(n) and n.get("alive") and n.get("rescued"):
			return {"health": float(n.get("health")), "max_health": float(n.get("max_health"))}
	return {}


func _on_player_died() -> void:
	if _ending:
		return
	_ending = true
	last_outcome = "credits" if in_credits else "failed"
	level_failed.emit()
	_go(RESULTS)


## The credits on their own, from the main menu or "Fly Again" on the end screen.
func play_credits() -> void:
	_ending = false
	_go(CREDITS)


## The credits scene reports itself when it starts, however it was reached.
func enter_credits() -> void:
	in_credits = true
	_ending = false


func show_licences() -> void:
	_go(LICENCES)


## The scene last asked for (tests read it when transitions are off).
var last_scene := ""


func _go(path: String) -> void:
	last_scene = path
	if transitions_enabled:
		get_tree().change_scene_to_file.call_deferred(path)
