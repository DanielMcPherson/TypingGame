class_name Npc
extends CharacterBody2D
## Crewmate companion (GDD 6). Fights words by typing at the nearest one it can
## claim, never making a mistake but at a human pace with pauses. Waits where it is
## found, fighting in place, until the player comes within `rescue_range`; then it
## follows the player, keeping between `min_distance` and `follow_distance`, and
## steps away from words that come close. Has health, flashes when hurt, can die.
## Events on the encounter director: "rescued:<Name>", "died:<Name>".
## The player always has precedence on a word: the Shooter here cannot steal, and
## when the player types into this NPC's word its bullets abort and it retargets.

const TINT := Color(0.78, 0.9, 1.0)
const HURT := Color("d83a3a")
const RESCUE_SFX := preload("res://assets/sfx/powerup.wav")

@export var health := 60.0
@export var max_health := 60.0
@export var speed := 250.0
## Stop this far from the player.
@export var follow_distance := 200.0
## Back away when the player gets closer than this.
@export var min_distance := 110.0
## Hurry when left further behind than this (the camera ignores the companion).
@export var catch_up_distance := 640.0
@export var catch_up_factor := 1.35
## The player in sight within this range rescues the NPC, once no word is still on
## it (see besieged_radius); then it follows.
@export var rescue_range := 760.0
## While any live word is this close, the NPC is besieged and cannot be rescued yet:
## clearing the words around it is what frees it.
@export var besieged_radius := 160.0
## Only words this close are typed at.
@export var engage_range := 720.0
## Typing cadence: seconds between letters, a pause after each word, and an
## occasional hesitation, so it reads as a person typing.
@export var letter_delay_min := 0.22
@export var letter_delay_max := 0.45
@export var word_pause_min := 0.7
@export var word_pause_max := 1.6
@export var hesitation_chance := 0.17
## Start already following (a crewmate met in the open).
@export var rescued := false
## The crewmate who cannot be saved (GDD 6, Level 1): never rescued, and dies
## `doom_after` seconds after the player first sees him, whatever the player does.
@export var doomed := false
@export var doom_after := 2.5
var _doom_clock := -1.0

var alive := true
var target: Node = null
var _following_now := false  # hysteresis: keep walking until well inside follow_distance
## Set by an airlock: come right up to the player so the doors can seal behind both.
var close_follow := false
var _type_clock := 0.0
var _hurt_cooldown := 0.0
var _rng := RandomNumberGenerator.new()
var _flash_timer: SceneTreeTimer

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var shooter: Shooter = $Muzzle/Shooter
@onready var muzzle_flash: Sprite2D = $Muzzle/Flash
@onready var health_bar: TextureProgressBar = $HealthBar
@onready var danger: Area2D = $DangerSense
@onready var shoot_sfx: AudioStreamPlayer = $ShootSfx
@onready var hurt_sfx: AudioStreamPlayer = $HurtSfx


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	add_to_group("npc")
	_rng.randomize()
	sprite.modulate = TINT
	shooter.can_steal = false
	shooter.counts_for_stats = false
	shooter.fired.connect(_on_fired)
	health_bar.top_level = true
	health_bar.max_value = max_health
	health_bar.value = health
	health_bar.visible = health < max_health  # a wounded crewmate shows it from the start
	_type_clock = _rng.randf_range(word_pause_min, word_pause_max)


func body_width() -> float:
	return 40.0


# ---------------------------------------------------------------- movement

func _physics_process(delta: float) -> void:
	if not alive:
		return
	if _hurt_cooldown > 0.0:
		_hurt_cooldown = maxf(_hurt_cooldown - delta, 0.0)
		if _hurt_cooldown == 0.0:
			sprite.modulate = TINT
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var move := Vector2.ZERO
	if doomed:
		_doom(delta)
	if player and not doomed:
		var to := player.global_position - global_position
		var d := to.length()
		if not rescued and d <= rescue_range and _can_see(player.global_position) and not is_besieged():
			rescue()
		if rescued:
			var stop := 48.0 if close_follow else follow_distance
			if d > stop:
				_following_now = true
			elif d < stop - 40.0:
				_following_now = false
			if _following_now:
				var dir := FlowField.steer_to_player(self, global_position, player.global_position, body_width())
				move = dir * speed * (catch_up_factor if d > catch_up_distance else 1.0)
			elif d < min_distance and d > 0.5 and not close_follow:
				move = -to.normalized() * speed * 0.5
	# Step away from words that come close, so it is not standing in their path.
	var avoid := Vector2.ZERO
	for b in danger.get_overlapping_bodies():
		if b.is_in_group("words") and not b.get("dormant"):
			var away: Vector2 = global_position - b.global_position
			var dist := away.length()
			if dist > 1.0:
				avoid += away.normalized() * (1.0 - clampf(dist / 110.0, 0.0, 1.0))
	if avoid != Vector2.ZERO:
		move += avoid.normalized() * speed * 0.6
	velocity = move
	if target and is_instance_valid(target):
		rotation = (target.global_position - global_position).angle()
	elif move.length() > 1.0:
		rotation = move.angle()
	move_and_slide()
	health_bar.global_position = global_position + Vector2(-24.0, -44.0)
	health_bar.rotation = 0.0


func _doom(delta: float) -> void:
	if _doom_clock < 0.0:
		var vp := get_viewport()
		var view: Rect2 = vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()
		if view.grow(-48.0).has_point(global_position):
			_doom_clock = 0.0
		return
	_doom_clock += delta
	# He is losing: his health runs down over the time he has left.
	take_damage(health * clampf(delta / maxf(doom_after - _doom_clock, 0.05), 0.0, 1.0))
	if _doom_clock >= doom_after:
		take_damage(health + 1.0)


func is_besieged() -> bool:
	for w in get_tree().get_nodes_in_group("words"):
		if is_instance_valid(w) and not w.is_queued_for_deletion() and not w.get("dormant") and w.get("alive") != false:
			if global_position.distance_to(w.global_position) < besieged_radius:
				return true
	return false


func _can_see(pos: Vector2) -> bool:
	var field := FlowField.find(self)
	return field == null or field.has_line_of_sight(global_position, pos)


func rescue() -> void:
	if rescued:
		return
	rescued = true
	Sfx.play(RESCUE_SFX, -6.0)
	get_tree().call_group("encounter_director", "fire_event", "rescued:%s" % name)


# ---------------------------------------------------------------- typing

func _process(delta: float) -> void:
	if not alive:
		return
	_type_clock -= delta
	if _type_clock > 0.0:
		return
	if target == null or not is_instance_valid(target) or not target.can_be_claimed_by(shooter) or target.peek_next(shooter).is_empty() or not _can_hit(target):
		var had := target != null
		target = _pick_target()
		if target == null:
			sprite.play("default")
			_type_clock = _rng.randf_range(word_pause_min, word_pause_max) if had else 0.25
			return
	var letter: String = target.peek_next(shooter)
	sprite.play("typing")
	shooter.type_letter(letter)
	_type_clock = _rng.randf_range(letter_delay_min, letter_delay_max)
	if _rng.randf() < hesitation_chance:
		_type_clock += _rng.randf_range(0.5, 0.9)
	if is_instance_valid(target) and target.remaining().is_empty():
		# Word finished (bullets in flight): pause before the next one.
		target = null
		_type_clock += _rng.randf_range(word_pause_min, word_pause_max)


## Nearest word in range this shooter may claim (never one the player holds) and can
## actually hit: a word behind a wall or a closed door is ignored. Never a mini boss:
## shooting one spawns more words, and when that starts is the player's call.
func _pick_target() -> Node:
	var best: Node = null
	var best_d := engage_range
	for w in get_tree().get_nodes_in_group("words"):
		if not is_instance_valid(w) or w.is_queued_for_deletion() or w.get("dormant") or w.get("kind") in ["miniboss", "boss"]:
			continue
		if not w.can_be_claimed_by(shooter) or w.peek_next(shooter).is_empty() or not _can_hit(w):
			continue
		var d: float = global_position.distance_to(w.global_position)
		if d < best_d:
			best_d = d
			best = w
	return best


## A word is worth typing at only if a bullet from here can reach some part of it.
func _can_hit(w: Node) -> bool:
	return w.visible_aim_point(shooter.global_position) != Vector2.INF


func _on_fired(_word: Node, _letter: String, _bullet: Node) -> void:
	shoot_sfx.play()
	muzzle_flash.visible = true
	muzzle_flash.rotation = 1.5708 + randf_range(-0.2, 0.2)
	_flash_timer = get_tree().create_timer(0.12)
	_flash_timer.timeout.connect(func(): muzzle_flash.visible = false)


# ---------------------------------------------------------------- health

func take_damage(amount: float) -> void:
	if not alive:
		return
	health = maxf(health - amount, 0.0)
	health_bar.value = health
	health_bar.visible = health < max_health
	if _hurt_cooldown <= 0.0:
		hurt_sfx.play()
	_hurt_cooldown = 0.35
	sprite.modulate = HURT
	if health <= 0.0:
		die()


## Hearts the player picks up heal a following crewmate by the same amount.
func heal(amount: float) -> void:
	if not alive:
		return
	health = minf(health + amount, max_health)
	health_bar.value = health
	health_bar.visible = health < max_health


func die() -> void:
	if not alive:
		return
	alive = false
	target = null
	shooter.release_all(Word.ReleaseReason.LOST)
	collision_layer = 0
	collision_mask = 0
	health_bar.visible = false
	velocity = Vector2.ZERO
	var t := create_tween()
	t.tween_property(sprite, "modulate", Color(0.35, 0.35, 0.4, 0.9), 0.6)
	t.parallel().tween_property(sprite, "scale", Vector2(1.0, 0.6), 0.6)
	get_tree().call_group("encounter_director", "fire_event", "died:%s" % name)
	get_tree().create_timer(1.5).timeout.connect(queue_free)
