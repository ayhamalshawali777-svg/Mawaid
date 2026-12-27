extends RefCounted
## The sticker album: things to reach over many stages. Every sticker pays coins once, some also bring a new paint
## (tram, cars or garages). Pure data and rules; the numbers they look at are kept in the save (save.gd, "stat").

const Lv = preload("res://scripts/core/levels.gd")

## id: [icon, sticker colour, what is counted, how much, coins, paint it brings ("" = none), stage from which it is no secret]
const LIST := {
	"first": ["flag", Color(0.36, 0.78, 0.45), "stages", 1, 30, "", 1],
	"stars30": ["star", Color(1.0, 0.74, 0.2), "stars", 30, 100, "car1", 1],
	"stars60": ["star", Color(0.98, 0.55, 0.2), "stars", 60, 200, "garage2", 1],
	"stars90": ["star", Color(0.92, 0.32, 0.4), "stars", 90, 500, "car4", 1],
	"cars100": ["car", Color(0.36, 0.64, 1.0), "served", 100, 40, "", 1],
	"cars1000": ["car", Color(0.3, 0.45, 0.9), "served", 1000, 120, "garage1", 1],
	"cars5000": ["car", Color(0.45, 0.32, 0.85), "served", 5000, 300, "car3", 1],
	"clean10": ["check", Color(0.25, 0.72, 0.62), "clean", 10, 120, "car2", 1],
	"bridges": ["bridge", Color(0.5, 0.62, 0.78), "bridges", 15, 80, "", 5],
	"perks": ["perk", Color(0.72, 0.48, 0.95), "perks", 25, 80, "", 7],
	"fines": ["radar", Color(0.95, 0.42, 0.3), "fines", 25, 100, "", 10],
	"rescue": ["ambulance", Color(0.93, 0.3, 0.32), "rescued", 10, 120, "garage3", 11],
	"vips": ["vip", Color(0.95, 0.72, 0.18), "vip", 40, 120, "", 14],
	"tram100": ["tram", Color(0.85, 0.28, 0.25), "riders", 100, 120, "tram2", 19],
	"tram500": ["tram", Color(0.2, 0.55, 0.75), "riders", 500, 250, "tram4", 19],
	"combos": ["combo", Color(0.4, 0.75, 0.5), "combo", 60, 120, "", 19],
	"chal10": ["bolt", Color(0.98, 0.62, 0.15), "chal", 10, 100, "tram1", 1],
	"chal30": ["bolt", Color(0.9, 0.38, 0.55), "chal", 30, 200, "tram3", 1],
	"chal60": ["bolt", Color(0.55, 0.3, 0.8), "chal", 60, 500, "garage4", 1],
	"daily7": ["moon", Color(0.32, 0.42, 0.72), "daily", 7, 150, "tram5", 1],
	"finale": ["party", Color(0.95, 0.4, 0.65), "stages", 30, 300, "garage5", 1],
	"endless": ["house", Color(0.3, 0.66, 0.86), "endless", 100, 200, "car5", 1],
	"tree": ["gear", Color(0.56, 0.6, 0.68), "skills", 100, 300, "", 1],
}
const ORDER := ["first", "stars30", "stars60", "stars90", "cars100", "cars1000", "cars5000", "clean10", "bridges", "perks", "fines", "rescue",
	"vips", "tram100", "tram500", "combos", "chal10", "chal30", "chal60", "daily7", "finale", "endless", "tree"]

## Paints: 0 is the one everybody has. Trams have pictures of their own (sprites.gd: paint_tram), cars get a stripe over the roof, garages bunting along the front.
const PAINT := {
	"tram": [Color(0.86, 0.17, 0.16), Color(0.12, 0.42, 0.85), Color(0.1, 0.58, 0.3), Color(0.94, 0.62, 0.05), Color(0.92, 0.3, 0.6), Color(0.48, 0.28, 0.78)],
	"car": [Color(1, 1, 1, 0), Color(1, 1, 1), Color(1.0, 0.8, 0.15), Color(0.12, 0.13, 0.18), Color(1.0, 0.35, 0.3), Color(0.35, 0.95, 0.95)],
	"garage": [Color(1, 1, 1, 0), Color(1.0, 0.78, 0.25), Color(0.4, 0.85, 1.0), Color(1.0, 0.42, 0.4), Color(0.62, 0.95, 0.5), Color(1.0, 0.55, 0.9)],
}


static func has(id: String) -> bool:
	return LIST.has(id)


static func goal(id: String) -> int:
	return int(LIST[id][3])


## The sticker that brings a paint ("" for the first one, which everybody has).
static func source(kind: String, n: int) -> String:
	for id in ORDER:
		if LIST[id][5] == "%s%d" % [kind, n]:
			return id
	return ""


## How far a sticker is, from the numbers in `v` (see save.gd: album_numbers).
static func have(id: String, v: Dictionary) -> int:
	return mini(int(v.get(LIST[id][2], 0)), goal(id))


static func reached(id: String, v: Dictionary) -> bool:
	return have(id, v) >= goal(id)
