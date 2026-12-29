// Ray tracing through the town. rays.gd writes the town into a small picture: for each of its 40 x 22 cells the box of the
// building (or the round crown of the tree) that stands there, its colours and the colour of the ground. A ray walks from cell
// to cell, is tested against what stands there, and a second ray from the place it hits asks whether the sun shines on it.
// So water, windows and wet streets mirror what really stands across the street, also what the camera does not see.
global uniform sampler2D rt_map : filter_nearest, repeat_disable;     // rows 0-21: wall rgb, height / 32; 22-43: box x0 z0 x1 z1 in the cell; 44-65: roof rgb, shape; 66-87: ground rgb
global uniform float rt_on;
global uniform vec3 rt_sun;                                          // towards the sun or the moon
global uniform vec3 rt_light;                                        // its light
global uniform vec3 rt_sky;                                          // light from everywhere else
global uniform float rt_lamps;                                       // lit windows at night
const vec2 RT_N = vec2(40.0, 22.0);
const float RT_CELL = 8.0;

float rt_hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }

// The first thing on the way: 0 nothing, 1 wall, 2 roof, 3 crown of a tree, 4 ground. `t` = how far.
int rt_walk(vec3 o, vec3 d, int steps, bool any, out float t, out vec3 n, out ivec2 at) {
	t = 0.0; n = vec3(0.0, 1.0, 0.0); at = ivec2(0);
	d = mix(d, vec3(1e-5), step(abs(d), vec3(1e-5)));                 // never divide by nothing
	vec2 inv = 1.0 / d.xz;
	float tg = d.y < 0.0 ? -o.y / d.y : 1e9;                          // where it meets the ground
	float enter = 0.0;
	vec2 lo = (vec2(0.0) - o.xz) * inv, hi = (RT_N * RT_CELL - o.xz) * inv;
	vec2 mn = min(lo, hi), mx = max(lo, hi);
	enter = max(max(mn.x, mn.y), 0.0);
	float leave = min(mx.x, mx.y);
	if (leave <= enter) { return 0; }
	vec2 p = (o.xz + d.xz * (enter + 0.001)) / RT_CELL;
	ivec2 c = ivec2(clamp(floor(p), vec2(0.0), RT_N - 1.0));
	ivec2 st = ivec2(sign(d.xz));
	vec2 nx = ((vec2(c) + max(vec2(st), 0.0)) * RT_CELL - o.xz) * inv;
	vec2 dl = abs(inv) * RT_CELL;
	for (int k = 0; k < steps; k++) {
		float far = min(nx.x, nx.y);
		vec4 a = texelFetch(rt_map, c, 0);
		float h = a.a * 32.0;
		if (h > 0.05 && min(o.y + d.y * enter, o.y + d.y * far) < h) {
			vec4 b = texelFetch(rt_map, c + ivec2(0, 22), 0);
			float shape = texelFetch(rt_map, c + ivec2(0, 44), 0).a;
			vec2 q0 = (vec2(c) + b.xy) * RT_CELL, q1 = (vec2(c) + b.zw) * RT_CELL;
			if (shape < 0.5) {
				vec3 t0 = (vec3(q0.x, -1.0, q0.y) - o) / d, t1 = (vec3(q1.x, h, q1.y) - o) / d;
				vec3 a0 = min(t0, t1), a1 = max(t0, t1);
				float te = max(max(a0.x, a0.y), a0.z), tl = min(min(a1.x, a1.y), a1.z);
				if (te < tl && te > 0.02 && te < tg) {
					t = te; at = c;
					if (any) { return 1; }
					if (te == a0.y) { n = vec3(0.0, -sign(d.y), 0.0); return 2; }
					n = te == a0.x ? vec3(-sign(d.x), 0.0, 0.0) : vec3(0.0, 0.0, -sign(d.z));
					return 1;
				}
			} else {                                                   // the crown is an egg from a third of the height up
				vec3 r = vec3((q1.x - q0.x) * 0.5, h * 0.36, (q1.y - q0.y) * 0.5);
				vec3 m = vec3((q0.x + q1.x) * 0.5, h * 0.64, (q0.y + q1.y) * 0.5);
				vec3 oo = (o - m) / r, dd = d / r;
				float qa = dot(dd, dd), qb = dot(oo, dd), qc = dot(oo, oo) - 1.0, disc = qb * qb - qa * qc;
				if (disc > 0.0) {
					float te = (-qb - sqrt(disc)) / qa;
					vec3 on = oo + dd * te;                                // a ragged edge: between the leaves one looks through
					vec3 q = floor((o + d * te) * 2.6);
					bool gap = !any && sqrt(disc / qa) < 0.62 * rt_hash(q);
					if (te > 0.02 && te < tg && !gap) { t = te; at = c; n = normalize(on / r); return 3; }
				}
			}
		}
		if (tg < far) { t = tg; at = c; return 4; }
		if (far >= leave) { break; }
		enter = far;
		if (nx.x < nx.y) { nx.x += dl.x; c.x += st.x; } else { nx.y += dl.y; c.y += st.y; }
		if (c.x < 0 || c.y < 0 || c.x >= 40 || c.y >= 22) { break; }
	}
	return 0;
}

// What a ray sees: colour, and how much of it is there (0 = the open sky).
vec4 rt_trace(vec3 o, vec3 d, int steps) {
	float t; vec3 n; ivec2 c;
	int what = rt_walk(o, d, steps, false, t, n, c);
	if (what == 0) { return vec4(0.0); }
	vec3 p = o + d * t;
	vec3 col, glow = vec3(0.0);
	if (what == 1) {
		vec4 w = texelFetch(rt_map, c, 0);
		col = w.rgb * w.rgb;
		// its windows: a row every 2.9 metres, one every 2.4 metres
		vec2 u = vec2(abs(n.x) > 0.5 ? p.z : p.x, p.y);
		vec2 g = vec2(fract(u.x / 2.4), fract(u.y / 2.9));
		float win = step(0.28, g.x) * step(g.x, 0.72) * step(0.32, g.y) * step(g.y, 0.80) * step(u.y, w.a * 32.0 - 0.6);
		float on = step(0.4, rt_hash(vec3(floor(u / vec2(2.4, 2.9)), float(c.x + c.y * 40)))) * rt_lamps;
		col = mix(col, vec3(0.03, 0.04, 0.05), win);
		glow = vec3(1.0, 0.70, 0.36) * win * on * 1.5;
	} else if (what == 4) {
		vec3 q = texelFetch(rt_map, c + ivec2(0, 66), 0).rgb;
		col = q * q;
	} else {
		vec3 q = texelFetch(rt_map, c + ivec2(0, 44), 0).rgb;
		col = q * q;
		if (what == 3) { col *= 0.45 + 0.9 * rt_hash(floor(p * 3.1)); }              // leaves in light and shade
	}
	float lit = max(dot(n, rt_sun), 0.0);
	if (lit > 0.0) {
		float t2; vec3 n2; ivec2 c2;
		if (rt_walk(p + n * 0.05, rt_sun, 7, true, t2, n2, c2) != 0) { lit *= 0.12; }
	}
	return vec4(col * (rt_light * lit + rt_sky * (0.75 + 0.25 * n.y)) + glow, 1.0);
}
