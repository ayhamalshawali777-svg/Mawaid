extends RefCounted
## The models of the town: assets/3d/*.glb holds many of them, each found by its name.

const Mats = preload("res://scripts/world3d/mats.gd")
const FILES := ["vehicles", "houses", "garages", "venues", "nature", "props", "services"]

static var _mesh := {}            # name -> Mesh
static var _place := {}           # name -> where the part sits on its machine (Vector3)
static var _loaded := false


static func ensure() -> void:
	if _loaded:
		return
	_loaded = true
	for f in FILES:
		var path := "res://assets/3d/%s.glb" % f
		if not ResourceLoader.exists(path):
			continue
		var root: Node = (load(path) as PackedScene).instantiate()
		for n in root.find_children("*", "MeshInstance3D", true, false):
			var me: Mesh = (n as MeshInstance3D).mesh
			for s in me.get_surface_count():
				var m := me.surface_get_material(s)
				if m != null and m.resource_name != "":
					me.surface_set_material(s, Mats.of(m.resource_name))
			_mesh[String(n.name)] = me
			_place[String(n.name)] = (n as Node3D).position
		root.free()


static func mesh(n: String) -> Mesh:
	ensure()
	if not _mesh.has(n):
		push_warning("no model called " + n)
	return _mesh.get(n)


## Several models baked into one (a car with its wheels): one surface per material.
static func union(parts: Array) -> Mesh:
	var key := "+".join(parts)
	if _mesh.has(key):
		return _mesh[key]
	ensure()
	var tools := {}
	var order: Array = []
	for n in parts:
		if not _mesh.has(n):
			continue
		var me: Mesh = _mesh[n]
		for s in me.get_surface_count():
			var m := me.surface_get_material(s)
			if not tools.has(m):
				tools[m] = SurfaceTool.new()
				tools[m].begin(Mesh.PRIMITIVE_TRIANGLES)
				order.append(m)
			tools[m].append_from(me, s, Transform3D(Basis(), place(n)))
	var out := ArrayMesh.new()
	for m in order:
		tools[m].commit(out)
		out.surface_set_material(out.get_surface_count() - 1, m)
	_mesh[key] = out
	return out


## A copy of a mesh with one of its materials exchanged.
static func swapped(me: Mesh, from: Material, to: Material) -> Mesh:
	var out: Mesh = me.duplicate()
	for s in out.get_surface_count():
		if out.surface_get_material(s) == from:
			out.surface_set_material(s, to)
	return out


static func has(n: String) -> bool:
	ensure()
	return _mesh.has(n)


static func place(n: String) -> Vector3:
	return _place.get(n, Vector3.ZERO)


static func names() -> Array:
	ensure()
	return _mesh.keys()


## A node that shows a model. `paint`: the colour of its painted parts.
static func node(n: String, paint = null, slot := "paint") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(n)
	mi.position = place(n)
	if paint != null:
		repaint(mi, paint, slot)
	return mi


static func repaint(mi: MeshInstance3D, c: Color, slot := "paint") -> void:
	var want: Material = Mats.of(slot)
	for s in mi.mesh.get_surface_count():
		if mi.mesh.surface_get_material(s) == want:
			mi.set_surface_override_material(s, Mats.paint(c))


## Several copies of one model in a single draw call.
static func many(n: String, places: Array, shadow := true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh(n)
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
