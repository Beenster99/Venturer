shader_type spatial;
render_mode cull_disabled, unshaded, fog_disabled, shadows_disabled;
#include "res://world/ocean/sea.gdshaderinc"
// Rails and rigging: never thinner than a pixel, but fainter instead, so they do not sparkle.
uniform vec3 paint : source_color = vec3(0.05);
uniform float radius = 0.015;
varying float cover;
varying vec3 wpos;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(w - CAMERA_POSITION_WORLD);
	float half_px = d / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float want = max(radius, half_px * 1.0);
	cover = pow(clamp(radius / want, 0.0, 1.0), 1.4);
	VERTEX += NORMAL * (want - radius);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 light = sea_amb.rgb * 0.8 + sea_sun_col.rgb * 0.4;
	if (CAMERA_POSITION_WORLD.y < -0.15) ALBEDO = through_water(paint * daylight_at(wpos.y) * 0.6, wpos - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD.y);
	else ALBEDO = through_air(paint * light, wpos - CAMERA_POSITION_WORLD);
	ALPHA = cover * 0.95;
}
