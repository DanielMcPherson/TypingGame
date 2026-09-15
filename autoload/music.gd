extends Node
## Music player. The prototype's tracks for now (to be replaced); levels pick a
## track with `music = N` in [meta], menus use track 0.

const TRACKS: Array[String] = [
	"res://assets/music/I-Can-Feel-it-Coming.ogg",
	"res://assets/music/Satiate-Percussion.ogg",
	"res://assets/music/Phantom-from-Space.ogg",
	"res://assets/music/Controlled-Chaos.ogg",
]

var current := -1
var _player: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # music carries on under the pause menu
	_player = AudioStreamPlayer.new()
	_player.volume_db = -5.0  # prototype Music.tscn level
	_player.bus = "Music"  # the options slider drives the bus, not this level
	add_child(_player)
	_player.finished.connect(func(): _player.play())  # loop


func play(index: int) -> void:
	if index == current and _player.playing:
		return
	current = clampi(index, 0, TRACKS.size() - 1)
	_player.stream = load(TRACKS[current])
	_player.play()


func stop() -> void:
	_player.stop()
	current = -1
