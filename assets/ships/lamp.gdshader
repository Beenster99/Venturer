shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;
#include "res://world/ocean/sea.gdshaderinc"
// One electric lamp as a soft point of light. It never gets smaller than about two pixels; beyond that it only gets fainter.
uniform float lit = 1.0;
const float HALO = 0.7;               // metres across, close to
const float POWER = 0.30;

varying flat vec4 tint;
varying flat float strength;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to = at - CAMERA_POSITION_WORLD;
	float dist = length(to);
	float px = dist * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float size = max(HALO, px * 2.6);
	// A little towards the eye, so that the lamp's own fitting does not cut it.
	vec3 p = at - to / max(dist, 0.1) * min(0.3, dist * 0.2) + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p, 1.0));
	tint = COLOR;
	strength = lit * pow(HALO / size, 1.3) * air_clear(dist) * step(-0.2, CAMERA_POSITION_WORLD.y);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float body = exp(-r * r * 9.0) + 0.12 * exp(-r * 3.0) * (1.0 - smoothstep(0.7, 1.0, r));
	// In twilight the eye is less open, and a lamp has to shine against a brighter sky.
	ALBEDO = tint.rgb * tint.a * body * strength * (POWER + min(sea_amb.g * 2.0, 0.6));
}
