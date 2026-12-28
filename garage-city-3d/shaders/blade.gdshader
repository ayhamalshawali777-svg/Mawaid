shader_type spatial;
render_mode cull_disabled;
// Grass blades. COLOR.r = how far up the blade.
global uniform float wind;
global uniform float snow;
global uniform float wet;
uniform vec3 tint : source_color = vec3(0.4, 0.6, 0.25);
varying float up;
varying float var_;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float w = sin(TIME * 1.7 - o.x * 0.35 + o.z * 0.2) * 0.6 + sin(TIME * 4.1 + o.x * 1.7 + VERTEX.x * 5.0) * 0.25;
	VERTEX.x += w * COLOR.r * 0.09 * wind * (1.0 + VERTEX.y);
	up = COLOR.g;
	var_ = fract(sin(dot(floor(o.xz * 5.0), vec2(12.98, 78.2))) * 437.5);
}
void fragment() {
	vec3 c = tint * mix(0.45, 1.05, up) * (0.82 + 0.36 * var_);
	ALBEDO = mix(c, vec3(0.86, 0.9, 0.95), snow * 0.7 * up);
	ROUGHNESS = mix(0.8, 0.45, wet);
	SPECULAR = 0.2;
	BACKLIGHT = c * 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
