class_name Word
extends CharacterBody2D
## A word enemy. Rendered text, rectangular collision sized to the text, moves
## via a Mover child, damages the player on contact.
##
## Typing model: a Shooter reserves letters by attaching bullets. The untyped
## remainder is derived: remaining() = display minus one letter per bullet in
## flight. The displayed text only loses a letter when a bullet arrives.

enum ReleaseReason { ESC, WALL, OFFSCREEN, STOLEN, DISAMBIGUATED, LOST }

signal claimed(word: Word, shooter: Node)
signal released(word: Word, reason: int)
signal letter_removed(word: Word, letter: String, display: String)
signal destroyed(word: Word, killer: Node)

@export var text := "word"
@export var speed := 120.0
@export var contact_dps := 6.0
@export var explode_damage := 5.0
## Seconds of continuous contact with the player before the word blows itself up.
@export var explode_after := 3.0
@export var knockback_impulse := 250.0
@export var knockback_decay := 8.0
## Accumulated knockback speed never exceeds this, so a burst of hits shoves a word about
## a cell and no further (impulses stacked without limit flung words around corners).
@export var knockback_max_speed := 320.0
## Seconds after a hit during which the word is not released for leaving the screen or
## for a bullet meeting a wall: it was shoved there by the player's own shots and is on
## its way back; a blocked bullet is merely aborted and its letter typed again.
@export var hit_grace := 1.5
@export var regrow_interval := 0.7
@export var hurtbox_margin := 6.0
var _stuck_time := 0.0
var _nudge_left := 0.0
## Seconds spent wedged without progress; past STUCK_RESCUE_AFTER the word is moved to
## the nearest cell it fits in (a word inside furniture or a wall can never push out).
var _wedged_total := 0.0
const STUCK_RESCUE_AFTER := 1.5
@export var font_size := 32
## Mini boss words (GDD 5.4): a heavier face, half again as big, and one standard word
## shed for every letter shot off; grenades do not kill them and they never blow
## themselves up on contact.
const MINIBOSS_FONT := preload("res://assets/fonts/russo_one.ttf")
@export var miniboss_font_size := 48
@export var color_normal := Color.WHITE
@export var color_targeted := Color(1.0, 0.1, 0.3)

## The prototype's five random death clips, with per-clip gain so they sit at the
## same loudness (measured RMS ranged from -12.8 to -17.7 dB).
const DEATH_SFX := [
	[preload("res://assets/sfx/sci-fi_explosion_03.wav"), 0.0],
	[preload("res://assets/sfx/sci-fi_explosion_04.wav"), 1.9],
	[preload("res://assets/sfx/sci-fi_explosion_05.wav"), -0.9],
	[preload("res://assets/sfx/sci-fi_explosion_06.wav"), 0.8],
	[preload("res://assets/sfx/word_die.wav"), 3.7],
]
const DEATH_VOLUME_DB := -6.0

var original := ""
var display := ""
## "standard", "miniboss", "shooter" or "letter" (WordTypes `kind`; letters are the
## shooter's projectiles).
var kind := "standard"
## Set while a shooter word stands still to fire; the mover's velocity is ignored.
var hold := false
## Type of the words a mini boss sheds per hit (WordTypes name).
var offspring_type := "fast_short"
var grenade_immune := false
## The final boss's state machine (words/boss_brain.gd), when this word is the boss.
var boss_brain: Node = null
## Set while the boss hides behind its shield: nothing can target it.
var shielded := false
## When not zero, the body's size regardless of the label (the boss's alien script).
var override_size := Vector2.ZERO
## Percent chance to drop loot on death (the prototype's loot_probability): half hearts,
## half grenades. Set from a spawn line's `loot=` option; 0 by default.
var loot_chance := 0.0
static var _loot_count := 0
## Spawn position; guard words wander around it.
var home := Vector2.ZERO
## Set once any bullet has landed; patrol/guard words switch to chasing.
var was_hit := false
## Encounter group key ("Room2.1") this word was spawned for, or "".
var group := ""
var in_flight: Array[Node] = []
var claimed_by: Node = null

var _knockback := Vector2.ZERO
var _grace_left := 0.0
## A launch (the prototype's spawn knockback on mini boss offspring, 10 px/frame decaying
## at 12/s): while it lasts the word only coasts along it, no chasing, so it lands clear
## of the player before it turns.
var _launch := Vector2.ZERO
@export var launch_decay := 12.0
var _touching: Array[Node2D] = []
## Staged words wait in a room, still, until they come on screen (or the encounter
## wakes them, or they are hit). They look like any other word: the player never
## sees a word standing inactive; if it is in view, it is moving.
var dormant := false
## Sleeping words (GDD 5.7): dormant and drawn dim, and they do NOT wake on sight,
## only when disturbed -- hit, touched, a shot landing or a word dying nearby, or an
## awake word blundering into them. Disturbance spreads.
var sleeping := false
const SLEEP_TINT := Color(0.55, 0.6, 0.7, 0.55)
## A word dying wakes sleepers this close; a letter landing, this close.
const DISTURB_DEATH := 230.0
const DISTURB_SHOT := 150.0
## Time freeze (GDD 7.8): until this tick (msec) every word, letter and the player
## stand still; typing still works.
static var frozen_until := 0


static func is_frozen() -> bool:
	return Time.get_ticks_msec() < frozen_until
## Vent words start inside the wall, drawn beneath the wall tiles, and slide out into
## the room before they become solid and targetable.
var emerging := false
var _emerge_target := Vector2.ZERO
const EMERGE_SPEED := 90.0
var _dying := false
var _size := Vector2(32, 32)
var _height := 32.0
var _body_shape: RectangleShape2D
var _hurt_shape: RectangleShape2D

@onready var label: Label = $Label
@onready var body_shape_node: CollisionShape2D = $CollisionShape2D
@onready var hurtbox: Area2D = $Hurtbox
@onready var hurt_shape_node: CollisionShape2D = $Hurtbox/CollisionShape2D
@onready var mover: Node = get_node_or_null("Mover")
@onready var regrow_timer: Timer = $RegrowTimer
@onready var explode_timer: Timer = $ExplodeTimer
@onready var die_timer: Timer = $DieTimer
@onready var electricity: Node = get_node_or_null("Electricity")


func _ready() -> void:
	add_to_group("words")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	wall_min_slide_angle = 0.0
	_body_shape = RectangleShape2D.new()
	body_shape_node.shape = _body_shape
	_hurt_shape = RectangleShape2D.new()
	hurt_shape_node.shape = _hurt_shape
	# LabelSettings from the scene is shared by every instance; colour changes
	# must not leak to other words, so give this word its own copy.
	label.label_settings = label.label_settings.duplicate() if label.label_settings else LabelSettings.new()
	label.label_settings.font_size = font_size
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hurtbox.body_entered.connect(_on_hurtbox_body_entered)
	hurtbox.body_exited.connect(_on_hurtbox_body_exited)
	regrow_timer.one_shot = true
	regrow_timer.timeout.connect(_on_regrow_timeout)
	explode_timer.one_shot = true
	explode_timer.timeout.connect(_on_explode_timeout)
	die_timer.one_shot = true
	die_timer.timeout.connect(queue_free)
	if original.is_empty():
		setup(text, speed)


func setup(word_text: String, move_speed: float) -> void:
	text = word_text
	original = word_text
	display = word_text
	speed = move_speed
	home = global_position
	label.text = original
	_height = label.get_minimum_size().y
	_refit()
	_set_targeted(false)
	_spawn_animation()


## The prototype's drop_loot: with loot_chance percent, leave a heart (25) or a grenade,
## even odds, where the word died. Not when it blew itself up on the player.
func _drop_loot() -> void:
	if loot_chance <= 0.0 or randf() * 100.0 >= loot_chance:
		return
	var pk: Node2D = load("res://pickups/Pickup.tscn").instantiate()
	var heart := randf() < 0.5
	pk.kind = 0 if heart else 1
	pk.amount = 25.0 if heart else 1.0
	_loot_count += 1
	pk.name = "Loot%d" % _loot_count
	var scene := get_tree().current_scene
	var holder: Node = scene.get_node_or_null("Pickups") if scene else null
	if holder == null:
		holder = get_parent()
	holder.add_child(pk)
	pk.global_position = global_position


## Flamethrower (GDD 7.2, the prototype's fireball): the word completed by a fireball
## blows up, killing every ordinary word within FLAME_RADIUS (the grenade's flash at half
## size); mini bosses shrug it off. One shot of flamethrower ammo per completed word.
const FLAME_RADIUS := 288.0

func _flame_explosion(shooter: Node) -> void:
	var blast := GrenadeBlast.new()
	blast.radius = FLAME_RADIUS
	blast.z_index = 12
	get_parent().add_child(blast)
	blast.global_position = global_position
	for w in get_tree().get_nodes_in_group("words"):
		if w == self or not is_instance_valid(w) or w.is_queued_for_deletion():
			continue
		if w.get("grenade_immune") or w.get("_dying") or w.get("emerging"):
			continue
		if w.global_position.distance_to(global_position) <= FLAME_RADIUS:
			GameState.add_score(GameState.SCORE_WORD)
			GameState.record_word()
			w.die(shooter)
	if shooter and shooter.get("counts_for_stats"):
		GameState.spend(GameState.Weapon.FLAMETHROWER)
	get_tree().call_group("level_camera", "shake", 0.4, 8.0)


## Text size of a shooter word: a touch bigger than standard (32), well short of a
## mini boss (48). Plain white like every other word, as in the prototype.
@export var shooter_font_size := 36


## Turn this word into a shooter (GDD 5.5): a LetterShooter child that stops it now and
## then to fire the letters of a short word at the player.
func make_shooter() -> void:
	kind = "shooter"
	label.label_settings.font_size = shooter_font_size
	label.text = original
	_height = label.get_minimum_size().y
	_refit()
	var gun := Node.new()
	gun.name = "LetterShooter"
	gun.set_script(load("res://words/letter_shooter.gd"))
	add_child(gun)


## Turn this word into a mini boss: Russo One at miniboss_font_size, body refitted,
## sheds one `offspring` word per letter removed, immune to grenades and to its own
## contact explosion (the prototype's BigWord).
func make_miniboss(offspring := "fast_short") -> void:
	kind = "miniboss"
	offspring_type = offspring
	grenade_immune = true
	label.label_settings.font = MINIBOSS_FONT
	label.label_settings.font_size = miniboss_font_size
	label.text = original
	_height = label.get_minimum_size().y
	_refit()
	_spawn_animation()


## Turn this word into the final boss (GDD 5.9; words/boss_brain.gd): huge, never
## explodes on contact, grenade-proof, and in charge of its own cycle of words,
## minions and shield. `spec` is its resolved WordTypes spec.
func make_boss(spec: Dictionary) -> void:
	kind = "boss"
	grenade_immune = true
	knockback_impulse = 30.0
	contact_dps = 10.0
	label.label_settings.font = MINIBOSS_FONT
	label.label_settings.outline_size = 10
	label.label_settings.outline_color = Color(0.25, 0.0, 0.3, 0.85)
	var brain: Node = load("res://words/boss_brain.gd").new()
	brain.configure(spec)
	set_mover(brain)
	boss_brain = brain
	brain.attach(self)


## Replace the whole word (the boss speaks a new one each cycle).
func retext(new_text: String, size := -1, animate := true) -> void:
	if not in_flight.is_empty() or claimed_by != null:
		release(ReleaseReason.DISAMBIGUATED)
	regrow_timer.stop()
	text = new_text
	original = new_text
	display = new_text
	if size > 0:
		label.label_settings.font_size = size
	label.text = original
	_height = label.get_minimum_size().y
	_refit()
	if animate:
		_spawn_animation()


func refit() -> void:
	_refit()


func text_height() -> float:
	return _height


func play_spawn_animation() -> void:
	_spawn_animation()


## The boss's last word has been typed: a long, loud death.
func boss_death() -> void:
	for i in 4:
		var at := global_position + Vector2(randf_range(-0.5, 0.5) * _size.x, randf_range(-0.5, 0.5) * _size.y)
		get_tree().create_timer(0.12 * i).timeout.connect(func(): if is_inside_tree(): ElectricExplosion.spawn(get_parent(), at))
	get_tree().call_group("level_camera", "shake", 1.0, 16.0)
	die(claimed_by)


## Scale in from nothing, as in the prototype's Spawn animation (visual only; the
## collision shape is never scaled).
func _spawn_animation() -> void:
	label.pivot_offset = _size * 0.5
	label.scale = Vector2.ONE * 0.01
	var t := create_tween()
	t.tween_property(label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- typing API -------------------------------------------------------------

func remaining() -> String:
	return display.substr(in_flight.size())


func is_claimed() -> bool:
	return claimed_by != null


func can_be_claimed_by(shooter: Node) -> bool:
	if _dying or emerging or shielded or not is_on_screen():
		return false
	if claimed_by == null or claimed_by == shooter:
		return true
	return bool(shooter.get("can_steal"))


func peek_next(shooter: Node) -> String:
	if not can_be_claimed_by(shooter):
		return ""
	if claimed_by != null and claimed_by != shooter:
		# A steal aborts the other shooter's bullets, so the next letter is the
		# first displayed one.
		return display.substr(0, 1)
	return remaining().substr(0, 1)


## Claim (stealing from another shooter if allowed) and attach a bullet that
## will remove the next remaining letter when it arrives.
func reserve_letter(shooter: Node, bullet: Node) -> void:
	if claimed_by != null and claimed_by != shooter:
		release(ReleaseReason.STOLEN)
	if claimed_by != shooter:
		claimed_by = shooter
		_set_targeted(true)
		claimed.emit(self, shooter)
	regrow_timer.stop()
	in_flight.append(bullet)


func apply_hit(bullet: Node) -> void:
	if dormant:
		wake()
	if bullet is Node2D:
		Word.disturb(get_tree(), (bullet as Node2D).global_position, DISTURB_SHOT)
	in_flight.erase(bullet)
	if _dying or display.is_empty():
		return
	var letter := display[0]
	display = display.substr(1)
	was_hit = true
	_refit()
	if bullet is Node2D:
		# Knock back along the bullet's line of travel (its rotation tracks that),
		# not from its landing point on the front letter, which is left of centre.
		var travel := Vector2.RIGHT.rotated((bullet as Node2D).rotation)
		apply_knockback(travel)
		ImpactSmoke.spawn(get_parent(), (bullet as Node2D).global_position + travel * 12.0)
	letter_removed.emit(self, letter, display)
	if kind == "miniboss":
		var spawner := get_tree().get_first_node_in_group("word_spawner")
		if spawner:
			var travel := Vector2.RIGHT.rotated((bullet as Node2D).rotation) if bullet is Node2D else Vector2.DOWN
			spawner.spawn_offspring(self, letter, travel)
	GameState.add_score(GameState.SCORE_LETTER)
	if display.is_empty():
		if kind == "boss" and boss_brain and boss_brain.absorb_completion():
			return
		GameState.add_score(GameState.SCORE_WORD)
		GameState.record_word()
		if bullet.get("explode"):
			_flame_explosion(bullet.get("shooter"))
		die(claimed_by)


func abort_bullet(bullet: Node) -> void:
	in_flight.erase(bullet)


## Drop the claim and abort bullets. Lost letters regrow unless the release is
## a steal or a disambiguation.
func release(reason: int) -> void:
	var bullets := in_flight.duplicate()
	in_flight.clear()
	for b in bullets:
		if is_instance_valid(b):
			b.abort()
	var had := claimed_by
	claimed_by = null
	_set_targeted(false)
	if had != null:
		released.emit(self, reason)
	if reason != ReleaseReason.STOLEN and reason != ReleaseReason.DISAMBIGUATED \
			and not _dying and display.length() < original.length():
		regrow_timer.start(regrow_interval)


func restore_instantly() -> void:
	release(ReleaseReason.DISAMBIGUATED)
	display = original
	_refit()


func penalize_mistake(factor: float) -> void:
	speed *= factor


func apply_knockback(dir: Vector2) -> void:
	_knockback += dir * knockback_impulse
	if _knockback.length() > knockback_max_speed:
		_knockback = _knockback.normalized() * knockback_max_speed
	_grace_left = hit_grace


## Fling the word along `dir` at `launch_speed` px/s, decaying; it does not chase until
## the launch has died out (about half a second and 50 px at the prototype's values).
func launch(dir: Vector2, launch_speed: float) -> void:
	_launch = dir.normalized() * launch_speed
	_grace_left = hit_grace


## True shortly after a hit: the word may be off screen or behind a corner because the
## player's own shots shoved it there, so it keeps its claim (see hit_grace).
func in_grace() -> bool:
	return _grace_left > 0.0


## Global centre of the front displayed letter (where the next bullet lands).
## Where a bullet fired from `from` should fly: the centre of the frontmost displayed
## letter that has a clear line from the shooter, so a word half hidden behind a wall
## can still be hit on its visible part. The front letter is still the one removed.
## Falls back to hit_point() when nothing is visible (the bullet then hits the wall).
func aim_point(from: Vector2) -> Vector2:
	var p := visible_aim_point(from)
	return p if p != Vector2.INF else hit_point()


## The frontmost displayed letter with a clear line from `from`, or Vector2.INF when
## no part of the word can be hit from there (behind a wall or a closed door).
func visible_aim_point(from: Vector2) -> Vector2:
	if display.is_empty():
		return global_position
	var letter_w := _size.x / display.length()
	var space := get_world_2d().direct_space_state
	for i in display.length():
		var p := global_position + Vector2(-_size.x * 0.5 + letter_w * (i + 0.5), 0.0)
		# The same wall geometry the bullet's own raycast sees, with a little
		# thickness so a grazing corner does not count as clear.
		var side := (p - from).orthogonal().normalized() * 6.0
		var clear := true
		for offset in [Vector2.ZERO, side, -side]:
			var query := PhysicsRayQueryParameters2D.create(from + offset, p + offset, 1)
			if not space.intersect_ray(query).is_empty():
				clear = false
				break
		if clear:
			return p
	return Vector2.INF


func hit_point() -> Vector2:
	if display.is_empty():
		return global_position
	var letter_w := _size.x / display.length()
	return global_position + Vector2(-_size.x * 0.5 + letter_w * 0.5, 0.0)


func rect() -> Rect2:
	return Rect2(global_position - _size * 0.5, _size)


func is_on_screen() -> bool:
	var vp := get_viewport()
	if vp == null:
		return false
	var world: Rect2 = vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()
	return world.intersects(rect())


func die(killer: Node, exploded := false) -> void:
	if _dying:
		return
	_dying = true
	if not in_flight.is_empty():
		release(ReleaseReason.LOST)
	claimed_by = null
	explode_timer.stop()
	regrow_timer.stop()
	destroyed.emit(self, killer)
	Word.disturb(get_tree(), global_position, DISTURB_DEATH)
	if not exploded:
		_drop_loot()
	var clip: Array = DEATH_SFX[randi() % DEATH_SFX.size()]
	Sfx.play(clip[0], DEATH_VOLUME_DB + clip[1])
	velocity = Vector2.ZERO
	body_shape_node.set_deferred("disabled", true)
	hurt_shape_node.set_deferred("disabled", true)
	hurtbox.set_deferred("monitoring", false)
	label.pivot_offset = _size * 0.5
	var tween := create_tween()
	if exploded:
		# Prototype "Explode": the label swells and burns orange, then collapses.
		tween.tween_property(label, "scale", Vector2(1.5, 1.5), 0.2)
		tween.parallel().tween_property(label, "modulate", Color(0.79, 0.22, 0.07), 0.2)
		tween.tween_property(label, "scale", Vector2.ZERO, 0.2)
		tween.parallel().tween_property(label, "modulate", Color(0.13, 0.22, 0.3, 0.0), 0.2)
	else:
		tween.tween_property(self, "modulate:a", 0.0, 0.3)
		tween.parallel().tween_property(label, "scale", Vector2(1.3, 1.3), 0.3)
	get_tree().call_group("level_camera", "shake", 0.2, 2.0)
	die_timer.start(0.4)


# --- movement and contact ---------------------------------------------------

## Replace the movement component (chase, guard, patrol, ...).
func set_mover(new_mover: Node) -> void:
	if mover and mover.get_parent() == self:
		mover.queue_free()
	mover = new_mover
	if new_mover:
		new_mover.name = "Mover"
		add_child(new_mover)


func set_dormant(value: bool) -> void:
	if dormant == value:
		return
	dormant = value
	hurtbox.set_deferred("monitoring", not value)


func wake() -> void:
	if sleeping:
		sleeping = false
		var t := create_tween()
		t.tween_property(label, "modulate", Color.WHITE, 0.2)
	set_dormant(false)


func sleep() -> void:
	sleeping = true
	set_dormant(true)
	hurtbox.set_deferred("monitoring", true)  # a touch wakes it
	label.modulate = SLEEP_TINT


## Wake every sleeping word within `radius` of `pos`.
static func disturb(tree: SceneTree, pos: Vector2, radius: float) -> void:
	for w in tree.get_nodes_in_group("words"):
		if is_instance_valid(w) and w.get("sleeping") and (w as Node2D).global_position.distance_to(pos) <= radius:
			w.wake()


## Appear from a wall recess at `from` (a vent cell), sliding to `target` on the floor.
func emerge_from(from: Vector2, target: Vector2) -> void:
	emerging = true
	_emerge_target = target
	global_position = from
	z_index = -8  # Words layer is z 8: this puts the word under the wall tiles while inside them
	collision_layer = 0
	collision_mask = 0
	hurtbox.set_deferred("monitoring", false)
	label.scale = Vector2.ONE  # the wall hides it; no scale-in


func _finish_emerge() -> void:
	emerging = false
	z_index = 8
	collision_layer = 8
	collision_mask = 43  # world, player, words, shield
	if not dormant:
		hurtbox.set_deferred("monitoring", true)


func _physics_process(delta: float) -> void:
	if _dying:
		return
	if emerging:
		global_position = global_position.move_toward(_emerge_target, EMERGE_SPEED * delta)
		if global_position.distance_to(_emerge_target) < 1.0:
			_finish_emerge()
		return
	if dormant:
		if is_on_screen() and not sleeping:
			wake()
		else:
			velocity = Vector2.ZERO
			return
	if Word.is_frozen():
		velocity = Vector2.ZERO
		return
	if _grace_left > 0.0:
		_grace_left -= delta
	if claimed_by != null and not is_on_screen() and _grace_left <= 0.0:
		release(ReleaseReason.OFFSCREEN)
	var desired := Vector2.ZERO
	if _launch.length() > 5.0:
		desired = _launch
		_launch = _launch.lerp(Vector2.ZERO, 1.0 - exp(-launch_decay * delta))
	elif mover and mover.has_method("desired_velocity") and not hold:
		desired = mover.desired_velocity(self, delta)
	# Wedged on a corner: head for the centre of the nearest cell wide enough for this body.
	if _nudge_left > 0.0:
		_nudge_left -= delta
		var field := FlowField.find(self)
		var centre := field.nearest_passable_centre(global_position, body_width()) if field else (Vector2(FlowField.cell_of(global_position)) + Vector2.ONE * 0.5) * FlowField.CELL
		if global_position.distance_to(centre) > 4.0:
			desired = (centre - global_position).normalized() * speed
	velocity = desired + _knockback
	_knockback = _knockback.lerp(Vector2.ZERO, 1.0 - exp(-knockback_decay * delta))
	move_and_slide()
	# An awake word blundering into a sleeper wakes it.
	for i in get_slide_collision_count():
		var other := get_slide_collision(i).get_collider()
		if other is Word and other.sleeping:
			other.wake()
	if desired.length() > 1.0 and get_real_velocity().length() < desired.length() * 0.2:
		_stuck_time += delta
		_wedged_total += delta
		if _stuck_time > 0.35 and _nudge_left <= 0.0:
			_nudge_left = 0.3
			_stuck_time = 0.0
		if _wedged_total > STUCK_RESCUE_AFTER:
			_wedged_total = 0.0
			# Only a body inside wall or furniture geometry gets moved; a word queued
			# behind another word or pressed against the player is simply waiting.
			var field := FlowField.find(self)
			if field and _embedded_in_world():
				var centre := field.nearest_passable_centre(global_position, body_width())
				if centre != global_position:
					global_position = centre
	else:
		_stuck_time = 0.0
		_wedged_total = 0.0
	for p in _touching:
		if is_instance_valid(p) and p.has_method("take_damage"):
			p.take_damage(contact_dps * delta)
	if electricity:
		if _touching.is_empty():
			electricity.stop_zapping_word()
		else:
			electricity.zap_word()


func _on_hurtbox_body_entered(body: Node2D) -> void:
	if sleeping and (body.is_in_group("player") or body.is_in_group("npc")):
		wake()
	if (body.is_in_group("player") or body.is_in_group("npc")) and not _touching.has(body):
		_touching.append(body)
		if explode_timer.is_stopped() and kind != "miniboss" and kind != "boss":
			explode_timer.start(explode_after)


func _on_hurtbox_body_exited(body: Node2D) -> void:
	_touching.erase(body)
	if _touching.is_empty():
		explode_timer.stop()


func _on_explode_timeout() -> void:
	if _dying:
		return
	for p in _touching:
		if is_instance_valid(p) and p.has_method("take_damage"):
			p.take_damage(explode_damage)
			if p.has_method("shock"):
				p.shock()
	ElectricExplosion.spawn(get_parent(), global_position)
	die(null, true)


func _on_regrow_timeout() -> void:
	if claimed_by != null or _dying:
		return
	if display.length() < original.length():
		var i := original.length() - display.length() - 1
		display = original[i] + display
		_refit()
	if display.length() < original.length():
		regrow_timer.start(regrow_interval)


## True when this body's rectangle overlaps something on the World layer (walls, doors,
## furniture), which move_and_slide can never recover from on its own.
func _embedded_in_world() -> bool:
	var space := get_world_2d().direct_space_state
	if space == null or _body_shape == null:
		return false
	var rect := RectangleShape2D.new()
	rect.size = _body_shape.size - Vector2.ONE * 4.0
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = rect
	q.transform = global_transform
	q.collision_mask = 1
	return not space.intersect_shape(q, 1).is_empty()


# --- presentation -----------------------------------------------------------

func body_width() -> float:
	return _body_shape.size.x if _body_shape else 64.0


func _refit() -> void:
	label.text = display
	var w := label.get_minimum_size().x if not display.is_empty() else 8.0
	_size = Vector2(maxf(w, 8.0), _height)
	if override_size != Vector2.ZERO:
		_size = override_size
	label.size = _size
	label.position = -_size * 0.5
	_body_shape.size = _size
	_hurt_shape.size = _size + Vector2.ONE * hurtbox_margin * 2.0


func _set_targeted(on: bool) -> void:
	# The claimant's colour: red for the player, the companion's own colour for the NPC,
	# so it is always clear which word is whose.
	var c := color_targeted
	if on and claimed_by != null and claimed_by.get("target_color") != null:
		c = claimed_by.target_color
	label.label_settings.font_color = c if on else color_normal
