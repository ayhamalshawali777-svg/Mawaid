extends Node2D
## Animated water: a shader draws gentle travelling waves, sun glints, caustics in the shallows, foam that
## washes up the shore and rain ripples, over an opaque depth gradient.
## One shader pass over the water rectangles only, so it stays cheap on phones.

const D = preload("res://scripts/core/data.gd")
const Save = preload("res://scripts/systems/save.gd")
const COLS := D.COLS
const ROWS := D.ROWS
const CELL := D.CELL

const CODE := """
shader_type canvas_item;
render_mode blend_mix;

uniform sampler2D depth_tex : filter_linear, repeat_disable;
uniform vec2 map_size = vec2(1216.0, 608.0);
uniform float speed = 1.0;
uniform float amp = 1.0;
uniform float sun = 1.0;
uniform float rain = 0.0;
uniform float foam_k = 1.0;
uniform vec3 deep_col = vec3(0.05, 0.2, 0.4);
uniform vec3 base_deep = vec3(0.1, 0.32, 0.55);
uniform vec3 base_shallow = vec3(0.3, 0.64, 0.8);
uniform float t_off = 0.0;

varying vec2 wp;

void vertex() {
	wp = VERTEX;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	float t = (TIME + t_off) * speed;
	vec2 p = wp / 38.0;                                 // map position in grid cells
	float dep = texture(depth_tex, wp / map_size).r * 4.0;   // distance to the nearest land, in cells (0 = waterline)

	// --- travelling waves: sum of a few directional sines, slope = analytic gradient
	vec2 g = vec2(0.0);
	vec2 k1 = vec2(0.8, 0.6);
	vec2 k2 = vec2(-0.5, 0.86);
	vec2 k3 = vec2(0.96, -0.28);
	vec2 k4 = vec2(-0.9, -0.43);
	float w1 = p.x * k1.x + p.y * k1.y;
	float w2 = p.x * k2.x + p.y * k2.y;
	float w3 = p.x * k3.x + p.y * k3.y;
	float w4 = p.x * k4.x + p.y * k4.y;
	// slow domain wobble so the crests are not perfectly straight
	float wob = vnoise(p * 0.45 + vec2(t * 0.05, -t * 0.04)) * 2.0;
	g += k1 * cos(w1 * 3.1 + t * 1.15 + wob) * 0.30;
	g += k2 * cos(w2 * 4.3 - t * 1.45 + wob * 1.3) * 0.22;
	g += k3 * cos(w3 * 6.7 + t * 1.9) * 0.14;
	g += k4 * cos(w4 * 9.3 - t * 2.3 + wob) * 0.08;
	g *= amp * (0.55 + 0.45 * smoothstep(0.4, 2.2, dep));     // calmer right at the shore

	vec3 n = normalize(vec3(-g * 0.55, 1.0));
	vec3 L = normalize(vec3(-0.45, -0.55, 0.75));
	float lam = dot(n, L) - L.z;                         // > 0 lit slope, < 0 shaded slope

	vec3 col = vec3(0.0);
	float a = 0.0;
	// shading of the slopes
	float sh = clamp(lam * 2.6, -1.0, 1.0);
	if (sh < 0.0) {
		col = deep_col;
		a = -sh * 0.34;
	} else {
		col = vec3(0.82, 0.95, 1.0);
		a = sh * 0.26;
	}

	// sun glitter on the steepest lit slopes
	vec3 R = reflect(-L, n);
	float spec = pow(max(R.z, 0.0), 80.0);
	float glow = spec * sun;
	col = mix(col, vec3(1.0, 0.98, 0.9), clamp(glow * 2.0, 0.0, 1.0));
	a = max(a, clamp(glow * 1.4, 0.0, 0.85));

	// twinkling sparkles
	vec2 sc = floor(wp / 5.0);
	float sr = hash21(sc);
	float tw = fract(t * 0.55 + sr * 7.0);
	vec2 sf = fract(wp / 5.0) - 0.5;
	float spark = step(0.972, sr) * smoothstep(0.0, 0.1, tw) * (1.0 - smoothstep(0.1, 0.45, tw)) * (1.0 - smoothstep(0.12, 0.34, length(sf)));
	col = mix(col, vec3(1.0), spark * sun);
	a = max(a, spark * 0.8 * sun);

	// caustics: bright net of lines in the shallows
	float shallow = 1.0 - smoothstep(0.8, 3.2, dep);
	float c1 = vnoise(p * 2.6 + vec2(t * 0.16, t * 0.11));
	float c2 = vnoise(p * 2.6 + vec2(-t * 0.13, t * 0.17) + 7.3);
	float cau = 1.0 - smoothstep(0.0, 0.075, abs(c1 - c2));
	col = mix(col, vec3(0.9, 1.0, 1.0), cau * shallow);
	a = max(a, cau * shallow * 0.30 * (0.4 + 0.6 * sun));

	// foam that washes up the shore and retreats
	float fd = dep;                                      // 0 at the waterline
	float br = vnoise(p * 3.2 + vec2(t * 0.2, 0.0));
	float swell = 0.5 + 0.5 * sin(t * 1.05 + br * 5.0);
	float band = 0.07 + 0.09 * swell;
	float foam = 1.0 - smoothstep(band - 0.03, band + 0.04, fd + (br - 0.5) * 0.12);
	float ph = fract(t * 0.13 + br * 0.5);
	float swash = (1.0 - smoothstep(0.0, 0.03, abs(fd - (0.1 + ph * 0.45)))) * (1.0 - ph) * smoothstep(0.0, 0.1, ph);
	float fo = clamp(foam * 0.9 + swash * 0.6, 0.0, 1.0) * foam_k * step(0.001, dep);
	col = mix(col, vec3(1.0), fo);
	a = max(a, fo * 0.85);

	// rain: expanding ripple rings
	if (rain > 0.0) {
		vec2 gp = p * 1.7;
		vec2 gc = floor(gp);
		vec2 lp = fract(gp) - 0.5;
		float rr = hash21(gc + 3.1);
		vec2 ctr = vec2(hash21(gc + 9.7), hash21(gc + 5.3)) - 0.5;
		float ph2 = fract(t * (0.5 + rr * 0.6) + rr * 11.0);
		float ring = (1.0 - smoothstep(0.0, 0.035, abs(length(lp - ctr * 0.6) - ph2 * 0.5))) * (1.0 - ph2);
		ring *= step(0.35, rr) * rain;
		col = mix(col, vec3(0.92, 0.97, 1.0), ring);
		a = max(a, ring * 0.7);
	}

	// opaque smooth depth gradient underneath (replaces the blocky per-cell colours)
	vec3 base = mix(base_shallow, base_deep, smoothstep(0.3, 3.0, dep));
	base *= 0.94 + 0.12 * vnoise(p * 0.35 + vec2(t * 0.02, t * 0.015));
	COLOR = vec4(mix(base, col, clamp(a, 0.0, 1.0)), 1.0);
}
"""

var sim
var _mat: ShaderMaterial
var _speed := 1.0
var _calm := false


## [deep, shallow] water of a region.
static func colors(theme: String) -> Array:
	match theme:
		"desert":
			return [Color(0.12, 0.42, 0.55), Color(0.35, 0.78, 0.8)]
		"snow":
			return [Color(0.16, 0.34, 0.52), Color(0.5, 0.74, 0.86)]
		"autumn":
			return [Color(0.14, 0.3, 0.4), Color(0.34, 0.56, 0.62)]
	return [Color(0.1, 0.32, 0.55), Color(0.3, 0.64, 0.8)]


func setup(s) -> void:
	sim = s
	var img := _distance_image()
	var sh := Shader.new()
	sh.code = CODE
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_mat.set_shader_parameter("depth_tex", ImageTexture.create_from_image(img))
	_mat.set_shader_parameter("map_size", Vector2(COLS * CELL, ROWS * CELL))
	_mat.set_shader_parameter("t_off", float(int(s.st.get("id", 0)) * 7 % 31))
	var theme: String = str(s.st.get("theme", "meadow"))
	var deep := Vector3(0.04, 0.16, 0.34)
	if theme == "desert":
		deep = Vector3(0.04, 0.22, 0.3)
	elif theme == "snow":
		deep = Vector3(0.08, 0.2, 0.34)
	elif theme == "autumn":
		deep = Vector3(0.06, 0.16, 0.22)
	_mat.set_shader_parameter("deep_col", deep)
	var tint := colors(theme)
	_mat.set_shader_parameter("base_deep", Vector3(tint[0].r, tint[0].g, tint[0].b))
	_mat.set_shader_parameter("base_shallow", Vector3(tint[1].r, tint[1].g, tint[1].b))
	var w: String = str(s.st.get("weather", "clear"))
	var amp := 1.0
	var sun := 1.0
	var rain := 0.0
	_speed = 1.0
	match w:
		"storm":
			amp = 1.9
			sun = 0.2
			rain = 1.0
			_speed = 1.7
		"rain":
			amp = 1.3
			sun = 0.3
			rain = 0.8
			_speed = 1.2
		"night", "nightfog":
			sun = 0.3
		"fog":
			sun = 0.4
			amp = 0.8
		"sand":
			amp = 1.2
			_speed = 1.3
	_mat.set_shader_parameter("amp", amp)
	_mat.set_shader_parameter("sun", sun)
	_mat.set_shader_parameter("rain", rain)
	_mat.set_shader_parameter("foam_k", 0.8 if theme == "snow" else 1.0)
	material = _mat
	_apply_speed()
	queue_redraw()


## Distance from every water pixel to the nearest land (in cells, capped at 4), ten texels per cell.
## Two-pass chamfer transform over the texel grid: a few hundred thousand simple steps instead of a search per texel.
func _distance_image() -> Image:
	var per := 10                                     # texels per cell
	var w := COLS * per
	var h := ROWS * per
	var cap := 4.0 * float(per)                       # texels
	var d := PackedFloat32Array()
	d.resize(w * h)
	for cy in ROWS:
		for cx in COLS:
			var t: int = sim.terrain[cy * COLS + cx]
			var v := 0.0 if (t != 1 and t != 3) else 1.0e6
			for py in range(cy * per, (cy + 1) * per):
				var row := py * w
				for px in range(cx * per, (cx + 1) * per):
					d[row + px] = v
	var a1 := 1.0
	var a2 := 1.41421
	for y in h:
		for x in w:
			var i := y * w + x
			var v := d[i]
			if v == 0.0:
				continue
			if x > 0:
				v = minf(v, d[i - 1] + a1)
			if y > 0:
				v = minf(v, d[i - w] + a1)
				if x > 0:
					v = minf(v, d[i - w - 1] + a2)
				if x < w - 1:
					v = minf(v, d[i - w + 1] + a2)
			d[i] = v
	for y in range(h - 1, -1, -1):
		for x in range(w - 1, -1, -1):
			var i := y * w + x
			var v := d[i]
			if v == 0.0:
				continue
			if x < w - 1:
				v = minf(v, d[i + 1] + a1)
			if y < h - 1:
				v = minf(v, d[i + w] + a1)
				if x < w - 1:
					v = minf(v, d[i + w + 1] + a2)
				if x > 0:
					v = minf(v, d[i + w - 1] + a2)
			d[i] = v
	var data := PackedByteArray()
	data.resize(w * h)
	for i in w * h:
		var v: float = d[i]
		# water texels: distance from the texel centre to the nearest land texel centre, minus half a texel
		data[i] = 0 if v == 0.0 else clampi(int((v - 0.5) / cap * 255.0), 0, 255)
	return Image.create_from_data(w, h, false, Image.FORMAT_R8, data)


func _apply_speed() -> void:
	_calm = not bool(Save.get_setting("fx"))
	_mat.set_shader_parameter("speed", 0.0 if _calm else _speed)


func _process(_d: float) -> void:
	if _mat != null and _calm != (not bool(Save.get_setting("fx"))):
		_apply_speed()


func _draw() -> void:
	if sim == null:
		return
	# merge each row of water cells into one rectangle
	for y in ROWS:
		var x := 0
		while x < COLS:
			if sim.terrain[y * COLS + x] != 1:
				x += 1
				continue
			var x0 := x
			while x < COLS and sim.terrain[y * COLS + x] == 1:
				x += 1
			draw_rect(Rect2(x0 * CELL, y * CELL, (x - x0) * CELL, CELL), Color.WHITE)
