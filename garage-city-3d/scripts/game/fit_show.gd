extends RefCounted
## The small jobs with a crew of their own: putting up and taking down speed cameras and stations, delivering a tram and
## taking one away. The vehicles drive in from the edge of the map, do the work step by step and drive off again.
## Construction keeps the list and the money; this file knows where everybody is and how far they are (works3d.gd draws it).

const D = preload("res://scripts/core/data.gd")
const CELL := D.CELL

const SPEED := 190.0               # px a second on the way
const RADAR := 4
const STOP := 5
const TRAM := 6
const RADAR_OFF := 14
const STOP_OFF := 15
const TRAM_OFF := 16
const WORK := {4: 3.0, 5: 4.6, 6: 6.0, 14: 3.4, 15: 5.6, 16: 6.0}      # seconds of work once the crew is there
## the vehicles of a job and how far before the site each of them parks
const CREW := {4: [["pickup", 24.0]], 5: [["crane", 36.0], ["flat_steel", 90.0]], 6: [["crane", 66.0], ["loader", 150.0]],
	14: [["pickup", 24.0]], 15: [["crane", 36.0], ["flat", 90.0]], 16: [["crane", 66.0], ["loader", 150.0]]}


## Gives a job its way in. `route` = cells from the edge of the map to the site.
static func prepare(f: Dictionary, entry: Vector2, route: Array) -> void:
	var pts: Array = [entry]
	var cum: Array = [0.0]
	for c in route:
		var p := (Vector2(c) + Vector2(0.5, 0.5)) * CELL
		var step: float = p.distance_to(pts[pts.size() - 1])
		if step < 1.0:
			continue
		cum.append(float(cum[cum.size() - 1]) + step)
		pts.append(p)
	f["pts"] = pts
	f["cum"] = cum
	f["len"] = cum[cum.size() - 1]
	f["in"] = (float(f["len"]) + 30.0) / SPEED
	f["dur"] = float(f["in"]) + float(WORK[int(f["c"])])


## How far the work itself is (0..1); below 0 the crew is still on its way.
static func progress(f: Dictionary) -> float:
	if float(f["t"]) < float(f["in"]):
		return -1.0
	return clampf((float(f["t"]) - float(f["in"])) / (float(f["dur"]) - float(f["in"])), 0.0, 1.0)


## A point of the way, u px from the edge of the map (straight on before its start).
static func _at(f: Dictionary, u: float) -> Vector2:
	var pts: Array = f["pts"]
	var cum: Array = f["cum"]
	if pts.size() < 2:
		return pts[0]
	var k := 0
	while k < cum.size() - 2 and float(cum[k + 1]) < u:
		k += 1
	var seg: float = maxf(float(cum[k + 1]) - float(cum[k]), 0.001)
	return (pts[k] as Vector2).lerp(pts[k + 1], minf((u - float(cum[k])) / seg, 1.0))


static func _angle(f: Dictionary, u: float) -> float:
	return (_at(f, u + 8.0) - _at(f, u - 8.0)).angle() if u < float(f["len"]) - 1.0 else (_at(f, u) - _at(f, u - 8.0)).angle()


## Where a vehicle of the crew is: [position, angle].
static func _vehicle(f: Dictionary, n: int) -> Array:
	var spot: float = float(f["len"]) - float(CREW[int(f["c"])][n][1])
	if f.has("gone"):                    # on the way home: turns round first
		var g: float = float(f["gone"])
		var u2: float = spot - maxf(0.0, g - 0.5) * SPEED
		return [_at(f, u2), _angle(f, u2) + PI * clampf(g / 0.5, 0.0, 1.0)]
	var u: float = minf(spot, spot - (float(f["in"]) - float(f["t"])) * SPEED)
	return [_at(f, u), _angle(f, u)]


static func left_map(f: Dictionary) -> bool:
	return (float(f["gone"]) - 0.5) * SPEED > float(f["len"]) + 40.0


## What lies on the lorry: how many pieces (of three) have been unloaded or loaded.
static func _pieces(f: Dictionary, p: float) -> Array:
	var c := int(f["c"])
	var out: Array = []
	for k in 3:
		var a: float = 0.06 + 0.3 * k                     # every tram section swings through the air in its own time
		var q: float = clampf((p - a) / 0.26, 0.0, 1.0)
		out.append(q if c == TRAM else 1.0 - q)           # 0 = on the lorry, 1 = on the track
	return out
