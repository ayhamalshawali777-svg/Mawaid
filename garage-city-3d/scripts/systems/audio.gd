extends Node
## Autoload "Audio": sound effects, looping music, the city ambience and the sounds of the worksites, driven by the saved settings.
## Every sound is a finished file in res://audio (made by tools/audio/make_sounds.py and tools/dev/render_music.gd), so nothing
## has to be computed while the game runs.
##
## Worksites: whoever works reports it with work("hammer"), as often as it likes. A conductor then lets ONE of them sound at a
## time, on a shared half-second beat, with rests in between; the engines and horns of the street are a second, softer voice.
## So a city full of building sites stays calm and every sound can be told apart.

const Save = preload("res://scripts/systems/save.gd")
const Music = preload("res://scripts/systems/music.gd")

const EFFECTS := ["click", "place", "undo", "enter", "cash", "crash", "angry", "error", "poweroff", "poweron", "ding", "done", "perk", "win", "lose",
	"amb_ok", "amb_late", "rush", "tram_bell", "challenge", "sticker", "lesson", "film", "layer_on", "layer_off", "thunder"]
const MIN_GAP_MS := {"cash": 220, "place": 90, "enter": 260, "ding": 120, "error": 250, "angry": 400, "crash": 250, "done": 900, "tram_bell": 900}

const BEAT := 0.5                     # seconds; the sounds themselves are made on the same grid
const FRESH_MS := 1300                # a report older than this is no longer true
const WORK_GAIN_DB := -3.0
const CITY_GAIN_DB := -13.0           # the ambience stays well below the music: just audible
const RAIN_GAIN_DB := -15.0
const SIREN_GAIN_DB := -17.0
## name: [how many versions, importance (what must be heard with the picture goes first), seconds until it may come again]
const WORK := {"demolish": [2, 4, 3.5], "rock": [1, 4, 2.0], "tree": [1, 4, 2.0], "breaker": [1, 3, 3.0], "pile": [1, 2, 3.0], "drill": [2, 2, 4.0],
	"saw": [1, 1, 5.0], "hammer": [3, 1, 2.0], "crane": [1, 3, 2.5], "clank": [2, 3, 2.0], "screw": [1, 3, 1.5], "beep": [1, 1, 6.0]}
const STREET := {"horn": [2, 2, 9.0], "brake": [1, 1, 9.0], "truck": [1, 0, 6.0]}

var _sounds := {}                     # name -> stream
var _sfx_players: Array = []
var _next := 0
var _music: AudioStreamPlayer
var _city: AudioStreamPlayer          # quiet city ambience, only while a stage is open
var _rain: AudioStreamPlayer
var _siren: AudioStreamPlayer          # the ambulance, while it is on its way
var _siren_on := ""                    # the sound of the siren that is on: "siren" (ambulance), "siren_fire"
var _city_users := 0
var _night := false
var _raining := false
var _voices: Array = []               # [worksite player, street player]
var _free_at := [0.0, 0.0]            # when each of the two voices may sound again (seconds)
var _wish := {}                       # reported sound -> time (ms)
var _last_played := {}                # sound name -> last start time (ms)
var _last_work := ""
var _beat_t := 0.0
var _clock := 0.0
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
	_rain = AudioStreamPlayer.new()
	add_child(_rain)
	_siren = AudioStreamPlayer.new()
	add_child(_siren)
	for i in 2:
		var wp := AudioStreamPlayer.new()
		add_child(wp)
		_voices.append(wp)
	for n in EFFECTS:
		_load(n)
	for set_of in [WORK, STREET]:
		for n in set_of:
			for k in int(set_of[n][0]):
				_load(_file(n, set_of[n], k))
	apply()


static func _file(sound: String, info: Array, k: int) -> String:
	return "w_" + sound + (str(k) if int(info[0]) > 1 else "")


func _load(file: String) -> AudioStream:
	if not _sounds.has(file):
		var path := "res://audio/%s.res" % file
		_sounds[file] = load(path) if ResourceLoader.exists(path) else null
	return _sounds[file]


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
	p.stream = _load(sfx_name)
	p.play()


func _city_volume() -> float:
	return float(Save.get_setting("city_vol")) if _city_users > 0 and Save.get_setting("city_on") else 0.0


## Reports that somebody is hammering, digging, honking ... right now; the conductor decides what is heard (see above).
func work(sound: String) -> void:
	if _city_volume() > 0.001:
		_wish[sound] = Time.get_ticks_msec()


func _process(delta: float) -> void:
	if _city_users <= 0:
		return
	_clock += delta
	_beat_t += delta
	if _beat_t >= BEAT:
		_beat_t = fmod(_beat_t, BEAT)
		beat()


## One beat: each of the two voices may start a sound if it is free.
func beat() -> void:
	var vol := _city_volume()
	if vol <= 0.001 or _wish.is_empty():
		return
	_start_voice(0, WORK, vol)
	_start_voice(1, STREET, vol)


func _start_voice(v: int, set_of: Dictionary, vol: float) -> void:
	if _clock < float(_free_at[v]):
		return
	var now := Time.get_ticks_msec()
	var pick := ""
	var best := -1.0
	for n in set_of:
		if now - int(_wish.get(n, -100000)) > FRESH_MS or now - int(_last_played.get("w_" + n, -100000)) < int(float(set_of[n][2]) * 1000.0):
			continue
		var score: float = float(set_of[n][1]) + randf() * 1.5 - (1.0 if n == _last_work else 0.0)
		if score > best:
			best = score
			pick = n
	if pick == "":
		return
	_wish.erase(pick)
	_last_played["w_" + pick] = now
	if v == 0:
		_last_work = pick
	var stream := _load(_file(pick, set_of[pick], randi() % int(set_of[pick][0])))
	if stream == null:
		return
	var p: AudioStreamPlayer = _voices[v]
	p.stream = stream
	p.pitch_scale = randf_range(0.97, 1.03)
	p.volume_db = linear_to_db(vol) + WORK_GAIN_DB - randf() * 2.0
	p.play()
	# let it end, then rest for one to three beats
	_free_at[v] = _clock + ceilf(stream.get_length() / BEAT) * BEAT + BEAT * float(randi_range(0, 2)) - 0.05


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


## The siren of the ambulance ("siren") or the fire engine ("siren_fire"): a loop, on while it drives to the house ("" = off).
func siren(which: String) -> void:
	if which == _siren_on:
		return
	_siren_on = which
	_apply_city()


## Day or night, dry or raining: picks the ambience of the stage.
func city_mood(night: bool, raining: bool) -> void:
	_night = night
	_raining = raining
	_apply_city()


func _apply_city() -> void:
	if _city == null:
		return
	var vol := _city_volume()
	_loop(_city, "city_night" if _night else "city_day", vol, CITY_GAIN_DB)
	_loop(_rain, "rain", vol if _raining else 0.0, RAIN_GAIN_DB)
	var fx: float = float(Save.get_setting("sfx_vol")) if _siren_on != "" and _city_users > 0 and Save.get_setting("sfx_on") else 0.0
	_loop(_siren, _siren_on if _siren_on != "" else "siren", fx, SIREN_GAIN_DB)
	if vol <= 0.001:
		_wish.clear()
		for wp in _voices:
			wp.stop()


func _loop(p: AudioStreamPlayer, file: String, vol: float, gain: float) -> void:
	p.volume_db = linear_to_db(maxf(0.001, vol)) + gain
	if vol <= 0.001:
		p.stop()
		return
	var stream := _load(file)
	if stream != null and (p.stream != stream or not p.playing):
		p.stream = stream
		p.play()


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
