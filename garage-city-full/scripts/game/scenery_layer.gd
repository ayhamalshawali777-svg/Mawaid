extends Node2D
## Cached scenery: house and garage art plus trees / shrubs / cacti for the region theme.
## Redrawn only when the road network or the buildings change (sim.net_ver).

const D = preload("res://scripts/core/data.gd")
const Art = preload("res://scripts/game/art.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const CELL := D.CELL
const COLS := D.COLS
const ROWS := D.ROWS

const DENSITY := {"meadow": 0.88, "autumn": 0.86, "oldtown": 0.93, "desert": 0.95, "snow": 0.87}

var sim
var theme := "meadow"
var _ver := -1


func setup(s) -> void:
	sim = s
	theme = str(s.st.get("theme", "meadow"))


func _process(_delta: float) -> void:
	if sim != null and sim.net_ver != _ver:
		_ver = sim.net_ver
		queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	var font: Font = Tr.font()
	for b in sim.buildings:
		if b.removed:
			continue
		if b.kind == "house":
			Art.house(self, b.x * CELL, b.y * CELL, CELL, (b.x * 7 + b.y * 13) % 5, false, theme)
		else:
			Art.garage(self, b.x * CELL, b.y * CELL, b.w * CELL, D.TYPES[b.type]["color"], b.type, font, theme)
	_draw_trees()


func _draw_trees() -> void:
	var dens: float = DENSITY.get(theme, 0.88)
	for y in ROWS:
		for x in COLS:
			var i: int = y * COLS + x
			if sim.terrain[i] != 0 or sim.road[i] != 0 or sim.bld[i] >= 0:
				continue
			# forests: a slow wave raises the density in patches
			var patch: float = 0.5 + 0.5 * sin(float(x) * 0.37 + 1.3) * cos(float(y) * 0.52 + 0.4)
			var n := Art.hash2(x, y, 99)
			if n < dens - patch * 0.1:
				continue
			var near := false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var nx: int = x + dx
					var ny: int = y + dy
					if nx >= 0 and nx < COLS and ny >= 0 and ny < ROWS and sim.bld[ny * COLS + nx] >= 0:
						near = true
			if near:
				continue
			var rad := 11.5 + Art.hash2(x, y, 98) * 4.5
			var c := Vector2(x * CELL + CELL * 0.5 + (Art.hash2(x, y, 97) - 0.5) * 8.0, y * CELL + CELL * 0.84 + (Art.hash2(x, y, 96) - 0.5) * 4.0)
			Art.tree(self, c, rad, Art.hash2(x, y, 95), theme)
