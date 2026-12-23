#[compute]
#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image2D lut;
layout(push_constant) uniform Push { vec4 sun; vec4 misc; } pc;   // misc.x = haze
#include "sky_core.gdshaderinc"

void main() {
	ivec2 id = ivec2(gl_GlobalInvocationID.xy);
	vec2 uv = (vec2(id) + 0.5) / vec2(imageSize(lut));
	float s = clamp((uv.y - 0.004) / 0.992, 0.0, 1.0);
	float el = s * s * 0.5 * SKY_PI;
	float az = uv.x * 2.0 * SKY_PI + atan(pc.sun.z, pc.sun.x);
	vec3 dir = vec3(cos(az) * cos(el), sin(el), sin(az) * cos(el));
	imageStore(lut, id, vec4(atmosphere(dir, normalize(pc.sun.xyz), pc.misc.x), 1.0));
}
