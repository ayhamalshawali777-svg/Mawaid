extends Node2D
## Trees and shrubs as individual cached nodes so they can sway in the wind.
## Every plant draws itself once (Godot keeps the draw commands); each frame we only change its skew,
## which bends the crown sideways around the foot of the trunk. Cheap enough for phones.

const D = preload("res://scripts/core/data.gd")
const Art = preload("res://scripts/game/art.gd")
const Save = preload("res://scripts/systems/save.gd")
const CELL := D.CELL
const COLS := D.COLS
const ROWS := D.ROWS

const DENSITY := {"meadow": 0.88, "autumn": 0.86, "oldtown": 0.93, "desert": 0.95, "snow": 0.87}
## How much each kind bends in the wind (1 = a normal broadleaf tree).
const FLEX := {"broad": 1.0, "blossom": 1.0, "birch": 1.35, "conifer": 0.55, "palm": 1.6, "shrub": 0.5, "bush": 0.45, "bare": 0.9, "cactus": 0.0}
const WIND := {"storm": 2.1, "rain": 1.25, "sand": 1.7, "snow": 0.8, "fog": 0.55, "nightfog": 0.5, "night": 0.9}

var sim
var theme := "meadow"
var build_ref = null
var wind_mul := 1.0
var _nodes := {}          # cell index -> PlantNode
var _ver := -1
var _cver := -1


class PlantNode extends Node2D:
	var rad := 12.0
	var seed_f := 0.5
	var theme := "meadow"
	var kind := "broad"
	var flex := 1.0
	var phase := 0.0

	func _draw() -> void:
		Art.tree(self, Vector2.ZERO, rad, seed_f, theme, kind)


## The plant that grows in cell (x, y), or an empty dictionary. Shared with the scenery layer so props avoid trees.
static func spot(sim_ref, theme_name: String, build, x: int, y: int) -> Dictionary:
	var i: int = y * COLS + x
	if sim_ref.terrain[i] != 0 or sim_ref.road[i] != 0 or sim_ref.bld[i] >= 0:
		return {}
	if y <= sim_ref.area.position.y:       # crowns would poke out over the edge of the town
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


func setup(s) -> void:
	sim = s
	theme = str(s.st.get("theme", "meadow"))
	wind_mul = float(WIND.get(str(s.st.get("weather", "clear")), 1.0))
	y_sort_enabled = true


func _sync() -> void:
	var want := {}
	for y in ROWS:
		for x in COLS:
			var sp := spot(sim, theme, build_ref, x, y)
			if not sp.is_empty():
				want[y * COLS + x] = sp
	for i in _nodes.keys():
		if not want.has(i):
			_nodes[i].queue_free()
			_nodes.erase(i)
	for i in want.keys():
		if _nodes.has(i):
			continue
		var sp: Dictionary = want[i]
		var n := PlantNode.new()
		n.position = sp["pos"]
		n.rad = sp["rad"]
		n.seed_f = sp["seed"]
		n.theme = theme
		n.kind = Art.tree_kind(theme, n.seed_f)
		n.flex = float(FLEX.get(n.kind, 1.0))
		n.phase = Art.hash2(i % COLS, i / COLS, 120) * TAU
		add_child(n)
		_nodes[i] = n


func _process(_delta: float) -> void:
	if sim == null:
		return
	var cv: int = build_ref.clear_ver if build_ref != null else 0
	if sim.net_ver != _ver or cv != _cver:
		_ver = sim.net_ver
		_cver = cv
		_sync()
	var calm: bool = not bool(Save.get_setting("fx"))
	var t: float = Time.get_ticks_msec() / 1000.0
	# slow gusts that build up and die down
	var gust: float = (0.55 + 0.45 * sin(t * 0.23 + 1.3)) * (0.75 + 0.25 * sin(t * 0.071))
	for n in _nodes.values():
		if calm or n.flex <= 0.0:
			n.skew = 0.0
			continue
		var p: Vector2 = n.position
		# a travelling wave across the map, plus a quick flutter
		var wave: float = sin(t * 1.55 - p.x * 0.012 + p.y * 0.005) * 0.65 + sin(t * 0.7 + p.x * 0.004) * 0.35
		var flutter: float = sin(t * 5.1 + n.phase) * 0.14
		n.skew = (wave + flutter) * gust * 0.13 * n.flex * wind_mul + 0.012 * wind_mul * n.flex
