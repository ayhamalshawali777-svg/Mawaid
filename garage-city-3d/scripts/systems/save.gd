extends RefCounted
## Persistent data: progress (stars, endless best) and user settings.

const Skills = preload("res://scripts/core/skills.gd")
const Lv = preload("res://scripts/core/levels.gd")
const Goals = preload("res://scripts/core/goals.gd")
const Ch = preload("res://scripts/core/challenges.gd")
const Ach = preload("res://scripts/core/achievements.gd")

const PATH := "user://garage_city_save.json"

const DEFAULT_SETTINGS := {
	"lang": "",            # "" = pick from device language on first run ("ar" or "en")
	"sfx_on": true,
	"sfx_vol": 0.8,
	"music_on": true,
	"music_vol": 0.5,
	"music_track": 0,
	"city_on": true,       # quiet city ambience (traffic, workshops, people) during a stage
	"city_vol": 0.5,
	"backup_email": "",    # optional address the player typed to e-mail a backup code to; stays on the device
	"finger_offset": true,
	"show_fps": false,
	"rays": true,        # ray-traced reflections (medium and high quality)
	"motion_blur": true,  # medium and high quality
	"fx": true,          # moving life: leaves, birds, smoke, rain
	"symbols": false,     # draw the service symbol on cars (helps colour-blind players)
	"vibrate": true,
	"quality": 1,         # 0 low, 1 medium, 2 high
	"auto_quality": true,  # the game may choose the quality itself until the player does
	"fullscreen": true,
	"text_size": 1,       # 0 normal, 1 large, 2 extra large
}

const MAX_FILE_BYTES := 64 * 1024      # a real save is < 2 KB; anything bigger is not ours
const MAX_STAGE := 120
const SETTING_RANGES := {              # numeric settings: [min, max]
	"sfx_vol": [0.0, 1.0], "music_vol": [0.0, 1.0], "city_vol": [0.0, 1.0], "music_track": [0, 2], "text_size": [0, 2], "quality": [0, 2],
}

const COIN_RATE := 2                   # 2 = coins are paid at Skills.RATE; older saves are topped up once when they are read
const STATS := ["served", "clean", "bridges", "perks", "fines", "rescued", "vip", "riders", "combo", "daily"]
const PAINTS := ["tram", "car", "garage"]

static var data := _blank()
static var _loaded := false


static func _blank() -> Dictionary:
	return {"stars": {}, "best_endless": 0, "settings": {}, "coins": 0, "skills": {}, "paid_stars": {}, "rate": COIN_RATE,
		"chal": {}, "stat": {}, "stickers": {}, "seen": {}, "paint": {}}


static func load_data() -> void:
	if _loaded:
		return
	_loaded = true
	var raw = _read_json(PATH)
	if raw == null:
		raw = _read_json(PATH + ".bak")      # previous good copy if the main file was damaged
	if raw != null:
		data = _sanitize(raw)
	else:
		data = _sanitize({})
	if data["settings"].get("lang", "") == "":
		var loc := OS.get_locale_language()
		data["settings"]["lang"] = "ar" if loc == "ar" else "en"


## Reads and parses a JSON dictionary; returns null for a missing, oversized or malformed file.
static func _read_json(path: String):
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > MAX_FILE_BYTES:
		return null
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK:
		return null
	return json.data if typeof(json.data) == TYPE_DICTIONARY else null


## Rebuilds the save from known keys only, forcing every value into a valid type and range,
## so a corrupted or hand-edited file can never crash the game or inject unexpected data.
static func _sanitize(raw: Dictionary) -> Dictionary:
	var out := _blank()
	if _is_num(raw.get("coins", 0)):
		out["coins"] = int(clampf(float(raw.get("coins", 0)), 0.0, 100000000.0))
	var sk = raw.get("skills", {})
	if typeof(sk) == TYPE_DICTIONARY:
		for k in sk:
			var kid := str(k)
			if Skills.has(kid) and _is_num(sk[k]):
				var lv: int = int(clampf(float(sk[k]), 0.0, float(Skills.max_level(kid))))
				if lv > 0:
					out["skills"][kid] = lv
	var st = raw.get("stars", {})
	if typeof(st) == TYPE_DICTIONARY:
		for k in st:
			var id := str(k)
			if id.is_valid_int() and int(id) >= 1 and int(id) <= MAX_STAGE and _is_num(st[k]):
				out["stars"][id] = int(clampf(float(st[k]), 0.0, 3.0))
	var pd = raw.get("paid_stars", null)
	if typeof(pd) == TYPE_DICTIONARY:
		for k in pd:
			var pid := str(k)
			if pid.is_valid_int() and int(pid) >= 1 and int(pid) <= MAX_STAGE and _is_num(pd[k]):
				out["paid_stars"][pid] = int(clampf(float(pd[k]), 0.0, 3.0))
	elif out["coins"] > 0 or not out["skills"].is_empty():
		out["paid_stars"] = out["stars"].duplicate()     # a save from before 1.8.2: its stars were paid when they were won
	if not _is_num(raw.get("rate", null)) or int(raw["rate"]) < COIN_RATE:
		for pid in out["paid_stars"]:                     # paid at the old rate: the difference comes on top
			var sid := int(pid)
			if sid <= Lv.LEVEL_COUNT:
				out["coins"] += Skills.back_pay({"id": sid, "duration": 240 + sid * 8, "goal": int(Goals.G.get(sid, 100))}, int(out["paid_stars"][pid]))
	var ch = raw.get("chal", {})
	if typeof(ch) == TYPE_DICTIONARY:
		for k in ch:
			var cid := str(k)
			if cid.is_valid_int() and Ch.OF.has(int(cid)) and _is_num(ch[k]):
				out["chal"][cid] = int(ch[k]) & 3
	var sn = raw.get("stat", {})
	if typeof(sn) == TYPE_DICTIONARY:
		for k in STATS:
			if _is_num(sn.get(k, null)):
				out["stat"][k] = int(clampf(float(sn[k]), 0.0, 100000000.0))
	for key in ["stickers", "seen"]:
		var d2 = raw.get(key, {})
		if typeof(d2) == TYPE_DICTIONARY and d2.size() <= 100:
			for k in d2:
				if typeof(d2[k]) == TYPE_BOOL and d2[k] and str(k).length() <= 16 and (key == "seen" or Ach.has(str(k))):
					out[key][str(k)] = true
	var pa = raw.get("paint", {})
	if typeof(pa) == TYPE_DICTIONARY:
		for k in PAINTS:
			if _is_num(pa.get(k, null)):
				var pn := int(clampf(float(pa[k]), 0.0, float(Ach.PAINT[k].size() - 1)))
				if pn > 0 and out["stickers"].has(Ach.source(k, pn)):
					out["paint"][k] = pn
	if _is_num(raw.get("best_endless", 0)):
		out["best_endless"] = int(clampf(float(raw.get("best_endless", 0)), 0.0, 100000000.0))
	var ss = raw.get("settings", {})
	if typeof(ss) == TYPE_DICTIONARY:
		for k in DEFAULT_SETTINGS:
			if not ss.has(k):
				continue
			var v = ss[k]
			var def = DEFAULT_SETTINGS[k]
			if typeof(def) == TYPE_BOOL and typeof(v) == TYPE_BOOL:
				out["settings"][k] = v
			elif k == "lang" and typeof(v) == TYPE_STRING and (v == "" or v == "ar" or v == "en"):
				out["settings"][k] = v
			elif k == "backup_email" and typeof(v) == TYPE_STRING and (v == "" or is_valid_email(v)):
				out["settings"][k] = v
			elif (typeof(def) == TYPE_INT or typeof(def) == TYPE_FLOAT) and _is_num(v):
				var r: Array = SETTING_RANGES.get(k, [0, 1])
				var n := clampf(float(v), float(r[0]), float(r[1]))
				out["settings"][k] = int(n) if typeof(def) == TYPE_INT else n
	var paid = raw.get("daily_paid", "")
	if typeof(paid) == TYPE_STRING and String(paid).length() <= 16:
		out["daily_paid"] = paid
		if _is_num(raw.get("daily_coins", null)):
			out["daily_coins"] = int(clampf(float(raw["daily_coins"]), 0.0, 100000.0))
	var d = raw.get("daily", null)
	if typeof(d) == TYPE_DICTIONARY and typeof(d.get("key", null)) == TYPE_STRING and _is_num(d.get("best", 0)):
		var key := String(d["key"])
		if key.length() <= 16:
			out["daily"] = {"key": key, "best": int(clampf(float(d["best"]), 0.0, 100000000.0))}
	return out


## Strict e-mail shape check (also guards the mailto: link built from it).
static func is_valid_email(s: String) -> bool:
	if s.length() > 120:
		return false
	var re := RegEx.new()
	re.compile("^[A-Za-z0-9._%+\\-]{1,64}@[A-Za-z0-9\\-]+(\\.[A-Za-z0-9\\-]+)*\\.[A-Za-z]{2,24}$")
	return re.search(s) != null


static func _is_num(v) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


## Writes to a temporary file first and swaps it in, so a crash mid-write cannot destroy the save.
static func save_data() -> void:
	var tmp := PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()
	var da := DirAccess.open("user://")
	if da == null:
		return
	if FileAccess.file_exists(PATH):
		da.copy(PATH, PATH + ".bak")
	da.rename(tmp, PATH)


# ---- settings ---------------------------------------------------------------
static func get_setting(key: String):
	load_data()
	if data["settings"].has(key):
		return data["settings"][key]
	if key == "finger_offset":
		return OS.has_feature("mobile")
	return DEFAULT_SETTINGS.get(key)


static func set_setting(key: String, value) -> void:
	load_data()
	if not DEFAULT_SETTINGS.has(key):
		return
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


## Endless City opens only after every campaign stage has been finished (at least one star each).
static func endless_unlocked() -> bool:
	for id in range(1, Lv.LEVEL_COUNT + 1):
		if stars(id) < 1:
			return false
	return true


## How many campaign stages have at least one star.
static func finished_stages() -> int:
	var n := 0
	for id in range(1, Lv.LEVEL_COUNT + 1):
		if stars(id) >= 1:
			n += 1
	return n


## The daily challenge is open from the start. Its prize depends on the stage it copies and on how well it went (skills.gd);
## it is paid once per calendar day, and a better run later the same day pays the difference.
static func daily_paid(key: String) -> bool:
	load_data()
	return str(data.get("daily_paid", "")) == key


## Coins today's challenge has paid so far.
static func daily_coins(key: String) -> int:
	return int(data.get("daily_coins", 10)) if daily_paid(key) else 0


## Pays today's daily prize (only what is more than was already paid today); returns the coins added.
static func claim_daily(key: String, prize: int) -> int:
	var add: int = maxi(0, prize - daily_coins(key))
	if add > 0:
		data["daily_coins"] = daily_coins(key) + add
		data["daily_paid"] = key
		add_coins(add)
	return add


static func daily_unlocked() -> bool:
	return true


## The stage the player is on (first one without a star, or the last): the daily challenge copies its difficulty.
static func daily_level() -> int:
	for id in range(1, Lv.LEVEL_COUNT + 1):
		if stars(id) < 1:
			return id
	return Lv.LEVEL_COUNT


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
	data["paid_stars"] = {}
	data["coins"] = 0
	data["skills"] = {}
	for k in ["chal", "stat", "stickers", "seen", "paint"]:
		data[k] = {}
	save_data()


# ---- coins and the skill tree ------------------------------------------------
static func coins() -> int:
	load_data()
	return int(data["coins"])


static func add_coins(n: int) -> void:
	load_data()
	data["coins"] = clampi(int(data["coins"]) + n, 0, 100000000)
	save_data()


## Stars of a campaign stage that have been paid. Not the same as stars(): those can come from a backup code, without coins.
static func paid_stars(id: int) -> int:
	load_data()
	return int(data.get("paid_stars", {}).get(str(id), 0))


## Pays a finished campaign stage (see Skills.stage_payout) and remembers its stars; returns the coins added.
static func claim_stage(id: int, result: Dictionary) -> int:
	var add: int = Skills.stage_payout(result, paid_stars(id))
	if add > 0:
		if not data.has("paid_stars"):
			data["paid_stars"] = {}
		data["paid_stars"][str(id)] = int(result["n"])
		add_coins(add)
	return add


## Pays `n` coins if the player has them. True = paid.
static func spend_coins(n: int) -> bool:
	load_data()
	if n < 0 or int(data["coins"]) < n:
		return false
	data["coins"] = int(data["coins"]) - n
	save_data()
	return true


static func skill_level(id: String) -> int:
	load_data()
	return int(data["skills"].get(id, 0))


## A copy of the bought levels {id: level} (what the stages read).
static func skill_levels() -> Dictionary:
	load_data()
	return (data["skills"] as Dictionary).duplicate()


## Buys the next level of a node. Returns "" or an error key (sk.err_*).
static func buy_skill(id: String) -> String:
	load_data()
	if not Skills.has(id):
		return "sk.err_locked"
	var cur: int = skill_level(id)
	if cur >= Skills.max_level(id):
		return "sk.err_max"
	if not Skills.unlocked(id, data["skills"]):
		return "sk.err_locked"
	if not spend_coins(Skills.cost(id, cur)):
		return "sk.err_coins"
	data["skills"][id] = cur + 1
	save_data()
	return ""


# ---- challenges, album, tutorials ----------------------------------------------
## Bit mask of the challenges of a stage that are done.
static func challenges(id: int) -> int:
	load_data()
	return int(data["chal"].get(str(id), 0))


static func challenges_done() -> int:
	load_data()
	var n := 0
	for k in data["chal"]:
		n += (int(data["chal"][k]) & 1) + (int(data["chal"][k]) >> 1 & 1)
	return n


## Pays the challenges in `mask` that were not done before; returns the coins added.
static func claim_challenges(id: int, mask: int) -> int:
	var fresh: int = mask & ~challenges(id)
	if fresh == 0:
		return 0
	data["chal"][str(id)] = challenges(id) | fresh
	var add: int = Ch.reward(id) * ((fresh & 1) + (fresh >> 1 & 1))
	add_coins(add)
	return add


## Adds a finished stage to the numbers the album counts.
static func count_up(add: Dictionary) -> void:
	load_data()
	for k in add:
		if STATS.has(k) and int(add[k]) > 0:
			data["stat"][k] = mini(int(data["stat"].get(k, 0)) + int(add[k]), 100000000)
	save_data()


## Everything the stickers look at.
static func album_numbers() -> Dictionary:
	load_data()
	var v: Dictionary = data["stat"].duplicate()
	v["stages"] = finished_stages()
	v["stars"] = total_stars()
	v["chal"] = challenges_done()
	v["endless"] = best_endless()
	var p := Skills.progress(data["skills"])
	v["skills"] = int(100.0 * float(p.x) / float(p.y))
	return v


static func sticker(id: String) -> bool:
	load_data()
	return data["stickers"].has(id)


static func stickers() -> int:
	load_data()
	return data["stickers"].size()


## Sticks in every sticker that has been reached since the last time, pays its coins and returns the new ones.
static func claim_stickers() -> Array:
	var v := album_numbers()
	var fresh: Array = []
	var pay := 0
	for id in Ach.ORDER:
		if not sticker(id) and Ach.reached(id, v):
			data["stickers"][id] = true
			fresh.append(id)
			pay += int(Ach.LIST[id][4])
	if not fresh.is_empty():
		add_coins(pay)
	return fresh


## The chosen paint of "tram", "car" or "garage" (0 = the usual one).
static func paint(kind: String) -> int:
	load_data()
	return int(data["paint"].get(kind, 0))


static func paint_open(kind: String, n: int) -> bool:
	return n == 0 or sticker(Ach.source(kind, n))


static func set_paint(kind: String, n: int) -> void:
	if PAINTS.has(kind) and n >= 0 and n < Ach.PAINT[kind].size() and paint_open(kind, n):
		data["paint"][kind] = n
		save_data()


## Has this lesson been shown?
static func seen(topic: String) -> bool:
	load_data()
	return data["seen"].has(topic)


static func set_seen(topic: String) -> void:
	if not seen(topic):
		data["seen"][topic] = true
		save_data()


## The furthest stage the player may enter: what appears later is not explained yet in the help.
static func reached() -> int:
	return daily_level()
