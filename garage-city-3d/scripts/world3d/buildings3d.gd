extends Node3D
## Houses, garages, featured buildings, street lamps and signals.

const W3 = preload("res://scripts/world3d/w3.gd")
const D = preload("res://scripts/core/data.gd")
const Mats = preload("res://scripts/world3d/mats.gd")
const Models = preload("res://scripts/world3d/models.gd")
const Crowd = preload("res://scripts/world3d/crowd.gd")
const Art = preload("res://scripts/game/art.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const Save = preload("res://scripts/systems/save.gd")
const Ach = preload("res://scripts/core/achievements.gd")
const Venues = preload("res://scripts/core/venues.gd")
const PIT := 16.5 * W3.K
const VARIANTS := 8
## Colours of the neon tubes of the garages.
const NEON := [Color(0.0, 0.22, 1.0), Color(1.0, 0.30, 0.0), Color(0.0, 1.0, 0.24), Color(1.0, 0.0, 0.04), Color(0.0, 0.80, 1.0), Color(1.0, 0.0, 0.10)]

var sim
var theme := "meadow"
var roads
var night := 0.0
var garages := {}               # building -> node
var marks := {}                 # building -> node (venues, depot, clinic)
var _houses: Array = []
var _hkey := 0
var _lkey := 0
var _lamps: Array = []
var _omni: Array = []
var _signals: Array = []        # {at, cell, axis}
var _poles: Array = []
var _lights := Crowd.new()      # the lamps of the signals that are on
var _shafts: Array = []         # cones of light under the street lamps
var _skey := 0
var _ver := -1
var _wheels: Array = []         # ferris wheels that turn
var _lang := ""
var _bright := 0.0
var _signs_of := -1


var _tops := {}


func setup(s, theme_name: String, r) -> void:
	sim = s
	theme = theme_name
	roads = r
	add_child(_lights)


static func variant(b) -> int:
	return int(Art.hash2(b.x, b.y, 301) * VARIANTS)


## The side of the building where its road is (2 = south when it has none yet).
func side(b) -> int:
	if not b.removed:
		var first := -1
		for i in sim.doors_of(b):
			var d := side_to(b, i)
			if d == b.front or b.front < 0:      # (hospital, fire station: the side its vehicle left from)
				return d
			if first < 0:
				first = d
		if first >= 0:
			return first
	return 2


static func side_to(b, i: int) -> int:
	var x: int = i % W3.COLS
	var y: int = i / W3.COLS
	if x >= b.x + b.w:
		return 0
	if x < b.x:
		return 1
	return 2 if y >= b.y + b.h else 3


static func middle(b) -> Vector3:
	return Vector3((b.x + b.w * 0.5) * W3.CELL, 0, (b.y + b.h * 0.5) * W3.CELL)


## How high a building is, with a little air above it (where its signs hang).
func top_of(b) -> float:
	if b.kind == "garage":
		return 8.6
	var key: String = "house_%s_%d" % [theme, variant(b)] if b.kind == "house" else "%s_%d" % [b.lm, b.vid]
	if not _tops.has(key):
		if b.kind == "house":
			_tops[key] = Models.mesh(key).get_aabb().end.y + 0.6
		else:
			var g := make_landmark(b.lm, b.vid)
			var h := 6.0
			for m in g.find_children("*", "MeshInstance3D", true, false):
				h = maxf(h, m.position.y + (m as MeshInstance3D).mesh.get_aabb().end.y)
			g.free()
			_tops[key] = minf(h, 19.0) + 0.8
	return _tops[key]


func update(delta: float, t: float) -> void:
	if sim.net_ver != _ver:
		_ver = sim.net_ver
		_street()
	_sync()
	for w in _wheels:
		if is_instance_valid(w):
			w.rotation.z += delta * 0.16
			for c in w.get_children():
				if not c.has_meta("shadow"):
					c.rotation.z = -w.rotation.z
	_switch_signals(t)


# ------------------------------------------------------------------ buildings
func _sync() -> void:
	var by_name := {}
	var h := 0
	var alive := {}
	if _lang != str(Save.get_setting("lang")):
		_lang = str(Save.get_setting("lang"))
		for b in garages:
			garages[b]["key"] = 0
	for b in sim.buildings:
		if b.removed:
			continue
		if b.kind == "house":
			if b.build_t > 0.0:
				continue
			var n := "house_%s_%d" % [theme, variant(b)]
			var d := side(b)
			h = hash([h, b.x, b.y, d])
			if not by_name.has(n):
				by_name[n] = []
			by_name[n].append(Transform3D(Basis(Vector3.UP, W3.face(d)), middle(b)))
		elif b.kind == "garage":
			alive[b] = true
			_garage(b)
		else:
			alive[b] = true
			_landmark(b)
	if h != _hkey:
		_hkey = h
		for n in _houses:
			n.queue_free()
		_houses.clear()
		for n in by_name:
			var mi := Models.many(n, by_name[n])
			add_child(mi)
			_houses.append(mi)
	for list: Dictionary in [garages, marks]:
		for b in list.keys():
			if not alive.has(b):
				list[b]["node"].queue_free()
				list.erase(b)


func _garage(b) -> void:
	var d := side(b)
	var key := hash([d, b.bays, b.turbo, Save.paint("garage")])
	if garages.has(b) and garages[b]["key"] == key:
		return
	if garages.has(b):
		garages[b]["node"].queue_free()
	var g := make_garage(b.type, b.bays, b.turbo)
	g.position = middle(b)
	g.rotation.y = W3.face(d)
	add_child(g)
	garages[b] = {"node": g, "key": key}


static var _shutter: BoxMesh
static var _frames := {}


## Neon tubes in the colour of the service: around the sign and along the edge of the roof.
static func _tubes(type: int) -> MeshInstance3D:
	if not _frames.has(type):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var w := 3.78
		for q: Array in [[Vector3(-w, 5.90, -1.10), Vector3(w, 5.90, -1.10)], [Vector3(-w, 7.62, -1.10), Vector3(w, 7.62, -1.10)], [Vector3(-w, 5.90, -1.10), Vector3(-w, 7.62, -1.10)], [Vector3(w, 5.90, -1.10), Vector3(w, 7.62, -1.10)],
				[Vector3(-7.0, 4.53, -0.66), Vector3(7.0, 4.53, -0.66)]]:
			var c := CapsuleMesh.new()
			c.radius = 0.045
			c.height = (q[0] as Vector3).distance_to(q[1])
			c.radial_segments = 8
			c.rings = 2
			var up: Vector3 = ((q[1] as Vector3) - q[0]).normalized()
			var b := Basis() if absf(up.y) > 0.9 else Basis(Vector3(0, 0, 1), PI * 0.5)
			st.append_from(c, 0, Transform3D(b, ((q[0] as Vector3) + q[1]) * 0.5))
		st.set_material(Mats.neon(NEON[type]))
		_frames[type] = st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _frames[type]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func bay_at(k: int) -> Vector3:
	return Vector3(-8.0 + 15.0 * W3.K + k * PIT, 0.13, 2.95)


## A garage with its open bays, its sign and its turbo units.
static func make_garage(type: int, bays: int, turbo: int, bare := false) -> Node3D:
	var g := Node3D.new()
	g.add_child(Models.shade(Models.node("garage_%d" % type)))
	if bare:
		return g
	g.add_child(_tubes(type))
	for k in range(bays, 4):                              # not built yet: the shutter is down
		var s := MeshInstance3D.new()
		if _shutter == null:                               # one mesh for all: the copies are drawn together
			_shutter = BoxMesh.new()
			_shutter.size = Vector3(2.9, 3.3, 0.12)
		s.mesh = _shutter
		s.material_override = Mats.of("metal#9FA6AE")
		s.position = Vector3(bay_at(k).x, 1.75, -0.72)
		g.add_child(s)
		var b := Models.node("barrier")
		b.position = Vector3(bay_at(k).x, 0.12, 5.2)
		g.add_child(b)
	var l := Label3D.new()
	l.text = Tr.t("type.%d" % type)
	l.font = Tr.font()
	l.font_size = 150
	l.outline_size = 0
	l.pixel_size = 0.0085
	l.width = 820
	l.modulate = Color(0.75, 0.06, 0.08) if type == D.T_ER else Color.WHITE
	l.position = Vector3(0, 6.7, -0.38)
	l.name = "sign"
	l.double_sided = false
	l.shaded = false
	g.add_child(l)
	while l.font_size > 60 and l.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * l.pixel_size > 6.6:
		l.font_size -= 6
	for k in turbo:                                        # turbo: exhaust fans with a glowing ring
		var f := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.55
		cm.bottom_radius = 0.65
		cm.height = 0.9
		f.mesh = cm
		f.material_override = Mats.of("steel")
		f.position = Vector3(-6.2 + k * 1.5, 5.6, -6.4)
		g.add_child(f)
		var r := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.5
		tm.outer_radius = 0.66
		r.mesh = tm
		r.material_override = Mats.of("glow#FF8A20")
		r.position = f.position + Vector3(0, 0.45, 0)
		g.add_child(r)
	var pn: int = Save.paint("garage")
	if pn > 0:
		_bunting(g, Ach.PAINT["garage"][pn])
	return g


static func _bunting(g: Node3D, col: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 26
	for k in n:
		var x := -7.2 + 14.4 * (k + 0.5) / n
		var y := 4.62 - 0.35 * sin(PI * fposmod((k + 0.5) / n * 3.0, 1.0))
		var c: Color = col if k % 2 == 0 else Color(0.97, 0.97, 0.97)
		for v in [Vector3(x - 0.24, y, 0.75), Vector3(x + 0.24, y, 0.75), Vector3(x, y - 0.5, 0.78)]:
			st.set_color(c)
			st.set_normal(Vector3(0, 0, 1))
			st.add_vertex(v)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	g.add_child(mi)


func _landmark(b) -> void:
	var d := side(b)
	var key := hash([d, b.unlocked])
	if marks.has(b) and marks[b]["key"] == key:
		return
	if marks.has(b):
		marks[b]["node"].queue_free()
	var g := make_landmark(b.lm, b.vid)
	g.position = middle(b)
	g.rotation.y = W3.face(d)
	add_child(g)
	for c in g.get_children():
		if c.has_meta("wheel"):
			_wheels = [c]
	marks[b] = {"node": g, "key": key}


static func make_landmark(lm: String, vid: int) -> Node3D:
	var g := Node3D.new()
	g.add_child(Models.shade(Models.node(("venue_%d" % vid) if lm == "venue" else lm)))
	if lm == "venue" and str(Venues.def(vid)["extra"]) == "ferris":
		var w := Models.shade(Models.node("ferris"))
		w.position = Vector3(3.9, 6.1, 4.4)
		w.set_meta("wheel", true)
		g.add_child(w)
		for k in 12:
			var a := k * TAU / 12.0
			var c := Models.node("ferris_cabin_%d" % (k % 4))
			c.position = Vector3(cos(a), sin(a), 0) * 5.0
			w.add_child(c)
	if lm == "venue" and str(Venues.def(vid)["extra"]) == "cars":
		for k in 2:
			var c := MeshInstance3D.new()
			c.mesh = Models.union(["sport", "sport_x", "sport_w"])
			c.position = Vector3(-5.4 + 10.8 * k, 0.24, 4.6)
			c.rotation.y = PI * 0.35 + k * 1.2
			g.add_child(c)
			Models.repaint(c, [Color(0.85, 0.1, 0.1), Color(0.95, 0.7, 0.1)][k])
	return g


# ------------------------------------------------------------------ street lamps, signals, roundabouts
func _street() -> void:
	var key := hash([sim.road, sim.ctrl, sim.bld, sim.rail, sim.stop, theme])
	if key != _lkey:
		_lkey = key
		_place_lamps()
	key = hash([sim.ctrl, sim.road])
	if key != _skey:
		_skey = key
		_place_signals()


func _place_lamps() -> void:
	for n in _lamps:
		n.queue_free()
	_lamps.clear()
	_omni.clear()
	var tr: Array = []
	var others := {"bench": [], "hydrant": [], "mailbox": [], "bin": []}
	var model := "lamp_old" if theme == "oldtown" else "lamp"
	var real: bool = int(Save.get_setting("quality")) >= 1
	for i in sim.NCELLS:
		if sim.road[i] == 0 or sim.ctrl[i] == 3 or sim.rail[i] > 0 or roads.is_deck(i):
			continue
		var x: int = i % W3.COLS
		var y: int = i / W3.COLS
		for d in 4:
			var n: int = sim.step_cell(i, d)
			if n >= 0 and (sim.road[n] > 0 or sim.rail[n] > 0):
				continue
			var f := W3.dir3(d)
			var r := Vector3(-f.z, 0, f.x)
			var at := W3.cell(i, W3.WALK_Y) + f * 3.72
			if (x + y * 2) % 3 == 0:
				tr.append(Transform3D(Basis(Vector3.UP, atan2(f.x, f.z)), at))
				if real:
					var o := OmniLight3D.new()
					o.position = at - f * (1.1 if model == "lamp" else 0.0) + Vector3(0, 4.3 if model == "lamp" else 3.1, 0)
					o.omni_range = 13.0
					o.omni_attenuation = 0.8
					o.light_color = Color(1.0, 0.78, 0.48)
					o.light_energy = 0.0
					o.distance_fade_enabled = true
					o.distance_fade_begin = 330.0
					o.distance_fade_length = 40.0
					add_child(o)
					_lamps.append(o)
					_omni.append(o)
			elif Art.hash2(x, y, 210 + d) < 0.10:
				var kind: String = ["bench", "hydrant", "mailbox", "bin"][int(Art.hash2(x, y, 220 + d) * 4.0) % 4]
				others[kind].append(Transform3D(Basis(Vector3.UP, atan2(-f.x, -f.z)), at + r * 1.6))
			break
	others[model] = tr
	_shafts.clear()
	if real and not tr.is_empty():                         # the light of every lamp can be seen in the air
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Mats.cone(4.75, 0.56, 0.045, Color(1.0, 0.80, 0.52), true) if model == "lamp" else Mats.cone(3.3, 0.85, 0.05, Color(1.0, 0.76, 0.46), true)
		mm.instance_count = tr.size()
		for k in tr.size():
			mm.set_instance_transform(k, (tr[k] as Transform3D) * Transform3D(Basis(), Vector3(0, 4.66, -1.17) if model == "lamp" else Vector3(0, 3.25, 0)))
		var ci := MultiMeshInstance3D.new()
		ci.multimesh = mm
		ci.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ci.visible = false
		add_child(ci)
		_lamps.append(ci)
		_shafts.append(ci)
	for n in others:
		if not others[n].is_empty():
			var mi := Models.many(n, others[n])
			add_child(mi)
			_lamps.append(mi)


func light(n: float, power: float) -> void:
	night = n
	var e := smoothstep(0.3, 0.6, n) * power * 3.6
	for o in _omni:
		o.light_energy = e
		o.visible = e > 0.01
	for c in _shafts:
		c.visible = e > 0.01
	var bright := 1.0 + 0.7 * smoothstep(0.3, 0.6, n) * power             # the lettering is lit from within after dark
	if absf(bright - _bright) > 0.02 or _signs_of != garages.size():
		_bright = bright
		_signs_of = garages.size()
		for b in garages:
			var l := (garages[b]["node"] as Node3D).get_node_or_null("sign") as Label3D
			if l != null:
				var c: Color = Color(0.75, 0.06, 0.08) if b.type == D.T_ER else Color.WHITE
				l.modulate = Color(c.r * bright, c.g * bright, c.b * bright)


func _place_signals() -> void:
	for n in _poles:
		n.queue_free()
	_poles.clear()
	_signals.clear()
	var islands: Array = []
	var poles: Array = []
	for i in sim.NCELLS:
		if sim.road[i] == 0:
			continue
		if sim.ctrl[i] == 2:
			islands.append(Transform3D(Basis.from_scale(Vector3(0.78, 1.0, 0.78)), W3.cell(i, W3.ROAD_Y - 0.02)))
		elif sim.ctrl[i] == 1:
			for d in 4:
				var n: int = sim.step_cell(i, d)
				if n < 0 or sim.road[n] == 0:
					continue
				var f := W3.dir3(d)
				var right := Vector3(f.z, 0, -f.x)               # right-hand side for somebody who comes from there
				var at := Transform3D(Basis(Vector3.UP, atan2(f.x, f.z)), W3.cell(i, W3.WALK_Y) + f * 3.72 + right * 3.72)
				poles.append(at)
				_signals.append({"at": at, "cell": i, "axis": d >> 1})
	for e: Array in [["island", islands], ["signal", poles]]:
		if not e[1].is_empty():
			var mi := Models.many(e[0], e[1])
			add_child(mi)
			_poles.append(mi)


func _switch_signals(t: float) -> void:
	var dark: bool = sim.is_blackout()
	for s in _signals:
		var i: int = s["cell"]
		var on := [false, false, false]
		if dark:
			on[1] = int(t * 2.0) % 2 == 0
		else:
			var st: int = sim.signal_state(i)
			on = [st != s["axis"], false, st == s["axis"]]
		for k in 3:
			if on[k]:
				var n: String = ["sig_r", "sig_y", "sig_g"][k]
				_lights.add(n, (s["at"] as Transform3D) * Transform3D(Basis(), Models.place(n)))
	_lights.flush()
