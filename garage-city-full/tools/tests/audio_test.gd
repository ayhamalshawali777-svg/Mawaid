extends SceneTree
## City ambience + cash sound: runs through the real main scene (dummy audio driver is fine).
## xvfb-run godot --path . --rendering-driver opengl3 -s tools/tests/audio_test.gd   (expect "fails: 0")
const Save := preload("res://scripts/systems/save.gd")
const Sfx := preload("res://scripts/systems/sfx.gd")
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
			main.cur._to_menu()
		60:
			check("stops when back on the menu", not a._city.playing)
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
