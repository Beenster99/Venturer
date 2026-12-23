shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
#include "res://world/ocean/sea.gdshaderinc"
// Hills across the water, seen as little more than shapes.
uniform sampler3D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 w;
varying vec3 n;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = NORMAL;
}
void fragment() {
	float a = textureLod(noise_tex, w / 420.0, 0.0).r;
	float b = textureLod(noise_tex, w / 90.0 + 0.4, 1.0).r;
	vec3 scrub = mix(vec3(0.05, 0.055, 0.03), vec3(0.15, 0.13, 0.09), smoothstep(0.35, 0.7, a * 0.6 + b * 0.4));
	vec3 nn = normalize(n + (vec3(a, b, a * b) - 0.4) * 0.8);
	vec3 light = sky_ambient(nn) + sea_sun_col.rgb * clamp(dot(nn, sea_sun_dir.xyz), 0.0, 1.0);
	ALBEDO = through_air(scrub * light, w - CAMERA_POSITION_WORLD);
}
