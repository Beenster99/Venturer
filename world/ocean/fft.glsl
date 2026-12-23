#[compute]
#version 450
// Inverse FFT of one whole row or column at a time, in shared memory.
layout(local_size_x = 128, local_size_y = 1, local_size_z = 1) in;
layout(rgba32f, set = 0, binding = 0) uniform restrict image2DArray field_a;
layout(rgba32f, set = 0, binding = 1) uniform restrict image2DArray field_b;
layout(push_constant) uniform Push { vec4 v; } pc;

shared vec4 line_a[512];
shared vec4 line_b[512];
const float PI = 3.14159265359;

vec4 cmul2(vec4 v, vec2 w) { return vec4(v.x * w.x - v.y * w.y, v.x * w.y + v.y * w.x, v.z * w.x - v.w * w.y, v.z * w.y + v.w * w.x); }
ivec3 at(int i) { return pc.v.z > 0.5 ? ivec3(int(gl_WorkGroupID.y), i, int(gl_WorkGroupID.z)) : ivec3(i, int(gl_WorkGroupID.y), int(gl_WorkGroupID.z)); }

void main() {
	int size = int(pc.v.x); int bits = int(pc.v.y);
	int me = int(gl_LocalInvocationID.x);
	int per = max(size / 128, 1);
	for (int j = 0; j < per; j++) {
		int i = me * per + j;
		if (i >= size) break;
		int r = int(bitfieldReverse(uint(i)) >> uint(32 - bits));
		line_a[r] = imageLoad(field_a, at(i));
		line_b[r] = imageLoad(field_b, at(i));
	}
	memoryBarrierShared(); barrier();
	int half_count = size / 2;
	int each = max(half_count / 128, 1);
	for (int s = 0; s < bits; s++) {
		int half_span = 1 << s;
		for (int j = 0; j < each; j++) {
			int b = me * each + j;
			if (b >= half_count) break;
			int lo = b & (half_span - 1);
			int i0 = ((b >> s) << (s + 1)) + lo;
			int i1 = i0 + half_span;
			float ang = PI * float(lo) / float(half_span);
			vec2 w = vec2(cos(ang), sin(ang));
			vec4 a0 = line_a[i0]; vec4 a1 = cmul2(line_a[i1], w);
			vec4 b0 = line_b[i0]; vec4 b1 = cmul2(line_b[i1], w);
			line_a[i0] = a0 + a1; line_a[i1] = a0 - a1;
			line_b[i0] = b0 + b1; line_b[i1] = b0 - b1;
		}
		memoryBarrierShared(); barrier();
	}
	for (int j = 0; j < per; j++) {
		int i = me * per + j;
		if (i >= size) break;
		imageStore(field_a, at(i), line_a[i]);
		imageStore(field_b, at(i), line_b[i]);
	}
}
