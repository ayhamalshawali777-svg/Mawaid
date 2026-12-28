extends Node3D
## Trees, bushes, flowers, rocks: those of the town (they make room for whatever is built) and the woods around it.

const W3 = preload("res://scripts/world3d/w3.gd")
const Models = preload("res://scripts/world3d/models.gd")
const Mats = preload("res://scripts/world3d/mats.gd")
const Art = preload("res://scripts/game/art.gd")
const TreeLayer = preload("res://scripts/game/tree_layer.gd")
const Save = preload("res://scripts/systems/save.gd")
const CELL := W3.CELL

const KINDS := {
	"broad": {"meadow": ["broad_0", "broad_1", "broad_2"], "autumn": ["autumn_0", "autumn_1", "autumn_2"], "oldtown": ["broad_1", "broad_2", "olive_0"], "snow": ["bare_0", "bare_1"], "desert": ["olive_0", "olive_1"]},
	"blossom": {"": ["blossom_0", "blossom_1"]}, "birch": {"": ["birch_0"], "autumn": ["birch_1"], "snow": ["bare_0"]}, "conifer": {"": ["conifer_0", "conifer_1", "conifer_2"]},
	"palm": {"": ["palm_0", "palm_1"]}, "bare": {"": ["bare_0", "bare_1"]}, "cactus": {"": ["cactus_0", "cactus_1"]},
	"shrub": {"": ["shrub_0"], "desert": ["shrub_1", "olive_1"], "autumn": ["shrub_2"]}, "bush": {"": ["bush_0", "bush_1"], "autumn": ["shrub_2", "bush_1"], "snow": ["shrub_0"]}}
const GRASS := {"meadow": ["grass_green", "flower_white", "flower_red", "flower_blue"], "autumn": ["grass_gold", "mushroom", "grass_gold", "flower_red"], "oldtown": ["grass_green", "flower_red", "flower_white", "grass_green"], "desert": ["grass_dry", "grass_dry", "grass_dry", "grass_dry"], "snow": ["grass_frost", "grass_frost", "grass_frost", "grass_frost"]}
const WOODS := {"meadow": ["broad", "broad", "conifer", "birch"], "autumn": ["broad", "broad", "broad", "conifer", "birch"], "oldtown": ["broad", "conifer", "broad", "birch"], "desert": ["palm", "cactus", "shrub", "cactus"], "snow": ["conifer", "conifer", "conifer", "bare"]}

var sim
var theme := "meadow"
var build_ref = null
var ground
var _ver := -1
var _cver := -1
var _town: Array = []
var _key := 0
var _grass: Array = []


func setup(s, theme_name: String, build, land) -> void:
	sim = s
	theme = theme_name
	build_ref = build
	ground = land
	_woods()


static func pick(kind: String, theme_name: String, f: float) -> String:
	var k: Dictionary = KINDS[kind]
	var list: Array = k.get(theme_name, k.get("", k.values()[0]))
	return list[clampi(int(f * list.size()), 0, list.size() - 1)]


func update() -> void:
	var cv: int = build_ref.clear_ver * 100 + build_ref.site_cells.size() if build_ref != null else 0
	if sim.net_ver == _ver and cv == _cver:
		return
	_ver = sim.net_ver
	_cver = cv
	_town_plants()


func _town_plants() -> void:
	var lists := {}
	var full: bool = int(Save.get_setting("quality")) >= 1
	for y in W3.ROWS:
		for x in W3.COLS:
			var i := y * W3.COLS + x
			if sim.terrain[i] == 2:
				_rocks(lists, x, y)
				continue
			if sim.terrain[i] == 1 and full:
				_reeds(lists, x, y)
			if sim.terrain[i] != 0 or sim.road[i] != 0 or sim.bld[i] >= 0 or sim.rail[i] != 0 or sim.stop[i] != 0 or (build_ref != null and (build_ref.is_cleared(x, y) or build_ref.site_cells.has(i))):
				continue
			var sp: Dictionary = TreeLayer.spot(sim, theme, build_ref, x, y)
			if not sp.is_empty():
				var f: float = sp["seed"]
				var kind: String = Art.tree_kind(theme, f)
				var at: Vector3 = W3.p(sp["pos"]) - Vector3(0, 0, 1.2)
				var sc: float = float(sp["rad"]) / 14.0 * (0.95 + 0.25 * Art.hash2(x, y, 121))
				_put(lists, pick(kind, theme, Art.hash2(x, y, 122)), at, f * TAU * 7.0, sc)
				if full:
					for k in 3:
						_put(lists, GRASS[theme][0], at + Vector3(cos(k * 2.1 + f * 9.0), 0, sin(k * 2.1 + f * 9.0)) * (0.6 + 0.3 * k), k, 0.9)
			if full:
				for k in 5:
					var a := Art.hash2(x, y, 130 + k)
					var b := Art.hash2(x, y, 140 + k)
					if Art.hash2(x, y, 150 + k) > (0.55 if theme != "desert" else 0.25):
						continue
					var g: String = GRASS[theme][0 if k < 3 else 1 + int(a * 3.0) % 3]
					_put(lists, g, W3.cell(i) + Vector3((a - 0.5) * 7.6, 0, (b - 0.5) * 7.6), a * TAU, 0.7 + b * 0.6)
	var key := hash(lists)
	if key == _key:
		return
	_key = key
	for n in _town:
		n.queue_free()
	_town.clear()
	for n in lists:
		var small: bool = String(n).begins_with("grass") or String(n).begins_with("flower")
		var mi := Models.many(n, lists[n], not small)
		if small:
			mi.visibility_range_end = 130.0
			mi.visibility_range_end_margin = 20.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		add_child(mi)
		_town.append(mi)


func _put(lists: Dictionary, n: String, at: Vector3, turn: float, sc: float) -> void:
	if not lists.has(n):
		lists[n] = []
	lists[n].append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(sc, sc, sc)), at))


func _rocks(lists: Dictionary, x: int, y: int) -> void:
	var c := W3.cell(y * W3.COLS + x)
	var base := "sandrock_%d" if theme == "desert" else "rock_%d"
	_put(lists, base % 2, c + Vector3(Art.hash2(x, y, 160) - 0.5, -0.15, Art.hash2(x, y, 161) - 0.5) * 2.0, Art.hash2(x, y, 162) * TAU, 2.1 + Art.hash2(x, y, 163) * 0.8)
	for k in 4:
		var a := Art.hash2(x, y, 164 + k) * TAU
		var r := 1.9 + Art.hash2(x, y, 170 + k) * 1.4
		_put(lists, base % (k % 2), c + Vector3(cos(a) * r, -0.05, sin(a) * r), a * 3.0, 0.7 + Art.hash2(x, y, 175 + k) * 0.9)


## Reeds and a boat now and then along the shore.
func _reeds(lists: Dictionary, x: int, y: int) -> void:
	if theme == "snow":
		return
	for d in 4:
		var n: int = sim.step_cell(y * W3.COLS + x, d)
		if n < 0 or sim.terrain[n] != 0 or sim.road[n] != 0:
			continue
		for k in 3:
			if Art.hash2(x * 5 + d, y, 180 + k) > 0.5:
				continue
			var f := W3.dir3(d)
			var r := Vector3(-f.z, 0, f.x)
			var at := W3.cell(y * W3.COLS + x) + f * (2.3 + Art.hash2(x, y, 185 + k) * 0.6) + r * ((Art.hash2(x, y, 190 + k + d) - 0.5) * 6.0)
			at.y = ground.height(at.x, at.z)
			if at.y > -1.5:
				_put(lists, "reeds", at, k, 0.9)


## The woods on the hills around the town, in blocks so that what is out of sight costs nothing.
func _woods() -> void:
	var rnd := RandomNumberGenerator.new()
	rnd.seed = int(sim.st.get("id", 1)) * 77 + 5
	var r: Rect2 = ground.rect
	var blocks := {}
	var noise := FastNoiseLite.new()
	noise.seed = rnd.seed
	noise.frequency = 0.02
	var reach := 190.0
	var many: float = {"desert": 0.16, "oldtown": 0.65, "snow": 0.9}.get(theme, 0.85)
	var q: int = int(Save.get_setting("quality"))
	many *= [0.55, 0.85, 1.0][q]
	var step := 5.6
	var z := r.position.y - reach
	while z < r.end.y + reach * 0.45:
		var x := r.position.x - reach
		while x < r.end.x + reach:
			var px := x + rnd.randf_range(-2.4, 2.4)
			var pz := z + rnd.randf_range(-2.4, 2.4)
			var d := maxf(maxf(r.position.x - px, px - r.end.x), maxf(r.position.y - pz, pz - r.end.y))
			x += step
			if d < 1.6:
				continue
			var dens := many * clampf(0.62 + noise.get_noise_2d(px, pz) * 1.5, 0.05, 1.0) * lerpf(1.0, 0.35, clampf(d / reach, 0.0, 1.0))
			if pz > r.end.y:
				dens *= 0.55
			if rnd.randf() > dens:
				continue
			var h: float = ground.height(px, pz)
			if h < -0.1:
				continue
			var w: Array = WOODS[theme]
			var kind: String = w[rnd.randi() % w.size()]
			var name_ := pick(kind, theme, rnd.randf())
			var key := "%d_%d" % [int(floor(px / 140.0)), int(floor(pz / 140.0))]          # bigger blocks = more copies in one draw call
			if not blocks.has(key):
				blocks[key] = {}
			_put(blocks[key], name_, Vector3(px, h - 0.05, pz), rnd.randf() * TAU, rnd.randf_range(0.85, 1.45))
		z += step
	for k in 30:                                # boulders
		var px := rnd.randf_range(r.position.x - 90, r.end.x + 90)
		var pz := rnd.randf_range(r.position.y - 90, r.end.y + 50)
		if r.grow(3.0).has_point(Vector2(px, pz)):
			continue
		var key := "rocks"
		if not blocks.has(key):
			blocks[key] = {}
		_put(blocks[key], ("sandrock_%d" if theme == "desert" else "rock_%d") % (k % 3), Vector3(px, ground.height(px, pz) - 0.2, pz), rnd.randf() * TAU, rnd.randf_range(1.2, 4.5))
	for key in blocks:
		for n in blocks[key]:
			add_child(Models.many(n, blocks[key][n]))


## Trees that are near a place (for the crews that clear them): none are kept as nodes, so the crew shows its own.
static func tree_of(sim_ref, theme_name: String, build, x: int, y: int) -> Dictionary:
	var sp: Dictionary = TreeLayer.spot(sim_ref, theme_name, build, x, y)
	if sp.is_empty():
		return {}
	return {"name": pick(Art.tree_kind(theme_name, sp["seed"]), theme_name, Art.hash2(x, y, 122)), "at": W3.p(sp["pos"]) - Vector3(0, 0, 1.2), "turn": float(sp["seed"]) * TAU * 7.0,
		"scale": float(sp["rad"]) / 14.0 * (0.95 + 0.25 * Art.hash2(x, y, 121))}
