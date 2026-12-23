shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled, ambient_light_disabled, blend_add;
#include "res://world/ocean/sea.gdshaderinc"
// Beams of sunlight hanging in the water, broken up by the waves overhead.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D foam_tex : filter_linear_mipmap, repeat_enable;
uniform int steps = 14;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(d, 0.0000001), 1.0);
	vec3 ray = mat3(INV_VIEW_MATRIX) * (v.xyz / v.w);
	float far = min(length(ray), 95.0);
	vec3 dir = normalize(ray);
	if (dir.y > 0.001) far = min(far, -CAMERA_POSITION_WORLD.y / dir.y);
	vec3 s = sun_in_water();
	float jit = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	vec3 sum = vec3(0.0);
	float dt = far / float(steps);
	for (int i = 0; i < steps; i++) {
		float t = (float(i) + jit) * dt;
		vec3 p = CAMERA_POSITION_WORLD + dir * t;
		vec2 q = p.xz - s.xz / s.y * p.y;
		vec2 w = textureLod(sea_slope, vec3((q + sea_origin_a.zw) / sea_patch.y, 1.0), 3.0).xy;
		float n = textureLod(foam_tex, (q + sea_origin_a.zw + w * 25.0) / 89.0 + sea_air.y * 0.0011, 2.5).b;
		float m = textureLod(foam_tex, (q + sea_origin_a.zw + w * 9.0) / 22.25 - sea_air.y * 0.002, 2.0).b;
		float beam = smoothstep(0.50, 0.80, n * 0.6 + m * 0.4);
		sum += beam * exp(min(p.y, 0.0) * WATER_K * 1.3) * exp(-t * sea_deep.w * 1.6) * dt;
	}
	float ahead = 0.25 + 1.4 * pow(max(dot(dir, s), 0.0), 5.0);
	ALBEDO = sum * sea_sun_col.rgb * max(sea_sun_dir.y, 0.0) * WATER_TINT * ahead * 0.24;
}
