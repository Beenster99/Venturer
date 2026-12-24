shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, ambient_light_disabled;
#include "res://world/ocean/sea.gdshaderinc"
// Fills the view behind everything with the glow of the water. Drawn first, before the sea's surface. It stands at the
// very back and is hidden by what is nearer, edge by edge, so that no sky shines through beside a hull.
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0); }
void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 dir = normalize(mat3(INV_VIEW_MATRIX) * (v.xyz / v.w));
	ALBEDO = water_glow(dir, CAMERA_POSITION_WORLD.y + dir.y * 15.0);
	ALPHA = 1.0;
}
