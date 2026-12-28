shader_type spatial;
// A lamp that is switched on when it gets dark.
global uniform float night;
global uniform float power;
uniform vec3 lamp : source_color = vec3(1.0, 0.82, 0.52);
uniform float strength = 4.5;
uniform float tube = 0.0;             // 1: neon - coloured glass, white-hot in the middle
void fragment() {
	float on = smoothstep(0.3, 0.6, night) * power;
	ALBEDO = mix(mix(vec3(0.75, 0.74, 0.7), lamp * 0.7 + 0.1, tube), lamp, on);
	ROUGHNESS = 0.25;
	float core = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * tube;
	EMISSION = mix(lamp, vec3(1.0), core * 0.05) * strength * on;
}
