extends Node2D
## The picture behind scripts/game/sprites.gd: shapes() makes the simple shapes, this node draws the cars and icons below them.

const D = preload("res://scripts/core/data.gd")
const Art = preload("res://scripts/game/art.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const TramArt = preload("res://scripts/game/tram_art.gd")
const Bank = preload("res://scripts/game/sprites.gd")
const SIZE := Bank.SIZE
const T := Bank.T
const R_IN := Bank.R_IN
const ARC_STEPS := Bank.ARC_STEPS
const RING_W := Bank.RING_W
const CAR_PX := Bank.CAR_PX
const CAR_TILE := Bank.CAR_TILE
const CAR_Y := Bank.CAR_Y
const ICON_Y := Bank.ICON_Y
const ICON_PX := Bank.ICON_PX
const ICON_LIST := Bank.ICON_LIST


func _draw() -> void:
	var S := CAR_PX
	var sz := Vector2(CAR_TILE)
	for k in 6:
		Art.car_body(self, Vector2(k * sz.x, 0) + sz * 0.5, S, D.TYPES[k]["color"], false, k)
		Art.car_body(self, Vector2(k * sz.x, 2.0 * sz.y) + sz * 0.5, S, D.TYPES[k]["color"], true, k)
		Art.car_wall(self, Vector2(k * sz.x, 3.0 * sz.y) + sz * 0.5, S, (D.TYPES[k]["color"] as Color).darkened(0.7))
	# a plain car for the private traffic, nearly white: it is tinted when drawn
	Art.car_body(self, Vector2(7.0 * sz.x, 0) + sz * 0.5, S, Color(0.84, 0.84, 0.86), false, 1)
	Art.car_wall(self, Vector2(7.0 * sz.x, 3.0 * sz.y) + sz * 0.5, S, Color(0.26, 0.26, 0.29))
	Art.car_shadow(self, Vector2(6.0 * sz.x, 0) + sz * 0.5, S)
	Art.car_wall(self, Vector2(6.0 * sz.x, sz.y) + sz * 0.5, S, Color(0.1, 0.08, 0.08))
	for k in ICON_LIST.size():
		var c := Vector2(k % 12, k / 12) * ICON_PX + Vector2(ICON_PX, ICON_PX) * 0.5 + Vector2(0, ICON_Y - CAR_Y)
		Icons.draw(self, ICON_LIST[k][1], c, ICON_PX * 0.4, ICON_LIST[k][2])
	var one := Vector2(S, S)
	for k in 29:
		draw_set_transform((Vector2(k % 8, k / 8) + Vector2(0.5, 0.5)) * Vector2(Bank.TRAM_TILE) + Vector2(0, Bank.TRAM_Y - CAR_Y), 0.0, one)
		_tram(self, k)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for k in 7:          # drawn four times as large, so everything (lines too) stays sharp
		var n := Node2D.new()
		n.position = Vector2(k * Bank.POLE_TILE.x, Bank.POLE_Y - CAR_Y) + Vector2(12, 33) * S
		n.scale = one
		n.draw.connect(_pole.bind(n, k))
		add_child(n)
	for k in Bank.PEOPLE:
		var n := Node2D.new()
		n.position = Vector2(k * Bank.PEOPLE_TILE.x, Bank.PEOPLE_Y - CAR_Y) + Vector2(4, 12) * S
		n.scale = one
		n.draw.connect(func() -> void: TramArt.person(n, Vector2.ZERO, k))
		add_child(n)


## The trams alone, in the paint TramArt.body.
static func tram_only(ci: CanvasItem) -> void:
	for k in 29:
		ci.draw_set_transform((Vector2(k % 8, k / 8) + Vector2(0.5, 0.5)) * Vector2(Bank.TRAM_TILE), 0.0, Vector2(CAR_PX, CAR_PX))
		_tram(ci, k)


static func _tram(ci: CanvasItem, k: int) -> void:
	if k < Bank.TRAM_ROOF:
		TramArt.slice(ci, k >= 12, k % 12)
	elif k < Bank.TRAM_SHADOW:
		TramArt.roof(ci, k - Bank.TRAM_ROOF)
	elif k == Bank.TRAM_SHADOW:
		Icons.rrp(ci, Rect2(-14.4, -7.2, 28.8, 14.4), Color.BLACK, 3.4)
	else:
		Icons.rrp(ci, Rect2(-2.5, -5.5, 5.0, 11.0), Color.WHITE, 0.6)


func _pole(n: Node2D, k: int) -> void:
	match k:
		0, 1:
			TramArt.mast(n, Vector2.ZERO, k == 1)
		2, 3:
			TramArt.camera(n, Vector2.ZERO, 1.0 if k == 2 else -1.0)
		_:
			TramArt.crossing_light(n, Vector2.ZERO, k - 4)


static func shapes() -> Image:
	var img := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	# tile (0,0): disc, (1,0): soft glow, (2,0): solid, (3..6,0): rings
	for y in T:
		for x in T:
			var d := Vector2(x + 0.5 - T * 0.5, y + 0.5 - T * 0.5).length()
			img.set_pixel(x, y, Color(1, 1, 1, clampf(R_IN + 0.5 - d, 0.0, 1.0)))
			img.set_pixel(T * 2 + x, y, Color.WHITE)
			for k in RING_W.size():
				img.set_pixel(T * (3 + k) + x, y, Color(1, 1, 1, _band(d, float(RING_W[k]))))
	# glow: 128 px at (0, 64)
	for y in 128:
		for x in 128:
			var g := Vector2(x + 0.5 - 64.0, y + 0.5 - 64.0).length() / 62.0
			var a := lerpf(1.0, 0.35, g / 0.35) if g < 0.35 else lerpf(0.35, 0.0, (g - 0.35) / 0.65)
			img.set_pixel(x, T + y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	# clock-wise arcs, 1/24 .. 24/24 of a circle, starting at the top: 12 per row at (128, 64) and (128, 128)
	for y in T:
		for x in T:
			var v := Vector2(x + 0.5 - T * 0.5, y + 0.5 - T * 0.5)
			var b := _band(v.length(), 0.27)
			if b <= 0.0:
				continue
			var turn := fposmod(v.angle() + PI * 0.5, TAU) / TAU
			for k in ARC_STEPS:
				if turn <= float(k + 1) / ARC_STEPS:
					img.set_pixel(128 + (k % 12) * T + x, T + (k / 12) * T + y, Color(1, 1, 1, b))
	return img


static func _band(d: float, w: float) -> float:
	var half := R_IN * w * 0.5
	return clampf(half + 0.5 - absf(d - (R_IN - half)), 0.0, 1.0)
