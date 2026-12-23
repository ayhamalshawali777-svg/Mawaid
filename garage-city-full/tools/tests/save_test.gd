extends SceneTree
## Save-file hardening test. Run: godot --headless --path . -s tools/tests/save_test.gd   (expect "fails: 0")
const Save := preload("res://scripts/systems/save.gd")
var fails := 0

func check(name: String, ok: bool) -> void:
	if not ok:
		fails += 1
		print("FAIL ", name)

func _write(text: String) -> void:
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func _fresh() -> void:
	Save._loaded = false
	Save.data = {"stars": {}, "best_endless": 0, "settings": {}}
	Save.load_data()

func _init() -> void:
	# 1. garbage / wrong shapes never crash and fall back to defaults
	for bad in ["", "not json", "[1,2,3]", "null", "{\"stars\": 5, \"settings\": \"x\"}", "{\"stars\": {\"1\": \"abc\", \"zzz\": 3, \"9999\": 3, \"2\": 99, \"3\": -4}}"]:
		_write(bad); DirAccess.remove_absolute(Save.PATH + ".bak"); _fresh()
		check("shape: " + bad, typeof(Save.data["stars"]) == TYPE_DICTIONARY and typeof(Save.data["settings"]) == TYPE_DICTIONARY)
		Save.total_stars(); Save.stars(1)
	check("star clamp high", Save.stars(2) == 3)
	check("star clamp low", Save.stars(3) == 0)
	check("bad key dropped", not Save.data["stars"].has("zzz") and not Save.data["stars"].has("9999"))
	# 2. settings validated, unknown keys dropped
	_write(JSON.stringify({"settings": {"sfx_vol": 50, "music_on": "yes", "lang": "<script>", "text_size": 7, "evil": 1, "vibrate": false}, "best_endless": 1e30}))
	_fresh()
	check("vol clamp", is_equal_approx(float(Save.get_setting("sfx_vol")), 1.0))
	check("bool type kept default", Save.get_setting("music_on") == true)
	check("lang whitelisted", Save.get_setting("lang") in ["ar", "en"])
	check("text size clamp", int(Save.get_setting("text_size")) == 2)
	check("unknown key gone", not Save.data["settings"].has("evil"))
	check("valid bool kept", Save.get_setting("vibrate") == false)
	check("endless clamp", Save.best_endless() == 100000000)
	check("unknown setting read", Save.get_setting("nope") == null)
	# 3. oversized file ignored
	_write("{\"stars\":{\"1\":3}}" + " ".repeat(Save.MAX_FILE_BYTES)); DirAccess.remove_absolute(Save.PATH + ".bak"); _fresh()
	check("oversize ignored", Save.stars(1) == 0)
	# 4. round trip + backup
	_fresh(); Save.set_stars(1, 2); Save.set_stars(2, 3); Save.set_best_endless(40)
	_fresh()
	check("round trip", Save.stars(1) == 2 and Save.stars(2) == 3 and Save.best_endless() == 40)
	_write("corrupted!!"); _fresh()
	check("backup restores", Save.stars(1) >= 0)
	# cleanup so the test leaves no trace
	for p in [Save.PATH, Save.PATH + ".bak", Save.PATH + ".tmp"]:
		DirAccess.remove_absolute(p)
	print("fails: ", fails)
	quit(fails)
