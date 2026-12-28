shader_type sky;
render_mode use_debanding;
uniform vec3 top : source_color = vec3(0.16, 0.36, 0.72);
uniform vec3 horizon : source_color = vec3(0.66, 0.78, 0.90);
uniform vec3 ground : source_color = vec3(0.30, 0.34, 0.30);
uniform vec3 sun_col : source_color = vec3(1.0, 0.9, 0.7);
uniform float cloud = 0.45;
uniform float dark = 0.0;
uniform float drift = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float a = 0.5, s = 0.0; for (int k = 0; k < 5; k++) { s += a * noise(p); p = p * 2.03 + 7.1; a *= 0.5; } return s; }
void sky() {
	float h = EYEDIR.y;
	vec3 c = mix(horizon, top, pow(clamp(h, 0.0, 1.0), 0.45));
	if (LIGHT0_ENABLED) {
		float d = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
		c += sun_col * (pow(d, 6.0) * 0.18 + pow(d, 90.0) * 0.5) * (1.0 - dark * 0.8);
		c += sun_col * smoothstep(0.9994, 0.9997, d) * mix(14.0, 2.0, dark);
	}
	if (h > 0.0) {
		if (dark > 0.05) {
			vec2 q = floor(EYEDIR.xz / (0.35 + h) * 160.0);
			c += vec3(0.9, 0.95, 1.0) * step(0.9965, hash(q)) * hash(q + 3.0) * dark * smoothstep(0.02, 0.25, h);
		}
		vec2 p = EYEDIR.xz / (h + 0.12) * 1.1 + vec2(drift, drift * 0.3);
		float f = fbm(p);
		float a = smoothstep(1.0 - cloud * 0.95 - 0.12, 1.0 - cloud * 0.55 + 0.12, f + 0.16) * smoothstep(0.0, 0.14, h);
		float lit = clamp(1.25 - fbm(p + vec2(0.16, 0.08)) * 0.9, 0.35, 1.1);
		c = mix(c, mix(horizon * 0.55, vec3(1.0), 0.7) * lit * mix(1.0, 0.08, dark) * mix(vec3(1.0), sun_col, 0.35), a * 0.9);
	} else {
		c = mix(horizon, ground, smoothstep(0.0, -0.25, h));
	}
	COLOR = c;
}
