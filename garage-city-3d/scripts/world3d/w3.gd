extends RefCounted
## Between the map of the rules (pixels, 38 to a cell) and the 3D town (metres, 8 to a cell; x = east, z = south, y = up).

const D = preload("res://scripts/core/data.gd")
const CELL := 8.0
const K := 8.0 / 38.0
const COLS := D.COLS
const ROWS := D.ROWS
const ROAD_Y := 0.04          # the asphalt
const WALK_Y := 0.17          # the pavement
const WATER_Y := -0.85
const THEMES := ["meadow", "autumn", "oldtown", "desert", "snow"]


static func p(v: Vector2, h := 0.0) -> Vector3:
	return Vector3(v.x * K, h, v.y * K)


static func px(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z) / K


## Middle of a cell.
static func cell(i: int, h := 0.0) -> Vector3:
	return Vector3((i % COLS + 0.5) * CELL, h, (i / COLS + 0.5) * CELL)


## The turn that makes something built to face south (+z) face direction d (0 east, 1 west, 2 south, 3 north).
static func face(d: int) -> float:
	return [PI * 0.5, -PI * 0.5, 0.0, PI][d]


## The turn for a vehicle (built to drive towards +x) from its angle on the map.
static func yaw(map_angle: float) -> float:
	return -map_angle


static func dir3(d: int) -> Vector3:
	return [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][d]
