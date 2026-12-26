extends SceneTree
## City ambience + cash sound: runs through the real main scene (dummy audio driver is fine).
## xvfb-run godot --path . --rendering-driver opengl3 -s tools/tests/audio_test.gd   (expect "fails: 0")
const Save := preload("res://scripts/systems/save.gd")
const Sfx := preload("res://scripts/systems/sfx.gd")
const Work := preload("res://scripts/systems/work_sound.gd")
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
				if p.playing and p.stream == Sfx.get_sound("cash"):
					started += 1
			check("cash sound throttled", started == 1)
			check("cash is quieter than the old ding", _rms(Sfx.get_sound("cash")) < _rms(Sfx.get_sound("ding")) * 0.6)
			# worksite / traffic sounds follow the city switch and slider
			var wsum := 0
			for nm in Work.names():
				var w: AudioStreamWAV = Work.get_sound(nm)
				var secs: float = float(w.data.size() / 2) / float(w.mix_rate)
				var peak := 0.0
				for i in range(0, w.data.size() / 2):
					peak = maxf(peak, absf(float(w.data.decode_s16(i * 2)) / 32768.0))
				if secs >= 0.5 and secs <= 2.0 and peak > 0.3 and peak < 0.7:
					wsum += 1
				else:
					print("  odd sound ", nm, " secs ", secs, " peak ", peak)
			check("all %d worksite sounds are 0.5-2 s with a sane peak" % Work.names().size(), wsum == Work.names().size())
			Save.set_setting("city_vol", 0.5); Save.set_setting("city_on", true); a.apply()
			a._last_played.clear()
			a.sfx("w_hammer")
			var played := 0
			for p in a._work_players:
				if p.playing:
					played += 1
			check("w_ sounds play through the city sounds", played == 1)
			var hv: float = 0.0
			for p in a._work_players:
				if p.playing:
					hv = p.volume_db
			check("worksite volume follows the slider (slider + base + trim)", absf(hv - (linear_to_db(0.5) + a.WORK_GAIN_DB + a.WORK_DB["hammer"])) < 0.5)
			a.sfx("w_hammer")
			var again := 0
			for p in a._work_players:
				if p.playing:
					again += 1
			check("a repeated sound inside its gap is ignored", again == 1)
			Save.set_setting("city_on", false); a.apply()
			for p in a._work_players:
				check("switching city sounds off silences worksite sounds", not p.playing)
				break
			a._last_played.clear()
			a.sfx("w_demolish")
			var off := 0
			for p in a._work_players:
				if p.playing:
					off += 1
			check("no worksite sounds with the city sounds off", off == 0)
			Save.set_setting("city_on", true); Save.set_setting("sfx_on", false); a.apply()
			a.sfx("w_demolish")
			var offsfx := 0
			for p in a._work_players:
				if p.playing:
					offsfx += 1
			check("effects switch does not mute them (they belong to the city sounds)", offsfx == 1)
			Save.set_setting("sfx_on", true); a.apply()
			main.cur._to_menu()
		60:
			check("stops when back on the menu", not a._city.playing)
			a._last_played.clear()
			a.sfx("w_horn")
			var menu_w := 0
			for p in a._work_players:
				if p.playing:
					menu_w += 1
			check("no worksite sounds on the menu", menu_w == 0)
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
