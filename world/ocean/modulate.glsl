#[compute]
#version 450
// Moves every wave on to the present moment and packs eight real fields into two images.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba32f, set = 0, binding = 0) uniform restrict readonly image2DArray h0_image;
layout(rgba32f, set = 0, binding = 1) uniform restrict writeonly image2DArray field_a;
layout(rgba32f, set = 0, binding = 2) uniform restrict writeonly image2DArray field_b;
layout(push_constant) uniform Push { vec4 patch_len; float time; float period; float pad0; float pad1; } pc;

const float PI = 3.14159265359;
vec2 cmul(vec2 a, vec2 b) { return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }
vec2 times_i(vec2 a) { return vec2(-a.y, a.x); }

void main() {
	ivec3 id = ivec3(gl_GlobalInvocationID);
	int size = imageSize(h0_image).x;
	ivec2 n = ivec2(id.x < size / 2 ? id.x : id.x - size, id.y < size / 2 ? id.y : id.y - size);
	vec2 k = vec2(n) * 2.0 * PI / pc.patch_len[id.z];
	float len = max(length(k), 1e-6);
	float w = sqrt(9.81 * len * (1.0 + pow(len / 370.0, 2.0)));
	float w0 = 2.0 * PI / pc.period;
	w = max(floor(w / w0 + 0.5), 1.0) * w0;    // the sea repeats after one period, so phases stay exact
	float cycles = fract(w / (2.0 * PI) * pc.time);
	vec2 e = vec2(cos(2.0 * PI * cycles), -sin(2.0 * PI * cycles));
	vec4 s = imageLoad(h0_image, id);
	vec2 h = cmul(s.xy, e) + cmul(s.zw, vec2(e.x, -e.y));
	vec2 ih = times_i(h);
	vec2 dx = ih * k.x / len;
	vec2 dz = ih * k.y / len;
	vec2 sx = ih * k.x;
	vec2 sz = ih * k.y;
	vec2 dxx = -h * k.x * k.x / len;
	vec2 dzz = -h * k.y * k.y / len;
	vec2 dxz = -h * k.x * k.y / len;
	if (n.x == -size / 2 || n.y == -size / 2) { dx = dz = sx = sz = dxz = vec2(0.0); }
	imageStore(field_a, id, vec4(dx + times_i(h), dz + times_i(dxz)));
	imageStore(field_b, id, vec4(sx + times_i(sz), dxx + times_i(dzz)));
}
