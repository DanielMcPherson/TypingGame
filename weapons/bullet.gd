class_name Bullet
extends Node2D
## A letter bullet. Not a physics body: it homes toward its target word at a
## fixed speed and raycasts against walls each step.

signal arrived(bullet: Bullet, word: Node)
signal blocked(bullet: Bullet, collider: Object, at: Vector2)

const WALL_MASK := 1

@export var speed := 900.0
@export var arrive_radius := 10.0
@export var max_lifetime := 3.0
## Fireball (flamethrower): the word it completes explodes, taking its neighbours with it.
@export var explode := false
## Seconds to wait at the muzzle before flying: the bullets of a rifle burst are launched
## together with rising delays so they leave, and land, one after another in order.
@export var start_delay := 0.0

var target: Node = null
var shooter: Node = null
var letter := ""

var _done := false
var _age := 0.0
var _delay_left := 0.0


func launch(from: Vector2, p_target: Node, p_shooter: Node, p_letter: String) -> void:
	global_position = from
	target = p_target
	shooter = p_shooter
	letter = p_letter
	_delay_left = start_delay
	visible = _delay_left <= 0.0
	if target is Node2D:
		rotation = ((target as Node2D).global_position - from).angle()


## Remove the bullet without touching the word. Idempotent.
func abort() -> void:
	if _done:
		return
	_done = true
	queue_free()


func _physics_process(delta: float) -> void:
	if _done:
		return
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		abort()
		return
	if _delay_left > 0.0:
		_delay_left -= delta
		if _delay_left > 0.0:
			return
		visible = true
	_age += delta
	if _age > max_lifetime:
		_done = true
		target.release(Word.ReleaseReason.LOST)
		queue_free()
		return
	var aim: Vector2 = target.aim_point(global_position)
	var to := aim - global_position
	var step := speed * delta
	var prev := global_position
	if to.length() <= step + arrive_radius or (target.rect() as Rect2).has_point(global_position):
		_done = true
		global_position = aim
		arrived.emit(self, target)
		target.apply_hit(self)
		queue_free()
		return
	global_position += to.normalized() * step
	rotation = to.angle()
	var query := PhysicsRayQueryParameters2D.create(prev, global_position, WALL_MASK)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		_done = true
		blocked.emit(self, hit.collider, hit.position)
		ImpactSmoke.spawn(get_parent(), hit.position, false)
		if target.has_method("in_grace") and target.in_grace():
			# The word was just knocked behind the corner by the player's own hits: keep
			# the claim, give the letter back, and let the player type it again.
			target.abort_bullet(self)
		else:
			target.release(Word.ReleaseReason.WALL)
		queue_free()
