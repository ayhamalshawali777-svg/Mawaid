shader_type spatial;
// The land: grass, earth, sand, rock and snow mixed by the shape of the terrain. COLOR: r shore, g earth, b rock, a wild (0 = inside the town).
global uniform float wet;
global uniform float snow;
uniform sampler2D base_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D base_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D base_r : filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shore_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lots : filter_linear, repeat_disable;     // per cell: r = a kept lawn, g = bare earth (building site)
uniform vec2 lots_size = vec2(320.0, 176.0);
uniform vec3 tint_a : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform vec3 lawn : source_color = vec3(1.0);
uniform float size = 5.0;
uniform vec4 field = vec4(0.0);      // the town: x0 z0 x1 z1
uniform float edge = 1.0;            // how strongly its border shows
varying vec3 w;
varying vec3 wn;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; }
void fragment() {
	vec2 uv = w.xz / size;
	float big = vn(w.xz * 0.045) * 0.6 + vn(w.xz * 0.16 + 9.0) * 0.4;
	float fine = vn(w.xz * 1.7);
	// the same picture at two scales hides the repeating
	vec3 c = mix(texture(base_c, uv).rgb, texture(base_c, uv * 0.37 + 0.31).rgb, 0.42);
	c *= mix(tint_a, tint_b, smoothstep(0.25, 0.75, big));
	vec3 n = texture(base_n, uv).rgb;
	float ro = texture(base_r, uv).g, ao = texture(base_r, uv).r;
	vec2 l = texture(lots, (w.xz + (vec2(vn(w.xz * 0.8), vn(w.zx * 0.8 + 5.0)) - 0.5) * 1.6) / lots_size).rg;
	c = mix(c, c * lawn, smoothstep(0.3, 0.7, l.r));
	float sh = smoothstep(0.25, 0.75, COLOR.r + (fine - 0.5) * 0.35);
	c = mix(c, texture(shore_c, w.xz / 6.0).rgb, sh);
	float di = clamp(max(smoothstep(0.35, 0.65, COLOR.g + (fine - 0.5) * 0.5), smoothstep(0.35, 0.6, l.g + (fine - 0.5) * 0.25)), 0.0, 1.0);
	c = mix(c, texture(dirt_c, w.xz / 4.0).rgb, di);
	n = mix(n, texture(dirt_n, w.xz / 4.0).rgb, max(di, sh * 0.5));
	float st = smoothstep(0.35, 0.7, COLOR.b + (fine - 0.5) * 0.3);
	c = mix(c, texture(rock_c, vec2(w.x + w.z, w.y * 1.3 + w.z * 0.3) / 7.0).rgb * tint_b, st);
	n = mix(n, texture(rock_n, vec2(w.x + w.z, w.y * 1.3 + w.z * 0.3) / 7.0).rgb, st);
	float under = smoothstep(-0.55, -1.6, w.y);
	c *= mix(vec3(1.0), vec3(0.34, 0.42, 0.36), under);
	float damp = max(wet * 0.9, smoothstep(-0.35, -0.8, w.y));
	c *= 1.0 - damp * 0.42;
	float sn = snow * smoothstep(0.45, 0.75, wn.y + (fine - 0.5) * 0.2) * (1.0 - di * 0.55) * (1.0 - smoothstep(-0.3, -0.7, w.y)) * (0.80 + 0.2 * smoothstep(0.3, 0.5, big + fine * 0.3));
	c = mix(c, vec3(0.83, 0.88, 0.95) * (0.93 + 0.07 * fine), sn);
	n = mix(n, vec3(0.5, 0.5, 1.0), sn * 0.7);
	// beyond the border of the town the land is a little darker, and a light line marks the border itself
	vec2 q = max(field.xy - w.xz, w.xz - field.zw);
	float out_d = max(q.x, q.y);
	c *= mix(1.0, 0.80, smoothstep(-0.2, 1.4, out_d));
	float line = (1.0 - smoothstep(0.10, 0.22, abs(out_d + 0.25))) * step(0.42, fract((abs(q.x) < abs(q.y) ? w.x : w.z) / 2.4)) * edge * step(-0.5, w.y);
	c = mix(c, vec3(0.95, 0.95, 0.88), line * 0.7);
	ALBEDO = c;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = mix(mix(ro, 0.75, sn), 0.35, damp * (1.0 - sn));
	SPECULAR = 0.35;
	AO = mix(ao, 1.0, 0.3);
}
