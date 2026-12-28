shader_type spatial;
global uniform float night;
global uniform float power;
uniform vec3 lamp : source_color = vec3(1.0, 0.82, 0.52);
uniform float strength = 4.5;
void fragment() {
	float on = smoothstep(0.3, 0.6, night) * power;
	ALBEDO = mix(vec3(0.75, 0.74, 0.7), lamp, on);
	ROUGHNESS = 0.25;
	EMISSION = lamp * strength * on;
}
