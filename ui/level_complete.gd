extends CanvasLayer
## Temporary results screen: the prototype's statistics and buttons.

@onready var title: Label = $Panel/VBox/Title
@onready var stats: Label = $Panel/VBox/Stats
@onready var again: Button = $Panel/VBox/Buttons/Again
@onready var next: Button = $Panel/VBox/Buttons/Next
@onready var quit: Button = $Panel/VBox/Buttons/Quit


func _ready() -> void:
	Music.play(0)
	if GameFlow.last_outcome == "credits":
		_the_end()
		return
	var failed: bool = GameFlow.last_outcome == "failed"
	title.text = "GAME OVER" if failed else "LEVEL COMPLETE"
	var accuracy := 100
	if GameState.keys > 0:
		accuracy = roundi(100.0 * (GameState.keys - GameState.mistakes) / GameState.keys)
	stats.text = "Score: %d\nDamage: %d\nAccuracy: %d%%\nWords Typed: %d\nLetters Typed: %d" % [
		GameState.score - GameState.level_start_score, roundi(GameState.damage_taken), accuracy, GameState.words, GameState.letters]
	next.disabled = failed or not GameFlow.has_next_level()
	again.pressed.connect(GameFlow.restart_level)
	next.pressed.connect(GameFlow.next_level)
	quit.pressed.connect(GameFlow.main_menu)
	again.grab_focus()


## The end of the game: the credits' endless wave got the player. The whole run's score.
func _the_end() -> void:
	title.text = "THE END"
	stats.text = "Final Score: %d\nWords Typed in the Credits: %d" % [GameState.score, GameState.words]
	again.text = "Fly Again"
	next.visible = false
	again.pressed.connect(GameFlow.restart_level)
	quit.pressed.connect(GameFlow.main_menu)
	quit.grab_focus()
