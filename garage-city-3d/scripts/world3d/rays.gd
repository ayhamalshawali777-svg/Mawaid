extends RefCounted
## Writes the town into the picture through which the shaders shoot their rays (rays.gdshaderinc).

const W3 = preload("res://scripts/world3d/w3.gd")
const Models = preload("res://scripts/world3d/models.gd")
const Mats = preload("res://scripts/world3d/mats.gd")
const Art = preload("res://scripts/game/art.gd")
const TreeLayer = preload("res://scripts/game/tree_layer.gd")
const Buildings3D = preload("res://scripts/world3d/buildings3d.gd")
const W := W3.COLS
const H := W3.ROWS
## Mean colour of the pictures in assets/3d/tex.
const MEAN := {"brick": Color(0.58, 0.35, 0.26), "plaster": Color(0.92, 0.91, 0.9), "wood": Color(0.62, 0.47, 0.32), "concrete": Color(0.62, 0.61, 0.6), "tiles": Color(0.48, 0.48, 0.48),
	"shingle": Color(0.42, 0.42, 0.42), "rock": Color(0.46, 0.45, 0.42), "metal": Color(0.78, 0.78, 0.78), "panel": Color(0.86, 0.86, 0.86), "paving": Color(0.58, 0.56, 0.53), "asphalt": Color(0.24, 0.24, 0.25)}
const LAND := {"meadow": Color(0.33, 0.44, 0.17), "autumn": Color(0.45, 0.42, 0.18), "oldtown": Color(0.36, 0.45, 0.2), "desert": Color(0.80, 0.66, 0.45), "snow": Color(0.88, 0.91, 0.96)}
const CROWN := {"broad": Color(0.27, 0.40, 0.13), "blossom": Color(0.86, 0.62, 0.70), "birch": Color(0.36, 0.48, 0.17), "conifer": Color(0.18, 0.30, 0.16), "palm": Color(0.25, 0.40, 0.14), "bare": Color(0.40, 0.35, 0.30),
	"cactus": Color(0.2, 0.42, 0.2), "shrub": Color(0.24, 0.34, 0.14), "bush": Color(0.27, 0.40, 0.15)}

static var _shapes := {}                # model -> {box, wall, roof}
var tex: ImageTexture
var image: Image
var _key := 0


## The body of a building: the box of its biggest wall, and the colours of wall and roof.
static func shape(n: String) -> Dictionary:
	if _shapes.has(n):
		return _shapes[n]
	var me := Models.mesh(n) as ArrayMesh
	var out := {"box": AABB(Vector3(-2.7, 0, -2.7), Vector3(5.4, 6.0, 5.4)), "wall": Color(0.8, 0.78, 0.74), "roof": Color(0.45, 0.32, 0.28)}
	if me != null:
		var big := 0.0
		var high := 0.0
		for s in me.get_surface_count():
			var m := me.surface_get_material(s) as ShaderMaterial
			if m == null or m.get_shader_parameter("tint") == null or m.get_shader_parameter("size") == null:
				continue
			var kind := String((m.get_shader_parameter("tex_c") as Texture2D).resource_path.get_file()).get_slice("_", 0)
			var pts: PackedVector3Array = me.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			var bb := AABB(pts[0], Vector3.ZERO)
			for k in range(0, pts.size(), 3):
				bb = bb.expand(pts[k])
			var tint: Color = m.get_shader_parameter("tint")
			var c: Color = MEAN.get(kind, Color(0.6, 0.6, 0.6)) * tint
			if kind in ["tiles", "shingle"]:
				if bb.size.x * bb.size.z > 6.0 and bb.end.y > high:
					high = bb.end.y
					out["roof"] = c
			elif not kind in ["paving", "asphalt", "grass", "dirt"]:
				var a := (bb.size.x + bb.size.z) * bb.size.y
				if a > big and bb.size.y > 1.5:
					big = a
					out["wall"] = c
					out["box"] = bb
		if high <= 0.0:
			out["roof"] = (out["wall"] as Color).darkened(0.25)
	_shapes[n] = out
	return out


func update(sim, theme: String, build, sides) -> void:
	var open := 0                              # buildings that are finished
	for b in sim.buildings:
		if not b.removed and b.build_t <= 0.0:
			open += 1
	var key := hash([sim.net_ver, sim.buildings.size(), open, build.clear_ver if build != null else 0])
	if key == _key:
		return
	_key = key
	var im := Image.create(W, H * 4, false, Image.FORMAT_RGBA8)
	im.fill(Color(0, 0, 0, 0))
	for i in sim.NCELLS:
		var x: int = i % W
		var y: int = i / W
		var land: Color = LAND[theme]
		if sim.road[i] > 0:
			land = Color(0.25, 0.25, 0.26)
		elif sim.terrain[i] == 1:
			land = Color(0.12, 0.26, 0.30)
		elif sim.terrain[i] == 2:
			_put(im, x, y, Rect2(0.18, 0.18, 0.64, 0.64), 2.6, MEAN["rock"], MEAN["rock"], 1.0)
		im.set_pixel(x, y + H * 3, land)
		var sp: Dictionary = TreeLayer.spot(sim, theme, build, x, y)
		if not sp.is_empty():
			var at: Vector3 = W3.p(sp["pos"]) - Vector3(0, 0, 1.2)
			var sc: float = float(sp["rad"]) / 14.0
			var kind: String = Art.tree_kind(theme, sp["seed"])
			var r: float = {"conifer": 1.6, "birch": 1.5, "shrub": 1.0, "bush": 0.8, "cactus": 0.5}.get(kind, 2.4) * sc
			var h: float = {"conifer": 7.0, "birch": 7.0, "shrub": 1.4, "bush": 1.1, "cactus": 3.4}.get(kind, 5.8) * sc
			var c: Color = Color(0.72, 0.36, 0.11) if theme == "autumn" and kind == "broad" else CROWN.get(kind, CROWN["broad"])
			var q := Vector2(at.x / 8.0 - x, at.z / 8.0 - y)
			var box := Rect2(q - Vector2(r, r) / 8.0, Vector2(r, r) / 4.0).intersection(Rect2(0, 0, 1, 1))
			if box.size.x > 0.05 and box.size.y > 0.05:
				_put(im, x, y, box, h, c, c, 1.0)
	for b in sim.buildings:
		if b.removed or b.build_t > 0.0:
			continue
		var n: String
		match b.kind:
			"house":
				n = "house_%s_%d" % [theme, Buildings3D.variant(b)]
			"garage":
				n = "garage_%d" % b.type
			_:
				n = ("venue_%d" % b.vid) if b.lm == "venue" else str(b.lm)
		if not Models.has(n):
			continue
		var s := shape(n)
		var t := Transform3D(Basis(Vector3.UP, W3.face(sides.side(b))), Buildings3D.middle(b))
		var box: AABB = t * (s["box"] as AABB)
		var flat := Rect2(box.position.x / 8.0, box.position.z / 8.0, box.size.x / 8.0, box.size.z / 8.0)
		for cy in range(maxi(int(flat.position.y), 0), mini(int(flat.end.y) + 1, H)):
			for cx in range(maxi(int(flat.position.x), 0), mini(int(flat.end.x) + 1, W)):
				var part := flat.intersection(Rect2(cx, cy, 1, 1))
				if part.size.x > 0.04 and part.size.y > 0.04:
					part.position -= Vector2(cx, cy)
					_put(im, cx, cy, part, maxf(box.end.y, 3.0), s["wall"], s["roof"], 0.0)
	image = im
	if tex == null:
		tex = ImageTexture.create_from_image(im)
	else:
		tex.update(im)
	take_over()


func take_over() -> void:
	if tex != null:
		RenderingServer.global_shader_parameter_set("rt_map", tex)


## Colours are kept as they look (the shader squares them, near enough to linear light).
static func _put(im: Image, x: int, y: int, r: Rect2, h: float, wall: Color, roof: Color, shape_: float) -> void:
	im.set_pixel(x, y, Color(wall.r, wall.g, wall.b, clampf(h / 32.0, 0.0, 1.0)))
	im.set_pixel(x, y + H, Color(r.position.x, r.position.y, r.end.x, r.end.y))
	im.set_pixel(x, y + H * 2, Color(roof.r, roof.g, roof.b, shape_))
