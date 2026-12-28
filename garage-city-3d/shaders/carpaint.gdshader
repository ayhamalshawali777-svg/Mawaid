shader_type spatial;
// Car paint for many cars at once: COLOR = the colour of the car, stripe = the paint from the album (a = 0: none).
// Three layers as on a real car: the colour, metal flakes in it that sparkle, and a clear lacquer that mirrors the street.
global uniform float wet;
global uniform float snow;
#include "res://shaders/rays.gdshaderinc"
uniform vec4 stripe : source_color = vec4(0.0);
uniform sampler2D flakes : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 l;
varying vec3 up;
varying vec3 wpos;
void vertex() { l = VERTEX; up = mat3(MODEL_MATRIX) * NORMAL; wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 c = COLOR.rgb;
	float a = abs(l.z);
	float s = step(0.10, a) * step(a, 0.30) * smoothstep(0.35, 0.5, normalize(up).y) * stripe.a;
	float look = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	c = mix(c * mix(0.72, 1.0, look), stripe.rgb, s);            // deeper towards the edges: the light has a longer way through the paint
	ALBEDO = c;
	METALLIC = 0.42 * (1.0 - s);
	ROUGHNESS = 0.34;
	NORMAL_MAP = texture(flakes, UV * 3.0).rgb;
	NORMAL_MAP_DEPTH = 0.35 * (1.0 - s);
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.04;
	if (rt_on > 0.5 && VERTEX.z > -90.0) {
		vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		RADIANCE = rt_trace(wpos + vec3(0.0, 0.1, 0.0), normalize(r), 10) * vec4(1.0, 1.0, 1.0, 0.85);
	}
}
