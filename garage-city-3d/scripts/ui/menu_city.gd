extends Node2D
## The town behind the menus: a quiet evening scene with traffic driving around it.
## The town itself is a finished picture (33 000 shapes); only the cars are drawn while the game runs (a few calls).

const D = preload("res://scripts/core/data.gd")
const Art = preload("res://scripts/game/art.gd")
const S = preload("res://scripts/game/sprites.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const LoopPath = preload("res://scripts/ui/loop_path.gd")
const SCREEN := Vector2(1280, 720)
const HALF := 21.0                 # half width of a street
const CELL := 54.0
const LANE := 9.5
const CAR_SIZE := 1.45
const ROUND_TIME := 34.0           # seconds a car needs for one side loop; the big loop takes exactly twice as long
## [loop, start]: chosen so that no two cars ever meet where the loops cross
const CARS := [[0, 0.192], [0, 0.37], [0, 0.593], [0, 0.635], [0, 0.671], [0, 0.824], [0, 0.909], [1, 0.259], [1, 0.395], [1, 0.507],
	[1, 0.714], [2, 0.351], [2, 0.474], [2, 0.861], [2, 0.92]]

var _pic: Texture2D = null         # tools/art/town_picture.gd draws it; the phone must never do that itself (see tools/dev/draws.gd)
var _t := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_load_pic()
	S.ensure()


## The letters on the garages follow the language.
func _load_pic() -> void:
	var path := "res://assets/menu/town_%s.res" % ("ar" if Tr.is_ar() else "en")
	if ResourceLoader.exists(path):
		_pic = load(path)


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func _draw() -> void:
	if _pic == null:
		draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.12, 0.17, 0.24))
		return
	draw_texture_rect(_pic, Rect2(Vector2.ZERO, SCREEN), false)
	for i in CARS.size():
		var ring: int = CARS[i][0]
		var rc: Rect2 = LoopPath.RINGS[ring]
		var u: float = _t / ROUND_TIME
		var at: Array = LoopPath.at(rc, (float(CARS[i][1]) + (u * 0.5 if ring == 0 else -u)) * LoopPath.length(rc))
		var ang: float = at[1] + (0.0 if ring == 0 else PI)
		var fwd := Vector2.from_angle(ang)
		var pos: Vector2 = at[0] + Vector2(-fwd.y, fwd.x) * LANE
		S.glow(self, pos + fwd * 34.0, 34.0, Color(1.0, 0.93, 0.65, 0.33))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_car(pos, ang, i % 5)
		S.glow(self, pos - fwd * 15.0, 9.0, Color(1.0, 0.15, 0.1, 0.5))


## Like S.car, a little larger and in the dim evening light.
func _car(pos: Vector2, ang: float, kind: int) -> void:
	var sz := Vector2(S.CAR_TILE) / S.CAR_PX * CAR_SIZE
	var dst := Rect2(-sz * 0.5, sz)
	var row := func(col: int, line: int) -> Rect2: return Rect2(Vector2(col * S.CAR_TILE.x, S.CAR_Y + line * S.CAR_TILE.y), S.CAR_TILE)
	for part in [[Vector2(3, 5), 6, 0, Color(1, 1, 1, 0.7)], [Vector2(0, 3), kind, 3, Color(0.6, 0.66, 0.85)], [Vector2.ZERO, kind, 0, Color(0.72, 0.78, 0.95)]]:
		draw_set_transform(pos + part[0], ang, Vector2.ONE)
		draw_texture_rect_region(S.tex, dst, row.call(part[1], part[2]), part[3], false, false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
