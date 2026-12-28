extends SceneTree
## City ambience + cash sound: runs through the real main scene (dummy audio driver is fine).
## xvfb-run godot --path . --rendering-driver opengl3 -s tools/tests/audio_test.gd   (expect "fails: 0")
const Save := preload("res://scripts/systems/save.gd")
var main
var frame := 0
var fails := 0

func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		fails += 1

func _init() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func _process(_d: float) -> bool:
	frame += 1
	var a = root.get_node("Audio")
	match frame:
		10:
			check("silent on the menu", not a._city.playing)
			main._start(2)
		40:
			check("city ambience plays in a stage", a._city.playing and a._city.stream != null)
			check("ambience is quiet (<= -13 dB at full slider)", a._city.volume_db <= -12.9)
			Save.set_setting("city_on", false); a.apply()
			check("toggle off stops it", not a._city.playing)
			Save.set_setting("city_on", true); Save.set_setting("city_vol", 0.0); a.apply()
			check("slider at zero is silent", not a._city.playing)
			Save.set_setting("city_vol", 0.5); a.apply()
			check("back on", a._city.playing)
			# throttle: many 'cash' requests in one instant start only one player
			var started := 0
			for i in 10:
				a.sfx("cash")
			for p in a._sfx_players:
				if p.playing and p.stream == a._sounds["cash"]:
					started += 1
			check("cash sound throttled", started == 1)
			check("cash is quieter than the ding", _rms(a._sounds["cash"]) < _rms(a._sounds["ding"]) * 0.8)
			var odd := 0
			for nm in a._sounds:
				var w: AudioStreamWAV = a._sounds[nm]
				if w == null:
					odd += 1
					print("  missing sound ", nm)
					continue
				if w.loop_mode != AudioStreamWAV.LOOP_DISABLED:
					continue
				var secs: float = w.get_length()
				var peak := 0.0
				for i in w.data.size() / 2:
					peak = maxf(peak, absf(float(w.data.decode_s16(i * 2)) / 32768.0))
				if secs > (5.0 if nm == "thunder" else 3.0) or peak > 0.8 or peak < 0.03 or absf(float(w.data.decode_s16(w.data.size() - 2))) > 200.0:
					odd += 1
					print("  odd sound ", nm, " secs ", secs, " peak ", peak)
			check("all %d sounds are there, short, not clipped and end silently" % a._sounds.size(), odd == 0 and a._sounds.size() >= 30)
			# the conductor of the worksites
			_calm(a)
			for k in 5:
				for nm in ["w_hammer", "w_saw", "w_demolish", "w_rock", "w_pile", "w_drill"]:
					a.sfx(nm)
			check("reports alone make no sound", _playing(a) == 0)
			a.beat()
			check("six sites at once: one sound", _playing(a) == 1)
			var first = a._voices[0].stream
			check("what matters most goes first", first in [a._sounds["w_demolish0"], a._sounds["w_demolish1"], a._sounds["w_rock"]])
			a.sfx("w_hammer")
			a._clock += 0.5
			a.beat()
			check("nothing starts on top of it", a._voices[0].stream == first)
			a.sfx("w_truck")
			a.beat()
			check("the street has a second voice", _playing(a) == 2)
			a._clock += 8.0
			a.sfx("w_hammer")
			a.beat()
			check("after a rest the next one follows", a._voices[0].stream != first)
			check("worksites follow the slider and stay below it", a._voices[0].volume_db <= linear_to_db(0.5) + a.WORK_GAIN_DB + 0.01)
			Save.set_setting("city_on", false); a.apply()
			check("switching city sounds off silences the worksites", _playing(a) == 0)
			_calm(a)
			a.sfx("w_demolish")
			a.beat()
			check("no worksite sounds with the city sounds off", _playing(a) == 0)
			Save.set_setting("city_on", true); Save.set_setting("sfx_on", false); a.apply()
			_calm(a)
			a.sfx("w_demolish")
			a.beat()
			check("effects switch does not mute them (they belong to the city sounds)", _playing(a) == 1)
			Save.set_setting("sfx_on", true); a.apply()
			a.city_mood(true, true)
			check("night and rain have their own ambience", a._city.stream == a._sounds["city_night"] and a._rain.playing)
			a.city_mood(false, false)
			check("and it changes back", a._city.stream == a._sounds["city_day"] and not a._rain.playing)
			main.cur._to_menu()
		60:
			check("stops when back on the menu", not a._city.playing)
			_calm(a)
			a.sfx("w_horn")
			a.beat()
			check("no worksite sounds on the menu", _playing(a) == 0)
			main._start(3)
		90:
			check("plays again in the next stage", a._city.playing)
			main.cur._to_menu()
		110:
			check("stopped again", not a._city.playing)
			Save.set_setting("city_on", true); Save.set_setting("city_vol", 0.5)
			print("fails: ", fails)
			quit(fails)
	return false

func _rms(w: AudioStreamWAV) -> float:
	var n := w.data.size() / 2
	var s := 0.0
	for i in n:
		var v := float(w.data.decode_s16(i * 2)) / 32768.0
		s += v * v
	return sqrt(s / n)


func _playing(a) -> int:
	var n := 0
	for p in a._voices:
		n += int(p.playing)
	return n


func _calm(a) -> void:
	a._last_played.clear()
	a._wish.clear()
	a._free_at = [0.0, 0.0]
	for p in a._voices:
		p.stop()
