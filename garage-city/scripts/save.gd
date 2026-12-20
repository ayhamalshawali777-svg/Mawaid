extends RefCounted
## Tiny persistent save: stars per stage, endless best score, sound toggle.

const PATH := "user://garage_city_save.json"
static var data := {"stars": {}, "best_endless": 0, "mute": false, "seen_help": false}
static var _loaded := false


static func load_data() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		for k in parsed:
			data[k] = parsed[k]


static func save_data() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))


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
	if id == 0:
		return stars(3) > 0
	return stars(id - 1) > 0


static func endless_unlocked() -> bool:
	return stars(3) > 0


static func best_endless() -> int:
	load_data()
	return int(data["best_endless"])


static func set_best_endless(n: int) -> void:
	load_data()
	if n > best_endless():
		data["best_endless"] = n
		save_data()


static func muted() -> bool:
	load_data()
	return bool(data["mute"])


static func set_muted(m: bool) -> void:
	load_data()
	data["mute"] = m
	save_data()
