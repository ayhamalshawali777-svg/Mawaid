extends Node3D
## Draws many copies of a few models that move every frame: list them with add(), then call flush().

const Models = preload("res://scripts/world3d/models.gd")

var _mm := {}                # key -> MultiMesh
var _n := {}                 # key -> how many this frame
var shadow := true


## Registers a mesh under a name.
func have(key: String, me: Mesh, tinted := false, cast := true) -> void:
	if _mm.has(key):
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = tinted
	mm.mesh = me
	mm.instance_count = 16
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(-100, -20, -100), Vector3(600, 80, 450))
	if not cast:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_mm[key] = mm
	_n[key] = 0


func add(key: String, at: Transform3D, col = null) -> void:
	if not _mm.has(key):
		have(key, Models.mesh(key))
	var mm: MultiMesh = _mm[key]
	var n: int = _n[key]
	if n >= mm.instance_count:                      # room for more: the buffer has to be filled again
		var old: Array = []
		var cols: Array = []
		for k in n:
			old.append(mm.get_instance_transform(k))
			if mm.use_colors:
				cols.append(mm.get_instance_color(k))
		mm.instance_count = n * 2
		for k in n:
			mm.set_instance_transform(k, old[k])
			if mm.use_colors:
				mm.set_instance_color(k, cols[k])
	mm.set_instance_transform(n, at)
	if col != null and mm.use_colors:
		mm.set_instance_color(n, col)
	_n[key] = n + 1


func flush() -> void:
	for k in _mm:
		(_mm[k] as MultiMesh).visible_instance_count = _n[k]
		_n[k] = 0


# ------------------------------------------------------------------ people: a body, two legs and two arms that swing
## `swing`: -1..1 how far the legs are apart, `wave`: angle of one arm (somebody who works).
func person(look: String, at: Vector3, yaw: float, swing := 0.0, wave := 0.0, sc := 1.0) -> void:
	var b := Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc))
	var t := Transform3D(b, at + Vector3(0, absf(swing) * 0.03, 0))
	add("person_" + look, t)
	for s in [-1.0, 1.0]:
		add("leg_" + look, t * Transform3D(Basis(Vector3(0, 0, 1), swing * s * 0.6), Vector3(0, 0.88, s * 0.085)))
		var arm: float = -swing * s * 0.5 + (wave if s > 0.0 else 0.0)
		add("arm_" + look, t * Transform3D(Basis(Vector3(0, 0, 1), arm), Vector3(0, 1.38, s * 0.225)))
