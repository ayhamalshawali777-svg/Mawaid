extends RefCounted
## Inverse kinematics: not the angles of an arm are given but the place its hand has to reach; the joints follow from that.


## The place of the elbow (or knee) between `a` and `b`; `bend` says to which side it points. If `b` is too far away the limb is
## stretched towards it, so ask reach() for the place where the hand really is.
static func joint(a: Vector3, b: Vector3, l1: float, l2: float, bend: Vector3) -> Vector3:
	var d := b - a
	var len := d.length()
	if len < 0.0001:
		return a + bend.normalized() * l1
	var u := d / len
	len = clampf(len, absf(l1 - l2) + 0.001, l1 + l2 - 0.0001)
	var along := (l1 * l1 - l2 * l2 + len * len) / (2.0 * len)
	var side := bend - u * bend.dot(u)
	if side.length() < 0.001:
		side = u.cross(Vector3.RIGHT if absf(u.x) < 0.9 else Vector3.UP)
	return a + u * along + side.normalized() * sqrt(maxf(l1 * l1 - along * along, 0.0))


## Where the end of the limb is: at `b`, or as near as it can get.
static func reach(a: Vector3, b: Vector3, l1: float, l2: float) -> Vector3:
	var d := b - a
	var len := d.length()
	var most := l1 + l2 - 0.0001
	return b if len <= most else a + d / len * most


## A bone from a to b for a model that hangs down from its joint (-y) and is one metre long; `front`: where its front looks.
static func bone(a: Vector3, b: Vector3, front: Vector3, thick := 1.0) -> Transform3D:
	var y := a - b
	var len := maxf(y.length(), 0.0001)
	y /= len
	var x := front - y * front.dot(y)
	if x.length() < 0.001:
		x = y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT)
	x = x.normalized()
	return Transform3D(Basis(x * thick, y * len, x.cross(y) * thick), a)


## The foot of somebody who walks. `p`: 0..1 through a step pair, `half`: half a step. Returns (forwards, up).
## In the first half the foot stands still on the ground while the body moves over it, in the second it swings ahead.
static func gait(p: float, half: float) -> Vector2:
	p = fposmod(p, 1.0)
	if p < 0.5:
		return Vector2(half * (1.0 - 4.0 * p), 0.0)
	var u := (p - 0.5) * 2.0
	return Vector2(-half + 2.0 * half * u * u * (3.0 - 2.0 * u), 0.15 * sin(PI * u) * minf(half * 3.0, 1.0))


## The two angles (turning about z, from +x upwards) of a digger's arm whose end shall be at `to` (x forwards, y up), seen from
## the foot of the boom. The elbow points up.
static func arm(to: Vector2, l1: float, l2: float) -> Vector2:
	var len := clampf(to.length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var a := acos(clampf((l1 * l1 + len * len - l2 * l2) / (2.0 * l1 * len), -1.0, 1.0))
	var e := acos(clampf((l1 * l1 + l2 * l2 - len * len) / (2.0 * l1 * l2), -1.0, 1.0))
	return Vector2(to.angle() + a, e - PI)
