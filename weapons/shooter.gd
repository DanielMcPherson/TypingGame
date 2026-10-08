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
## Bullet of a rifle burst (red laser).
@export var bullet_scene_rifle: PackedScene = preload("res://weapons/BulletRifle.tscn")
## Letters removed by one rifle burst.
@export var burst_length := 6
## Seconds between the bullets of a burst.
@export var burst_spacing := 0.06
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


## Words a manually typed letter may go to: the usual candidates, plus every
## incoming shooter-word letter on screen. A volley can always be answered without
## abandoning the word in progress, because pressing ESC first would cost the
## player everything they had typed while the letters were still arriving (GDD 4.1).
## Only ordinary typing uses this. Auto-aim and the rifle keep the word they are
## engaged with and pick from `candidates()` instead (GDD 7.2, 7.4); the
## flamethrower types by the normal rules, so it gets the exception (GDD 7.3).
## Ordinary single-letter word enemies are NOT included: one of those is a word the
## player chose not to fight, and starting it still means dropping the current word.
func typing_candidates() -> Array[Node]:
	var out := candidates()
	for w in get_tree().get_nodes_in_group("words"):
		if w.get("kind") != "letter" or out.has(w):
			continue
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


## Words among `cands` whose next letter is `letter`. Another shooter's word is taken
## over only when nothing else takes the letter: a deliberate takeover, never a side
## effect of starting a word of one's own.
func _takers(letter: String, cands: Array[Node]) -> Array[Node]:
	var takers: Array[Node] = []
	for w in cands:
		if w.peek_next(self) == letter:
			takers.append(w)
	var own: Array[Node] = []
	for w in takers:
		if w.claimed_by == null or w.claimed_by == self:
			own.append(w)
	return own if not own.is_empty() else takers


func _misfire(letter: String) -> void:
	if counts_for_stats:
		GameState.record_mistake()
	for w in targets:
		if is_instance_valid(w):
			w.penalize_mistake(mistake_speedup)
	misfired.emit(letter)


func _claim(w: Node) -> void:
	if not targets.has(w):
		targets.append(w)
	if not w.released.is_connected(_on_word_released):
		w.released.connect(_on_word_released)
		w.destroyed.connect(_on_word_destroyed)


## Rifle: one keystroke fires a burst of up to `burst_length` bullets at ONE word (the
## nearest that takes the letter), each removing a letter, so the next valid key is the
## letter after the burst. A key for a letter the burst already covers (the reflex of
## typing on) is swallowed: no bullet, no mistake. Returns 1 fired, 0 swallowed,
## -1 misfire; the caller spends one shot per burst.
func type_burst(letter: String) -> int:
	var cands := candidates()
	var takers := _takers(letter, cands)
	var target: Node = null
	var best_d := INF
	for w in takers:
		var d: float = global_position.distance_squared_to((w as Node2D).global_position)
		if d < best_d:
			best_d = d
			target = w
	if target == null:
		for w in targets:
			if is_instance_valid(w):
				for b in w.in_flight:
					if is_instance_valid(b) and b.get("letter") == letter:
						return 0
		_misfire(letter)
		return -1
	var rem: String = target.remaining()
	var n := mini(burst_length, rem.length())
	_next_bullet_scene = bullet_scene_rifle
	for i in n:
		var bullet := _spawn_bullet(target, rem[i], i * burst_spacing)
		target.reserve_letter(self, bullet)
		if i == 0:
			fired.emit(target, rem[i], bullet)
	_next_bullet_scene = null
	_claim(target)
	# Claimed words that could not take this letter are dropped and restored; claimed
	# words that could take it but were not the burst's target are left as they are.
	for w in cands:
		if targets.has(w) and w != target and w.peek_next(self) != letter and not w.remaining().is_empty():
			w.restore_instantly()
	if counts_for_stats:
		GameState.record_letter()
	targets_changed.emit(targets)
	return 1


## A single-letter word beats longer candidates, so a swarm of loose letters can
## always be answered (GDD 4.1).
func _prefer_singles(takers: Array[Node]) -> Array[Node]:
	var singles: Array[Node] = []
	for w in takers:
		if w.original.length() == 1:
			singles.append(w)
	return singles if not singles.is_empty() else takers


## Offer a letter. Returns true if at least one bullet was fired.
func type_letter(letter: String) -> bool:
	var cands := typing_candidates()
	var volley: Array[Node] = []
	var words: Array[Node] = []
	for w in _takers(letter, cands):
		if w.get("kind") == "letter":
			volley.append(w)
		else:
			words.append(w)
	var takers: Array[Node] = []
	var answered_volley := not volley.is_empty()
	if not answered_volley:
		takers = _prefer_singles(words)
	else:
		# An incoming letter never competes with the word in progress: one key kills
		# every projectile it fits AND advances the word the player was already
		# typing, so answering a volley costs neither the word nor a keystroke
		# (GDD 4.1). It will not start a NEW word, though -- that key was pressed to
		# defend, not to pick a target.
		takers = volley.duplicate()
		for w in words:
			if targets.has(w):
				takers.append(w)
	if takers.is_empty():
		_misfire(letter)
		return false
	var first := true
	for w in takers:
		var bullet := _spawn_bullet(w, letter)
		w.reserve_letter(self, bullet)
		_claim(w)
		if first:
			fired.emit(w, letter, bullet)
			first = false
	# Disambiguation: claimed words that could have taken this letter but did not.
	# A fully typed word whose bullets are still flying has nothing left to take
	# and must be left alone, or finishing one word and starting the next would
	# restore the finished word.
	# Answering a volley is not abandoning anything, so an incoming letter never
	# disturbs the word in progress (GDD 4.1) -- without this the player would
	# lose exactly what the rule exists to protect.
	if not answered_volley:
		for w in cands:
			if not takers.has(w) and targets.has(w) and not w.remaining().is_empty():
				w.restore_instantly()
	if counts_for_stats:
		GameState.record_letter()
	targets_changed.emit(targets)
	return true


## ESC: drop every claim; lost letters regrow. Returns true if there was
## anything to drop, which is how the Player tells a clear-target ESC from an
## idle one (the idle one opens the pause menu).
func release_all(reason: int) -> bool:
	var released := false
	for w in targets.duplicate():
		if is_instance_valid(w):
			w.release(reason)
			released = true
	targets.clear()
	targets_changed.emit(targets)
	return released


func _spawn_bullet(word: Node, letter: String, delay := 0.0) -> Node:
	var bullet := (_next_bullet_scene if _next_bullet_scene else bullet_scene).instantiate()
	bullet.set("start_delay", delay)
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
