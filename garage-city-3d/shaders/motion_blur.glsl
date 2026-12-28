#[compute]
#version 450
// Motion blur: every pixel knows how far away its point of the town is; where that point was on the screen a picture ago gives
// the way it moved, and the colours along this way are mixed.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D depth_tex;
layout(set = 0, binding = 1) uniform sampler2D color_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D out_img;
layout(push_constant, std430) uniform Params {
	mat4 back;            // from this picture (clip space) to the one before
	vec2 size;
	float strength;
	float most;           // longest way in pixels
} p;

void main() {
	ivec2 at = ivec2(gl_GlobalInvocationID.xy);
	if (at.x >= int(p.size.x) || at.y >= int(p.size.y)) { return; }
	vec2 uv = (vec2(at) + 0.5) / p.size;
	float z = max(texelFetch(depth_tex, at, 0).r, 1e-5);
	vec4 was = p.back * vec4(uv * 2.0 - 1.0, z, 1.0);
	vec2 way = (uv - (was.xy / was.w * 0.5 + 0.5)) * p.strength;
	float len = length(way * p.size);
	vec4 mid = texelFetch(color_tex, at, 0);
	if (len < 0.8 || was.w <= 0.0) {
		imageStore(out_img, at, mid);
		return;
	}
	if (len > p.most) { way *= p.most / len; len = p.most; }
	int n = clamp(int(len * 0.6) + 2, 3, 14);
	float jit = fract(52.9829189 * fract(dot(vec2(at), vec2(0.06711056, 0.00583715)))) - 0.5;
	vec3 sum = mid.rgb;
	float w = 1.0;
	for (int k = 0; k < n; k++) {
		vec2 q = uv + way * ((float(k) + 0.5 + jit) / float(n) - 0.5);
		if (q.x < 0.0 || q.y < 0.0 || q.x > 1.0 || q.y > 1.0) { continue; }
		vec3 c = textureLod(color_tex, q, 0.0).rgb;
		sum += min(c, vec3(8.0));
		w += 1.0;
	}
	imageStore(out_img, at, vec4(sum / w, mid.a));
}
