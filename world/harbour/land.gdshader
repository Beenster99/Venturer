shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
#include "res://world/ocean/sea.gdshaderinc"
// Hills across the water, seen as little more than shapes.
uniform sampler3D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float bare = 0.0;      // 1 = pale dry limestone country with terraces
uniform float snow = 0.0;      // how much of the ground lies white
varying vec3 w;
varying vec3 place;
varying vec3 n;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = NORMAL;
	place = VERTEX;
}
void fragment() {
	float a = textureLod(noise_tex, place / 420.0, 0.0).r;
	float b = textureLod(noise_tex, place / 90.0 + 0.4, 1.0).r;
	vec3 scrub = mix(vec3(0.05, 0.055, 0.03), vec3(0.15, 0.13, 0.09), smoothstep(0.35, 0.7, a * 0.6 + b * 0.4));
	vec3 nn = normalize(n + (vec3(a, b, a * b) - 0.4) * 0.8);
	float terrace = smoothstep(0.3, 0.5, abs(fract(place.y / 4.5 + a) - 0.5));
	scrub = mix(scrub, mix(vec3(0.42, 0.34, 0.22), vec3(0.20, 0.18, 0.09), smoothstep(0.4, 0.6, b)) * mix(1.0, 0.75, terrace), bare);
	scrub = mix(scrub, vec3(0.74, 0.78, 0.83), smoothstep(1.0 - snow, 1.25 - snow, a * 0.5 + b * 0.5 + nn.y * 0.25) * step(0.01, snow) * smoothstep(3.0, 12.0, place.y));
	vec3 light = sky_ambient(nn) + sea_sun_col.rgb * clamp(dot(nn, sea_sun_dir.xyz), 0.0, 1.0);
	ALBEDO = through_air(scrub * light, w - CAMERA_POSITION_WORLD);
}
