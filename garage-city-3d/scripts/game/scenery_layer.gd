extends Node2D
## Buildings, street lamps and small props of one block of cells (trees are TreeLayer).
## Part of the static map: static_map.gd decides when it has to be drawn again.

const D = preload("res://scripts/core/data.gd")
const TramArt = preload("res://scripts/game/tram_art.gd")
const Art = preload("res://scripts/game/art.gd")
const LandmarkArt = preload("res://scripts/game/landmark_art.gd")
const VenueArt = preload("res://scripts/game/venue_art.gd")
const TreeLayer = preload("res://scripts/game/tree_layer.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const CELL := D.CELL
const COLS := D.COLS
const ROWS := D.ROWS


var sim
var theme := "meadow"
var part := Rect2i(0, 0, COLS, ROWS)
var build_ref = null
var lamps: PackedVector2Array = PackedVector2Array()      # glow points for the night pass
var lamp_bases: PackedVector2Array = PackedVector2Array()


func setup(s, build, cells: Rect2i) -> void:
	sim = s
	build_ref = build
	part = cells
	theme = str(s.st.get("theme", "meadow"))


func _draw() -> void:
	if sim == null:
		return
	var font: Font = Tr.font()
	for b in sim.buildings:
		if b.removed or not part.has_point(Vector2i(b.x, b.y)):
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
			_bays(b)
		_doors(b, D.TYPES[b.type]["color"] if b.kind == "garage" else Color(1, 1, 1, 0.9))
	_draw_nature()
	for lp in lamp_bases:
		Art.lamp(self, lp)
	for y in range(part.position.y, part.end.y):
		for x in range(part.position.x, part.end.x):
			var i: int = y * COLS + x
			if sim.stop[i] > 0:
				var side: int = TramArt.SIDE[sim.stop[i] - 1]
				# platforms side by side share one sign, at the last of them
				var nxt: int = sim.step_cell(i, 0 if side % 2 == 0 else 2)
				TramArt.shelter(self, Vector2i(x, y), side, nxt < 0 or sim.stop[nxt] != sim.stop[i])


## The empty working bays and the turbo signs of a garage (cars in them are drawn by the world view).
func _bays(b) -> void:
	var x0: float = b.x * CELL
	var y0: float = b.y * CELL
	for i in b.bays:
		var bx: float = x0 + 8 + i * 16.5
		Icons.rr(self, Rect2(bx - 1, y0 + 37, 16, 30), Color(0.55, 0.58, 0.65), 3)
		Icons.rr(self, Rect2(bx, y0 + 38, 14, 28), Color(0.07, 0.08, 0.12), 3)
		for k in 3:
			draw_line(Vector2(bx + 1, y0 + 42 + k * 7), Vector2(bx + 13, y0 + 42 + k * 7), Color(1, 1, 1, 0.07), 1.0)
	for k in b.turbo:
		Icons.draw(self, "turbo", Vector2(x0 + b.w * CELL - 11, y0 + 53 + k * 9), 4.5)


## A small driveway where a building touches a road it can use.
func _doors(b, col: Color) -> void:
	for dc in sim.doors_of(b):
		var p := Vector2i(dc % COLS, dc / COLS)
		for d in 4:
			var q := p - Vector2i(sim.DX[d], sim.DY[d])
			if q.x < b.x or q.x >= b.x + b.w or q.y < b.y or q.y >= b.y + b.h:
				continue
			var dv := Vector2(sim.DX[d], sim.DY[d])
			var pv := Vector2(-dv.y, dv.x)
			var c := (Vector2(q) + Vector2(0.5, 0.5)) * CELL + dv * (CELL * 0.5)
			var a := c - dv * 3.0 - pv * 6.0
			var e := c + dv * 7.5 + pv * 6.0
			draw_rect(Rect2(a, Vector2.ZERO).expand(e), Color(0.42, 0.43, 0.46))
			draw_rect(Rect2(a, Vector2.ZERO).expand(e).grow(-1.2), Color(0.34, 0.35, 0.38))
			var m := c + dv * 1.0
			draw_colored_polygon(PackedVector2Array([m + dv * 4.0, m - dv * 1.5 + pv * 4.0, m - dv * 1.5 - pv * 4.0]), col)


func _near_building(x: int, y: int) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var nx: int = x + dx
			var ny: int = y + dy
			if nx >= 0 and nx < COLS and ny >= 0 and ny < ROWS and sim.bld[ny * COLS + nx] >= 0:
				return true
	return false


func collect_lamps() -> void:
	lamp_bases.clear()
	lamps.clear()
	for y in range(part.position.y, mini(part.end.y, ROWS - 1)):
		for x in range(part.position.x, part.end.x):
			var i: int = y * COLS + x
			if sim.road[i] == 0 or sim.ctrl[i] != 0 or sim.terrain[i] != 0:
				continue
			if Art.hash2(x, y, 410) < 0.9:
				continue
			var below: int = i + COLS
			if sim.road[below] != 0 or sim.terrain[below] != 0 or sim.bld[below] >= 0 or sim.rail[below] != 0 or sim.rail[i] != 0 or sim.stop[below] != 0:
				continue
			if x > 0 and sim.road[i - 1] == 0 and x < COLS - 1 and sim.road[i + 1] == 0:
				continue
			var base := Vector2(x * CELL + CELL * 0.5 + 7.0, (y + 1) * CELL - 1.5)
			lamp_bases.append(base)
			lamps.append(Art.lamp_head(base))


func _draw_nature() -> void:
	for y in range(part.position.y, part.end.y):
		for x in range(part.position.x, part.end.x):
			var i: int = y * COLS + x
			if sim.terrain[i] != 0 or sim.road[i] != 0 or sim.bld[i] >= 0 or sim.rail[i] != 0 or sim.stop[i] != 0:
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
