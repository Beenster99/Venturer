#[compute]
#version 450
// One point in sixteen of the clouds that the camera sees. See cloud_view.gd.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image2D fresh;
layout(set = 0, binding = 1) uniform sampler3D shape_tex;
layout(set = 0, binding = 2) uniform sampler3D detail_tex;
layout(std430, set = 0, binding = 3) restrict readonly buffer Params {
	vec4 right;        // the camera's axes; w = half its width and height at one metre, with a margin
	vec4 up;
	vec4 back;         // w = steps
	vec4 was_right;    // and as they were in the last frame
	vec4 was_up;
	vec4 was_back;     // w = 1 when the last picture can be used
	vec4 light_dir;
	vec4 cloud;        // cover, kind, top
	vec4 drift;        // xy now, zw in the last frame
	ivec4 size;        // of the whole picture; zw = the point of each four by four drawn now
} p;
#include "sky_core.gdshaderinc"

void main() {
	ivec2 id = ivec2(gl_GlobalInvocationID.xy);
	ivec2 px = id * 4 + p.size.zw;
	vec2 q = (vec2(px) + 0.5) / vec2(p.size.xy) * 2.0 - 1.0;
	vec3 dir = normalize(p.right.xyz * q.x * p.right.w - p.up.xyz * q.y * p.up.w - p.back.xyz);
	float jitter = fract(52.9829189 * fract(dot(vec2(px), vec2(0.06711056, 0.00583715))));
	imageStore(fresh, id, march_low_clouds(shape_tex, detail_tex, dir, p.light_dir.xyz, p.drift.xy, p.cloud.x, p.cloud.y, p.cloud.z, int(p.back.w), jitter));
}
