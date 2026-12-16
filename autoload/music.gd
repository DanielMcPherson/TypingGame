extends Node
## Music player.
##
## Layered music (Daniel's plan): Ovani songs played through Ovani's own OvaniPlayer,
## with the intensity rising as more words are on screen. Ovani's audio and its player
## are licensed and stay out of this public repo, so both are optional:
##   res://OvaniPlugin/            (OvaniPlayer.gd, OvaniSong.gd; Daniel's Ovani purchase)
##   res://music/<Song>/HyperAction <Song> Intensity 1.ogg, ... Intensity 2.ogg, ... Main.ogg
## The Hyper Action songs are placeholders from the hover racer's Sci-Fi City track. With
## the plugin or the songs missing, the prototype tracks below play as before.
## Levels pick a track with `music = N` in [meta]; menus use track 0.

const TRACKS: Array[String] = [
	"res://assets/music/I-Can-Feel-it-Coming.ogg",
	"res://assets/music/Satiate-Percussion.ogg",
	"res://assets/music/Phantom-from-Space.ogg",
	"res://assets/music/Controlled-Chaos.ogg",
]

## [title, reverb tail in seconds]: Hyper Action placeholders. Track N plays SONGS[N % size].
const SONGS := [["Countdown", 3.008], ["Back Again", 3.186]]
const PLUGIN := "res://OvaniPlugin/"
const VOLUME_DB := -6.0
## Words on screen for full intensity; the menu and results screens stay calm.
const FULL_AT := 8.0

var current := -1
var intensity := 0.0
var _player: AudioStreamPlayer
var _ovani: Node          # OvaniPlayer, when the plugin is there
var _songs: Array = []    # OvaniSong resources
var _calm := true         # no word counting on menus


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # music carries on under the pause menu
	_player = AudioStreamPlayer.new()
	_player.volume_db = -5.0  # prototype Music.tscn level
	_player.bus = "Music"  # the options slider drives the bus, not this level
	add_child(_player)
	_player.finished.connect(func(): _player.play())  # loop
	_load_layered()


## True when the Ovani player and at least one song are present.
func layered() -> bool:
	return _ovani != null


func _load_layered() -> void:
	if not ResourceLoader.exists(PLUGIN + "OvaniPlayer.gd") or not ResourceLoader.exists(PLUGIN + "OvaniSong.gd"):
		return
	var song_script: Script = load(PLUGIN + "OvaniSong.gd")
	for s in SONGS:
		var title: String = s[0]
		var paths: Array[String] = []
		for layer in ["Intensity 1", "Intensity 2", "Main"]:
			var p := "res://music/%s/HyperAction %s %s.ogg" % [title, title, layer]
			if ResourceLoader.exists(p):
				paths.append(p)
		if paths.size() < 3:
			continue
		var song: Resource = song_script.new()
		song.set("Intensity1", load(paths[0]))
		song.set("Intensity2", load(paths[1]))
		song.set("Intensity3", load(paths[2]))
		song.set("ReverbTail", float(s[1]))
		_songs.append(song)
	if _songs.is_empty():
		return
	_ovani = (load(PLUGIN + "OvaniPlayer.gd") as Script).new()
	_ovani.set("Bus", &"Music")
	_ovani.set("Volume", -80.0)
	add_child(_ovani)


func play(index: int) -> void:
	_calm = index == 0
	if layered():
		var song: Resource = _songs[index % _songs.size()]
		if index == current:
			return
		current = index
		_ovani.call("PlaySongNow", song, 2.0)
		_ovani.call("FadeVolume", VOLUME_DB, 2.0)
		return
	if index == current and _player.playing:
		return
	current = clampi(index, 0, TRACKS.size() - 1)
	_player.stream = load(TRACKS[current])
	_player.play()


func stop() -> void:
	_player.stop()
	if layered():
		_ovani.call("FadeVolume", -80.0, 1.0)
	current = -1


## How many word enemies are on screen and awake: what the music's intensity follows.
func words_on_screen() -> int:
	var n := 0
	for w in get_tree().get_nodes_in_group("words"):
		if is_instance_valid(w) and not w.is_queued_for_deletion() and w.has_method("is_on_screen") \
				and w.is_on_screen() and not bool(w.get("dormant")):
			n += 1
	return n


func _process(delta: float) -> void:
	if not layered():
		return
	var target := 0.0 if _calm else clampf(words_on_screen() / FULL_AT, 0.0, 1.0)
	# Up fast when a wave arrives, down slowly once it is cleared, so it doesn't lurch.
	var rate := 0.8 if target > intensity else 0.15
	intensity = move_toward(intensity, target, rate * delta)
	_ovani.set("Intensity", intensity)
