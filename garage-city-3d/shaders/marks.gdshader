shader_type spatial;
// The plans and marks of the player, painted onto the ground. Where something stands in front of it, it shines through faintly.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D marks : filter_linear, repeat_disable;
uniform sampler2D decks : filter_nearest, repeat_disable;     // cells with a bridge: the marks lie on its deck
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 area;                                            // the town: corner and size in metres
uniform float boost = 1.0;

varying vec3 world;

vec3 linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, d);
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	v.xyz /= v.w;
	vec3 seen = (INV_VIEW_MATRIX * vec4(v.xyz, 1.0)).xyz;
	vec2 at = (world.xz - area.xy) / area.zw;
	float show = 1.0;
	vec2 sat = (seen.xz - area.xy) / area.zw;
	bool inside = sat.x > 0.0 && sat.y > 0.0 && sat.x < 1.0 && sat.y < 1.0;
	if (inside && seen.y > 0.3 && seen.y < 4.2 && texture(decks, sat).r > 0.5) {
		at = sat;
	} else if (v.z > VERTEX.z + 0.45) {
		show = 0.4;
	}
	vec4 c = texture(marks, at);
	if (c.a < 0.004) {
		discard;
	}
	ALBEDO = linear(clamp(c.rgb / c.a, 0.0, 1.0)) * boost;
	ALPHA = c.a * show;
}
