shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled, ambient_light_disabled, blend_premul_alpha;
#include "res://world/ocean/sea.gdshaderinc"
// Fills the view behind everything with the glow of the water. Drawn first, before the sea's surface.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 dir = normalize(mat3(INV_VIEW_MATRIX) * (v.xyz / v.w));
	float sky = d <= 0.0000001 ? 1.0 : 0.0;
	ALBEDO = water_glow(dir, CAMERA_POSITION_WORLD.y + dir.y * 15.0) * sky;
	ALPHA = sky;
}
