shader_type spatial;
render_mode unshaded, cull_back, fog_disabled, shadows_disabled, ambient_light_disabled;
#include "res://world/ocean/sea.gdshaderinc"
// The sea floor and the stones on it. Vertex colour: r rock, g weed, b mud, the rest sand.
uniform sampler3D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 hull;            // heading sin/cos, half length, height of the keel above y = 0 (negative)
uniform bool stone = false;   // a loose stone or ridge: rock all over, silted on top
uniform vec2 origin;          // the boat's true place, so the pattern stays with the ground
varying vec3 w;
varying vec3 tp;
varying vec3 gn;
varying vec4 kind;

// The noise repeats after one unit, so two copies at odd angles are laid over each other to hide it.
float n3(vec3 p, float lod) {
	float a = textureLod(noise_tex, p, lod).r;
	float b = textureLod(noise_tex, vec3(p.x * 0.31 - p.z * 0.22, p.y * 0.38 + 0.4, p.x * 0.22 + p.z * 0.31), max(lod - 1.4, 0.0)).r;
	return clamp((a * 0.5 + b * 0.5 - 0.5) * 1.35 + 0.5, 0.0, 1.0);
}

float height_of(vec3 p, vec4 k, float px) {
	float lod = clamp(log2(px * 28.0), 0.0, 5.0);
	float warp = n3(p / 9.0, 0.0) - 0.5;
	float along = p.x * 0.86 + p.z * 0.5 + warp * 6.0 + (n3(p / 37.0, 0.0) - 0.5) * 22.0;
	float ripple = (0.5 + 0.5 * sin(along * 6.0)) * (1.0 - smoothstep(0.04, 0.22, px));
	float sand = pow(ripple, 1.6) * 0.06 * smoothstep(0.35, 0.6, n3(p / 31.0, 0.0)) + n3(p / 3.1, lod) * 0.05;
	float mud = n3(p / 4.7, lod) * 0.05 + pow(n3(p / 1.3 + 0.4, lod), 6.0) * 0.35;
	float rock = n3(p / 5.3, lod) * 0.9 + n3(p / 1.7 + 0.2, lod) * 0.35 + abs(n3(p / 11.0 + 0.6, 0.0) - 0.5) * 1.5;
	float weed = n3(p / 2.1, lod) * 0.35;
	return sand * k.w + mud * k.b + rock * k.r + weed * k.g;
}

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tp = vec3(w.x + origin.x, w.y, w.z + origin.y);
	gn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	kind = stone ? vec4(1.0, 0.0, 0.0, 0.0) : vec4(COLOR.rgb, max(1.0 - COLOR.r - COLOR.g - COLOR.b, 0.0));
}

void fragment() {
	vec3 to = w - CAMERA_POSITION_WORLD;
	float dist = length(to);
	float px = dist * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	// Break up the borders between one ground and the next.
	float fray = n3(tp / 7.0, 0.0) - 0.5;
	vec4 k = clamp((kind + fray * vec4(0.7, 0.5, -0.4, 0.0) * step(0.02, kind) - 0.25) * 2.0, 0.0, 1.0);
	k /= max(k.r + k.g + k.b + k.w, 0.001);
	if (k.r + k.g + k.b + k.w < 0.5) k = kind;
	vec3 n = normalize(gn);
	float e = max(0.05, px * 1.5);
	float h = height_of(tp, k, px);
	vec3 ax = normalize(cross(n, vec3(0.0, 0.0, 1.0)) + vec3(0.0001));
	vec3 az = cross(ax, n);
	float hx = height_of(tp + ax * e, k, px) - h;
	float hz = height_of(tp + az * e, k, px) - h;
	n = normalize(n - (ax * hx + az * hz) / e * (0.8 + 0.9 * k.r));
	float big = n3(tp / 43.0, 0.0);
	float mid = n3(tp / 6.0 + 0.3, 0.0);
	float fine = n3(tp / 0.9, clamp(log2(px * 70.0), 0.0, 5.0));
	vec3 sand = mix(vec3(0.38, 0.33, 0.24), vec3(0.28, 0.25, 0.20), big) * (0.8 + 0.4 * fine);
	sand *= 1.0 - 0.35 * smoothstep(0.72, 0.85, fine);     // shell and pebble flecks
	vec3 mud = mix(vec3(0.17, 0.16, 0.13), vec3(0.12, 0.125, 0.11), big) * (0.85 + 0.3 * mid);
	vec3 rock = mix(vec3(0.17, 0.155, 0.135), vec3(0.09, 0.09, 0.085), mid) * (0.65 + 0.7 * fine);
	float flat_top = smoothstep(0.45, 0.9, n.y);
	rock = mix(rock, vec3(0.09, 0.115, 0.05), flat_top * smoothstep(0.35, 0.7, mid) * exp(min(w.y, 0.0) / 60.0));  // turf where light reaches
	rock = mix(rock, vec3(0.30, 0.09, 0.08), smoothstep(0.72, 0.85, n3(tp / 2.3 + 0.8, 0.0)) * 0.6 * (1.0 - flat_top));  // red crusts in the shade
	if (stone) rock = mix(rock, sand * 0.8, smoothstep(0.80, 0.97, n.y) * 0.6);
	vec3 weed = vec3(0.06, 0.085, 0.035) * (0.6 + 0.8 * mid);
	vec3 col = sand * k.w + mud * k.b + rock * k.r + weed * k.g;
	// Hollows are dark.
	float shade = mix(1.0, clamp(0.45 + h * 1.1, 0.35, 1.1), clamp(k.r + k.g, 0.0, 1.0));
	vec3 day = daylight_at(w.y);
	float soft = 0.22 + 0.90 * clamp(n.y * 0.6 + 0.4 * dot(n, sun_in_water()), 0.0, 1.0);
	float sunny = clamp(sea_sun_col.g * max(sea_sun_dir.y, 0.0) / max(sea_amb.g + sea_sun_col.g * max(sea_sun_dir.y, 0.0), 0.0001), 0.0, 1.0);
	float glint = mix(1.0, 0.7 + caustics(w), sunny);
	// The boat's own shadow, wider and fainter the higher she floats above the bottom.
	vec3 s = sun_in_water();
	float gap = max(hull.w - w.y, 0.0);
	vec2 q = w.xz + s.xz / s.y * gap;
	float along = clamp(dot(q, hull.xy), -hull.z, hull.z);
	float away = length(q - hull.xy * along);
	float blur = 2.5 + gap * 0.30;
	float dark = (1.0 - smoothstep(max(3.2 - gap * 0.08, 0.0), 3.2 + blur, away)) * 0.75 * exp(-gap / 26.0);
	// Silt hangs over the bottom and the ground is dull with it, so the deep stays a gloomy place.
	float gloom = mix(0.62, 0.055, smoothstep(14.0, 48.0, -w.y));
	col *= day * soft * glint * shade * (1.0 - dark) * gloom;
	ALBEDO = through_water(col, to, CAMERA_POSITION_WORLD.y);
}
