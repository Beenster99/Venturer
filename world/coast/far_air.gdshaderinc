#include "res://world/ocean/sea.gdshaderinc"
// The light on the land and the air before it change slowly from place to place. Low and Medium (LAND_PLAIN) work them out
// at the corners of the mesh, which saves four looks at the picture of the sky for every point drawn.
#ifdef LAND_PLAIN
varying vec3 air_back;
varying vec3 air_sky;
varying vec3 light_side;
varying vec3 light_over;
varying vec2 air_part;       // how much shows through, and how much of that is not yet lost into the sky

vec3 air_behind(vec3 ray) { return sky_light(vec3(ray.x, abs(ray.y) * 0.2 + length(ray) * 0.006, ray.z), 3.0); }

// For the vertex stage: the way the ground faces there, and the ray from the eye. Only that stage may write a varying, hence no function.
#define SET_AIR(facing, ray) air_part.x = air_clear(length(ray)); air_part.y = smoothstep(0.0, 0.22, air_part.x); air_back = air_behind(ray); air_sky = air_part.x < 0.22 ? sky_light(ray, 1.0) : air_back; light_side = sky_light(normalize(vec3((facing).x, 0.35, (facing).z) + vec3(0.0001)), 6.0); light_over = sky_light(vec3(0.25, 0.95, 0.1), 6.0)
#else
#define SET_AIR(facing, ray)
#endif

vec3 land_ambient(vec3 n) {
#ifdef LAND_PLAIN
	vec3 up = mix(light_side, light_over, 0.35 + 0.35 * clamp(n.y, 0.0, 1.0));
	vec3 low = (sea_deep.rgb * 2.0 + 0.07) * (sea_amb.rgb + sea_sun_col.rgb * max(sea_sun_dir.y, 0.0) * 0.5);
	return mix(low, up, clamp(0.5 + 0.5 * n.y, 0.0, 1.0));
#else
	return sky_ambient(n);
#endif
}

// In thick weather the heights must vanish into the very piece of sky behind them.
vec3 land_air(vec3 lit, vec3 ray) {
#ifdef LAND_PLAIN
	return mix(air_sky, mix(air_back, lit, air_part.x), air_part.y);
#else
	return mix(through_air(lit, ray), sky_light(ray, 1.0), 1.0 - smoothstep(0.0, 0.22, air_clear(length(ray))));
#endif
}
