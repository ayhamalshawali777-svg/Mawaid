shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
global uniform float wind;
global uniform float wet;
varying float shade;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float g = 0.55 + 0.45 * sin(TIME * 0.23 + 1.3);
	VERTEX.x += (sin(TIME * 1.3 - o.x * 0.06) * 0.02 * VERTEX.y * g + sin(TIME * 3.1 + VERTEX.z * 2.0) * 0.05 * COLOR.r) * wind;
	VERTEX.y += sin(TIME * 2.3 + VERTEX.x * 1.5 + VERTEX.z) * 0.07 * COLOR.r * wind;
	shade = COLOR.g;
}
void fragment() {
	// leaflets: slanted stripes, the mid rib at UV.x = 0
	float s = fract(UV.y * 17.0 - UV.x * 1.4);
	float gap = smoothstep(0.30, 0.42, abs(s - 0.5) + (1.0 - UV.x) * -0.0);
	ALPHA = (UV.x < 0.10) ? 1.0 : 1.0 - gap;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec3 c = mix(vec3(0.10, 0.22, 0.05), vec3(0.26, 0.42, 0.10), shade) * (UV.x < 0.10 ? 1.3 : 1.0);
	ALBEDO = c;
	BACKLIGHT = c * 0.7;
	ROUGHNESS = mix(0.55, 0.3, wet);
	SPECULAR = 0.3;
}
