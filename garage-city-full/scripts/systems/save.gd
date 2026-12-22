extends RefCounted
## Persistent data: progress (stars, endless best) and user settings.

const PATH := "user://garage_city_save.json"

const DEFAULT_SETTINGS := {
	"lang": "",            # "" = pick from device language on first run ("ar" or "en")
	"sfx_on": true,
	"sfx_vol": 0.8,
	"music_on": true,
	"music_vol": 0.5,
	"music_track": 0,
	"finger_offset": true,
	"show_fps": false,
	"fx": false,         # cinematic look is opt-in (lighting, moving water and trees)
	"symbols": false,     # draw the service symbol on cars (helps colour-blind players)
	"vibrate": true,
	"text_size": 1,       # 0 normal, 1 large, 2 extra large
}

static var data := {"stars": {}, "best_endless": 0, "settings": {}}
static var _loaded := false


static func load_data() -> void:
	if _loaded:
		return
	_loaded = true
	if FileAccess.file_exists(PATH):
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY:
				for k in parsed:
					data[k] = parsed[k]
	if typeof(data["settings"]) != TYPE_DICTIONARY:
		data["settings"] = {}
	if data["settings"].get("lang", "") == "":
		var loc := OS.get_locale_language()
		data["settings"]["lang"] = "ar" if loc == "ar" else "en"


static func save_data() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))


# ---- settings ---------------------------------------------------------------
static func get_setting(key: String):
	load_data()
	if data["settings"].has(key):
		return data["settings"][key]
	if key == "finger_offset":
		return OS.has_feature("mobile")
	return DEFAULT_SETTINGS[key]


static func set_setting(key: String, value) -> void:
	load_data()
	data["settings"][key] = value
	save_data()


# ---- progress ---------------------------------------------------------------
static func stars(id: int) -> int:
	load_data()
	return int(data["stars"].get(str(id), 0))


static func set_stars(id: int, n: int) -> void:
	load_data()
	if n > stars(id):
		data["stars"][str(id)] = n
		save_data()


static func unlocked(id: int) -> bool:
	load_data()
	if id <= 1:
		return true
	return stars(id - 1) > 0


static func endless_unlocked() -> bool:
	return stars(6) > 0


static func daily_unlocked() -> bool:
	return stars(3) > 0


static func total_stars() -> int:
	load_data()
	var n := 0
	for k in data["stars"]:
		n += int(data["stars"][k])
	return n


static func region_stars(r: int) -> int:
	var n := 0
	for k in 6:
		n += stars(r * 6 + k + 1)
	return n


static func best_daily(key: String) -> int:
	load_data()
	var d = data.get("daily", {})
	if typeof(d) == TYPE_DICTIONARY and d.get("key", "") == key:
		return int(d.get("best", 0))
	return 0


static func set_best_daily(key: String, n: int) -> void:
	if n > best_daily(key):
		data["daily"] = {"key": key, "best": n}
		save_data()


static func best_endless() -> int:
	load_data()
	return int(data["best_endless"])


static func set_best_endless(n: int) -> void:
	load_data()
	if n > best_endless():
		data["best_endless"] = n
		save_data()


static func reset_progress() -> void:
	load_data()
	data["stars"] = {}
	data["best_endless"] = 0
	save_data()
