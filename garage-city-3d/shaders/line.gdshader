shader_type spatial;
// Road paint: a little worn; reflective when it is wet.
render_mode depth_draw_opaque;
global uniform float wet;
global uniform float snow;
uniform vec3 tint : source_color = vec3(0.9);
varying vec3 w;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float worn = vn(w.xz * 5.0) * 0.5 + vn(w.xz * 17.0) * 0.5;
	ALBEDO = mix(tint * vec3(0.55), tint, smoothstep(0.18, 0.45, worn)) * (1.0 - wet * 0.25);
	ALPHA = 0.92 - 0.35 * snow;
	ROUGHNESS = mix(0.6, 0.25, wet);
}
