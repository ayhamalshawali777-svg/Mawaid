extends RefCounted
## The pages of "How to play" and the short lessons are the same thing: each page explains one part of the game and belongs to the
## stage in which that part first appears. Until the player gets there the page stays locked, so nothing is given away; when the
## stage is opened for the first time its pages are shown once before the clock starts.

const Save = preload("res://scripts/systems/save.gd")

## [id (texts help.<id>.t / .b, picture _<id> in help_art.gd), stage from which it is open, icon]
const PAGES := [
	["look", 1, "zoom_in"], ["p1", 1, "car"], ["p2", 1, "road"], ["p3", 1, "erase"], ["p4", 1, "angry"], ["p7", 1, "star"],
	["junction", 2, "signal"], ["p6", 2, "bay"], ["chal", 3, "album"], ["heat", 3, "heat"], ["round", 4, "round"], ["bridge", 5, "bridge"],
	["rush", 6, "clock"], ["perk", 7, "perk"], ["avenue", 8, "avenue"], ["radar", 10, "radar"], ["hosp", 11, "ambulance"], ["depot", 12, "garage"],
	["oneway", 13, "oneway"], ["vip", 14, "vip"], ["fire", 15, "firetruck"], ["power", 16, "bolt"], ["clinic", 17, "house"], ["tram", 19, "tram"], ["combo", 19, "combo"],
	["festival", 21, "party"], ["er", 24, "t5"],
]
## Shown before stage 1; the other first pages are for looking up.
const FIRST := ["look", "p1", "p2"]
## Added later: everybody gets these, also somebody who is far ahead already.
const NEW := ["chal", "heat", "rush", "hosp", "fire"]
const MOST := 3                    # lessons before one stage


static func from(id: String) -> int:
	for p in PAGES:
		if p[0] == id:
			return p[1]
	return 1


static func open(id: String) -> bool:
	return Save.reached() >= from(id)


## The lessons to show before this stage starts.
static func due(stage: int) -> Array:
	if not Save.seen("start"):
		Save.set_seen("start")
		for p in PAGES:                 # an older save: what was played already needs no lesson
			if int(p[1]) < Save.reached() and not NEW.has(p[0]):
				Save.set_seen(p[0])
	var level: int = stage if stage > 0 else Save.reached()
	var out: Array = []
	for p in PAGES:
		if int(p[1]) <= level and not Save.seen(p[0]) and (int(p[1]) > 1 or FIRST.has(p[0])) and out.size() < MOST:
			out.append(p[0])
	return out
