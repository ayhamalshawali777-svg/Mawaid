shader_type spatial;
// Light you can see in the air: the cone below a street lamp or in front of a car. For every pixel the way of the look through
// the cone is worked out exactly, and along it the light that dust and mist send to the eye (the integral of 1 / distance^2).
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
global uniform float night;
global uniform float power;
global uniform float wet;
uniform float len = 4.4;            // height of the cone (its tip is the lamp, it opens towards -y)
uniform float slope = 0.62;         // radius per metre
uniform vec3 tint : source_color = vec3(1.0, 0.80, 0.52);
uniform float strength = 0.05;
uniform float street = 1.0;         // 1: a lamp that the town switches on, 0: carried by a vehicle (COLOR = its light)
varying vec3 eye;                   // in the space of the cone
varying vec3 pos;
varying vec3 wpos;
varying vec3 col;

void vertex() {
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	pos = VERTEX;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	col = mix(COLOR.rgb, tint, street);
}

void fragment() {
	vec3 d = normalize(pos - eye);
	float k = slope * slope;
	float a = d.x * d.x + d.z * d.z - k * d.y * d.y;
	float b = eye.x * d.x + eye.z * d.z - k * eye.y * d.y;
	float c = eye.x * eye.x + eye.z * eye.z - k * eye.y * eye.y;
	float t0 = 1e6, t1 = -1e6;                                       // the way in and the way out: through the side ...
	int hits = 0;
	float disc = b * b - a * c;
	if (disc > 0.0) {
		float q = sqrt(disc);
		vec2 r = vec2((-b - q) / a, (-b + q) / a);
		for (int i = 0; i < 2; i++) {
			float y = eye.y + d.y * r[i];
			if (y < 0.0 && y > -len) { t0 = min(t0, r[i]); t1 = max(t1, r[i]); hits++; }
		}
		if (hits == 1) {                                                // ... or through the open end
			float e = (-len - eye.y) / d.y;
			t0 = min(t0, e); t1 = max(t1, e);
		}
	}
	t0 = max(t0, 0.0);
	vec3 w = normalize(wpos - CAMERA_POSITION_WORLD);
	if (w.y < 0.0) { t1 = min(t1, (0.05 - CAMERA_POSITION_WORLD.y) / w.y); }        // the street stops the look
	float light = 0.0;
	if (t1 > t0) {
		float near = -dot(eye, d);                                     // closest to the lamp
		float h = max(length(eye + d * near), 0.12);
		light = (atan((t1 - near) / h) - atan((t0 - near) / h)) / h;
		vec3 m = eye + d * (t0 + t1) * 0.5;
		float edge = length(m.xz) / max(-m.y * slope, 0.01);
		light *= (1.0 - smoothstep(0.35, 1.0, edge)) * (1.0 - smoothstep(len * 0.55, len, -m.y));
	}
	float on = mix(1.0, smoothstep(0.3, 0.6, night) * power, street);
	ALBEDO = col * min(light, 3.0) * strength * on * (1.0 + wet * 0.8);
}
