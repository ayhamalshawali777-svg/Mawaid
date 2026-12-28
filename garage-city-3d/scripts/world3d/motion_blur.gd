extends CompositorEffect
## Motion blur for the moving camera (see motion_blur.glsl). Runs on the graphics card right after the town is drawn.

var strength := 0.42
var _rd: RenderingDevice
var _shader := RID()
var _pipe := RID()
var _smooth := RID()
var _last := Projection()
var _ready_ := false
var _copy := RID()
var _copy_size := Vector2i.ZERO


func _init() -> void:
	effect_callback_type = CompositorEffect.EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_color = true
	access_resolved_depth = true
	RenderingServer.call_on_render_thread(_make)


func _make() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return
	var file: RDShaderFile = load("res://shaders/motion_blur.glsl")
	if file == null or file.get_spirv() == null:
		return
	_shader = _rd.shader_create_from_spirv(file.get_spirv())
	if _shader.is_valid():
		_pipe = _rd.compute_pipeline_create(_shader)
	var st := RDSamplerState.new()
	st.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	st.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_smooth = _rd.sampler_create(st)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd != null:
		for r: RID in [_copy, _shader, _smooth]:
			if r.is_valid():
				_rd.free_rid(r)


func _render_callback(_type: int, data: RenderData) -> void:
	if _rd == null or not _pipe.is_valid():
		return
	var bufs := data.get_render_scene_buffers() as RenderSceneBuffersRD
	var scene := data.get_render_scene_data() as RenderSceneDataRD
	if bufs == null or scene == null:
		return
	var size := bufs.get_internal_size()
	if size.x < 8 or size.y < 8:
		return
	var view := Projection(scene.get_cam_transform().affine_inverse())
	var now := Projection.create_depth_correction(true) * scene.get_cam_projection() * view
	var back := _last * now.inverse()
	var first := not _ready_
	_last = now
	_ready_ = true
	if first or strength <= 0.0 or _still(back):
		return
	var color := bufs.get_color_layer(0)
	var depth := bufs.get_depth_layer(0)
	if _copy_size != size or not _copy.is_valid():
		if _copy.is_valid():
			_rd.free_rid(_copy)
		var f := RDTextureFormat.new()
		f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
		f.width = size.x
		f.height = size.y
		f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
		_copy = _rd.texture_create(f, RDTextureView.new())
		_copy_size = size
	_pass(depth, color, _copy, back, size, strength)
	_pass(depth, _copy, color, back, size, 0.0)                  # and back (strength 0 copies)


func _pass(depth: RID, from: RID, to: RID, back: Projection, size: Vector2i, much: float) -> void:
	var u: Array[RDUniform] = []
	for k in 3:
		var q := RDUniform.new()
		q.binding = k
		q.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE if k == 2 else RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		if k < 2:
			q.add_id(_smooth)
		q.add_id([depth, from, to][k])
		u.append(q)
	var push := PackedFloat32Array()
	for c in 4:
		for r in 4:
			push.append(back[c][r])
	push.append_array([float(size.x), float(size.y), much, size.y * 0.032])
	var bytes := push.to_byte_array()
	var set_ := UniformSetCacheRD.get_cache(_shader, 0, u)
	var l := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(l, _pipe)
	_rd.compute_list_bind_uniform_set(l, set_, 0)
	_rd.compute_list_set_push_constant(l, bytes, bytes.size())
	_rd.compute_list_dispatch(l, (size.x + 7) / 8, (size.y + 7) / 8, 1)
	_rd.compute_list_end()


## The camera did not move: nothing to do.
static func _still(m: Projection) -> bool:
	for p: Vector2 in [Vector2(-0.9, -0.9), Vector2(0.9, 0.9), Vector2(0, 0)]:
		var a := m * Vector4(p.x, p.y, 0.004, 1.0)
		if a.w == 0.0 or Vector2(a.x / a.w - p.x, a.y / a.w - p.y).length() > 0.0012:
			return false
	return true
