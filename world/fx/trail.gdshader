shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, ambient_light_disabled;
#include "res://world/ocean/sea.gdshaderinc"
// Foam left on the water behind ships and torpedoes. Rides the same waves as the sea.
uniform sampler2D foam_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float bubbles = 0.0;    // torpedo track: a pale line of rising bubbles, not white foam
varying vec3 w;
varying vec2 flat_xz;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	flat_xz = w.xz;
	vec2 rel = w.xz - CAMERA_POSITION_WORLD.xz;
	float d = length(rel);
	vec3 disp = sea_displace(w.xz, max(d * 0.018, 0.5));
	w += vec3(disp.x, disp.y - earth_drop(rel) + 0.04, disp.z);
	// Lift it towards the eye a little, so the coarser sea in the distance never hides it.
	vec3 to = CAMERA_POSITION_WORLD - w;
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w + to * min(0.012, 1.5 / max(d, 1.0)) + vec3(0.0, min(d * 0.0006, 0.6), 0.0), 1.0);
	POSITION = clip;
}
void fragment() {
	vec2 p = flat_xz + sea_origin_a.zw;
	float t = texture(foam_tex, p / 11.125).r * 0.6 + texture(foam_tex, p / 44.5).r * 0.4;
	float edge = 1.0 - pow(abs(UV.x * 2.0 - 1.0), 2.5);
	float want = COLOR.a * edge;
	float a = smoothstep(1.0 - want, 1.35 - want * 0.6, t + 0.12) * smoothstep(0.0, 0.15, want);
	a = max(a, want * 0.35);
	vec3 light = sea_amb.rgb + sea_sun_col.rgb * max(sea_sun_dir.y, 0.0);
	vec3 col = mix(vec3(0.85), vec3(0.42, 0.66, 0.68), bubbles) * light;
	float d = length(w - CAMERA_POSITION_WORLD);
	if (CAMERA_POSITION_WORLD.y < -0.15) ALBEDO = through_water(light * exp(CAMERA_POSITION_WORLD.y * WATER_K) * 0.22, w - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD.y);
	else ALBEDO = through_air(col, w - CAMERA_POSITION_WORLD);
	ALPHA = clamp(a, 0.0, 1.0) * mix(0.85, 0.7, bubbles);
}
