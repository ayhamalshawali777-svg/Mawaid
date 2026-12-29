shader_type spatial;
// Every textured surface of the town: colour, normal and roughness map with a tint. Rain makes it dark and shiny, winter puts
// snow on whatever looks up. Streets are drawn with PUDDLES defined (mats.gd): rain leaves pools in which the town is mirrored.
global uniform float wet;
global uniform float snow;
#ifdef PUDDLES
#include "res://shaders/rays.gdshaderinc"
#endif
uniform sampler2D tex_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_r : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float size = 2.0;            // metres of one tile of the picture
uniform float relief = 1.0;
uniform float shine = 0.0;           // 0..1: smoother than the picture says
uniform float metal = 1.0;
uniform float no_snow = 0.0;
varying vec3 up_n;
varying vec3 wpos;

void vertex() {
	up_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 uv = UV / size;
	vec3 c = texture(tex_c, uv).rgb * tint;
	vec3 r = texture(tex_r, uv).rgb;
	float rough = mix(r.g, 0.12, shine);
	float up = clamp(up_n.y, 0.0, 1.0);
	float grime = vnoise(wpos.xz * 0.35 + wpos.y * 0.21) * 0.16;
	c *= 1.0 - grime * (1.0 - up * 0.5);
	c = mix(c, c * 0.62, wet * (0.35 + 0.65 * up));
	rough = mix(rough, rough * 0.38, wet * (0.3 + 0.7 * up));
	float s = snow * (1.0 - no_snow) * smoothstep(0.35, 0.72, up_n.y + vnoise(wpos.xz * 2.3) * 0.22 - 0.1);
	NORMAL_MAP = mix(texture(tex_n, uv).rgb, vec3(0.5, 0.5, 1.0), s * 0.8);
	NORMAL_MAP_DEPTH = relief;
	ALBEDO = mix(c, vec3(0.76, 0.81, 0.90), s);
	ROUGHNESS = mix(rough, 0.7, s);
	METALLIC = r.b * metal * (1.0 - s);
	AO = r.r;
	AO_LIGHT_AFFECT = 0.35;
#ifdef PUDDLES
	if (wet > 0.5 && up > 0.92) {
		float pud = smoothstep(0.50, 0.66, vnoise(wpos.xz * 0.33) * 0.7 + vnoise(wpos.xz * 1.3 + 4.0) * 0.3);
		float ring = sin(length(fract(wpos.xz * 1.7) - 0.5) * 60.0 - TIME * 14.0) * step(0.55, fract(sin(dot(floor(wpos.xz * 1.7), vec2(12.9, 78.2)) + floor(TIME * 2.2)) * 437.5));
		ROUGHNESS = mix(ROUGHNESS, 0.05, pud);
		ALBEDO *= 1.0 - 0.45 * pud;
		NORMAL_MAP = mix(NORMAL_MAP, vec3(0.5 + ring * 0.02, 0.5 + ring * 0.02, 1.0), pud * 0.9);
		SPECULAR = mix(0.5, 0.75, pud);
		if (rt_on > 0.5 && pud > 0.05 && VERTEX.z > -150.0) {
			vec3 rd = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
			rd.y = abs(rd.y) + 0.01;
			vec4 hit = rt_trace(wpos + vec3(0.0, 0.05, 0.0), normalize(rd), 16);
			RADIANCE = vec4(hit.rgb, hit.a * pud);
		}
	}
#endif
}
