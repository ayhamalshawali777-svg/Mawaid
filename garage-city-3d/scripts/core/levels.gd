extends RefCounted
## Campaign (5 regions x 6 levels), Endless and Daily challenge definitions.
## Maps are generated from a fixed seed per level (see mapgen.gd); goals come from goals.gd (tuned with tools/tune.gd).

const Mapgen = preload("res://scripts/core/mapgen.gd")
const Goals = preload("res://scripts/core/goals.gd")
const D = preload("res://scripts/core/data.gd")

const PER_REGION := 6
const REGION_COUNT := 5
const LEVEL_COUNT := 30

const REGIONS := [
	{"key": "meadow", "theme": "meadow", "en": "Green Valley", "ar": "الوادي الأخضر",
		"en_d": "Learn the basics in a friendly suburb.", "ar_d": "تعلّم الأساسيات في ضاحية هادئة."},
	{"key": "river", "theme": "autumn", "en": "Riverside", "ar": "ضفاف النهر",
		"en_d": "Rivers split the city. Bridges and perk cards.", "ar_d": "أنهار تقسم المدينة. جسور وبطاقات مزايا."},
	{"key": "oldtown", "theme": "oldtown", "en": "Old Town", "ar": "المدينة القديمة",
		"en_d": "One-way streets, VIP guests and power cuts.", "ar_d": "شوارع باتجاه واحد وضيوف مهمون وانقطاع كهرباء."},
	{"key": "desert", "theme": "desert", "en": "Sunset Highway", "ar": "طريق الغروب",
		"en_d": "Combo jobs, festivals and a fast highway.", "ar_d": "مهام مزدوجة ومهرجانات وطريق سريع."},
	{"key": "snow", "theme": "snow", "en": "Frost Metro", "ar": "مترو الصقيع",
		"en_d": "Ice, storms and everything at once.", "ar_d": "جليد وعواصف وكل شيء معاً."},
]

# id -> [english name, arabic name, types, weather, water style, layout, extra flags]
const LV := {
	1: ["Quiet Suburb", "الضاحية الهادئة", [0], "clear", "none", "none", {}],
	2: ["Corner Shop", "متجر الزاوية", [0, 1], "clear", "none", "none", {}],
	3: ["Charging Point", "محطة الشحن", [0, 1, 2], "clear", "none", "none", {}],
	4: ["Round We Go", "حول الدوّار", [0, 1, 2], "rain", "none", "none", {"events": true}],
	5: ["Little Lake", "البحيرة الصغيرة", [0, 1, 2], "clear", "lake", "none", {"events": true}],
	6: ["Market Day", "يوم السوق", [0, 1, 2], "clear", "lakes", "none", {"events": true, "rush": true}],
	7: ["Two Banks", "ضفتان", [0, 1, 2, 4], "clear", "v", "none", {"perks": true}],
	8: ["Foggy Morning", "صباح ضبابي", [0, 1, 2, 4], "fog", "h", "none", {"perks": true, "events": true}],
	9: ["Slanting River", "النهر المائل", [0, 1, 2, 4], "rain", "diag", "none", {"perks": true, "events": true}],
	10: ["Body Works", "ورشة الهياكل", [0, 1, 2, 3, 4], "clear", "v", "none", {"perks": true, "events": true}],
	11: ["Twin Lakes", "البحيرتان", [0, 1, 2, 3, 4], "clear", "lakes", "none", {"perks": true, "events": true}],
	12: ["Flood Season", "موسم الفيضان", [0, 1, 2, 3, 4], "rain", "v", "none", {"perks": true, "events": true}],
	13: ["One-Way Street", "شارع باتجاه واحد", [0, 1, 2, 3], "clear", "none", "oldtown", {"perks": true, "events": true}],
	14: ["VIP Guests", "ضيوف مهمون", [0, 1, 2, 3], "clear", "none", "oldtown", {"perks": true, "events": true, "vip": 0.12}],
	15: ["Night Market", "سوق الليل", [0, 1, 2, 3, 4], "night", "lake", "oldtown", {"perks": true, "events": true, "vip": 0.12}],
	16: ["Blackout", "انقطاع الكهرباء", [0, 1, 2, 3, 4], "night", "none", "oldtown", {"perks": true, "events": true, "vip": 0.1, "power_cut": true}],
	17: ["Foggy Quarter", "الحي الضبابي", [0, 1, 2, 3, 4], "nightfog", "h", "oldtown", {"perks": true, "events": true, "vip": 0.12, "power_cut": true}],
	18: ["Old Town Rush", "ذروة المدينة القديمة", [0, 1, 2, 3, 4], "clear", "lake", "oldtown", {"perks": true, "events": true, "rush": true, "vip": 0.15, "power_cut": true}],
	19: ["Sunset Highway", "طريق الغروب", [0, 1, 2, 4], "clear", "none", "highway", {"perks": true, "events": true, "combo": 0.2}],
	20: ["Wash & Go", "اغسل وانطلق", [0, 1, 2, 3, 4], "clear", "none", "highway", {"perks": true, "events": true, "combo": 0.28}],
	21: ["Festival Road", "طريق المهرجان", [0, 1, 2, 3, 4], "clear", "lakes", "highway", {"perks": true, "events": true, "combo": 0.22, "festival": true, "rush": true}],
	22: ["Dust Storm", "عاصفة الغبار", [0, 1, 2, 3, 4], "sand", "none", "highway", {"perks": true, "events": true, "combo": 0.22, "power_cut": true, "vip": 0.1}],
	23: ["Bridge Highway", "الطريق الجسري", [0, 1, 2, 3, 4], "clear", "v", "highway", {"perks": true, "events": true, "combo": 0.25, "festival": true, "vip": 0.1}],
	24: ["Desert Rush", "ذروة الصحراء", [0, 1, 2, 3, 4, 5], "clear", "lake", "highway", {"perks": true, "events": true, "rush": true, "combo": 0.25, "festival": true, "power_cut": true}],
	25: ["Frost Valley", "وادي الصقيع", [0, 1, 2, 3, 4, 5], "snow", "none", "none", {"perks": true, "events": true, "combo": 0.2, "vip": 0.1}],
	26: ["Ice Roads", "طرق الجليد", [0, 1, 2, 3, 4, 5], "snow", "diag", "oldtown", {"perks": true, "events": true, "combo": 0.2, "vip": 0.12}],
	27: ["Metro Moat", "خندق المترو", [0, 1, 2, 3, 4, 5], "snow", "moat", "none", {"perks": true, "events": true, "combo": 0.22, "vip": 0.12, "power_cut": true}],
	28: ["Winter Festival", "مهرجان الشتاء", [0, 1, 2, 3, 4, 5], "snow", "lakes", "highway", {"perks": true, "events": true, "rush": true, "combo": 0.25, "festival": true, "vip": 0.12}],
	29: ["Storm Night", "ليلة العاصفة", [0, 1, 2, 3, 4, 5], "storm", "v", "oldtown", {"perks": true, "events": true, "combo": 0.22, "vip": 0.14, "power_cut": true}],
	30: ["Grand Finale", "الختام الكبير", [0, 1, 2, 3, 4, 5], "snow", "h", "highway", {"perks": true, "events": true, "rush": true, "combo": 0.28, "vip": 0.15, "festival": true, "power_cut": true}],
}


static func region_of(id: int) -> int:
	return clampi((id - 1) / PER_REGION, 0, REGION_COUNT - 1)


static func theme_of(id: int) -> String:
	if id <= 0:
		return "meadow" if id == 0 else "desert"
	return REGIONS[region_of(id)]["theme"]


static func tools_for(id: int, layout: String, extra: Dictionary) -> Array:
	var t: Array = ["road"]
	if id >= 8 or id <= 0 or layout == "highway":
		t.append("avenue")
	if id >= 2 or id <= 0:
		t.append("signal")
	if id >= 4 or id <= 0:
		t.append("round")
	if id >= 5 or id <= 0:
		t.append("bridge")
	if id >= 13 or id <= 0 or layout == "oldtown":
		t.append("oneway")
	t.append("erase")
	if id >= 2 or id <= 0:
		t.append("bay")
		t.append("turbo")
	return t


## Size of the town per stage in cells, centred in the world. The town starts small and grows with every
## stage (14x8 up to the full 36x18): every step adds a column or a row, every third stage both, so each new stage hands the player fresh ground to build on. Endless uses the full map.
## Around the town runs a free margin of D.MARGIN tiles: nothing ever appears there, but roads can be built on it.
const AREA_W := [14, 15, 15, 16, 16, 17, 19, 20, 21, 23, 23, 24, 25, 25, 26, 27, 27, 28, 29, 29, 30, 31, 31, 32, 33, 33, 34, 35, 35, 36]
const AREA_H := [8, 8, 9, 9, 10, 10, 10, 11, 11, 11, 12, 12, 12, 13, 13, 13, 14, 14, 14, 15, 15, 15, 16, 16, 16, 17, 17, 17, 18, 18]


static var test_full_area := false      # tools/*_test.gd drive the game with fixed screen coordinates


## The town of a stage [x, y, w, h]: the part of the map where buildings appear.
static func core_of(id: int) -> Array:
	if id < 1 or test_full_area:
		return [D.MARGIN, D.MARGIN, D.TOWN_COLS, D.TOWN_ROWS]
	var i := clampi(id, 1, LEVEL_COUNT) - 1
	var w: int = AREA_W[i]
	var h: int = AREA_H[i]
	return [(D.COLS - w) / 2, (D.ROWS - h) / 2, w, h]


## Everything the player can see and build on: the town plus the margin around it.
static func area_of(id: int) -> Array:
	var c := core_of(id)
	return [int(c[0]) - D.MARGIN, int(c[1]) - D.MARGIN, int(c[2]) + D.MARGIN * 2, int(c[3]) + D.MARGIN * 2]


## id: 1..30 campaign, 0 = endless, -1 = daily challenge.
## `level` is only used by the daily challenge: the campaign stage the player has reached (the challenge copies its difficulty).
static func get_level(id: int, seed_override: int = -1, level: int = 1) -> Dictionary:
	if id == 0:
		return _endless(seed_override)
	if id < 0:
		return _daily(seed_override, level)
	id = clampi(id, 1, LEVEL_COUNT)
	var key := id + (1000 if test_full_area else 0)
	if not _cache.has(key):                # building a map takes a moment: every stage is generated once per session
		_cache[key] = _campaign(id)
	return (_cache[key] as Dictionary).duplicate(true)


static var _cache := {}


static func _campaign(id: int) -> Dictionary:
	var row: Array = LV[id]
	var types: Array = row[2]
	var extra: Dictionary = row[6]
	var layout: String = row[5]
	var n_houses := mini(3 + id / 8, 6)
	var garage_types: Array = types.duplicate()
	if id >= 10:
		garage_types.append(types[0])
	if id >= 14:
		garage_types.append(types[1])
	if id >= 22:
		garage_types.append(types[mini(2, types.size() - 1)])
	var water: String = row[4]
	var map: Dictionary = Mapgen.generate(id * 7919 + 31, {
		"water": water, "layout": layout, "garages": garage_types, "houses": n_houses,
		"rocks": 4 + id / 5, "area": core_of(id),
	})
	var s := _base(id, types, row[3], extra, map)
	s["area"] = area_of(id)
	s["core"] = core_of(id)
	s["name_en"] = row[0]
	s["name_ar"] = row[1]
	s["layout"] = layout
	s["theme"] = theme_of(id)
	s["tools"] = _with_garage_tools(id, tools_for(id, layout, extra), types)
	s["duration"] = 240 + id * 8
	s["goal"] = int(Goals.G.get(id, 20 + id * 7))
	# harder than v1 everywhere: much faster early on, a gentler step in the stages that were already tough
	var old_spawn := clampf(22.0 - 0.18 * float(id - 1), 15.5, 22.0)
	s["spawn"] = old_spawn * lerpf(0.82, 0.95, float(id - 1) / 29.0)
	s["patience_k"] = lerpf(1.3, 1.4, float(id - 1) / 29.0)     # no pause button, so drivers wait longer
	s["money"] = int(lerpf(0.82, 1.0, float(id - 1) / 29.0) * float(120 + 55 * types.size() + 4 * id + (110 if water in ["v", "h", "diag", "moat"] else 0) + (40 if layout == "oldtown" else 0)))
	s["max_cars"] = mini(40 + id, 60)
	s["max_acc"] = 5 if id <= 12 else 4
	s["max_angry"] = 8 if id < 12 else (9 if id < 20 else 10)
	# 3 stars need quick service, but it must stay possible: stage 1 has one long route, so it gets the most time
	if id == 1:
		s["star_wait"] = 34.0
	elif id == 2:
		s["star_wait"] = 26.0
	else:
		s["star_wait"] = maxf(20.0 - 0.18 * float(id - 3), 14.0)
	# a small town means short trips: waits are shorter, so the 3-star limit is tighter there (full-size map = unchanged)
	var ar: Array = s["core"]
	var fill := clampf((float(int(ar[2]) * int(ar[3])) / float(D.TOWN_COLS * D.TOWN_ROWS) - 0.17) / 0.83, 0.0, 1.0)
	s["star_wait"] = float(s["star_wait"]) * lerpf(0.7, 1.0, fill)
	s["amb"] = id >= AMB_FROM
	s["fire"] = id >= FIRE_FROM
	s["services"] = _services(id)
	if id >= RUSH_FROM:                    # private cars and the siren cost a little time
		s["star_wait"] = float(s["star_wait"]) * 1.1
		s["patience_k"] = float(s["patience_k"]) * 1.07
	s["commute"] = 0.0 if id < RUSH_FROM else (1.5 if s["rush"] else 0.8)
	s["grow"] = {"first": int(38 - id * 0.3), "every": int(31 - id * 0.25)}
	# landmarks (special buildings with their own road requirement) appear only in advanced stages
	if id >= 12:
		s["landmarks"] = ["depot"]
	if id >= 17:
		s["landmarks"] = ["depot", "clinic"]
	s["lm_max"] = 2 if id < 22 else 3
	s["venue"] = id          # every stage opens its own featured building (see venues.gd)
	return s


const RADAR_FROM := 10             # first stage with speed cameras
const TRAM_FROM := 19              # first stage with trams
const AMB_FROM := 11               # first stage with a hospital and ambulance emergencies
const FIRE_FROM := 15              # first stage with a fire station and burning houses
const RUSH_FROM := 6               # first stage with a rush hour in the morning and in the evening


## The emergency buildings that stand in the town (see emergency.gd).
static func _services(id: int) -> Array:
	var out: Array = []
	if id >= AMB_FROM or id <= 0:
		out.append("hospital")
	if id >= FIRE_FROM or id <= 0:
		out.append("firestation")
	return out


## The garages of the stage behind the other tools, then the speed camera and the tram.
static func _with_garage_tools(id: int, tools: Array, types: Array) -> Array:
	var out := tools.duplicate()
	for t in types:
		out.append("g%d" % int(t))
	if id >= RADAR_FROM or id <= 0:
		out.append("radar")
	if id >= TRAM_FROM or id <= 0:
		out.append_array(["rail", "stop", "tram"])
	return out


static func _weights(types: Array) -> Dictionary:
	# fast cheap services are common, slow expensive ones rarer; emergency is rare
	var base := {0: 24, 1: 24, 2: 17, 3: 12, 4: 17, 5: 7}
	var w := {}
	for t in types:
		w[t] = base[t]
	return w


static func _base(id: int, types: Array, weather: String, extra: Dictionary, map: Dictionary) -> Dictionary:
	return {
		"id": id, "name": "", "tip": "", "weather": weather,
		"events": bool(extra.get("events", false)), "rush": bool(extra.get("rush", false)),
		"perks": bool(extra.get("perks", false)), "vip": float(extra.get("vip", 0.0)),
		"combo": float(extra.get("combo", 0.0)), "power_cut": bool(extra.get("power_cut", false)),
		"festival": bool(extra.get("festival", false)),
		"landmarks": [], "lm_max": 2,
		"types": types, "weights": _weights(types),
		"houses": map["houses"], "garages": map["garages"], "water": map["water"], "rocks": map["rocks"],
		"roads": map["roads"], "oneways": map["oneways"], "bridges": map["bridges"],
		"area": [0, 0, D.COLS, D.ROWS],
		"core": [D.MARGIN, D.MARGIN, D.TOWN_COLS, D.TOWN_ROWS],
	}


static func _endless(seed_override: int) -> Dictionary:
	var sd := seed_override if seed_override >= 0 else int(Time.get_ticks_usec() % 1000000)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var styles := ["none", "v", "h", "diag", "lake", "lakes", "moat"]
	var layouts := ["none", "none", "oldtown", "highway"]
	var water: String = styles[rng.randi() % styles.size()]
	var layout: String = layouts[rng.randi() % layouts.size()]
	var types := [0, 1, 2, 3, 4, 5]
	var map := Mapgen.generate(sd, {
		"water": water, "layout": layout, "garages": [0, 1, 2, 3, 4, 5, 0, 1], "houses": 5, "rocks": 6,
	})
	var extra := {"events": true, "rush": true, "perks": true, "vip": 0.1, "combo": 0.15, "power_cut": true, "festival": true}
	var weathers := ["clear", "clear", "rain", "fog", "night", "snow", "sand"]
	var s := _base(0, types, weathers[rng.randi() % weathers.size()], extra, map)
	s["theme"] = ["meadow", "autumn", "oldtown", "desert", "snow"][rng.randi() % 5]
	s["tools"] = _with_garage_tools(0, tools_for(0, layout, extra), types)
	s["duration"] = 0
	s["goal"] = 0
	s["targets"] = [30, 80, 160]
	s["spawn"] = 15.0
	s["money"] = 520
	s["max_cars"] = 60
	s["max_acc"] = 4
	s["max_angry"] = 8
	s["star_wait"] = 34.0
	s["grow"] = {"first": 40, "every": 28}
	s["landmarks"] = ["depot", "clinic"]
	s["lm_max"] = 3
	s["venue"] = 1 + int(rng.randi() % 30)
	s["amb"] = true
	s["fire"] = true
	s["services"] = _services(0)
	s["commute"] = 1.2
	s["seed"] = sd
	return s


static func daily_seed() -> int:
	var d := Time.get_date_dict_from_system()
	return int(d["year"]) * 10000 + int(d["month"]) * 100 + int(d["day"])


static func daily_key() -> String:
	return str(daily_seed())


## Today's special rule. Only rules that make sense at the player's level are offered (no storms or VIP guests on stage 1).
static func daily_modifier(sd: int, level: int = 30) -> String:
	var mods := ["rush", "poor"]
	if level >= 2:
		mods.append("combo")
	if level >= 6:
		mods.append("festival")
	if level >= 7:
		mods.append("vip")
	if level >= 10:
		mods.append("storm")
	return mods[sd % mods.size()]


static func daily_duration(level: int) -> int:
	return 240 + level * 8 + 60


## Cars to serve for one, two and three stars in the daily challenge, from the goal of the stage it copies.
static func daily_targets(level: int) -> Array:
	var goal: float = float(int(Goals.G.get(level, 20 + level * 7)))
	return [int(goal * 0.5), int(goal * 0.8), int(goal * 1.1)]


## Daily challenge: a fresh map every day, built with the difficulty, services, tools, map size and weather style of the
## campaign stage the player has reached (`level`), so a new player gets an easy one and a veteran gets a hard one.
static func _daily(seed_override: int, level: int) -> Dictionary:
	level = clampi(level, 1, LEVEL_COUNT)
	var sd := seed_override if seed_override >= 0 else daily_seed()
	var rng := RandomNumberGenerator.new()
	rng.seed = sd * 31 + 7
	var s := get_level(level)                       # the stage's own settings are the starting point
	var row: Array = LV[level]
	var types: Array = row[2]
	var layout: String = row[5]
	var water: String = row[4]
	var n_houses := mini(3 + level / 8, 6)
	var garage_types: Array = types.duplicate()
	if level >= 10:
		garage_types.append(types[0])
	if level >= 14:
		garage_types.append(types[1])
	if level >= 22:
		garage_types.append(types[mini(2, types.size() - 1)])
	var map := Mapgen.generate(sd * 53 + level, {
		"water": water, "layout": layout, "garages": garage_types, "houses": n_houses,
		"rocks": 4 + level / 5, "area": core_of(level),
	})
	for k in ["houses", "garages", "water", "rocks", "roads", "oneways", "bridges"]:
		s[k] = map[k]
	var mod := daily_modifier(sd, level)
	s["id"] = -1
	s["level"] = level
	s["theme"] = REGIONS[rng.randi() % (region_of(level) + 1)]["theme"]
	var weathers := ["clear", row[3]]
	s["weather"] = "storm" if mod == "storm" else weathers[rng.randi() % weathers.size()]
	s["duration"] = daily_duration(level)
	s["targets"] = daily_targets(level)
	s["goal"] = 0
	s["score_mode"] = true
	s["spawn"] = float(s["spawn"]) * (0.85 if mod == "rush" else 1.0)
	s["money"] = int(float(s["money"]) * (0.5 if mod == "poor" else 1.0))
	s["max_angry"] = int(s["max_angry"]) + 1
	s["rush"] = bool(s["rush"]) or mod == "rush"
	s["commute"] = 1.5 if s["rush"] else float(s["commute"])
	s["festival"] = bool(s["festival"]) or mod == "festival"
	s["vip"] = maxf(float(s["vip"]), 0.3 if mod == "vip" else 0.0)
	s["combo"] = maxf(float(s["combo"]), 0.35 if mod == "combo" else 0.0)
	s["events"] = bool(s["events"]) or level >= 4
	s["seed"] = sd
	s["venue"] = 1 + (sd + level) % 30
	s["modifier"] = mod
	return s
