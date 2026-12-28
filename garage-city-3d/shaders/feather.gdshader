shader_type spatial;
// A feather: a shaft with barbs to both sides. The outline, the gaps between the barbs and their relief are worked out from the UV
// (v along the shaft, u across), so that no picture is needed and every feather of a bird can have its own colour (vertex colour).
render_mode cull_disabled, depth_prepass_alpha;
uniform float gloss = 0.0;             // the green and violet shimmer on the neck of a pigeon or a drake
varying vec3 col;
varying float seed;
void vertex() { col = COLOR.rgb; seed = COLOR.a; }
void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float v = UV.y;
	float wide = sqrt(clamp(1.0 - pow(abs(v * 2.0 - 1.05), 3.2), 0.0, 1.0)) * mix(0.55, 1.0, smoothstep(0.0, 0.35, v));
	float barb = fract((v + abs(x) * -0.22) * 34.0 + seed * 7.0);
	float gap = step(0.72, abs(x) / max(wide, 0.01)) * step(0.55, barb) * step(0.4, fract(sin(floor((v - abs(x) * 0.22) * 9.0) * 12.9 + seed * 91.0) * 437.5));
	ALPHA = step(abs(x), wide) * (1.0 - gap);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	float shaft = 1.0 - smoothstep(0.0, 0.07, abs(x));
	vec3 c = col * 0.62 * mix(0.72, 1.06, smoothstep(0.0, 0.5, v)) * (0.90 + 0.14 * barb);
	c = mix(c, vec3(0.80, 0.76, 0.68) * (0.4 + col.r * 0.6), shaft * 0.6);
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	c = mix(c, mix(vec3(0.06, 0.34, 0.20), vec3(0.20, 0.07, 0.24), edge), gloss * 0.7);
	ALBEDO = c;
	ROUGHNESS = mix(0.72, 0.30, gloss);
	SPECULAR = 0.35;
	NORMAL_MAP = normalize(vec3(sign(x) * 0.20 + (barb - 0.5) * 0.18, (barb - 0.5) * 0.26, 1.0)) * 0.5 + 0.5;
	BACKLIGHT = col * 0.15;                 // light shines through a wing
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
