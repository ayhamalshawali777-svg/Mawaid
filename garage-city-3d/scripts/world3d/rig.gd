extends Node3D
## The camera: it looks at a point of the town from a distance, can turn around it, tilt, and come down to street level.

const W3 = preload("res://scripts/world3d/w3.gd")
const FOV := 38.0
const NEAR := 11.0
const PITCH_FAR := 1.08

var bars := Vector2(60, 94)            # what the HUD covers above and below
var _home_z := 0.0

var cam := Camera3D.new()
var field := Rect2()                   # the town in metres
var land
var focus := Vector3.ZERO              # where it wants to be ...
var dist := 60.0
var yaw := 0.0
var pitch := 1.0                      # radians down from the horizon
var far := 200.0
var s_focus := Vector3.ZERO            # ... and where it is right now
var s_dist := 60.0
var s_yaw := 0.0
var s_pitch := 0.95
var _turn := Quaternion()              # the turn of the camera; it glides to its goal on the shortest arc (slerp)
var shake := Vector3.ZERO
var home_pitch := 0.95
var auto_tilt := true                  # the tilt follows the distance until the player sets it


func setup(rect: Rect2, ground) -> void:
	field = rect
	land = ground
	cam.fov = FOV
	cam.near = 0.3
	cam.far = 1500.0
	add_child(cam)
	measure()
	whole_town()
	snap()


## The distance from which the whole town is in the picture, between the two bars of the screen, and where to look then.
func measure() -> void:
	var size := Vector2(1280, 720)
	if cam.is_inside_tree():
		size = cam.get_viewport().get_visible_rect().size
	var th := tan(deg_to_rad(FOV * 0.5))
	var asp := size.x / maxf(size.y, 1.0)
	var top := (1.0 - 2.0 * (bars.x + 16.0) / size.y) * th
	var low := (1.0 - 2.0 * (bars.y + 10.0) / size.y) * th
	var sn := sin(PITCH_FAR)
	var cs := cos(PITCH_FAR)
	var h := field.size.y * 0.5 + 2.0
	var w := field.size.x * 0.5 + 2.0
	var a := NEAR
	var b := 900.0
	for _k in 30:
		var d := (a + b) * 0.5
		# the near edge touches the lower bar when the camera looks at `z` metres behind the middle
		var z := low * d / (sn + low * cs)               # from the look-at point to the near edge
		var depth := d - z * cs
		var back := z - 2.0 * h                          # the far edge
		if z > 0.0 and -back * sn <= top * (d - back * cs) and w <= 0.97 * th * asp * depth:
			b = d
			_home_z = h - z
		else:
			a = d
	far = b


func snap() -> void:
	s_focus = focus
	s_dist = dist
	_turn = goal()
	_angles()
	_place()


func tilt_for(d: float) -> float:
	return lerpf(0.62, PITCH_FAR, clampf(inverse_lerp(NEAR * 2.0, far, d), 0.0, 1.0))


func clamp_all() -> void:
	dist = clampf(dist, NEAR, far * 1.15)
	pitch = clampf(pitch, 0.10, 1.50)
	if auto_tilt:
		pitch = tilt_for(dist)
	var m := 6.0
	focus.x = clampf(focus.x, field.position.x - m, field.end.x + m)
	focus.z = clampf(focus.z, field.position.y - m, field.end.y + m)
	focus.y = 0.0


func update(delta: float) -> void:
	clamp_all()
	var k := 1.0 - exp(-delta * 13.0)
	s_focus = s_focus.lerp(focus, k)
	s_dist = lerpf(s_dist, dist, k)
	_turn = _turn.slerp(goal(), k).normalized()
	_angles()
	_place()


## Turn and tilt that the player asked for, as one rotation.
func goal() -> Quaternion:
	return Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, -pitch)


func _angles() -> void:
	var d := _turn * Vector3(0, 0, 1)
	s_yaw = atan2(d.x, d.z)
	s_pitch = asin(clampf(d.y, -1.0, 1.0))


func _place() -> void:
	var dir := _turn * Vector3(0, 0, 1)
	var at := s_focus + dir * s_dist
	if land != null:                                    # never inside a hill
		at.y = maxf(at.y, land.height(at.x, at.z) + 1.6)
	cam.position = at + shake
	cam.look_at_from_position(cam.position, s_focus + Vector3(0, 0.6, 0) + shake)
	cam.near = clampf(s_dist * 0.02, 0.12, 1.5)


# ------------------------------------------------------------------ between the screen and the town
## The place on the ground (metres) under a point of the screen.
func ground_at(screen: Vector2) -> Vector3:
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	if d.y > -0.02:
		d.y = -0.02
	return o - d * (o.y / d.y)


func on_screen(at: Vector3) -> Vector2:
	return cam.unproject_position(at)


func visible_point(at: Vector3) -> bool:
	return not cam.is_position_behind(at)


## Drags the ground along with the pointer.
func drag(from: Vector2, to: Vector2) -> void:
	var a := ground_at(from)
	var b := ground_at(to)
	var d := a - b
	if d.length() > s_dist * 1.5:
		d = d.normalized() * s_dist * 1.5
	focus += Vector3(d.x, 0, d.z)
	clamp_all()
	s_focus = focus
	_place()


func turn(d: Vector2) -> void:
	yaw -= d.x * 0.006
	pitch += d.y * 0.005
	auto_tilt = false
	clamp_all()


## Closer (factor > 1) or further away, keeping the place under `screen` where it is.
func zoom(factor: float, screen: Vector2) -> void:
	var before := ground_at(screen)
	var old := dist
	dist = clampf(dist / factor, NEAR, far * 1.15)
	if is_equal_approx(old, dist):
		return
	var u := 1.0 - dist / old
	if before.distance_to(s_focus) < s_dist * 2.0:
		focus += (Vector3(before.x, 0, before.z) - focus) * u
	clamp_all()


func whole_town() -> void:
	focus = Vector3(field.get_center().x, 0, field.get_center().y + _home_z)
	dist = far
	yaw = 0.0
	auto_tilt = true
	clamp_all()
