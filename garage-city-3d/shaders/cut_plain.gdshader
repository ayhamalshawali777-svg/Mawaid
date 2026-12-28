shader_type spatial;
instance uniform float cut_y = 1000.0;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 glow = vec3(0.0);
uniform float rough = 0.6;
uniform float metal = 0.0;
void fragment() {
	if ((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y > cut_y) { discard; }
	ALBEDO = tint;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = glow;
}
