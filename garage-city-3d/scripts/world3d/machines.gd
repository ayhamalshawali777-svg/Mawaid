extends RefCounted
## Building machines put together from their moving parts. Everything is drawn into a crowd (see crowd.gd), frame by frame.

const Models = preload("res://scripts/world3d/models.gd")
const Mats = preload("res://scripts/world3d/mats.gd")
const IK = preload("res://scripts/world3d/ik.gd")

var crowd
## The way of the bucket's teeth: turn of the cab, distance from the boom's foot, height over the ground, tilt of the bucket.
## Boom and stick follow from that (inverse kinematics).
const DIG := [[0.0, 5.3, 0.55, 0.40], [0.0, 5.0, -0.28, 0.20], [0.0, 3.5, -0.38, -0.35], [0.0, 2.9, 0.40, -1.25], [0.0, 3.4, 1.9, -1.45], [1.7, 3.8, 2.3, -1.45], [1.78, 4.4, 1.9, 0.50], [0.5, 5.0, 1.6, 0.45]]
const TEETH := Vector2(-0.46, -0.64)          # from the joint of the bucket
const BOOM := Vector2(3.72, 0.12)             # the joints at the ends of boom and stick, and how high the boom's foot is
const STICK := 2.32
const FOOT := 1.58
const FOLDED := [0.0, 0.62, -2.35, -1.0]


func _init(c) -> void:
	crowd = c
	for k in ["flatbed", "lowloader", "workcar", "pickup", "mixer", "crane", "roller"]:
		var parts: Array = [k, k + "_w"]
		if Models.has(k + "_x"):
			parts.append(k + "_x")
		var me := Models.union(parts)
		if k in ["workcar", "pickup"]:
			me = Models.swapped(me, Mats.of("paint"), Mats.paint(Color(0.95, 0.55, 0.05)))
		crowd.have(k, me)
	crowd.have("dozer", Models.mesh("dozer"))
	var cable := CylinderMesh.new()
	cable.top_radius = 0.022
	cable.bottom_radius = 0.022
	cable.height = 1.0
	cable.radial_segments = 5
	cable.rings = 0
	cable.material = Mats.of("trim")
	crowd.have("cable", cable, false, false)


static func at(v: Vector3, r := Basis()) -> Transform3D:
	return Transform3D(r, v)


static func rz(a: float) -> Basis:
	return Basis(Vector3(0, 0, 1), a)


static func ry(a: float) -> Basis:
	return Basis(Vector3.UP, a)


func _place(n: String) -> Vector3:
	return Models.place(n)


func cable(a: Vector3, b: Vector3) -> void:
	var l := a.distance_to(b)
	if l < 0.02:
		return
	var up := (b - a) / l
	var x := up.cross(Vector3(0, 0, 1))
	if x.length() < 0.05:
		x = up.cross(Vector3(1, 0, 0))
	x = x.normalized()
	crowd.add("cable", Transform3D(Basis(x, up * l, x.cross(up)), (a + b) * 0.5))


# ------------------------------------------------------------------ excavator and breaker
func excavator(t: Transform3D, pose: Array, tool := "ex_bucket") -> void:
	crowd.add("excavator", t)
	var top := t * at(_place("excavator_top"), ry(pose[0]))
	crowd.add("excavator_top", top)
	var boom := top * at(_place("ex_boom"), rz(pose[1]))
	crowd.add("ex_boom", boom)
	var stick := boom * at(_place("ex_stick"), rz(pose[2]))
	crowd.add("ex_stick", stick)
	var end := stick * at(_place(tool), rz(pose[3]))
	crowd.add(tool, end)
	var foot := _place("ex_boom")
	for z in [-0.30, 0.30]:
		ram(top * Vector3(foot.x + 0.32, 0.10, foot.z + z), boom * Vector3(1.72, 0.60, z), 1.05)
	ram(boom * Vector3(1.72, 1.12, 0), stick * Vector3(-0.42, 0.50, 0), 1.25)
	ram(stick * Vector3(0.25, 0.50, 0), end * Vector3(0.30, 0.09, 0), 1.35)


## A hydraulic cylinder between two joints: the sleeve keeps its length, the rod slides out of it.
func ram(a: Vector3, b: Vector3, sleeve: float) -> void:
	var l := a.distance_to(b)
	var end := a.lerp(b, minf(sleeve / maxf(l, 0.01), 0.94))
	crowd.add("ex_tube", IK.bone(a, end, Vector3.UP))
	crowd.add("ex_rod", IK.bone(end, b, Vector3.UP))


## `time` runs while it works.
static func digging(time: float, speed := 0.42) -> Array:
	var u := fposmod(time * speed, 1.0) * DIG.size()
	var i := int(u)
	var f := smoothstep(0.0, 1.0, u - i)
	var a: Array = DIG[i % DIG.size()]
	var b: Array = DIG[(i + 1) % DIG.size()]
	return pose(lerpf(a[0], b[0], f), Vector2(lerpf(a[1], b[1], f), lerpf(a[2], b[2], f)), lerpf(a[3], b[3], f), TEETH)


## The angles [cab, boom, stick, tool] that bring the tip of the tool to `to` (x: in front of the boom's foot, y: height over
## the ground) while the tool is tilted by `tilt`; `tip`: from the joint of the tool to its tip.
static func pose(turn: float, to: Vector2, tilt: float, tip: Vector2) -> Array:
	var a := IK.arm(to - tip.rotated(tilt) - Vector2(0, FOOT), BOOM.length(), STICK)
	var boom := a.x - BOOM.angle()
	return [turn, boom, a.y + BOOM.angle(), tilt - (a.x + a.y)]


static func breaking(time: float, turn := 0.0, high := 0.0) -> Array:
	var hit := absf(sin(time * 26.0)) * 0.03
	return pose(turn + 0.14 * sin(time * 0.9), Vector2(4.9 + 0.25 * sin(time * 1.3), 0.02 + hit * 1.6 + high * 2.4), 0.0, Vector2(0.05, -1.85))


# ------------------------------------------------------------------ mobile crane: `load_at` = the place of the hook (null: folded)
func crane(t: Transform3D, load_at = null) -> void:
	crowd.add("crane", t)
	var foot := Vector3(0.1, 0.7, 0.25)
	if load_at == null:
		var top0 := t * at(_place("crane_top"), ry(0.0))
		crowd.add("crane_top", top0)
		crowd.add("crane_boom", top0 * at(foot, rz(0.02)))
		return
	var local: Vector3 = t.affine_inverse() * (load_at as Vector3) - _place("crane_top")
	var turn := atan2(-local.z, local.x)
	var top := t * at(_place("crane_top"), ry(turn))
	crowd.add("crane_top", top)
	var reach := maxf(Vector2(local.x, local.z).length() - 0.1, 1.2)
	var tall := maxf(local.y + 2.2 - foot.y, 3.4)
	var l := clampf(Vector2(reach, tall).length(), 5.6, 10.6)
	var el := acos(clampf(reach / l, 0.1, 0.98))
	var boom := top * at(foot, rz(el))
	crowd.add("crane_boom", boom)
	crowd.add("crane_boom2", boom * at(Vector3(l - 5.35, 0, 0)))
	var tip := boom * Vector3(l, 0, 0)
	var h: Vector3 = load_at
	cable(tip, h + Vector3(0, 0.4, 0))
	crowd.add("hook", at(h))


# ------------------------------------------------------------------ tower crane: the hook hangs from a trolley
func tower(base: Vector3, sections: int, grown: float, load_at: Vector3) -> void:
	crowd.add("tc_base", at(base))
	var n := int(ceilf(sections * grown))
	for k in n:
		crowd.add("tc_mast", at(base + Vector3(0, 0.4 + 2.4 * k - (1.0 - grown) * 2.4 * float(k == n - 1), 0)))
	var top_y := 0.4 + 2.4 * sections * grown
	var top := base + Vector3(0, top_y, 0)
	var d := load_at - top
	var turn := atan2(-d.z, d.x)
	crowd.add("tc_top", at(top, ry(turn)))
	if grown < 1.0:
		return
	var out := clampf(Vector2(d.x, d.z).length(), 1.5, 14.6)
	var tr := top + ry(turn) * Vector3(out, 1.5, 0)
	for z in [-0.16, 0.16]:
		cable(tr + ry(turn) * Vector3(0, 0, z), load_at + ry(turn) * Vector3(0, 0.4, z * 0.5))
	crowd.add("hook", at(load_at))


# ------------------------------------------------------------------ road machines
func dozer(t: Transform3D, working: bool, time: float) -> void:
	crowd.add("dozer", t)
	crowd.add("dozer_blade", t * at(Vector3(0, 0.0 if working else 0.42, 0), rz(0.02 * sin(time * 3.0) if working else 0.0)))


func roller(t: Transform3D) -> void:
	crowd.add("roller", t)


func paver(t: Transform3D) -> void:
	crowd.add("paver", t)


func mixer(t: Transform3D, time: float) -> void:
	crowd.add("mixer", t)
	crowd.add("mixer_drum", t * at(_place("mixer_drum"), Basis(Vector3(1, 0, 0), time * 1.4)))


func lorry(t: Transform3D, load_name := "") -> void:
	crowd.add("flatbed", t)
	if load_name != "":
		crowd.add(load_name, t)
