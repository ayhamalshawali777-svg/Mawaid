extends SceneTree
## Pictures of single models:  -s tools/dev3d/show.gd -- out.png columns spacing pitch name name:part+part ...
const Models = preload("res://scripts/world3d/models.gd")

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var cols := int(a[1]); var gap := float(a[2]); var pitch := float(a[3])
	var w := Node3D.new(); root.add_child(w)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new(); var sm := ProceduralSkyMaterial.new(); env.sky.sky_material = sm
	sm.sky_top_color = Color(0.25, 0.45, 0.75); sm.sky_horizon_color = Color(0.75, 0.82, 0.9); sm.ground_bottom_color = Color(0.3, 0.32, 0.3); sm.ground_horizon_color = Color(0.7, 0.75, 0.8)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.ssao_enabled = true
	var we := WorldEnvironment.new(); we.environment = env; w.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-48, -35, 0); sun.light_energy = 1.5; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 120; w.add_child(sun)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(400, 400); fl.mesh = pm; fl.material_override = preload("res://scripts/world3d/mats.gd").plain(Color(0.42, 0.45, 0.4), 0.9); fl.position.y = -0.005; w.add_child(fl)
	var list := a.slice(4)
	var rows := ceili(float(list.size()) / cols)
	var pal := [Color(0.31, 0.55, 1.0), Color(1.0, 0.64, 0.23), Color(0.24, 0.81, 0.48), Color(0.94, 0.3, 0.3), Color(0.24, 0.78, 0.85), Color(0.96, 0.96, 0.98)]
	for i in list.size():
		var g := Node3D.new(); w.add_child(g)
		g.position = Vector3((i % cols - (cols - 1) * 0.5) * gap, 0, (i / cols - (rows - 1) * 0.5) * gap)
		var spec: PackedStringArray = list[i].split("@")
		if spec.size() > 1: g.rotation_degrees.y = float(spec[1])
		for part in spec[0].split("+"):
			g.add_child(Models.node(part, pal[i % 6]))
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 28
	var d: float = maxf(cols * gap * 1.12 * 9.0 / 16.0, rows * gap * 1.05) / (2.0 * tan(deg_to_rad(14.0)))
	cam.position = Vector3(0, sin(deg_to_rad(pitch)) * d, cos(deg_to_rad(pitch)) * d); cam.look_at(Vector3(0, gap * 0.08, 0))
	for k in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[0]); print("saved")
	quit()
