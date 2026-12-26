extends Node2D
## Cached scenery: house and garage art plus trees / shrubs / cacti for the region theme.
## Redrawn only when the road network or the buildings change (sim.net_ver).

const D = preload("res://scripts/core/data.gd")
const Art = preload("res://scripts/game/art.gd")
const LandmarkArt = preload("res://scripts/game/landmark_art.gd")
const VenueArt = preload("res://scripts/game/venue_art.gd")
const TreeLayer = preload("res://scripts/game/tree_layer.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const CELL := D.CELL
const COLS := D.COLS
const ROWS := D.ROWS

const DENSITY := {"meadow": 0.88, "autumn": 0.86, "oldtown": 0.93, "desert": 0.95, "snow": 0.87}

var sim
var theme := "meadow"
var _ver := -1
var _cver := -1
var build_ref = null
var lamps: PackedVector2Array = PackedVector2Array()      # glow points for the night pass
var lamp_bases: PackedVector2Array = PackedVector2Array()


func setup(s) -> void:
	sim = s
	theme = str(s.st.get("theme", "meadow"))


func _process(_delta: float) -> void:
	if sim == null:
		return
	var cv: int = build_ref.clear_ver if build_ref != null else 0
	if sim.net_ver != _ver or cv != _cver:
		_ver = sim.net_ver
		_cver = cv
		queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	var font: Font = Tr.font()
	lamps.clear()
	for b in sim.buildings:
		if b.removed:
			continue
		if b.kind == "house" and b.build_t > 0.0:
			continue          # still a building site (drawn live by the world view)
		if b.kind == "house":
			var sd: int = (b.x * 7 + b.y * 13) % 5 + 5 * int(Art.hash2(b.x, b.y, 301) * 8.0) + 40 * int(Art.hash2(b.x, b.y, 302) * 6.0)
			Art.house(self, b.x * CELL, b.y * CELL, CELL, sd, false, theme)
		elif b.kind == "landmark" and b.lm == "venue":
			VenueArt.draw(self, b.vid, b.x * CELL, b.y * CELL, b.w * CELL, theme)
		elif b.kind == "landmark":
			LandmarkArt.draw(self, b.lm, b.x * CELL, b.y * CELL, b.w * CELL, theme, b.unlocked)
		else:
			Art.garage(self, b.x * CELL, b.y * CELL, b.w * CELL, D.TYPES[b.type]["color"], b.type, font, theme)
	_collect_lamps()
	_draw_nature()
	for lp in lamp_bases:
		Art.lamp(self, lp)


func _near_building(x: int, y: int) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var nx: int = x + dx
			var ny: int = y + dy
			if nx >= 0 and nx < COLS and ny >= 0 and ny < ROWS and sim.bld[ny * COLS + nx] >= 0:
				return true
	return false


func _collect_lamps() -> void:
	lamp_bases.clear()
	lamps.clear()
	for y in range(0, ROWS - 1):
		for x in COLS:
			var i: int = y * COLS + x
			if sim.road[i] == 0 or sim.ctrl[i] != 0 or sim.terrain[i] != 0:
				continue
			if Art.hash2(x, y, 410) < 0.9:
				continue
			var below: int = i + COLS
			if sim.road[below] != 0 or sim.terrain[below] != 0 or sim.bld[below] >= 0:
				continue
			if x > 0 and sim.road[i - 1] == 0 and x < COLS - 1 and sim.road[i + 1] == 0:
				continue
			var base := Vector2(x * CELL + CELL * 0.5 + 7.0, (y + 1) * CELL - 1.5)
			lamp_bases.append(base)
			lamps.append(Art.lamp_head(base))


func _draw_nature() -> void:
	for y in ROWS:
		for x in COLS:
			var i: int = y * COLS + x
			if sim.terrain[i] != 0 or sim.road[i] != 0 or sim.bld[i] >= 0:
				continue
			if build_ref != null and build_ref.is_cleared(x, y):
				continue
			if _near_building(x, y):
				continue
			# trees are separate swaying nodes (TreeLayer); the cell is theirs
			if not TreeLayer.spot(sim, theme, build_ref, x, y).is_empty():
				continue
			var jx: float = (Art.hash2(x, y, 97) - 0.5) * 8.0
			# small props in some of the empty cells
			var h: float = Art.hash2(x, y, 150)
			var b := Vector2(x * CELL + CELL * 0.5 + jx, y * CELL + CELL * 0.78)
			var sdp: int = int(Art.hash2(x, y, 151) * 1000.0)
			if h < 0.03:
				if theme == "snow":
					Art.snowman(self, b)
				elif theme == "desert":
					Art.flower_patch(self, b, sdp, theme)
				else:
					Art.stump(self, b, sdp)
			elif h < 0.05:
				if theme == "desert":
					pass
				else:
					Art.log_pile(self, b)
			elif h < 0.095 and theme != "snow":
				Art.flower_patch(self, b, sdp, theme)
			elif h < 0.115 and theme == "autumn":
				Art.haystack(self, b)
			elif h < 0.115 and theme == "oldtown":
				Art.bench(self, b)
