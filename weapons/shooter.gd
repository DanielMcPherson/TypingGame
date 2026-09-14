class_name Shooter
extends Node2D
## Targeting and firing component. The Player drives one from keystrokes; the
## NPC will drive one from a timer. Owns the set of words it has claimed.

signal fired(word: Node, letter: String, bullet: Node)
signal misfired(letter: String)
signal targets_changed(targets: Array[Node])

@export var bullet_scene: PackedScene = preload("res://weapons/Bullet.tscn")
## Bullet fired by an auto-aim shot (the prototype's green laser).
@export var bullet_scene_auto: PackedScene = preload("res://weapons/BulletAutoAim.tscn")
## Bullet fired with the flamethrower (the prototype's fireball; explodes the word it completes).
@export var bullet_scene_flame: PackedScene = preload("res://weapons/BulletFireball.tscn")
## Whether this shooter may take a word already claimed by another shooter.
@export var can_steal := false
## Whether shots count toward the player's letters and mistakes (false for the NPC).
@export var counts_for_stats := true
## Colour a word takes while this shooter is typing at it (the player: red).
@export var target_color := Color(1.0, 0.1, 0.3)
## Speed multiplier applied to claimed words on a misfire.
@export var mistake_speedup := 1.1

var targets: Array[Node] = []
var _next_bullet_scene: PackedScene = null


## The lowercase letter for an a-z key press, or "" for anything else
## (modifiers held, echo, release, non-letter keys).
static func letter_from_event(event: InputEvent) -> String:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return ""
	if k.shift_pressed or k.ctrl_pressed or k.alt_pressed or k.meta_pressed:
		return ""
	if k.keycode >= KEY_A and k.keycode <= KEY_Z:
		return char(k.keycode).to_lower()
	return ""


## Words this shooter may aim the next letter at: its own claimed words that
## still have untyped letters, else every claimable word on screen.
func candidates() -> Array[Node]:
	var out: Array[Node] = []
	for w in targets:
		if is_instance_valid(w) and not w.remaining().is_empty():
			out.append(w)
	if not out.is_empty():
		return out
	for w in get_tree().get_nodes_in_group("words"):
		if w.can_be_claimed_by(self) and not w.peek_next(self).is_empty():
			out.append(w)
	return out


## The letter an auto-aim shot fires (the prototype's auto_aim): the next letter of
## the nearest word this shooter is typing, else the first letter of the nearest word
## it could claim; "" when there is nothing to shoot.
func auto_letter() -> String:
	var best: Node = null
	var best_d := INF
	for w in candidates():
		var d: float = global_position.distance_squared_to((w as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = w
	return best.peek_next(self) if best else ""


## Auto-aim: fire the correct next letter at the nearest word, whatever key was
## pressed. Returns false, with no misfire, when there is nothing to shoot; the
## caller spends the ammo.
func type_auto() -> bool:
	var letter := auto_letter()
	if letter.is_empty():
		return false
	_next_bullet_scene = bullet_scene_auto
	var ok := type_letter(letter)
	_next_bullet_scene = null
	return ok


## Flamethrower: the usual letter rules, but the bullets are fireballs.
func type_flame(letter: String) -> bool:
	_next_bullet_scene = bullet_scene_flame
	var ok := type_letter(letter)
	_next_bullet_scene = null
	return ok


## Offer a letter. Returns true if at least one bullet was fired.
func type_letter(letter: String) -> bool:
	var cands := candidates()
	var takers: Array[Node] = []
	for w in cands:
		if w.peek_next(self) == letter:
			takers.append(w)
	# Another shooter's word is taken over only when nothing else takes the letter:
	# a deliberate takeover, never a side effect of starting a word of one's own.
	var own: Array[Node] = []
	for w in takers:
		if w.claimed_by == null or w.claimed_by == self:
			own.append(w)
	if not own.is_empty():
		takers = own
	var has_single := false
	for w in takers:
		if w.original.length() == 1:
			has_single = true
	if has_single:
		var singles: Array[Node] = []
		for w in takers:
			if w.original.length() == 1:
				singles.append(w)
		takers = singles
	if takers.is_empty():
		if counts_for_stats:
			GameState.record_mistake()
		for w in targets:
			if is_instance_valid(w):
				w.penalize_mistake(mistake_speedup)
		misfired.emit(letter)
		return false
	var first := true
	for w in takers:
		var bullet := _spawn_bullet(w, letter)
		w.reserve_letter(self, bullet)
		if not targets.has(w):
			targets.append(w)
		if not w.released.is_connected(_on_word_released):
			w.released.connect(_on_word_released)
			w.destroyed.connect(_on_word_destroyed)
		if first:
			fired.emit(w, letter, bullet)
			first = false
	# Disambiguation: claimed words that could have taken this letter but did not.
	# A fully typed word whose bullets are still flying has nothing left to take
	# and must be left alone, or finishing one word and starting the next would
	# restore the finished word.
	for w in cands:
		if not takers.has(w) and targets.has(w) and not w.remaining().is_empty():
			w.restore_instantly()
	if counts_for_stats:
		GameState.record_letter()
	targets_changed.emit(targets)
	return true


## ESC: drop every claim; lost letters regrow.
func release_all(reason: int) -> void:
	for w in targets.duplicate():
		if is_instance_valid(w):
			w.release(reason)
	targets.clear()
	targets_changed.emit(targets)


func _spawn_bullet(word: Node, letter: String) -> Node:
	var bullet := (_next_bullet_scene if _next_bullet_scene else bullet_scene).instantiate()
	var container := get_tree().get_first_node_in_group("projectiles")
	if container == null:
		container = get_tree().current_scene if get_tree().current_scene else get_tree().root
	container.add_child(bullet)
	bullet.launch(global_position, word, self, letter)
	return bullet


func _on_word_released(word: Node, _reason: int) -> void:
	if targets.has(word):
		targets.erase(word)
		targets_changed.emit(targets)


func _on_word_destroyed(word: Node, _killer: Node) -> void:
	if targets.has(word):
		targets.erase(word)
		targets_changed.emit(targets)
