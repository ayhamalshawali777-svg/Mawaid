extends SceneTree
## Stores the sounds made by make_sounds.py as res://audio/*.res:
##   godot --headless --path . -s tools/audio/pack_sounds.gd -- <folder with the .wav files>
const LOOPS := ["city_day", "city_night", "rain", "siren", "siren_fire"]


func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".wav"):
			continue
		var name := f.get_basename()
		var raw := FileAccess.get_file_as_bytes(dir.path_join(f))
		var w := AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = raw.decode_u32(24)
		w.stereo = false
		w.data = raw.slice(44)                 # plain 16-bit mono files with the usual 44-byte header
		if LOOPS.has(name):
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = w.data.size() / 2
		var err := ResourceSaver.save(w, "res://audio/%s.res" % name, ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			print("could not save ", name, ": ", err)
	quit()
