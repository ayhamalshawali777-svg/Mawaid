extends RefCounted
## Materials of the 3D town. A model only carries the name of a material ("brick#C08060", "glass", "lamp_red" ...); here the
## name becomes the real thing. Everything is made once and shared.

const TEX := "res://assets/3d/tex/"
## name -> [metres of one tile, relief, metal]
const SIZE := {"asphalt": 5.0, "paving": 2.4, "concrete": 4.0, "grass": 5.0, "dirt": 4.0, "sand": 7.0, "snow": 8.0, "gravel": 1.8, "rock": 5.0, "brick": 2.0, "plaster": 3.0,
	"tiles": 3.0, "shingle": 3.4, "wood": 1.6, "metal": 4.0, "panel": 4.0, "bark": 1.6}

static var _cache := {}
static var _surface: Shader
static var _window: Shader
static var _foliage: Shader


static func tex(n: String, kind: String) -> Texture2D:
	return load(TEX + n + "_" + kind + ".webp")


## The material behind a name.
static func of(n: String) -> Material:
	if _cache.has(n):
		return _cache[n]
	var m := _make(n)
	_cache[n] = m
	return m


static func surface(kind: String, tint: Color, shine := 0.0) -> ShaderMaterial:
	if _surface == null:
		_surface = load("res://shaders/surface.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _surface
	m.set_shader_parameter("tex_c", tex(kind, "c"))
	m.set_shader_parameter("tex_n", tex(kind, "n"))
	m.set_shader_parameter("tex_r", tex(kind, "r"))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("size", float(SIZE.get(kind, 2.0)))
	m.set_shader_parameter("shine", shine)
	m.set_shader_parameter("no_snow", {"asphalt": 0.86, "paving": 0.45}.get(kind, 0.0))      # where people drive and walk it gets cleared
	return m


static func leaf(kind: String, tint: Color, flex := 1.0) -> ShaderMaterial:
	if _foliage == null:
		_foliage = load("res://shaders/foliage.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _foliage
	m.set_shader_parameter("tex", load(TEX + "leaf_" + kind + ".webp"))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("flex", flex)
	return m


static var _cut_shader := {}


## The same material, but only up to a height that every object sets for itself ("cut_y"): walls that are still going up.
static func cut(m: Material) -> Material:
	var key := "cut:%d" % m.get_instance_id()
	if _cache.has(key):
		return _cache[key]
	var out := ShaderMaterial.new()
	if m is ShaderMaterial:
		var from: Shader = (m as ShaderMaterial).shader
		if not _cut_shader.has(from):
			var sh := Shader.new()
			var at := from.code.find("void fragment()")
			var body := from.code.find("{", at) + 1
			sh.code = from.code.substr(0, at) + "instance uniform float cut_y = 1000.0;\n" + from.code.substr(at, body - at) + "\n\tif ((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y > cut_y) { discard; }\n" + from.code.substr(body)
			_cut_shader[from] = sh
		out.shader = _cut_shader[from]
		for u in from.get_shader_uniform_list():
			var v = (m as ShaderMaterial).get_shader_parameter(u["name"])
			if v != null:
				out.set_shader_parameter(u["name"], v)
	else:
		var st := m as StandardMaterial3D
		out.shader = load("res://shaders/cut_plain.gdshader")
		out.set_shader_parameter("tint", st.albedo_color)
		out.set_shader_parameter("rough", st.roughness)
		out.set_shader_parameter("metal", st.metallic)
		out.set_shader_parameter("glow", st.emission * st.emission_energy_multiplier if st.emission_enabled else Color(0, 0, 0))
	_cache[key] = out
	return out


## Gives every surface of a model its cut material.
static func make_cut(mi: MeshInstance3D) -> void:
	for s in mi.mesh.get_surface_count():
		mi.set_surface_override_material(s, cut(mi.get_active_material(s)))


static func plain(c: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


static func glow(c: Color, energy: float, base := Color(0, 0, 0, 0)) -> StandardMaterial3D:
	var m := plain(c.darkened(0.25) if base.a == 0.0 else base, 0.25)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m


## Car paint: a coloured layer with fine flakes under clear lacquer.
static func paint(c: Color) -> StandardMaterial3D:
	var key := "paint:" + c.to_html()
	if not _cache.has(key):
		var m := plain(c, 0.38, 0.35)
		m.clearcoat_enabled = true
		m.clearcoat = 1.0
		m.clearcoat_roughness = 0.06
		_cache[key] = m
	return _cache[key]


static func see_through(c: Color, glow_e := 0.0) -> StandardMaterial3D:
	var m := plain(c, 0.4)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow_e > 0.0:
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = glow_e
	return m


static func _make(n: String) -> Material:
	if n.begins_with("leaf_"):
		var lp := n.substr(5).split("#")
		return leaf(lp[0], Color(lp[1]) if lp.size() > 1 else Color.WHITE)
	if n.begins_with("blade#"):
		var b := ShaderMaterial.new()
		b.shader = load("res://shaders/blade.gdshader")
		b.set_shader_parameter("tint", Color(n.substr(5)))
		return b
	if n.contains("#"):
		var p := n.split("#")
		if p[0] == "flat":
			return plain(Color(p[1]), 0.65)
		if p[0] == "satin":
			return plain(Color(p[1]), 0.32)
		if p[0] == "glow":
			return glow(Color(p[1]), 2.4)
		if p[0] == "roof":
			return surface("tiles", Color(p[1]))
		if p[0] == "wet":
			return surface("tiles", Color(p[1]), 0.5)
		return surface(p[0], Color(p[1]))
	match n:
		"paint":
			return paint(Color(0.8, 0.1, 0.1))
		"tram_paint":
			return paint(Color(0.86, 0.17, 0.16))
		"tram_cream":
			return paint(Color(0.97, 0.96, 0.93))
		"glass":
			var g := plain(Color(0.025, 0.035, 0.045), 0.04, 0.25)
			g.metallic_specular = 0.9
			return g
		"window", "shopwindow":
			if _window == null:
				_window = load("res://shaders/window.gdshader")
			var w := ShaderMaterial.new()
			w.shader = _window
			if n == "shopwindow":
				w.set_shader_parameter("lit_share", 1.0)
				w.set_shader_parameter("lamp", Color(1.0, 0.9, 0.72))
				w.set_shader_parameter("tint", Color(0.16, 0.2, 0.23))
			return w
		"mirror":
			return plain(Color(0.7, 0.75, 0.8), 0.05, 1.0)
		"tyre":
			return plain(Color(0.03, 0.03, 0.033), 0.88)
		"rim":
			return plain(Color(0.72, 0.74, 0.77), 0.28, 0.9)
		"trim":
			return plain(Color(0.035, 0.037, 0.042), 0.6)
		"seam":
			return plain(Color(0.02, 0.02, 0.02), 0.9)
		"chrome":
			return plain(Color(0.86, 0.88, 0.9), 0.14, 1.0)
		"steel":
			return plain(Color(0.46, 0.48, 0.52), 0.42, 0.85)
		"rail":
			return plain(Color(0.55, 0.53, 0.52), 0.3, 0.9)
		"plate":
			return plain(Color(0.9, 0.9, 0.86), 0.5)
		"track":
			return plain(Color(0.07, 0.068, 0.065), 0.8, 0.2)
		"drum":
			return plain(Color(0.42, 0.43, 0.45), 0.36, 0.8)
		"tar":
			return surface("asphalt", Color(0.5, 0.5, 0.52))
		"bellows":
			return plain(Color(0.08, 0.08, 0.09), 0.9)
		"cone":
			return plain(Color(1.0, 0.33, 0.04), 0.55)
		"machine":
			return paint(Color(1.0, 0.64, 0.03))
		"machine_orange":
			return paint(Color(0.96, 0.36, 0.04))
		"machine_dark":
			return plain(Color(0.13, 0.135, 0.145), 0.5, 0.3)
		"truck_blue":
			return paint(Color(0.09, 0.27, 0.56))
		"truck_red":
			return paint(Color(0.72, 0.08, 0.07))
		"lamp_white":
			return glow(Color(1.0, 0.95, 0.82), 0.9, Color(0.95, 0.95, 0.92))
		"lamp_red":
			return glow(Color(1.0, 0.06, 0.03), 0.8, Color(0.55, 0.02, 0.02))
		"beacon_a":
			return glow(Color(1.0, 0.5, 0.02), 1.8)
		"beacon_l":
			return glow(Color(0.05, 0.2, 1.0), 2.2)
		"beacon_r":
			return glow(Color(1.0, 0.04, 0.03), 2.2)
		"signal_red":
			return plain(Color(0.8, 0.05, 0.05), 0.45)
		"signal_blue":
			return plain(Color(0.05, 0.18, 0.6), 0.45)
		"nightlamp", "beam":                 # dark by day, see lamp.gdshader
			var l := ShaderMaterial.new()
			l.shader = load("res://shaders/lamp.gdshader")
			if n == "beam":
				l.set_shader_parameter("strength", 7.0)
			return l
		"hall":                              # the inside of a workshop
			return glow(Color(1.0, 0.86, 0.62), 0.35, Color(0.17, 0.15, 0.13))
		"screen":
			return glow(Color(0.35, 0.8, 1.0), 1.2)
		"line":
			return plain(Color(0.86, 0.86, 0.84), 0.7)
		"solar":
			var so := plain(Color(0.02, 0.05, 0.16), 0.12, 0.4)
			so.clearcoat_enabled = true
			return so
		"brush":
			return plain(Color(0.1, 0.42, 0.72), 0.95)
		"pool":
			return plain(Color(0.08, 0.52, 0.66), 0.03, 0.1)
		"ice":
			return plain(Color(0.74, 0.86, 0.95), 0.08)
		"cactus":
			return plain(Color(0.2, 0.42, 0.2), 0.75)
		"birchbark":
			return surface("plaster", Color(0.93, 0.92, 0.88))
		"frond":                             # one half of a palm leaf
			var fr := ShaderMaterial.new()
			fr.shader = load("res://shaders/frond.gdshader")
			return fr
		"clear":
			return see_through(Color(0.75, 0.88, 0.95, 0.28))
		"gold":
			return plain(Color(1.0, 0.72, 0.18), 0.22, 0.85)
		"skin":
			return plain(Color(0.78, 0.56, 0.43), 0.6)
	push_warning("no material called " + n)
	return plain(Color(1, 0, 1))
