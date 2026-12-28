extends SceneTree
## Melts every model into one surface for the shadow maps, welds it and adds coarser versions for far away:
##   godot --headless --path . -s tools/dev3d/make_shadows.gd      (after every change of a .glb)
const Models = preload("res://scripts/world3d/models.gd")
const Cars3D = preload("res://scripts/world3d/cars3d.gd")
const Machines = preload("res://scripts/world3d/machines.gd")
const Crowd = preload("res://scripts/world3d/crowd.gd")


func _init() -> void:
	Models.ensure()
	for n in Cars3D.LOOKS + ["police", "ambulance"]:              # the models that the game puts together from parts
		Models.union([n, n + "_x", n + "_w"])
	Models.union(["firetruck", "firetruck_w"])
	for n in ["tram_a", "tram_b", "tram_c"]:
		Models.union([n, n + "_w"] + (["pantograph"] if n == "tram_b" else []))
	var c := Crowd.new()
	Machines.new(c)
	var out := {}
	var before := 0
	var after := 0
	for n in Models.names():
		var me: Mesh = Models.mesh(n)
		if me.get_surface_count() < 2:
			continue
		var a := Models.melt(me)
		if a.get_surface_count() == 0:
			continue
		var arr := a.surface_get_arrays(0)
		var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var seen := {}
		var np := PackedVector3Array()
		var ni := PackedInt32Array()
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for k in range(0, idx.size(), 3):
			var t: Array = []
			for q in 3:
				var v := pts[idx[k + q]].snapped(Vector3.ONE * 0.002)
				if not seen.has(v):
					seen[v] = np.size()
					np.append(v)
				t.append(seen[v])
			if t[0] != t[1] and t[1] != t[2] and t[0] != t[2]:
				ni.append_array(t)
		var full := []
		full.resize(Mesh.ARRAY_MAX)
		full[Mesh.ARRAY_VERTEX] = np
		full[Mesh.ARRAY_INDEX] = ni
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, full)
		im.generate_lods(60, 25, [])
		var lods := {}
		for q in im.get_surface_lod_count(0):
			lods[im.get_surface_lod_size(0, q)] = im.get_surface_lod_indices(0, q)
		# (up close the full shape: a shadow that differs from its model by a centimetre draws spots on it)
		var sizes := lods.keys()
		sizes.sort()
		if OS.get_cmdline_user_args().has("list"):
			print(n, " ", ni.size() / 3, " ", sizes.slice(0, 4), " ", lods.values().slice(0, 4).map(func(x) -> int: return x.size() / 3))
		if not sizes.is_empty() and sizes[0] < 0.004:
			full[Mesh.ARRAY_INDEX] = lods[sizes[0]]
			lods.erase(sizes[0])
			sizes.pop_front()
		var im2 := ImporterMesh.new()
		im2.add_surface(Mesh.PRIMITIVE_TRIANGLES, full, [], lods)
		out[n] = im2.get_mesh()
		before += idx.size() / 3
		after += (full[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var res := Resource.new()
	res.set_meta("solids", out)
	print(out.size(), " models, ", before, " -> ", after, " triangles ", error_string(ResourceSaver.save(res, Models.SHADOWS, ResourceSaver.FLAG_COMPRESS)))
	c.free()
	quit()
