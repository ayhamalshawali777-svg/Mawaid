extends Node
## Autoload "Audio": sound effects pool + looping background music, driven by the saved settings.

const Save = preload("res://scripts/systems/save.gd")
const Sfx = preload("res://scripts/systems/sfx.gd")
const Music = preload("res://scripts/systems/music.gd")

var _sfx_players: Array = []
var _next := 0
var _music: AudioStreamPlayer
var _cache := {}
var _thread: Thread = null
var _want := -1
var _playing := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_players.append(p)
	_music = AudioStreamPlayer.new()
	add_child(_music)
	apply()


## Play a named sound effect (respects the SFX setting).
func sfx(sfx_name: String) -> void:
	if not Save.get_setting("sfx_on"):
		return
	var p: AudioStreamPlayer = _sfx_players[_next]
	_next = (_next + 1) % _sfx_players.size()
	p.volume_db = linear_to_db(maxf(0.001, float(Save.get_setting("sfx_vol"))))
	p.stream = Sfx.get_sound(sfx_name)
	p.play()


## Re-read the saved settings: volume, on/off and which tune is selected.
func apply() -> void:
	_music.volume_db = linear_to_db(maxf(0.001, float(Save.get_setting("music_vol")))) - 4.0
	if Save.get_setting("music_on"):
		_want = int(Save.get_setting("music_track"))
		_ensure_track()
	else:
		_music.stop()
		_playing = -1


func _ensure_track() -> void:
	if not _cache.has(_want):
		# the tunes are pre-rendered into res://audio (nothing to synthesise on the phone)
		var path := "res://audio/track%d.res" % _want
		if ResourceLoader.exists(path):
			var res = load(path)
			if res is AudioStreamWAV:
				_cache[_want] = res
	if _cache.has(_want):
		if _playing != _want or not _music.playing:
			_music.stream = _cache[_want]
			_music.play()
			_playing = _want
		return
	if _thread != null:
		return   # a tune is still being generated; _on_ready will pick up the latest wish
	_thread = Thread.new()
	_thread.start(_generate.bind(_want), Thread.PRIORITY_LOW)   # fallback only: synthesise quietly in the background


func _generate(track: int) -> void:
	var stream := Music.make(track)
	_on_ready.call_deferred(track, stream)


func _on_ready(track: int, stream: AudioStreamWAV) -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	_cache[track] = stream
	if Save.get_setting("music_on"):
		_ensure_track()


func _exit_tree() -> void:
	# Never leave the generator thread running while the engine shuts down.
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
