shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, ambient_light_disabled;
#include "res://world/ocean/sea.gdshaderinc"
// Sea grass, leaning and swaying with the swell overhead.
varying vec3 w;
varying float up;
varying float tone;
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = UV.y;
	tone = COLOR.r;
	vec2 at = root.xz + sea_origin_a.xy;
	float t = sea_air.y;
	vec2 sway = vec2(sin(t * 0.8 + at.x * 0.11 + at.y * 0.05), cos(t * 0.63 + at.y * 0.09)) * 0.32 + vec2(0.18, 0.05);
	sway += vec2(sin(t * 1.9 + w.x * 2.0), cos(t * 1.7 + w.z * 2.3)) * 0.06;
	w.xz += sway * up * up;
	w.y -= dot(sway, sway) * up * up * 0.5;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() {
	vec3 col = mix(vec3(0.035, 0.05, 0.02), mix(vec3(0.12, 0.17, 0.05), vec3(0.20, 0.17, 0.07), tone), up);
	col = mix(col, mix(vec3(0.05, 0.035, 0.015), vec3(0.17, 0.115, 0.04), up), 0.8 * COLD_WATER);     // brown kelp in the north
	col *= daylight_at(w.y) * (0.4 + 0.6 * up) * (0.8 + caustics(w) * 0.6);
	ALBEDO = through_water(col, w - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD.y);
}
