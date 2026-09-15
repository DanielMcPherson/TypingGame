class_name Pickup
extends Area2D
## A collectable on the floor. Applies its effect to the player on contact (a heart
## heals every crewmate travelling with the player by the same amount), raises the
## encounter event "pickup:<node name>", and disappears.

enum Kind { HEART, GRENADE, AUTO_AIM, FLAMETHROWER, RIFLE, SHIELD }

@export var kind: Kind = Kind.HEART
## Health restored (heart), grenades added (grenade) or shots added (auto-aim).
@export var amount := 25.0
## Art and sounds come from the Godot 3 prototype (its gameplay feel is the reference).
@export var heart_texture: Texture2D = preload("res://assets/gfx/heart.png")
@export var grenade_texture: Texture2D = preload("res://assets/gfx/grenade.png")
@export var auto_aim_texture: Texture2D = preload("res://assets/gfx/tazer.png")
@export var flamethrower_texture: Texture2D = preload("res://assets/gfx/flamethrower.png")
@export var rifle_texture: Texture2D = preload("res://assets/gfx/rifle.png")
@export var shield_texture: Texture2D = preload("res://assets/gfx/shield_icon.png")
@export var heart_scale := 2.0
@export var grenade_scale := 0.7
@export var auto_aim_scale := 0.5
@export var flamethrower_scale := 0.4
@export var rifle_scale := 0.3
@export var shield_scale := 0.35
const HEART_SFX := preload("res://assets/sfx/pickup.wav")
const GRENADE_SFX := preload("res://assets/sfx/powerup.wav")

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("pickups")
	collision_layer = 64
	collision_mask = 2
	match kind:
		Kind.HEART:
			sprite.texture = heart_texture
			sprite.scale = Vector2.ONE * heart_scale
		Kind.GRENADE:
			sprite.texture = grenade_texture
			sprite.scale = Vector2.ONE * grenade_scale
		Kind.AUTO_AIM:
			sprite.texture = auto_aim_texture
			sprite.scale = Vector2.ONE * auto_aim_scale
		Kind.FLAMETHROWER:
			sprite.texture = flamethrower_texture
			sprite.scale = Vector2.ONE * flamethrower_scale
		Kind.RIFLE:
			sprite.texture = rifle_texture
			sprite.scale = Vector2.ONE * rifle_scale
		Kind.SHIELD:
			sprite.texture = shield_texture
			sprite.scale = Vector2.ONE * shield_scale
	body_entered.connect(_on_body_entered)
	var tween := create_tween().set_loops()
	tween.tween_property(sprite, "position:y", -6.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(sprite, "position:y", 0.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	match kind:
		Kind.HEART:
			GameState.heal(amount)
			for n in get_tree().get_nodes_in_group("npc"):
				if n.get("alive") and n.get("rescued") and n.has_method("heal"):
					n.heal(amount)
			Sfx.play(HEART_SFX)
		Kind.GRENADE:
			GameState.add_grenades(int(amount))
			Sfx.play(GRENADE_SFX)
		Kind.AUTO_AIM:
			GameState.add_ammo(GameState.Weapon.AUTO_AIM, int(amount))
			Sfx.play(GRENADE_SFX)
		Kind.FLAMETHROWER:
			GameState.add_ammo(GameState.Weapon.FLAMETHROWER, int(amount))
			Sfx.play(GRENADE_SFX)
		Kind.RIFLE:
			GameState.add_ammo(GameState.Weapon.RIFLE, int(amount))
			Sfx.play(GRENADE_SFX)
		Kind.SHIELD:
			if body.has_method("add_shield"):
				body.add_shield()
			Sfx.play(GRENADE_SFX)
	get_tree().call_group("encounter_director", "fire_event", "pickup:%s" % name)
	set_deferred("monitoring", false)
	queue_free()
