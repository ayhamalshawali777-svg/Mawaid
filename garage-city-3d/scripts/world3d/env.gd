extends Node3D
## Sky, sun, moon, weather and the picture quality.

const Save = preload("res://scripts/systems/save.gd")
const Mats = preload("res://scripts/world3d/mats.gd")
const Air = preload("res://scripts/world3d/air.gd")
const MotionBlur = preload("res://scripts/world3d/motion_blur.gd")

var world := WorldEnvironment.new()
var env := Environment.new()
var sun := DirectionalLight3D.new()
var moon := DirectionalLight3D.new()
var flash := OmniLight3D.new()
var sky_mat := ShaderMaterial.new()
var cam_attr := CameraAttributesPractical.new()
var weather := "clear"
var theme := "meadow"
var night := 0.0                # 0 day .. 1 night
var power := 1.0
var hour := 12.0
var rain: GPUParticles3D
var snow: GPUParticles3D
var dust: GPUParticles3D
var _fog := 0.0009
var _bolt := 9.0
var _shown_hour := -99.0
signal thunder
var _sky_h := -1.0
var _far := Color(0.62, 0.76, 0.92)            # colour of the air in front of far hills
var _far_e := 1.0
const SKY_POWER := 9.0
var blur := MotionBlur.new()


func setup(theme_name: String, weather_name: String) -> void:
	theme = theme_name
	weather = weather_name
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES      # the film curve of the cinema: deep shadows, lights that burn out softly
	env.tonemap_white = 7.0
	env.adjustment_enabled = true
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sky_affect = 0.0
	world.environment = env
	world.camera_attributes = cam_attr
	world.compositor = Compositor.new()
	world.compositor.compositor_effects = [blur]
	add_child(world)
	for l: DirectionalLight3D in [sun, moon]:
		l.shadow_enabled = true
		l.shadow_bias = 0.04
		l.shadow_normal_bias = 2.4
		l.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		l.directional_shadow_blend_splits = true
		l.light_angular_distance = 0.0            # (the soft edge comes from the filter: measured penumbras draw a grid of dots)
		add_child(l)
	moon.light_color = Color(0.55, 0.68, 1.0)
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	moon.rotation_degrees = Vector3(-52, 38, 0)
	take_over()
	_weather_nodes()
	quality()
	set_hour(9.0, 1.0)


## The weather is known to all materials at once, so only one town can set it: the one that is on the screen.
func take_over() -> void:
	RenderingServer.global_shader_parameter_set("wet", 1.0 if weather in ["rain", "storm"] else 0.0)
	RenderingServer.global_shader_parameter_set("snow", 1.0 if weather == "snow" or theme == "snow" else 0.0)
	RenderingServer.global_shader_parameter_set("wind", {"storm": 2.1, "rain": 1.25, "sand": 1.7, "snow": 0.8, "fog": 0.55, "nightfog": 0.5, "night": 0.9}.get(weather, 1.0))
	RenderingServer.global_shader_parameter_set("power", 1.0)


## Low / medium / high (the settings).
func quality() -> void:
	var q: int = int(Save.get_setting("quality"))
	env.ssao_enabled = q >= 1
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.2
	env.ssil_enabled = q >= 2
	env.ssr_enabled = false
	env.glow_enabled = q >= 1
	env.glow_intensity = 0.55
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT if q < 0 else Environment.GLOW_BLEND_MODE_ADDITIVE
	env.volumetric_fog_enabled = q >= 2                  # light becomes visible in the air: shafts between the houses
	env.volumetric_fog_length = 200.0
	env.volumetric_fog_detail_spread = 1.6
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_ambient_inject = 0.05
	env.volumetric_fog_sky_affect = 0.0
	var rays: bool = q >= 1 and bool(Save.get_setting("rays"))
	RenderingServer.global_shader_parameter_set("rt_on", (2.0 if q >= 2 else 1.0) if rays else 0.0)
	blur.enabled = q >= 1 and bool(Save.get_setting("motion_blur"))
	sun.directional_shadow_mode = [DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS][q]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 8192][q], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][q])
	var vp := get_viewport()
	if vp != null:
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
		vp.scaling_3d_scale = 0.8 if q == 0 else 1.0


## Everything a time of day looks like. `pw`: 1 = the town has electricity.
func set_hour(h: float, pw: float) -> void:
	hour = h
	power = pw
	var always_night: bool = weather in ["night", "nightfog", "storm"]
	var u := clampf((h - 5.2) / 15.4, 0.0, 1.0)              # the sun is up from 5:12 to 20:36
	var el := sin(u * PI)
	night = 1.0 if always_night else 1.0 - smoothstep(0.02, 0.2, el)
	var warm := 1.0 - smoothstep(0.08, 0.55, el)
	var dull: float = {"rain": 0.75, "fog": 0.7, "snow": 0.45, "sand": 0.45}.get(weather, 0.0)
	# the sun stays at the viewer's right: straight behind him the houses would hide their own shadows
	sun.rotation_degrees = Vector3(-maxf(9.0, 12.0 + 37.0 * el), lerpf(98.0, 40.0, u), 0)
	# how high it stands for the air (the lamp stays a little higher so that the streets are not all shadow)
	var at := Basis.from_euler(Vector3(-deg_to_rad(2.0 + 47.0 * el), sun.rotation.y, 0)).z
	var air := clampf((1.0 - night) * (1.0 - dull * 1.25), 0.0, 1.0)
	var haze: float = {"snow": 1.6, "fog": 3.0, "rain": 2.0}.get(weather, 1.0)
	sun.light_color = Air.sunlight(at.y, haze).linear_to_srgb().lerp(Color(1, 0.97, 0.93), 0.18).lerp(Color(0.8, 0.86, 0.95), dull * 0.7)
	sun.light_energy = (1.0 - night) * lerpf(2.5, 1.9, warm) * (1.0 - dull * 0.72)
	sun.visible = sun.light_energy > 0.01
	sun.light_volumetric_fog_energy = 1.0
	moon.light_energy = night * (1.15 if weather != "storm" else 0.7)
	moon.visible = night > 0.02
	var top := Color(0.14, 0.34, 0.72).lerp(Color(0.25, 0.32, 0.55), warm * 0.7).lerp(Color(0.42, 0.47, 0.53), dull)
	var hor := Color(0.62, 0.76, 0.92).lerp(Color(1.0, 0.7, 0.5), warm * 0.7).lerp(Color(0.62, 0.66, 0.70), dull)
	if weather == "sand":
		top = Color(0.62, 0.48, 0.32)
		hor = Color(0.86, 0.68, 0.44)
	top = top.lerp(Color(0.022, 0.036, 0.095), night)
	hor = hor.lerp(Color(0.075, 0.115, 0.23), night)
	if absf(h - _sky_h) > 0.08:            # not every time: each change makes the light of the sky be worked out anew over some frames
		_sky_h = h
		sky_mat.set_shader_parameter("top", top)
		sky_mat.set_shader_parameter("horizon", hor)
		sky_mat.set_shader_parameter("ground", hor.darkened(0.45))
		sky_mat.set_shader_parameter("sun_dir", at)
		sky_mat.set_shader_parameter("air", 0.0 if weather == "sand" else air)
		sky_mat.set_shader_parameter("haze", haze)
		sky_mat.set_shader_parameter("power", SKY_POWER)
		# far hills fade into the light that the air itself scatters
		var side := Vector3(-at.x, 0.06, -at.z)
		var far := Air.scatter(side.rotated(Vector3.UP, 0.9), at, SKY_POWER, haze).lerp(hor.srgb_to_linear(), 1.0 - air if weather != "sand" else 1.0)
		_far_e = maxf(far.r, maxf(far.g, far.b))
		_far = (far / maxf(_far_e, 0.001)).linear_to_srgb()
		_far.a = 1.0
		sky_mat.set_shader_parameter("sun_col", sun.light_color)
		sky_mat.set_shader_parameter("dark", night)
		sky_mat.set_shader_parameter("cloud", {"clear": 0.42, "night": 0.3, "sand": 0.2}.get(weather, 0.95))
	env.ambient_light_sky_contribution = lerpf(0.75, 0.25, night)
	env.ambient_light_color = Color(0.72, 0.8, 0.95).lerp(Color(0.24, 0.32, 0.52), night)
	env.ambient_light_energy = lerpf(0.72, 1.0, night)
	env.background_energy_multiplier = 1.0
	env.tonemap_exposure = lerpf(0.60 if theme == "snow" else 0.80 if theme == "desert" else 0.88, 1.15 if theme == "snow" else 1.45, night)
	env.tonemap_exposure *= 1.0 + (0.45 * dull * (1.0 - night) if weather in ["rain", "fog"] else 0.0) + 0.5 * warm * (1.0 - night)
	env.glow_hdr_threshold = lerpf(3.2, 1.0, night)      # white walls in the sun must not glow, windows at night should
	env.adjustment_saturation = lerpf(0.80, 0.92, night)      # ACES makes colours fuller by itself
	env.fog_light_color = _far
	env.fog_light_energy = _far_e
	env.volumetric_fog_albedo = Color(1, 1, 1)
	env.volumetric_fog_density = {"fog": 0.006, "nightfog": 0.006, "storm": 0.005, "rain": 0.0022, "sand": 0.004}.get(weather, 0.0007 + 0.0016 * warm)
	sun.light_volumetric_fog_energy = 1.0 + warm
	RenderingServer.global_shader_parameter_set("rt_sun", at if night < 0.5 else moon.basis.z)
	var lamp: DirectionalLight3D = sun if night < 0.5 else moon
	var lc := lamp.light_color.srgb_to_linear() * lamp.light_energy
	RenderingServer.global_shader_parameter_set("rt_light", Vector3(lc.r, lc.g, lc.b))
	var sc := env.ambient_light_color.srgb_to_linear() * env.ambient_light_energy
	RenderingServer.global_shader_parameter_set("rt_sky", Vector3(sc.r, sc.g, sc.b))
	RenderingServer.global_shader_parameter_set("rt_lamps", smoothstep(0.3, 0.6, night) * pw)
	env.fog_sun_scatter = 0.12 * (1.0 - night)
	_fog = {"fog": 0.0048, "nightfog": 0.0045, "sand": 0.0042, "rain": 0.0014, "storm": 0.0018, "snow": 0.0019}.get(weather, 0.0009)
	env.fog_aerial_perspective = 0.35
	RenderingServer.global_shader_parameter_set("night", night)
	RenderingServer.global_shader_parameter_set("power", pw)


func exposure() -> float:
	return env.tonemap_exposure


func _weather_nodes() -> void:
	flash.omni_range = 600.0
	flash.light_energy = 0.0
	flash.light_color = Color(0.8, 0.88, 1.0)
	flash.omni_attenuation = 0.4
	flash.visible = false
	add_child(flash)
	match weather:
		"rain", "storm":
			rain = _fall(5200 if weather == "storm" else 3600, Vector2(0.018, 0.95), Color(0.75, 0.84, 1.0, 0.26), Vector3(-2.5, -32.0, 0.6), 1.3, false)
		"snow":
			snow = _fall(3600, Vector2(0.10, 0.10), Color(1, 1, 1, 0.92), Vector3(-1.2, -3.4, 0.4), 8.0, true)
		"sand":
			dust = _fall(1100, Vector2(1.6, 0.03), Color(0.95, 0.8, 0.55, 0.30), Vector3(16.0, -0.6, 2.0), 3.0, true)


func _fall(n: int, size: Vector2, col: Color, vel: Vector3, life: float, wild: bool) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	g.amount = n
	g.lifetime = life
	g.preprocess = life
	g.local_coords = false
	g.visibility_aabb = AABB(Vector3(-80, -60, -80), Vector3(160, 120, 160))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(46, 16, 46)
	pm.gravity = Vector3.ZERO
	pm.direction = vel.normalized()
	pm.spread = 3.0
	pm.initial_velocity_min = vel.length() * 0.85
	pm.initial_velocity_max = vel.length() * 1.15
	if wild:
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 1.2
		pm.turbulence_noise_scale = 6.0
		pm.turbulence_influence_min = 0.05
		pm.turbulence_influence_max = 0.15
	g.process_material = pm
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if weather != "rain" else BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if size.y > size.x * 3.0 else BaseMaterial3D.BILLBOARD_ENABLED
	if weather == "snow":
		var gt := GradientTexture2D.new()
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 32
		gt.height = 32
		gt.gradient = Gradient.new()
		gt.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		m.albedo_texture = gt
	q.material = m
	g.draw_pass_1 = q
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)
	return g


## `focus`: what the camera looks at, `dist`: how far away it is.
func update(delta: float, focus: Vector3, dist: float) -> void:
	for l: DirectionalLight3D in [sun, moon]:
		l.directional_shadow_max_distance = clampf(dist * 1.45 + 26.0, 60.0, 420.0)
	env.fog_density = _fog * clampf(60.0 / maxf(dist, 1.0), 0.32, 1.0)       # from high up the air must not hide the town
	var fx: bool = bool(Save.get_setting("fx"))
	for g: GPUParticles3D in [rain, snow, dust]:
		if g != null:
			g.emitting = fx
			g.visible = fx
			g.position = focus + Vector3(0, clampf(dist * 0.35, 8.0, 34.0), dist * 0.18)
	if weather == "storm":
		_bolt -= delta
		if _bolt <= 0.0:
			_bolt = randf_range(9.0, 22.0)
			thunder.emit()
			flash.visible = true
			flash.position = focus + Vector3(randf_range(-150, 150), 120, -140)
			var tw := create_tween()
			tw.tween_property(flash, "light_energy", 14.0, 0.05)
			tw.tween_property(flash, "light_energy", 2.0, 0.09)
			tw.tween_property(flash, "light_energy", 10.0, 0.05)
			tw.tween_property(flash, "light_energy", 0.0, 0.4)
			tw.tween_callback(func() -> void: flash.visible = false)
