shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, ambient_light_disabled;
#include "res://world/ocean/sea.gdshaderinc"
// In Norway: wet dark rock at the tide line, thin birch and heather, bare grey rock, then snow wherever it can lie.
uniform sampler3D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float snow_line = 420.0;
uniform float dry = 0.0;      // 1 = Mediterranean: pale limestone, dust and thorn scrub
uniform vec4 hole = vec4(0.0);    // the stretch that is drawn finely instead: middle along and inland, half sizes
uniform vec4 lie = vec4(0.0);     // the ways along the shore and inland, east and north
uniform float fine = 0.0;
varying vec3 w;
varying vec3 place;
varying vec3 n;
void vertex() {
	place = VERTEX;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w.y -= earth_drop(w.xz);
	n = NORMAL;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() {
	if (hole.z > 0.0) {
		vec2 q = vec2(place.x, -place.z);
		if (abs(dot(q, lie.xy) - hole.x) < hole.z && abs(dot(q, lie.zw) - hole.y) < hole.w) discard;
	}
	vec4 a = textureLod(noise_tex, place / vec3(2600.0, 1500.0, 2600.0), 0.0);
	vec4 b = textureLod(noise_tex, place / vec3(610.0, 420.0, 610.0) + 0.3, 0.0);
	vec4 c = textureLod(noise_tex, place / 170.0 + 0.6, 0.0);
	float near = 1.0 - smoothstep(5000.0, 16000.0, length(w));
	// Gullies and buttresses finer than the mesh.
	vec3 bump = (vec3(b.r, 0.5, textureLod(noise_tex, place.zxy / vec3(610.0, 610.0, 420.0), 0.0).r) - 0.5) * 2.4 + (vec3(c.r, 0.5, textureLod(noise_tex, place.zxy / 170.0, 0.0).r) - 0.5) * 1.6 * near;
	// Close to, rocks and hollows of a few metres.
	float by = fine * (1.0 - smoothstep(1500.0, 5000.0, length(w)));
	vec4 d = textureLod(noise_tex, place / vec3(47.0, 30.0, 47.0) + 0.2, 0.0);
	vec4 f = textureLod(noise_tex, place.zxy / vec3(15.0, 15.0, 9.0) + 0.7, 0.0);
	bump += ((vec3(d.r, 0.5, d.g) - 0.5) * 2.2 + (vec3(f.r, 0.5, f.g) - 0.5) * 1.3) * by;
	vec3 nn = normalize(n + bump * max(smoothstep(5.0, 90.0, place.y), by * 0.35 * smoothstep(0.5, 4.0, place.y)) * 0.8 + vec3(0.0, 0.15, 0.0));
	float rough = a.r * 0.5 + b.r * 0.5;
	vec3 rock = mix(vec3(0.075, 0.078, 0.085), vec3(0.19, 0.185, 0.18), smoothstep(0.3, 0.7, rough));
	vec3 scrub = mix(vec3(0.035, 0.040, 0.022), vec3(0.085, 0.070, 0.035), smoothstep(0.3, 0.7, c.r));
	vec3 stone = mix(vec3(0.20, 0.155, 0.11), vec3(0.42, 0.36, 0.28), smoothstep(0.3, 0.7, rough));
	vec3 thorn = mix(vec3(0.060, 0.062, 0.030), vec3(0.24, 0.18, 0.10), smoothstep(0.38, 0.62, c.r * 0.6 + b.r * 0.4));
	rock = mix(rock, stone, dry);
	scrub = mix(scrub, thorn, dry);
	float grows = smoothstep(0.62, 0.86, nn.y + (rough - 0.5) * 0.5) * smoothstep(4.0, 16.0, place.y) * (1.0 - smoothstep(min(snow_line, 1400.0) * 0.5, min(snow_line, 1400.0) * 0.9, place.y + (rough - 0.5) * 220.0));
	vec3 col = mix(rock, scrub, grows);
	col *= 1.0 + (d.r * 0.6 + f.r * 0.4 - 0.5) * 1.1 * by;
	// Shingle and sand above the wash, in the gentler places.
	vec3 sand = mix(vec3(0.16, 0.155, 0.145), vec3(0.40, 0.34, 0.25), dry) * (0.8 + 0.4 * f.r);
	col = mix(col, sand, fine * smoothstep(0.3, 1.2, place.y) * (1.0 - smoothstep(2.5, 5.5, place.y + (d.r - 0.5) * 3.0)) * smoothstep(0.90, 0.97, n.y));
	col *= mix(0.45, 1.0, smoothstep(mix(0.5, 0.2, fine), mix(5.0, 1.4, fine), place.y));
	float white = smoothstep(-90.0, 120.0, place.y - snow_line + (rough - 0.5) * 520.0) * smoothstep(0.42, 0.72, nn.y + (b.r - 0.5) * 0.35);
	col = mix(col, vec3(0.80, 0.83, 0.87), white);
	vec3 light = sky_ambient(nn) + sea_sun_col.rgb * clamp(dot(nn, sea_sun_dir.xyz), 0.0, 1.0);
	// A thin line of surf where the swell meets the rock.
	float surf = (1.0 - smoothstep(mix(0.4, 0.1, fine), mix(2.6, 1.0, fine), place.y - b.r * mix(1.5, 0.6, fine))) * smoothstep(0.35, 0.6, textureLod(noise_tex, vec3(place.xz / 260.0, sea_air.y * 0.03), 0.0).r) * near;
	col = mix(col, vec3(0.75), surf * 0.8);
	if (CAMERA_POSITION_WORLD.y < -0.15 && w.y < 0.5) discard;
	vec3 ray = w - CAMERA_POSITION_WORLD;
	col = through_air(col * light, ray);
	// In thick weather the heights must vanish into the very piece of sky behind them.
	ALBEDO = mix(col, sky_light(ray, 1.0), 1.0 - smoothstep(0.0, 0.22, air_clear(length(ray))));
}
