shader_type spatial;
render_mode cull_disabled, unshaded, fog_disabled, shadows_disabled;
#include "res://world/ocean/sea.gdshaderinc"
// Rails and rigging: never thinner than a pixel, but fainter instead, so they do not sparkle.
uniform vec3 paint : source_color = vec3(0.05);
uniform float radius = 0.015;
varying float cover;
varying vec3 wpos;
varying vec3 wnorm;
varying float along;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(w - CAMERA_POSITION_WORLD);
	float half_px = d / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float want = max(radius, half_px * 1.0);
	cover = pow(clamp(radius / want, 0.0, 1.0), 1.4);
	VERTEX += NORMAL * (want - radius);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	along = VERTEX.z;
}
void fragment() {
	vec3 light = sea_amb.rgb * 0.8 + sea_sun_col.rgb * 0.4;
	float near = 1.0 - smoothstep(0.0012, 0.005, length(fwidth(wpos)));
	if (near > 0.0) {
		// Close to it is round, and laid up of twisted strands.
		vec3 n = normalize(wnorm);
		float strand = abs(sin(atan(n.y, n.x) * 2.0 + along * 70.0));
		light = mix(light, (sea_amb.rgb * (0.75 + 0.45 * n.y) + sea_sun_col.rgb * clamp(dot(n, sea_sun_dir.xyz), 0.0, 1.0) * 1.2) * mix(0.35, 1.25, sqrt(strand)), near);
	}
	if (CAMERA_POSITION_WORLD.y < -0.15) ALBEDO = through_water(paint * daylight_at(wpos.y) * 0.6, wpos - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD.y);
	else ALBEDO = through_air(paint * light, wpos - CAMERA_POSITION_WORLD);
	ALPHA = cover * 0.95;
}
