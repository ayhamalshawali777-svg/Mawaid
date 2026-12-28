extends RefCounted
## Renders vector art into pictures. Only for the tools on the developer's computer, never in the game.


class Canvas extends Node2D:
	var fn: Callable

	func _init(f: Callable) -> void:
		fn = f

	func _draw() -> void:
		fn.call(self)


## Draws `node` into a transparent picture of `size` pixels and returns it with straight (not premultiplied) colours.
static func render(host: Node, node: Node2D, size: Vector2i) -> Image:
	var a := SubViewport.new()
	a.size = size
	a.transparent_bg = true
	a.disable_3d = true
	a.world_2d = World2D.new()
	a.render_target_update_mode = SubViewport.UPDATE_ONCE
	a.add_child(node)
	host.add_child(a)
	# second pass: a transparent target collects premultiplied colours; divide them again
	var b := SubViewport.new()
	b.size = size
	b.transparent_bg = true
	b.disable_3d = true
	b.world_2d = World2D.new()
	b.render_target_update_mode = SubViewport.UPDATE_ONCE
	var sp := Sprite2D.new()
	sp.centered = false
	sp.texture = a.get_texture()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nrender_mode blend_disabled, unshaded;\nvoid fragment() { vec4 c = texture(TEXTURE, UV); COLOR = vec4(c.a > 0.003 ? c.rgb / c.a : c.rgb, c.a); }"
	var m := ShaderMaterial.new()
	m.shader = sh
	sp.material = m
	b.add_child(sp)
	host.add_child(b)
	await RenderingServer.frame_post_draw
	if not is_instance_valid(b):
		return null
	b.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if not is_instance_valid(b):
		return null
	var img := b.get_texture().get_image()
	a.queue_free()
	b.queue_free()
	if img == null or img.is_empty():
		return null
	img.convert(Image.FORMAT_RGBA8)
	img.fix_alpha_edges()
	return img


static func save(img: Image, path: String, lossless: bool, mipmaps: bool) -> void:
	if mipmaps:
		img.generate_mipmaps()
	var t := PortableCompressedTexture2D.new()
	t.keep_compressed_buffer = true
	t.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS if lossless else PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, 0.92)
	var err := ResourceSaver.save(t, path)
	print(path, " ", img.get_size(), " ", error_string(err))


## Transparent round corners.
static func round_off(img: Image, r: float) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for y in int(ceil(r)):
		for x in int(ceil(r)):
			var a := clampf(r + 0.5 - Vector2(r - x - 0.5, r - y - 0.5).length(), 0.0, 1.0)
			if a < 1.0:
				for p in [Vector2i(x, y), Vector2i(w - 1 - x, y), Vector2i(x, h - 1 - y), Vector2i(w - 1 - x, h - 1 - y)]:
					var c := img.get_pixelv(p)
					img.set_pixelv(p, Color(c.r, c.g, c.b, a))
