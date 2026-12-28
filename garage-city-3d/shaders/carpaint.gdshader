shader_type spatial;
// Car paint for many cars at once: COLOR = the colour of the car, stripe = the paint from the album (a = 0: none).
global uniform float wet;
global uniform float snow;
uniform vec4 stripe : source_color = vec4(0.0);
varying vec3 l;
varying vec3 up;
void vertex() { l = VERTEX; up = mat3(MODEL_MATRIX) * NORMAL; }
void fragment() {
	vec3 c = COLOR.rgb;
	float a = abs(l.z);
	float s = step(0.10, a) * step(a, 0.30) * smoothstep(0.35, 0.5, normalize(up).y) * stripe.a;
	c = mix(c, stripe.rgb, s);
	ALBEDO = c;
	METALLIC = 0.3 * (1.0 - s);
	ROUGHNESS = 0.36;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.06;
}
