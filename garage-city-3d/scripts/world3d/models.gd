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
			me.resource_name = String(n.name)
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
	out.resource_name = key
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


const SHADOWS := "res://assets/3d/shadows.res"       # made by tools/dev3d/make_shadows.gd
static var _solid := {}
static var _ready_made := {}


## The shape of a model for the shadow maps: everything that lets no light through melted into a single surface, leaves
## (whose gaps the light does pass) with their own material.
static func solid(me: Mesh) -> Mesh:
	if _solid.has(me):
		return _solid[me]
	if _ready_made.is_empty():
		_ready_made = {"": null}
		if ResourceLoader.exists(SHADOWS):
			_ready_made = (load(SHADOWS) as Resource).get_meta("solids")
	var made: ArrayMesh = _ready_made.get(me.resource_name)
	if made != null:                                    # (melted beforehand, with coarser versions for far away)
		made = made.duplicate()
		made.surface_set_material(0, dark())
		_solid[me] = _with_leaves(made, me)
		return _solid[me]
	_solid[me] = _with_leaves(melt(me), me)
	return _solid[me]


static func _soft(m: Material) -> bool:
	return m is ShaderMaterial and (m as ShaderMaterial).shader.resource_path.get_file().get_basename() in ["foliage", "frond", "blade", "feather"]


static func _with_leaves(out: ArrayMesh, me: Mesh) -> ArrayMesh:
	for s in me.get_surface_count():
		if _soft(me.surface_get_material(s)):
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, me.surface_get_arrays(s))
			out.surface_set_material(out.get_surface_count() - 1, me.surface_get_material(s))
	return out


## Everything of a model that lets no light through, as one surface.
static func melt(me: Mesh) -> ArrayMesh:
	var pts := PackedVector3Array()
	var idx := PackedInt32Array()
	var out := ArrayMesh.new()
	for s in me.get_surface_count():
		var m := me.surface_get_material(s)
		if m is StandardMaterial3D and (m as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			continue
		if _soft(m):
			continue
		var a := me.surface_get_arrays(s)
		var from := pts.size()
		pts.append_array(a[Mesh.ARRAY_VERTEX])
		if a[Mesh.ARRAY_INDEX] == null:
			for k in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
				idx.append(from + k)
		else:
			for k: int in a[Mesh.ARRAY_INDEX]:
				idx.append(from + k)
	if not pts.is_empty():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pts
		arr[Mesh.ARRAY_INDEX] = idx
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(0, dark())
	return out


static var _dark: StandardMaterial3D


static func dark() -> StandardMaterial3D:
	if _dark == null:
		_dark = Mats.plain(Color.BLACK)
		_dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _dark


## Lets a node of a building cast its shadow through the twin of its model.
static func shade(mi: MeshInstance3D) -> MeshInstance3D:
	if mi.mesh.get_surface_count() > 1:
		var s := MeshInstance3D.new()
		s.mesh = solid(mi.mesh)
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		s.set_meta("shadow", true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(s)
	return mi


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
	elif mm.mesh.get_surface_count() > 1:
		var twin := MultiMesh.new()
		twin.transform_format = MultiMesh.TRANSFORM_3D
		twin.mesh = solid(mm.mesh)
		twin.instance_count = places.size()
		for i in places.size():
			twin.set_instance_transform(i, places[i])
		var si := MultiMeshInstance3D.new()
		si.multimesh = twin
		si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(si)
	return mi
