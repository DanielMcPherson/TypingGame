extends "res://words/word.gd"
## A letter fired by a shooter word (GDD 5.5, the prototype's LetterBullet): a one-letter
## word that flies in a straight line toward where the player was, hurts once on contact
## and dies, and dies on any wall or furniture. It is a Word, so it is typed like any
## single-letter word (which always wins over longer candidates), and shooting every
## letter of a volley earns the bonus (see letter_shooter.gd).

## Damage on hitting the player or a crewmate (the prototype took 2).
@export var hit_damage := 2.0
## Seconds before a letter that hit nothing fades away.
@export var lifetime := 6.0

var motion := Vector2.ZERO
var _flown := 0.0


func _ready() -> void:
	super()
	kind = "letter"
	set_mover(null)
	collision_mask = 35  # world, player and the shield bubble: letters pass through other words
	hurtbox.set_deferred("monitoring", false)  # contact is handled here, once, not per frame


func fire(letter: String, direction: Vector2, fly_speed: float) -> void:
	setup(letter, fly_speed)
	motion = direction.normalized() * fly_speed


func _physics_process(delta: float) -> void:
	if _dying:
		return
	if Word.is_frozen():
		return
	_flown += delta
	if _flown > lifetime:
		die(null)
		return
	if claimed_by != null and not is_on_screen():
		release(ReleaseReason.OFFSCREEN)
	velocity = motion
	move_and_slide()
	for i in get_slide_collision_count():
		var c := get_slide_collision(i).get_collider()
		if c == null:
			continue
		if c.has_method("take_bullet_hit"):
			c.take_bullet_hit()  # the shield bubble: a chip, and the letter is spent
		elif (c.is_in_group("player") or c.is_in_group("npc")) and c.has_method("take_damage"):
			c.take_damage(hit_damage)
		die(null)
		return


## A letter goes out with a puff of smoke, not a word's explosion.
func die(killer: Node, _exploded := false) -> void:
	if _dying:
		return
	_dying = true
	if not in_flight.is_empty():
		release(ReleaseReason.LOST)
	claimed_by = null
	destroyed.emit(self, killer)
	ImpactSmoke.spawn(get_parent(), global_position, killer != null)
	velocity = Vector2.ZERO
	body_shape_node.set_deferred("disabled", true)
	hurt_shape_node.set_deferred("disabled", true)
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.15)
	die_timer.start(0.2)
