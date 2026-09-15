extends Node
## Fire-and-forget sound effects. Players are created per call and freed when
## finished, so a node can play its death sound and free itself immediately.


func _ready() -> void:
	# Always: a sound already playing when the game pauses finishes and frees
	# itself, instead of hanging silent until the player resumes.
	process_mode = Node.PROCESS_MODE_ALWAYS


func play(stream: AudioStream, volume_db := 0.0, pitch := 1.0) -> void:
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = "Sfx"  # the options slider drives the bus
	p.volume_db = volume_db
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func play_random(streams: Array, volume_db := 0.0) -> void:
	if streams.is_empty():
		return
	play(streams[randi() % streams.size()], volume_db)
