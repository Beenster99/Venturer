#[compute]
#version 450
// Averages slopes and squared slopes, so distant water turns lost ripples into roughness.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict readonly image2DArray src;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2DArray dst;

void main() {
	ivec3 id = ivec3(gl_GlobalInvocationID);
	ivec2 s = id.xy * 2;
	vec4 v = imageLoad(src, ivec3(s, id.z)) + imageLoad(src, ivec3(s + ivec2(1, 0), id.z))
		+ imageLoad(src, ivec3(s + ivec2(0, 1), id.z)) + imageLoad(src, ivec3(s + ivec2(1, 1), id.z));
	imageStore(dst, id, v * 0.25);
}
