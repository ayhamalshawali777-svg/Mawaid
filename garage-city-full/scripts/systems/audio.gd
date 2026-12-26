extends Node
## Autoload "Audio": sound effects pool + looping background music, driven by the saved settings.

const Save = preload("res://scripts/systems/save.gd")
const Sfx = preload("res://scripts/systems/sfx.gd")
const Music = preload("res://scripts/systems/music.gd")
const CitySound = preload("res://scripts/systems/city_sound.gd")
const WorkSound = preload("res://scripts/systems/work_sound.gd")

var _sfx_players: Array = []
var _next := 0
var _music: AudioStreamPlayer
var _city: AudioStreamPlayer          # quiet city ambience, only while a stage is open
var _city_users := 0
var _work_players: Array = []         # worksite / traffic sounds: they follow the "City sounds" setting
var _work_next := 0
var _last_played := {}                # sound name -> last start time (ms), to keep frequent sounds from piling up
const MIN_GAP_MS := {"cash": 140, "place": 40, "enter": 60, "ding": 80}
const WORK_GAIN_DB := -12.0           # worksite sounds sit a little above the ambience bed: heard now and then, never loud
# per-sound trim (dB), chosen from each clip's RMS so that engines and beeps do not sit louder than a single hammer blow
const WORK_DB := {"hammer": 6.0, "saw": -5.0, "drill": -6.0, "pile": -2.0, "demolish": 6.0, "breaker": -1.0, "rock": 1.0, "tree": -1.0,
	"truck": -10.0, "beep": -14.0, "horn": -9.0}
const WORK_GAP_MS := {"hammer": 260, "saw": 700, "drill": 500, "pile": 450, "demolish": 650, "breaker": 600, "rock": 900, "tree": 900,
	"truck": 1150, "beep": 1500, "horn": 900}
const CITY_GAIN_DB := -13.0           # keeps the ambience about 10 dB below the music: just audible, never busy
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
	_city = AudioStreamPlayer.new()
	add_child(_city)
	for i in 6:
		var wp := AudioStreamPlayer.new()
		add_child(wp)
		_work_players.append(wp)
	apply()


## Play a named sound effect (respects the SFX setting).
func sfx(sfx_name: String) -> void:
	if sfx_name.begins_with("w_"):        # worksite and traffic sounds belong to the city sounds, not to the effects
		work(sfx_name.substr(2))
		return
	if not Save.get_setting("sfx_on"):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(sfx_name, -100000)) < int(MIN_GAP_MS.get(sfx_name, 0)):
		return
	_last_played[sfx_name] = now
	var p: AudioStreamPlayer = _sfx_players[_next]
	_next = (_next + 1) % _sfx_players.size()
	p.volume_db = linear_to_db(maxf(0.001, float(Save.get_setting("sfx_vol"))))
	p.stream = Sfx.get_sound(sfx_name)
	p.play()


## Plays a worksite / traffic sound (hammer, demolish, breaker, rock, tree, truck, beep, horn, ...). Only while a stage
## is open and only if the player has the city sounds on; their slider sets the volume together with the ambience.
func work(sound: String) -> void:
	if _city_users <= 0 or not Save.get_setting("city_on"):
		return
	var vol := float(Save.get_setting("city_vol"))
	if vol <= 0.001:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get("w_" + sound, -100000)) < int(WORK_GAP_MS.get(sound, 300)):
		return
	_last_played["w_" + sound] = now
	var file := sound
	if sound == "horn":
		file = "horn%d" % (randi() % 3)
	var p: AudioStreamPlayer = _work_players[_work_next]
	_work_next = (_work_next + 1) % _work_players.size()
	p.stream = WorkSound.get_sound(file)
	p.volume_db = linear_to_db(vol) + WORK_GAIN_DB + float(WORK_DB.get(sound, 0.0))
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
	_apply_city()


## A stage that wants the city ambience announces itself; the loop stops when the last one leaves.
func city_enter() -> void:
	_city_users += 1
	_apply_city()


func city_leave() -> void:
	_city_users = maxi(0, _city_users - 1)
	_apply_city()


## Lets the player hear the city ambience for a moment while adjusting its slider in the settings.
func city_preview() -> void:
	city_enter()
	get_tree().create_timer(2.5).timeout.connect(city_leave)


func _apply_city() -> void:
	if _city == null:
		return
	var vol := float(Save.get_setting("city_vol"))
	_city.volume_db = linear_to_db(maxf(0.001, vol)) + CITY_GAIN_DB
	if _city_users > 0 and Save.get_setting("city_on") and vol > 0.001:
		if _city.stream == null:
			var path := "res://audio/city.res"
			if ResourceLoader.exists(path):
				var res = load(path)
				if res is AudioStreamWAV:
					_city.stream = res
			if _city.stream == null:
				_city.stream = CitySound.make()     # fallback: synthesise (takes a few seconds)
		if _city.stream != null and not _city.playing:
			_city.play()
	else:
		_city.stop()
		for wp in _work_players:
			wp.stop()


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
