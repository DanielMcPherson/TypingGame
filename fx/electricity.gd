class_name Electricity
extends AnimatedSprite2D
## Ported from the prototype's Electricity scene: crackling bolts over a word
## while it touches the player, a burst over the player while being hurt.
## Word explosion is a separate one-shot (fx/electric_explosion.gd).

enum State { IDLE, ZAP_PLAYER, ZAP_WORD }

signal finished

const ZAP_SFX := preload("res://assets/sfx/zap.wav")

## Bolt frames are ~1024 px; the prototype showed them at scale 0.1 in a 1024-wide
## world. Our rooms are ~1.75x larger.
@export var bolt_scale := 0.16
@export var burst_seconds := 0.5

var state := State.IDLE
var _keep_zapping := false
var _timer: Timer


func _ready() -> void:
	sprite_frames = _build_frames()
	scale = Vector2.ONE * bolt_scale
	z_index = 11
	visible = false
	_timer = Timer.new()
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(_on_timer_timeout)


## Call every frame while a word touches the player; keeps a random bolt loop going.
func zap_word() -> void:
	_keep_zapping = true
	if state == State.ZAP_WORD:
		return
	state = State.ZAP_WORD
	visible = true
	_play_random_flash()
	_timer.start(burst_seconds)


func stop_zapping_word() -> void:
	_keep_zapping = false


## Burst over the player for `burst_seconds`.
func zap_player() -> void:
	state = State.ZAP_PLAYER
	visible = true
	play("burst")
	_timer.start(burst_seconds)


func return_to_idle() -> void:
	state = State.IDLE
	visible = false
	stop()
	_timer.stop()


func _play_random_flash() -> void:
	play("flash%d" % (randi() % 3 + 1))
	Sfx.play(ZAP_SFX, -8.0)
	get_tree().call_group("level_camera", "shake", 0.1, 2.0)


func _on_timer_timeout() -> void:
	match state:
		State.ZAP_PLAYER:
			return_to_idle()
			finished.emit()
		State.ZAP_WORD:
			if _keep_zapping:
				_play_random_flash()
				_timer.start(burst_seconds)
			else:
				return_to_idle()
		_:
			return_to_idle()


static func _load_dir(dir: String) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	var files := DirAccess.get_files_at(dir)
	var names: Array = []
	for f in files:
		if f.ends_with(".png"):
			names.append(f)
	names.sort()
	for f in names:
		out.append(load(dir.path_join(f)))
	return out


static func _build_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	var b1 := _load_dir("res://assets/fx/bolt1")
	var b2 := _load_dir("res://assets/fx/bolt2")
	var b3 := _load_dir("res://assets/fx/bolt3")
	var b4 := _load_dir("res://assets/fx/bolt4")
	# The prototype's flash animations interleave two bolt sets each.
	for spec in [["flash1", b1 + b3], ["flash2", b1 + b4], ["flash3", b3 + b4]]:
		sf.add_animation(spec[0])
		sf.set_animation_speed(spec[0], 15.0)
		sf.set_animation_loop(spec[0], true)
		for t in spec[1]:
			sf.add_frame(spec[0], t)
	sf.add_animation("burst")
	sf.set_animation_speed("burst", 30.0)
	sf.set_animation_loop("burst", true)
	for t in b2:
		sf.add_frame("burst", t)
	sf.remove_animation("default")
	return sf
