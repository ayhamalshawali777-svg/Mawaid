extends Node2D
## Trees and shrubs that sway in the wind.
## The plants of a region are drawn once into a picture sheet (VARIANTS different ones); the map then shows them as
## rectangles from that one sheet: a single draw call for the whole forest. A vertex shader leans every crown sideways
## around the foot of its trunk, so the swaying costs nothing on the processor.

const D = preload("res://scripts/core/data.gd")
const Art = preload("res://scripts/game/art.gd")
const Save = preload("res://scripts/systems/save.gd")
const S = preload("res://scripts/game/sprites.gd")
const CELL := D.CELL
const COLS := D.COLS
const ROWS := D.ROWS

const DENSITY := {"meadow": 0.88, "autumn": 0.86, "oldtown": 0.93, "desert": 0.95, "snow": 0.87}
## How much each kind bends in the wind (1 = a normal broadleaf tree).
const FLEX := {"broad": 1.0, "blossom": 1.0, "birch": 1.35, "conifer": 0.55, "palm": 1.6, "shrub": 0.5, "bush": 0.45, "bare": 0.9, "cactus": 0.0}
const WIND := {"storm": 2.1, "rain": 1.25, "sand": 1.7, "snow": 0.8, "fog": 0.55, "nightfog": 0.5, "night": 0.9}

const VARIANTS := 20
const SHEET := Vector2i(5, 4)
const TILE := Vector2(60, 60)           # map units of one picture; the foot of the plant is at FOOT
const FOOT := Vector2(28, 50)
const BASE_RAD := 14.0
const PX := 4.0                         # pixels per map unit

const CODE := """
shader_type canvas_item;
// the plant's wind settings travel in the vertex colour: r = flex / 2, g = phase, b = size / 2
uniform float wind = 1.0;

void vertex() {
	vec2 f = fract(UV * vec2(5.0, 4.0));
	vec2 tile = vec2(60.0, 60.0) * COLOR.b * 2.0;
	vec2 foot = vec2(28.0, 50.0) * COLOR.b * 2.0;
	vec2 local = step(0.5, f) * tile;             // which corner of the picture this is
	vec2 p = VERTEX - local + foot;               // the foot of the trunk on the map
	float t = TIME;
	float gust = (0.55 + 0.45 * sin(t * 0.23 + 1.3)) * (0.75 + 0.25 * sin(t * 0.071));
	float wave = sin(t * 1.55 - p.x * 0.012 + p.y * 0.005) * 0.65 + sin(t * 0.7 + p.x * 0.004) * 0.35;
	float flutter = sin(t * 5.1 + COLOR.g * 6.2832) * 0.14;
	float lean = ((wave + flutter) * gust * 0.13 + 0.012) * COLOR.r * 2.0 * wind;
	VERTEX.x += lean * (foot.y - local.y);
}

void fragment() {
	COLOR = texture(TEXTURE, UV);
}
"""

static var _sheets := {}                # theme -> ImageTexture (kept for the whole session)

var sim
var theme := "meadow"
var build_ref = null
var wind_mul := 1.0
var plants: Array = []                  # {pos, rad, seed, v, kind, flex, phase} from back to front
var _ver := -1
var _cver := -1
var _mat: ShaderMaterial
var _calm := false


class Sheet extends Node2D:
	var theme := "meadow"

	func _draw() -> void:
		for v in VARIANTS:
			var o := Vector2(v % SHEET.x, v / SHEET.x) * TILE + FOOT
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var sf := (float(v) + 0.5) / float(VARIANTS)
			Art.tree(self, o, BASE_RAD, sf, theme, Art.tree_kind(theme, sf))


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
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var sh := Shader.new()
	sh.code = CODE
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_mat.set_shader_parameter("wind", wind_mul)


## Draws this region's plants into their sheet (once per session). Without a screen the vector art is used.
func bake() -> void:
	if DisplayServer.get_name() == "headless" or _sheets.has(theme):
		queue_redraw()
		return
	var sheet := Sheet.new()
	sheet.theme = theme
	sheet.scale = Vector2(PX, PX)
	var img: Image = await S.render(self, sheet, Vector2i(TILE * PX) * SHEET)
	if img == null:
		return
	img.generate_mipmaps()
	_sheets[theme] = ImageTexture.create_from_image(img)
	queue_redraw()


func _sync() -> void:
	plants.clear()
	for y in ROWS:
		for x in COLS:
			var sp := spot(sim, theme, build_ref, x, y)
			if sp.is_empty():
				continue
			var v := clampi(int(float(sp["seed"]) * VARIANTS), 0, VARIANTS - 1)
			sp["v"] = v
			sp["kind"] = Art.tree_kind(theme, (float(v) + 0.5) / float(VARIANTS))
			sp["flex"] = float(FLEX.get(sp["kind"], 1.0))
			sp["phase"] = Art.hash2(x, y, 120)
			plants.append(sp)
	plants.sort_custom(func(a, b): return (a["pos"] as Vector2).y < (b["pos"] as Vector2).y)


func _process(_delta: float) -> void:
	if sim == null:
		return
	var cv: int = build_ref.clear_ver if build_ref != null else 0
	if sim.net_ver != _ver or cv != _cver:
		_ver = sim.net_ver
		_cver = cv
		var before := hash(plants)
		_sync()
		if hash(plants) != before:
			queue_redraw()
	var calm: bool = not bool(Save.get_setting("fx"))
	if calm != _calm:
		_calm = calm
		_mat.set_shader_parameter("wind", 0.0 if calm else wind_mul)


func _draw() -> void:
	if not _sheets.has(theme):
		material = null
		for p in plants:
			Art.tree(self, p["pos"], p["rad"], (float(p["v"]) + 0.5) / float(VARIANTS), theme, p["kind"])
		return
	material = _mat
	var tex: ImageTexture = _sheets[theme]
	var one := TILE * PX
	for p in plants:
		var k: float = float(p["rad"]) / BASE_RAD
		var v: int = p["v"]
		draw_texture_rect_region(tex, Rect2((p["pos"] as Vector2) - FOOT * k, TILE * k), Rect2(Vector2(v % SHEET.x, v / SHEET.x) * one + Vector2(1, 1), one - Vector2(2, 2)), Color(float(p["flex"]) * 0.5, p["phase"], k * 0.5), false, false)
