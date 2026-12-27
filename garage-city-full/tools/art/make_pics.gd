extends SceneTree
## Makes the finished pictures the game shows (res://assets/pics). Run it again, windowed, after changing the art
## (art.gd, icons.gd), the stages (levels.gd) or the letters on the garages, and commit the result:
##   godot --path . -s tools/art/make_pics.gd            (-- sprites: only the cars, trams, signs and icons)

const D = preload("res://scripts/core/data.gd")
const Art = preload("res://scripts/game/art.gd")
const S = preload("res://scripts/game/sprites.gd")
const Pics = preload("res://scripts/game/pics.gd")
const Trees = preload("res://scripts/game/tree_layer.gd")
const Lv = preload("res://scripts/core/levels.gd")
const Menu = preload("res://scripts/ui/menu.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const Save = preload("res://scripts/systems/save.gd")
const Render = preload("res://tools/art/render.gd")
const SpriteSheet = preload("res://tools/art/sprite_sheet.gd")
const Draw = preload("res://tools/art/stage_pictures.gd")
const TramArt = preload("res://scripts/game/tram_art.gd")
const Ach = preload("res://scripts/core/achievements.gd")
const DIR := "res://assets/pics/"
const SHARP := 1.5                 # pixels per unit of the stage and region pictures
const RADIUS := 12.0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	if OS.get_cmdline_user_args().has("sprites"):          # only the sprite bank
		await _sprites()
		quit()
		return
	var before: String = Save.get_setting("lang")
	await _sprites()
	for r in Lv.REGIONS:
		await _trees(str(r["theme"]))
	for lang in ["en", "ar"]:
		Save.set_setting("lang", lang)
		for type in D.TYPES.size():
			await _garage(type)
		for r in Lv.REGIONS.size():
			await _card("region%d_%s" % [r, lang], Menu.REGION_PIC, Draw.region_view(r, Lv.REGIONS[r]["theme"]))
	for id in Lv.LEVEL_COUNT:
		await _card("stage%d" % (id + 1), Menu.STAGE_PIC, Draw.stage_map(D.stage_by_id(id + 1)))
	Save.set_setting("lang", before)
	quit()


func _sprites() -> void:
	var img: Image = SpriteSheet.shapes()
	S.tex = ImageTexture.create_from_image(img)          # the art itself may use the simple shapes
	var got: Image = await Render.render(root, SpriteSheet.new(), Vector2i(S.SIZE.x, S.SIZE.y - S.CAR_Y))
	img.blit_rect(got, Rect2i(Vector2i.ZERO, got.get_size()), Vector2i(0, S.CAR_Y))
	Render.save(img, S.PICTURE, true, true)
	for n in range(1, Ach.PAINT["tram"].size()):
		TramArt.body = Ach.PAINT["tram"][n]
		var one := Render.Canvas.new(func(ci: CanvasItem) -> void: SpriteSheet.tram_only(ci))
		Render.save(await Render.render(root, one, Vector2i(S.TRAM_TILE.x * 8, S.TRAM_TILE.y * 4)), S.tram_picture(n), true, true)
	TramArt.body = TramArt.RED


func _trees(theme: String) -> void:
	var n := Render.Canvas.new(func(ci: CanvasItem) -> void:
		for v in Trees.VARIANTS:
			var sf := (float(v) + 0.5) / float(Trees.VARIANTS)
			Art.tree(ci, Vector2(v % Trees.SHEET.x, v / Trees.SHEET.x) * Trees.TILE + Trees.FOOT, Trees.BASE_RAD, sf, theme, Art.tree_kind(theme, sf)))
	n.scale = Vector2(Trees.PX, Trees.PX)
	Render.save(await Render.render(root, n, Vector2i(Trees.TILE * Trees.PX) * Trees.SHEET), DIR + "trees_%s.res" % theme, true, true)


func _garage(type: int) -> void:
	var n := Render.Canvas.new(func(ci: CanvasItem) -> void: Art.garage(ci, 0.0, -Pics.W2, Pics.W2, D.TYPES[type]["color"], type, Tr.font()))
	n.scale = Vector2(Pics.PX, Pics.PX)
	n.position = -Pics.GARAGE_BOX.position * Pics.PX
	Render.save(await Render.render(root, n, Vector2i(Pics.GARAGE_BOX.size * Pics.PX)), Pics.garage_path(type, Tr.is_ar()), true, true)


func _card(file: String, size: Vector2, fn: Callable) -> void:
	var n := Render.Canvas.new(func(ci: CanvasItem) -> void: fn.call(ci, size))
	n.scale = Vector2(SHARP, SHARP)
	var img: Image = await Render.render(root, n, Vector2i(size * SHARP))
	_round(img, RADIUS * SHARP)
	Render.save(img, DIR + file + ".res", false, false)


static func _round(img: Image, r: float) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for y in int(ceil(r)):
		for x in int(ceil(r)):
			var a := clampf(r + 0.5 - Vector2(r - x - 0.5, r - y - 0.5).length(), 0.0, 1.0)
			if a < 1.0:
				for p in [Vector2i(x, y), Vector2i(w - 1 - x, y), Vector2i(x, h - 1 - y), Vector2i(w - 1 - x, h - 1 - y)]:
					var c := img.get_pixelv(p)
					img.set_pixelv(p, Color(c.r, c.g, c.b, a))
