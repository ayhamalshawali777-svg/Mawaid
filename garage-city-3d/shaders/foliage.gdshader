shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// Leaves: cards that sway; light shines through them. COLOR.r = how far a leaf is from the trunk, INSTANCE_CUSTOM.x = phase, .y = size of the tint change.
global uniform float wind;
global uniform float snow;
global uniform float wet;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float flex = 1.0;
varying float phase;
varying vec3 up_n;
varying float shade;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 o = MODEL_MATRIX[3].xyz;
	phase = fract(sin(dot(floor(o.xz * 3.0), vec2(12.98, 78.2))) * 437.5);
	float t = TIME;
	float gust = (0.55 + 0.45 * sin(t * 0.23 + 1.3)) * (0.75 + 0.25 * sin(t * 0.071));
	float wave = sin(t * 1.5 - o.x * 0.06 + o.z * 0.03 + phase) * 0.65 + sin(t * 0.7 + o.x * 0.02) * 0.35;
	float h = VERTEX.y;
	vec3 lean = vec3(wave * gust * 0.022 * h * h * 0.16, 0.0, wave * gust * 0.008 * h * h * 0.16) * flex * wind;
	vec3 flut = vec3(sin(t * 4.3 + w.x * 2.1 + w.y * 3.0), sin(t * 5.1 + w.z * 2.7), cos(t * 4.7 + w.y * 2.2)) * 0.028 * COLOR.r * wind;
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * (lean + flut));
	up_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	shade = COLOR.g;
}

void fragment() {
	vec4 c = texture(tex, UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(tex, 0));
	vec3 col = c.rgb * tint * mix(0.55, 1.08, shade) * (0.88 + 0.24 * phase);
	float s = snow * smoothstep(0.25, 0.75, up_n.y);
	ALBEDO = mix(col, vec3(0.88, 0.92, 0.97), s * 0.85);
	ROUGHNESS = mix(0.72, 0.4, wet);
	SPECULAR = 0.25;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	BACKLIGHT = col * 0.55;
	AO = mix(0.5, 1.0, shade);
}
