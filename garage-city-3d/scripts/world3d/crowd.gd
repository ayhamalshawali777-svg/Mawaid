extends Node3D
## Draws many copies of a few models that move every frame: list them with add(), then call flush().
## Shadows are cast by a simple twin of every model whose parts are melted into one (see Models.solid): instead of one draw
## call for each material and each of the four shadow maps there is one for each map.

const Models = preload("res://scripts/world3d/models.gd")
const IK = preload("res://scripts/world3d/ik.gd")

var _mm := {}                # key -> MultiMesh
var _n := {}                 # key -> how many this frame
var _twin := {}              # key -> MultiMesh of the shadow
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
	if cast and me.get_surface_count() > 1:
		var twin := MultiMesh.new()
		twin.transform_format = MultiMesh.TRANSFORM_3D
		twin.use_colors = tinted
		twin.mesh = Models.solid(me)
		twin.instance_count = 16
		twin.visible_instance_count = 0
		var si := MultiMeshInstance3D.new()
		si.multimesh = twin
		si.custom_aabb = mi.custom_aabb
		si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(si)
		_twin[key] = twin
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
		var mm: MultiMesh = _mm[k]
		mm.visible_instance_count = _n[k]
		if _twin.has(k):
			var tw: MultiMesh = _twin[k]
			if _n[k] > 0:
				if tw.instance_count != mm.instance_count:
					tw.instance_count = mm.instance_count
				var all := mm.buffer
				if not all.is_empty():            # (empty without a graphics card, in the tests)
					tw.buffer = all
			tw.visible_instance_count = _n[k]
		_n[k] = 0


# ------------------------------------------------------------------ people: a body, and limbs that inverse kinematics moves
const HIP := 0.875
const THIGH := 0.42
const SHIN := 0.40
const UPPER := 0.285
const FORE := 0.255
const STEP := 0.30                    # half a step in metres
const SHOE := Color(0.13, 0.11, 0.10)
## shirt, trousers, skin, long sleeves
const LOOKS := {"0": [Color("#D8403C"), Color("#2A3650"), Color("#D8A480"), false], "1": [Color("#3E78D0"), Color("#4A4A52"), Color("#B07850"), true], "2": [Color("#F0B830"), Color("#38445A"), Color("#8A5A3C"), false],
	"3": [Color("#48A068"), Color("#6A5A48"), Color("#E8BC98"), true], "4": [Color("#9A5AC0"), Color("#22262E"), Color("#D8A480"), false], "5": [Color("#F2F2EE"), Color("#3A5A88"), Color("#6A4430"), true],
	"w": [Color("#FF540A"), Color("#2A3A5A"), Color("#D8A480"), true], "m": [Color("#E8F4F4"), Color("#1F6E78"), Color("#D8A480"), true], "f": [Color("#C8A648"), Color("#B08E3A"), Color("#D09A78"), true]}
var near := true                      # from far away nobody sees knees and hands


## `swing`: -1..1 how far the legs are apart, `wave`: angle of the hands that work (0: they hang down), `step`: how far
## somebody has walked in step pairs (then the feet stand still on the ground), `hands`: places in the town that the
## [left, right] hand holds on to (null: it does what `wave` says).
func person(look: String, at: Vector3, yaw: float, swing := 0.0, wave := 0.0, sc := 1.0, step := NAN, hands := []) -> void:
	var walks := not is_nan(step)
	var drop := 0.035 - 0.022 * cos(step * TAU * 2.0) if walks else 0.012 + 0.05 * swing * swing
	var lean := Quaternion(Vector3(0, 0, 1), -0.05 if walks else (-0.10 if wave > 0.6 else 0.0))
	var t := Transform3D(Basis(Quaternion(Vector3.UP, yaw)).scaled(Vector3(sc, sc, sc)), at)
	var hip := Vector3(0, HIP - drop, 0)
	var body := Transform3D(Basis(lean), hip - Vector3(0, HIP, 0) + (Vector3(0, HIP, 0) - lean * Vector3(0, HIP, 0)))
	add("person_" + look, t * body)
	if not _mm.has("limb_thigh"):
		for n in ["thigh", "shin", "upper", "fore", "hand", "shoe"]:
			have("limb_" + n, Models.mesh("limb_" + n), true)
	var c: Array = LOOKS[look]
	var fwd := Vector3(1, 0, 0)
	for s: float in [-1.0, 1.0]:
		var g := IK.gait(step + (0.5 if s > 0.0 else 0.0), STEP) if walks else Vector2(swing * s * 0.25, 0.0)
		var a := hip + Vector3(0, 0, s * 0.082)
		var foot := IK.reach(a, Vector3(g.x, 0.08 + g.y, s * 0.09), THIGH, SHIN)
		var knee := IK.joint(a, foot, THIGH, SHIN, Vector3(1, 0, s * 0.12))
		add("limb_thigh", t * IK.bone(a, knee, fwd), c[1])
		add("limb_shin", t * IK.bone(knee, foot, fwd), c[1])
		if near:
			var toe := Quaternion(Vector3(0, 0, 1), (-2.6 * g.y * (1.0 if g.x < 0.0 else -0.7)) if walks else 0.0)
			add("limb_shoe", t * Transform3D(Basis(toe), foot), SHOE)
		var sh := body * Vector3(0, 1.375, s * 0.19)
		var k := 1 if s > 0.0 else 0
		var to: Vector3
		if hands.size() > k and hands[k] != null:
			to = t.affine_inverse() * (hands[k] as Vector3)
		elif wave > 0.3:                                 # both hands on the tool in front of the body
			var w := wave - (0.0 if s > 0.0 else 0.28)
			to = sh * Vector3(1, 1, 0.45) + Vector3(sin(w), -cos(w), 0) * 0.43
		else:
			var w := (-0.75 * (g.x / STEP) if walks else -swing * s * 0.5) + 0.06
			to = sh + Vector3(sin(w), -cos(w), s * 0.10) * (0.50 if walks else 0.525)
		var wrist := IK.reach(sh, to, UPPER, FORE)
		var elbow := IK.joint(sh, wrist, UPPER, FORE, Vector3(-1.0, -0.7, s * 0.45))
		add("limb_upper", t * IK.bone(sh, elbow, fwd), c[0])
		add("limb_fore", t * IK.bone(elbow, wrist, fwd), c[0] if c[3] else c[2])
		if near:
			add("limb_hand", t * Transform3D(IK.bone(elbow, wrist, fwd).basis.orthonormalized(), wrist), c[2])


## A dog that trots: `step` as above.
func dog(at: Vector3, yaw: float, step: float) -> void:
	var t := Transform3D(Basis(Quaternion(Vector3.UP, yaw)), at)
	add("dog", t * Transform3D(Basis(), Vector3(0, 0.012 * cos(step * TAU * 2.0), 0)))
	if not _mm.has("limb_paw"):
		have("limb_paw", Models.mesh("limb_paw"), true)
	for k in 4:
		var s := -1.0 if k % 2 == 0 else 1.0
		var front := k < 2
		var g := IK.gait(step + (0.0 if (s > 0.0) == front else 0.5), 0.13)
		var a := Vector3(0.17 if front else -0.20, 0.34, s * 0.058)
		add("limb_paw", t * IK.bone(a, a * Vector3(1, 0, 1) + Vector3(g.x, 0.02 + g.y * 0.6, 0), Vector3(1, 0, 0)), Color("#A8743E"))
