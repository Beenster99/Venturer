#[compute]
#version 450
// Turns the transformed fields into displacement, slopes and lasting whitecaps.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba32f, set = 0, binding = 0) uniform restrict readonly image2DArray field_a;
layout(rgba32f, set = 0, binding = 1) uniform restrict readonly image2DArray field_b;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2DArray displacement;
layout(rgba16f, set = 0, binding = 3) uniform restrict image2DArray slopes;
layout(push_constant) uniform Push { float choppiness; float delta; float foam_bias; float foam_gain; } pc;

void main() {
	ivec3 id = ivec3(gl_GlobalInvocationID);
	vec4 a = imageLoad(field_a, id);
	vec4 b = imageLoad(field_b, id);
	float c = pc.choppiness;
	float jxx = 1.0 + c * b.z;
	float jzz = 1.0 + c * b.w;
	float jacobian = jxx * jzz - c * c * a.w * a.w;
	float fresh = clamp((pc.foam_bias - (id.z == 2 ? 0.2 : 0.0) - jacobian) * pc.foam_gain, 0.0, 1.0);
	float old = imageLoad(slopes, id).z;
	float foam = clamp(max(fresh, old * exp(-pc.delta * 0.38) - pc.delta * 0.02), 0.0, 1.0);
	vec2 slope = vec2(b.x / max(jxx, 0.3), b.y / max(jzz, 0.3));
	imageStore(displacement, id, vec4(a.x * c, a.y, a.z * c, jacobian));
	imageStore(slopes, id, vec4(slope, foam, dot(slope, slope)));
}
