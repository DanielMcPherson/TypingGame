extends CharacterBody2D

class_name Player

## Player's speed
@export var speed := 300.0
## Player's starting health
@export var health := 100.0

@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down").normalized()
	if (direction != Vector2.ZERO):
		rotation = direction.angle()

	# Either move and collide or move and slide work. Not sure which is better.
	#var motion : Vector2 = direction * speed * delta
	#move_and_collide(motion)
	
	velocity = direction * speed
	move_and_slide()
