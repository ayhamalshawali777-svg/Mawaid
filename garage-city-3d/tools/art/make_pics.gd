extends SceneTree
## Makes the drawn pictures for the help pages and the album (res://assets/pics). Run it again, windowed, after changing the art
## (art.gd, icons.gd) and commit the result. The pictures of stages and regions come from tools/dev3d/make_pics3d.gd.
##   godot --path . -s tools/art/make_pics.gd            (-- sprites: only the cars, trams, signs and icons)

const D = preload("res://scripts/core/data.gd")
const Art = preload("res://scripts/game/art.gd")
const S = preload("res://scripts/game/sprites.gd")
const Pics = preload("res://scripts/game/pics.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const Save = preload("res://scripts/systems/save.gd")
const Render = preload("res://tools/art/render.gd")
const SpriteSheet = preload("res://tools/art/sprite_sheet.gd")
const TramArt = preload("res://scripts/game/tram_art.gd")
const Ach = preload("res://scripts/core/achievements.gd")
const DIR := "res://assets/pics/"


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	if OS.get_cmdline_user_args().has("sprites"):          # only the sprite bank
		await _sprites()
		quit()
		return
	var before: String = Save.get_setting("lang")
	await _sprites()
	for lang in ["en", "ar"]:
		Save.set_setting("lang", lang)
		for type in D.TYPES.size():
			await _garage(type)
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


func _garage(type: int) -> void:
	var n := Render.Canvas.new(func(ci: CanvasItem) -> void: Art.garage(ci, 0.0, -Pics.W2, Pics.W2, D.TYPES[type]["color"], type, Tr.font()))
	n.scale = Vector2(Pics.PX, Pics.PX)
	n.position = -Pics.GARAGE_BOX.position * Pics.PX
	Render.save(await Render.render(root, n, Vector2i(Pics.GARAGE_BOX.size * Pics.PX)), Pics.garage_path(type, Tr.is_ar()), true, true)
