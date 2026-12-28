shader_type sky;
render_mode use_debanding;
// The sky as physics makes it: sunlight scattered on its way through the air - by the air itself (Rayleigh: blue far more than
// red, so noon is blue and the evening red) and by haze (Mie: the bright ring around the sun). Clouds, stars and the overcast
// colours of bad weather are painted on top. The same formulas are in air.gd (colour of the sun, of the haze far away).
uniform vec3 sun_dir = vec3(0.3, 0.6, 0.3);          // where the sun really is (the shadows use a higher one)
uniform float power = 20.0;
uniform float haze = 1.0;                            // how much dust and vapour is in the air
uniform float air = 1.0;                             // 1: a clear sky, 0: only the colours below (rain, sand storm, night)
uniform vec3 top : source_color = vec3(0.16, 0.36, 0.72);
uniform vec3 horizon : source_color = vec3(0.66, 0.78, 0.90);
uniform vec3 ground : source_color = vec3(0.30, 0.34, 0.30);
uniform vec3 sun_col : source_color = vec3(1.0, 0.9, 0.7);
uniform float cloud = 0.45;
uniform float dark = 0.0;
uniform float drift = 0.0;
const float R = 6371.0;                              // kilometres
const float TOP = 6451.0;
const vec3 RAY = vec3(0.0058, 0.0135, 0.0331);       // scattering per kilometre of red, green, blue: 1 / wavelength^4
const float MIE = 0.0040;
const vec3 OZONE = vec3(0.00065, 0.00188, 0.00008);

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float a = 0.5, s = 0.0; for (int k = 0; k < 5; k++) { s += a * noise(p); p = p * 2.03 + 7.1; a *= 0.5; } return s; }

// how many atmospheres thick the air is towards an angle (Kasten and Young)
float mass(float mu) {
	float m = max(mu, -0.02);
	return 1.0 / (m + 0.15 * pow(93.885 - degrees(acos(clamp(m, -1.0, 1.0))), -1.253));
}

vec3 scatter(vec3 d, vec3 s) {
	d.y = max(d.y, 0.004);
	d = normalize(d);
	vec3 o = vec3(0.0, R + 0.2, 0.0);
	float b = dot(o, d);
	float len = -b + sqrt(b * b - dot(o, o) + TOP * TOP);
	float mu = dot(d, s);
	float pr = 0.0596831 * (1.0 + mu * mu);
	float g = 0.78;
	float pm = 0.1193662 * (1.0 - g * g) * (1.0 + mu * mu) / ((2.0 + g * g) * pow(max(1.0 + g * g - 2.0 * g * mu, 1e-4), 1.5));
	vec3 sum = vec3(0.0);
	float dr = 0.0, dm = 0.0, t0 = 0.0;
	const int N = 14;
	for (int k = 1; k <= N; k++) {
		float u = float(k) / float(N);
		float t1 = len * u * u;                       // short steps near the eye, where the air is thick
		float dt = t1 - t0;
		vec3 p = o + d * (t0 + dt * 0.5);
		t0 = t1;
		float r = length(p), h = max(r - R, 0.0);
		float er = exp(-h / 8.0), em = exp(-h / 1.2);
		dr += er * dt * 0.5;
		dm += em * dt * 0.5;
		float m = mass(dot(p / r, s));
		vec3 t = exp(-(RAY * (dr + er * 8.0 * m) + MIE * haze * 1.1 * (dm + em * 1.2 * m) + OZONE * m * 20.0));
		// light that was scattered more than once comes from everywhere: it fills what the first bounce leaves dark
		vec3 more = exp(-RAY * (dr * 0.6 + er * 4.0 * min(m, 8.0))) * 0.022;
		sum += dt * (t * (RAY * er * pr + MIE * haze * em * pm) + more * RAY * er);
		dr += er * dt * 0.5;
		dm += em * dt * 0.5;
	}
	return sum * power;
}

void sky() {
	float h = EYEDIR.y;
	vec3 flat_c = mix(horizon, top, pow(clamp(h, 0.0, 1.0), 0.45));
	vec3 c = air > 0.01 ? mix(flat_c, scatter(EYEDIR, sun_dir), air) : flat_c;
	if (LIGHT0_ENABLED) {
		vec3 at = dark > 0.5 ? LIGHT0_DIRECTION : sun_dir;
		float d = max(dot(EYEDIR, at), 0.0);
		c += sun_col * (pow(d, 6.0) * 0.10 * (1.0 - air) + pow(d, 160.0) * 0.35) * (1.0 - dark * 0.8);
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
		c = mix(c, mix(horizon * 0.55, vec3(1.0), 0.7) * lit * mix(1.0, 0.08, dark) * mix(vec3(1.0), sun_col, 0.35 + 0.35 * air), a * 0.9);
	} else {
		c = mix(air > 0.01 ? mix(horizon, scatter(vec3(EYEDIR.x, 0.01, EYEDIR.z), sun_dir), air) : horizon, ground, smoothstep(0.0, -0.25, h));
	}
	COLOR = c;
}
