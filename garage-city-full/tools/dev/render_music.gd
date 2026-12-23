extends SceneTree
## Renders the three tunes to res://audio/trackN.res so the game does not synthesise them on the phone:
##   godot --headless --path . -s tools/dev/render_music.gd
const Music = preload("res://scripts/systems/music.gd")

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://audio")
	for t in Music.TUNES.size():
		var w: AudioStreamWAV = Music.make(t)
		var err := ResourceSaver.save(w, "res://audio/track%d.res" % t, ResourceSaver.FLAG_COMPRESS)
		print("track ", t, " saved err=", err, " bytes=", w.data.size())
	quit()
