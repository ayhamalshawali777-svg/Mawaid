shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
global uniform float wind;
global uniform float snow;
global uniform float wet;
#include "res://shaders/rays.gdshaderinc"
uniform sampler2D waves : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 shallow : source_color = vec3(0.16, 0.45, 0.45);
uniform vec3 deep : source_color = vec3(0.015, 0.10, 0.16);
varying vec3 w;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (sin(w.x * 0.32 + TIME * 0.9) + sin(w.z * 0.41 - TIME * 0.7)) * 0.03 * wind;
}
void fragment() {
	vec2 a = w.xz * 0.085 + vec2(TIME * 0.012, TIME * 0.007) * (0.6 + 0.4 * wind);
	vec2 b = w.zx * 0.21 + vec2(-TIME * 0.021, TIME * 0.014);
	vec3 n1 = texture(waves, a).rgb * 2.0 - 1.0, n2 = texture(waves, b).rgb * 2.0 - 1.0;
	vec2 nn = (n1.xy * 0.55 + n2.xy * 0.45);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(nn.x * 0.42 * (0.6 + 0.4 * wind), 1.0, nn.y * 0.42 * (0.6 + 0.4 * wind))), 0.0)).xyz);
	vec2 off = nn * 0.018;
	float d0 = texture(depth, SCREEN_UV + off).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4((SCREEN_UV + off) * 2.0 - 1.0, d0, 1.0); v.xyz /= v.w;
	vec2 suv = SCREEN_UV + off;
	if (v.z > VERTEX.z) { suv = SCREEN_UV; }
	d0 = texture(depth, suv).r;
	v = INV_PROJECTION_MATRIX * vec4(suv * 2.0 - 1.0, d0, 1.0); v.xyz /= v.w;
	vec3 bed = (INV_VIEW_MATRIX * vec4(v.xyz, 1.0)).xyz;
	float dep = max(0.0, w.y - bed.y);
	float path = max(0.0, VERTEX.z - v.z);
	float murk = 1.0 - exp(-path * 0.55);
	vec3 under = textureLod(screen, suv, 0.0).rgb;
	vec3 body = mix(shallow, deep, clamp(1.0 - exp(-dep * 1.1), 0.0, 1.0));
	// foam that breathes along the shore
	float fn = vn(w.xz * 1.3 + TIME * 0.12) * 0.6 + vn(w.xz * 3.7 - TIME * 0.2) * 0.4;
	float ring = smoothstep(0.42, 0.0, dep) * smoothstep(0.35, 0.75, fn + 0.25 * sin(dep * 14.0 - TIME * 1.6));
	ring = max(ring, smoothstep(0.10, 0.02, dep) * 0.8);
	ring += wet * smoothstep(0.93, 1.0, vn(w.xz * 6.0 + floor(TIME * 9.0) * 3.7)) * 0.5;
	float ice = snow * smoothstep(1.0, 0.35, dep + (fn - 0.5) * 1.2);
	float f = clamp(ring, 0.0, 1.0);
	EMISSION = under * (1.0 - murk) * (1.0 - f) * (1.0 - ice) * mix(vec3(1.0), shallow * 2.2, 0.35);
	ALBEDO = mix(mix(body * murk, vec3(0.92, 0.96, 0.97), f * 0.85), vec3(0.72, 0.83, 0.90), ice);
	ROUGHNESS = mix(mix(0.05, 0.6, f), 0.22, ice);
	METALLIC = 0.0;
	SPECULAR = 0.55;
	ALPHA = 1.0;
	if (rt_on > 0.5 && f < 0.7) {
		// the mirror image: first along the picture (cars, people, bridges: exactly as they are), then through the map of the town
		vec3 r = reflect(-VIEW, normalize(mix(normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), NORMAL, 0.55)));
		vec3 rw = (INV_VIEW_MATRIX * vec4(r, 0.0)).xyz;
		rw.y = abs(rw.y) + 0.01;
		vec4 hit = rt_trace(w, normalize(rw), 26);
		if (rt_on > 1.5) {
			vec3 q = VERTEX;
			float st = 0.35;
			for (int k = 0; k < 22; k++) {
				q += r * st;
				st *= 1.16;
				vec4 sp = PROJECTION_MATRIX * vec4(q, 1.0);
				vec2 s2 = sp.xy / sp.w * 0.5 + 0.5;
				if (sp.w <= 0.0 || s2.x < 0.0 || s2.y < 0.0 || s2.x > 1.0 || s2.y > 1.0) { break; }
				float ds = texture(depth, s2).r;
				vec4 vs = INV_PROJECTION_MATRIX * vec4(s2 * 2.0 - 1.0, ds, 1.0);
				float behind = vs.z / vs.w - q.z;
				if (behind > 0.02 && behind < st * 1.6 + 0.4) {
					vec3 wp = (INV_VIEW_MATRIX * vec4(vs.xyz / vs.w, 1.0)).xyz;
					if (wp.y > w.y + 0.12) {
						vec2 rim = smoothstep(vec2(0.0), vec2(0.08), s2) * smoothstep(vec2(0.0), vec2(0.08), 1.0 - s2);
						hit = mix(hit, vec4(textureLod(screen, s2, 0.0).rgb, 1.0), rim.x * rim.y);
					}
					break;
				}
			}
		}
		RADIANCE = vec4(hit.rgb, hit.a);
	}
}
