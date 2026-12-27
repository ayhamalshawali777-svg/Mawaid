extends SceneTree
## Guards against what kept 1.8.0 from starting on phones: the game must never render pictures and read them back from the
## graphics chip, and every finished picture it needs instead has to be there. (tools/dev/draws.gd counts the shapes per frame.)
const D = preload("res://scripts/core/data.gd")
const Lv = preload("res://scripts/core/levels.gd")
const S = preload("res://scripts/game/sprites.gd")
const Pics = preload("res://scripts/game/pics.gd")
var fails := 0


func _init() -> void:
	_scan("res://scripts")
	var need: Array = [S.PICTURE]
	for lang in ["en", "ar"]:
		need.append("res://assets/menu/town_%s.res" % lang)
		for t in D.TYPES.size():
			need.append(Pics.garage_path(t, lang == "ar"))
		for r in Lv.REGIONS.size():
			need.append("res://assets/pics/region%d_%s.res" % [r, lang])
	for r in Lv.REGIONS:
		need.append("res://assets/pics/trees_%s.res" % r["theme"])
	for i in Lv.LEVEL_COUNT:
		need.append("res://assets/pics/stage%d.res" % (i + 1))
	for n in range(1, 6):
		need.append(S.tram_picture(n))
	for p in need:
		var t = load(p) if ResourceLoader.exists(p) else null
		if not t is Texture2D or t.get_width() < 16:
			_fail("picture missing: " + p)
	print("pictures: ", need.size(), "  fails: ", fails)
	quit(1 if fails > 0 else 0)


func _scan(dir: String) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			var code := FileAccess.get_file_as_string(dir.path_join(f))
			for bad in ["get_image()", "frame_post_draw", "force_draw"]:
				if code.contains(bad):
					_fail("%s uses %s" % [dir.path_join(f), bad])
	for d in DirAccess.get_directories_at(dir):
		_scan(dir.path_join(d))


func _fail(text: String) -> void:
	fails += 1
	print("FAIL  ", text)
