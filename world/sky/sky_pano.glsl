#[compute]
#version 450
// The whole sky, clouds included, as the sea sees it. Drawn a band at a time.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image2D pano;
layout(set = 0, binding = 1) uniform sampler2D lut;
layout(set = 0, binding = 2) uniform sampler3D shape_tex;
layout(set = 0, binding = 3) uniform sampler3D detail_tex;
layout(std430, set = 0, binding = 4) restrict readonly buffer Params {
	vec4 sun;          // w = sky brightness
	vec4 light_dir;    // the sun or the moon, whichever lights the clouds
	vec4 light_col;
	vec4 amb_top;
	vec4 amb_low;
	vec4 night;        // rgb added to the sky, w = haze blend
	vec4 cloud;        // cover, kind, top, dark
	vec4 drift;
	vec4 haze_col;
} p;
layout(push_constant) uniform Push { vec4 v; } pc;
#include "sky_core.gdshaderinc"

void main() {
	ivec2 id = ivec2(gl_GlobalInvocationID.xy) + ivec2(0, int(pc.v.x));
	ivec2 size = imageSize(pano);
	if (id.y >= size.y) return;
	vec3 dir = pano_dir((vec2(id) + 0.5) / vec2(size));
	dir.y = abs(dir.y);
	vec3 col = textureLod(lut, sky_lut_uv(dir, p.sun.xyz), 0.0).rgb * p.sun.w + p.night.rgb * (0.5 + 0.5 * exp(-dir.y * 3.0));
	col += aurora(shape_tex, dir, p.drift.z, p.drift.w, 0.5);
	vec4 c = march_clouds(shape_tex, detail_tex, dir, p.light_dir.xyz, p.light_col.rgb, p.amb_top.rgb, p.amb_low.rgb,
		p.drift.xy, p.cloud.x, p.cloud.y, p.cloud.z, int(pc.v.y), 0.5);
	float far = max(exp(-dir.y * 26.0), 1.0 - smoothstep(0.008, 0.075, dir.y));
	c.rgb = mix(c.rgb, col * (1.0 - c.a), far * 0.92);
	col = col * c.a + c.rgb;
	col = mix(col, p.haze_col.rgb, clamp(p.night.w * exp(-dir.y * p.haze_col.w), 0.0, 1.0));
	imageStore(pano, id, vec4(col, 1.0));
}
