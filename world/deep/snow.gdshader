shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, ambient_light_disabled, blend_add;
#include "res://world/ocean/sea.gdshaderinc"
// Specks drifting in the water. They fill a box that travels with the eye and wraps round, so there is always the same number.
const float BOX = 26.0;
uniform vec3 drift;
varying vec3 w;
varying float shine;
void vertex() {
	vec3 r = MODEL_MATRIX[3].xyz;
	vec3 slow = vec3(sin(r.x * 40.0 + sea_air.y * 0.3), -sea_air.y * 0.12 * (0.5 + INSTANCE_CUSTOM.x), cos(r.z * 37.0 + sea_air.y * 0.23)) * 0.5;
	vec3 p = mod(r * BOX + slow - drift - CAMERA_POSITION_WORLD, BOX) - BOX * 0.5;
	w = CAMERA_POSITION_WORLD + p;
	float d = length(p);
	float size = (0.004 + 0.011 * INSTANCE_CUSTOM.y * INSTANCE_CUSTOM.y) + d * 0.0006;
	vec3 view = (VIEW_MATRIX * vec4(w, 1.0)).xyz + vec3(VERTEX.xy * size * 2.0, 0.0);
	POSITION = PROJECTION_MATRIX * vec4(view, 1.0);
	shine = (1.0 - smoothstep(BOX * 0.3, BOX * 0.5, d)) * smoothstep(0.3, 1.5, d) * (0.3 + 0.7 * INSTANCE_CUSTOM.z);
	if (w.y > -0.3) shine = 0.0;
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = daylight_at(w.y) * vec3(0.05, 0.075, 0.08) * shine * (1.0 - smoothstep(0.2, 1.0, r));
}
