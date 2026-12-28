extends RefCounted
## Where the trees of a town stand. The rules (what has to be cleared, what costs a fee) and the 3D plants use the same places.

const Art = preload("res://scripts/game/art.gd")
const D = preload("res://scripts/core/data.gd")
const CELL := D.CELL
const COLS := D.COLS
const ROWS := D.ROWS
const DENSITY := {"meadow": 0.88, "autumn": 0.86, "oldtown": 0.93, "desert": 0.95, "snow": 0.87}


## The plant that grows in cell (x, y), or an empty dictionary. 
static func spot(sim_ref, theme_name: String, build, x: int, y: int) -> Dictionary:
	var i: int = y * COLS + x
	if sim_ref.terrain[i] != 0 or sim_ref.road[i] != 0 or sim_ref.bld[i] >= 0 or sim_ref.rail[i] != 0 or sim_ref.stop[i] != 0:
		return {}
	if y <= sim_ref.area.position.y:       # crowns would poke out over the edge of the town
		return {}
	if y > 0 and (sim_ref.rail[i - COLS] != 0 or sim_ref.stop[i - COLS] != 0):       # the crown would hang over the track
		return {}
	if build != null and build.is_cleared(x, y):
		return {}
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var nx: int = x + dx
			var ny: int = y + dy
			if nx >= 0 and nx < COLS and ny >= 0 and ny < ROWS and sim_ref.bld[ny * COLS + nx] >= 0:
				return {}
	var dens: float = DENSITY.get(theme_name, 0.88)
	var patch: float = 0.5 + 0.5 * sin(float(x) * 0.37 + 1.3) * cos(float(y) * 0.52 + 0.4)
	if Art.hash2(x, y, 99) < dens - patch * 0.1:
		return {}
	var jx: float = (Art.hash2(x, y, 97) - 0.5) * 8.0
	var jy: float = (Art.hash2(x, y, 96) - 0.5) * 4.0
	return {
		"pos": Vector2(x * CELL + CELL * 0.5 + jx, y * CELL + CELL * 0.84 + jy),
		"rad": 11.5 + Art.hash2(x, y, 98) * 4.5,
		"seed": Art.hash2(x, y, 95),
	}
