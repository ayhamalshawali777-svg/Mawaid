shader_type spatial;
// A window: mirrors the sky by day; behind it lies a dim room with curtains; at night some rooms are lit.
global uniform float night;
global uniform float power;
#include "res://shaders/rays.gdshaderinc"
uniform vec3 tint : source_color = vec3(0.09, 0.12, 0.15);
uniform float lit_share = 0.62;
uniform vec3 lamp : source_color = vec3(1.0, 0.76, 0.42);
varying vec3 wpos;
varying vec3 base;

float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	base = MODEL_MATRIX[3].xyz;
}

void fragment() {
	vec3 room = floor(vec3(UV * 0.5, 0.0) + 0.001) + floor(base * 0.5 + 0.25);          // (a house stands exactly on a border: without the shift every pixel rolled its own dice)
	float h = hash(room);
	float on = step(1.0 - lit_share, h) * smoothstep(0.25 + h * 0.3, 0.55 + h * 0.3, night) * power;
	float curtain = smoothstep(0.30, 0.34, abs(fract(UV.x * 0.9 + h) - 0.5));
	vec3 inside = mix(tint, tint * 2.6 + 0.05, curtain * 0.5);
	ALBEDO = inside;
	ROUGHNESS = 0.06;
	SPECULAR = 0.85;
	METALLIC = 0.12;
	EMISSION = lamp * mix(1.0, 0.45, curtain) * on * (0.75 + 0.55 * h);
	if (rt_on > 0.5 && VERTEX.z > -150.0) {         // the pane mirrors the houses, trees and streets across from it
		vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		RADIANCE = rt_trace(wpos + n * 0.9, normalize(r), 16);
	}
}
