extends RefCounted
## The colours that the air gives to sunlight: the same physics as in sky.gdshader (Rayleigh and Mie scattering), for the
## sun lamp and for the haze in front of far hills.

const RAY := Vector3(0.0058, 0.0135, 0.0331)      # scattering per kilometre: blue is scattered 5.7 times as much as red
const MIE := 0.0040
const OZONE := Vector3(0.00065, 0.00188, 0.00008)
const R := 6371.0
const TOP := 6451.0


## How many atmospheres of air the light crosses when it comes from `mu` (sine of the height of the sun).
static func mass(mu: float) -> float:
	var m := maxf(mu, -0.02)
	return 1.0 / (m + 0.15 * pow(93.885 - rad_to_deg(acos(clampf(m, -1.0, 1.0))), -1.253))


static func _exp(v: Vector3) -> Vector3:
	return Vector3(exp(-v.x), exp(-v.y), exp(-v.z))


## What is left of white sunlight on the ground: white at noon, orange and red in the evening. The brightest part is 1.
static func sunlight(mu: float, haze := 1.0) -> Color:
	var m := mass(mu)
	var t := _exp(RAY * 8.0 * m + Vector3.ONE * MIE * haze * 1.1 * 1.2 * m + OZONE * 20.0 * m)
	var top := maxf(t.x, maxf(t.y, t.z))
	return Color(t.x / top, t.y / top, t.z / top)


## Light that the air itself sends from direction `d` when the sun stands at `s`.
static func scatter(d: Vector3, s: Vector3, power: float, haze := 1.0) -> Color:
	d.y = maxf(d.y, 0.004)
	d = d.normalized()
	var o := Vector3(0, R + 0.2, 0)
	var b := o.dot(d)
	var len := -b + sqrt(b * b - o.dot(o) + TOP * TOP)
	var mu := d.dot(s)
	var pr := 0.0596831 * (1.0 + mu * mu)
	var g := 0.78
	var pm := 0.1193662 * (1.0 - g * g) * (1.0 + mu * mu) / ((2.0 + g * g) * pow(maxf(1.0 + g * g - 2.0 * g * mu, 1e-4), 1.5))
	var sum := Vector3.ZERO
	var dr := 0.0
	var dm := 0.0
	var t0 := 0.0
	for k in range(1, 15):
		var u := k / 14.0
		var t1 := len * u * u
		var dt := t1 - t0
		var p := o + d * (t0 + dt * 0.5)
		t0 = t1
		var r := p.length()
		var h := maxf(r - R, 0.0)
		var er := exp(-h / 8.0)
		var em := exp(-h / 1.2)
		dr += er * dt * 0.5
		dm += em * dt * 0.5
		var m := mass((p / r).dot(s))
		var t := _exp(RAY * (dr + er * 8.0 * m) + Vector3.ONE * MIE * haze * 1.1 * (dm + em * 1.2 * m) + OZONE * m * 20.0)
		var more := _exp(RAY * (dr * 0.6 + er * 4.0 * minf(m, 8.0))) * 0.022
		sum += dt * (t * (RAY * er * pr + Vector3.ONE * MIE * haze * em * pm) + more * RAY * er)
		dr += er * dt * 0.5
		dm += em * dt * 0.5
	sum *= power
	return Color(sum.x, sum.y, sum.z)
