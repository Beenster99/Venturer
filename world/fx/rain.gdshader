shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, ambient_light_disabled;
#include "res://world/ocean/sea.gdshaderinc"
varying vec3 w;
void vertex() {
	// Streaks hang along their fall and turn to face the eye.
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 fall = normalize(vec3(sea_origin_b.z * sea_state.y * 0.9, -1.0, sea_origin_b.w * sea_state.y * 0.9));
	vec3 side = normalize(cross(fall, CAMERA_POSITION_WORLD - c));
	w = c + side * VERTEX.x + fall * VERTEX.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() {
	ALBEDO = sea_amb.rgb * 1.3;
	ALPHA = 0.30 * (1.0 - abs(UV.y * 2.0 - 1.0)) * smoothstep(2.5, 9.0, length(w - CAMERA_POSITION_WORLD)) * step(0.0, w.y);
}
