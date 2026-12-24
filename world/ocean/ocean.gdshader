shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, fog_disabled, shadows_disabled, ambient_light_disabled;
#include "sea.gdshaderinc"

uniform sampler2D foam_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 fan;          // yaw, half angle, nearest radius, farthest radius
uniform vec3 eye;          // camera position
uniform float rings = 600.0;
uniform float spokes = 220.0;
uniform bool mirror_ships = true;
// Ships close by: position xz, heading sin/cos; then length, beam, speed m/s, strength.
uniform vec4 ship_pos[6];
uniform vec4 ship_dim[6];
uniform int ship_count = 0;
uniform sampler2D kelvin : filter_linear_mipmap, repeat_disable, hint_default_black; // r height, g foam
// Rings of disturbed water: x, z, radius, strength
uniform vec4 boils[12];
uniform int boil_count = 0;
// Oil on the water: x, z, radius, strength
uniform vec4 slicks[4];
uniform int slick_count = 0;
// Lamps on shore, for the streaks they lay on the water: place, brightness
uniform vec4 lamps[6];
uniform int lamp_count = 0;

varying vec3 world;
varying vec2 flat_xz;
varying float ship_foam;

vec2 ship_wave(vec2 xz) {
	vec2 sum = vec2(0.0);
	for (int i = 0; i < ship_count; i++) {
		vec2 d = xz - ship_pos[i].xy;
		float len = ship_dim[i].x;
		if (dot(d, d) > len * len * 20.0) continue;
		vec2 fwd = ship_pos[i].zw;
		vec2 local = vec2(dot(d, vec2(-fwd.y, fwd.x)), -dot(d, fwd)); // starboard, astern
		vec2 uv = vec2(abs(local.x) / (len * 1.6), (local.y + len * 0.75) / (len * 4.75));
		if (uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) continue;
		vec4 k = textureLod(kelvin, uv, 0.0);
		sum += vec2((k.r - 0.5) * 2.0, k.g) * ship_dim[i].w;
		// Broken water sliding along the hull.
		float along_hull = local.y / (len * 0.5);
		float gap = abs(local.x) - ship_dim[i].y * 0.5 * (1.0 - pow(abs(along_hull), 3.0));
		sum.y += exp(-max(gap, 0.0) / 1.1) * (1.0 - smoothstep(0.92, 1.05, abs(along_hull))) * clamp(ship_dim[i].z / 6.0, 0.0, 1.0) * 0.85;
	}
	return sum;
}

void vertex() {
	float a = fan.x + VERTEX.x * fan.y;
	float t = VERTEX.z;
	float r = fan.z * pow(fan.w / fan.z, t);
	vec2 xz = eye.xz + vec2(sin(a), -cos(a)) * r;
	float spacing = max(r * log(fan.w / fan.z) / rings, r * fan.y * 2.0 / spokes);
	flat_xz = xz;
	vec3 d = sea_displace(xz, spacing);
	vec2 sw = ship_wave(xz);
	ship_foam = sw.y;
	d.y += sw.x;
	world = vec3(xz.x + d.x, d.y - (eye.y < -0.15 ? 0.0 : earth_drop(xz - eye.xz)), xz.y + d.z);
	VERTEX = world;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

float fresnel_rough(float c, float var) {
	float s = sqrt(var);
	return 0.02 + 0.98 * pow(1.0 - c, 5.0 * exp(-2.69 * s)) / (1.0 + 22.7 * pow(s, 1.5));
}

float beckmann(vec3 h, vec3 n, float var) {
	float c = max(dot(h, n), 0.001);
	float c2 = c * c;
	return exp((c2 - 1.0) / (c2 * var)) / (3.14159 * var * c2 * c2);
}

float scene_depth(vec2 uv, mat4 inv_proj) {
	float d = textureLod(depth_tex, uv, 0.0).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec3 to_eye = CAMERA_POSITION_WORLD - world;
	float dist = length(to_eye);
	vec3 v = to_eye / dist;
	// Slopes from the three patches, and how rough the unseen part is.
	vec4 s0 = texture(sea_slope, vec3((flat_xz + sea_origin_a.xy) / sea_patch.x, 0.0));
	vec4 s1 = texture(sea_slope, vec3((flat_xz + sea_origin_a.zw) / sea_patch.y, 1.0));
	vec4 s2 = texture(sea_slope, vec3((flat_xz + sea_origin_b.xy) / sea_patch.z, 2.0));
	// Gusts darken some patches of water and leave others smoother.
	vec2 wind_xz = (flat_xz + sea_origin_a.xy);
	vec2 along = vec2(dot(wind_xz, sea_origin_b.zw), dot(wind_xz, vec2(-sea_origin_b.w, sea_origin_b.z)));
	float gust = textureLod(foam_tex, vec2(along.x / 2605.0, along.y / 1042.0) + sea_air.y * vec2(-0.0016, 0.0), 2.0).b;
	gust = mix(1.0, smoothstep(0.25, 0.75, gust) * 1.3 + 0.35, 0.8 - 0.5 * sea_state.y);
	vec2 slope = s0.xy + s1.xy + s2.xy * gust;
	float var = max(s0.w - dot(s0.xy, s0.xy), 0.0) + max(s1.w - dot(s1.xy, s1.xy), 0.0) + max(s2.w - dot(s2.xy, s2.xy), 0.0) * gust * gust;
	var += (sea_state.z * 1.6 + 0.0035 + 0.010 * sea_state.y) * gust + 0.00006;
	// Oil calms the ripples and lies in long streaks downwind.
	float oil = 0.0;
	for (int i = 0; i < slick_count; i++) {
		vec2 off = flat_xz - slicks[i].xy;
		vec2 lie = vec2(dot(off, sea_origin_b.zw), dot(off, vec2(-sea_origin_b.w, sea_origin_b.z)));
		float ragged = textureLod(foam_tex, vec2(along.x / 310.0, along.y / 90.0), 1.0).b - 0.5;
		oil = max(oil, slicks[i].w * (1.0 - smoothstep(0.6, 1.0, length(lie * vec2(0.62, 1.4)) / slicks[i].z + ragged * 0.9)));
	}
	slope = mix(slope, s0.xy + s1.xy * 0.35, oil);
	var *= 1.0 - 0.8 * oil;
	// Rain dimples the surface.
	var += sea_air.z * 0.006;
	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));
	bool below = CAMERA_POSITION_WORLD.y < world.y && (!FRONT_FACING || CAMERA_POSITION_WORLD.y < -4.0);
	vec3 light_dir = sea_sun_dir.xyz;
	vec3 down_light = sea_sun_col.rgb * max(light_dir.y, 0.0) + sea_amb.rgb;
	vec3 deep = sea_deep.rgb * down_light * (1.0 - 0.75 * oil);
	vec3 col;
	if (below) {
		// Looking up from under the water: a bright window overhead, dark mirror outside it.
		vec3 up = -v;
		vec3 nn = normalize(mix(vec3(0.0, 1.0, 0.0), n, 0.8));
		vec3 refr = refract(up, -nn, 1.333);
		float open = dot(refr, refr) > 0.0 ? 1.0 - pow(1.0 - clamp(dot(refr, nn), 0.0, 1.0), 4.0) : 0.0;
		vec3 sky = sky_light(refr, 2.5) + sea_sun_col.rgb * pow(max(dot(refr, light_dir), 0.0), 120.0) * 9.0;
		vec3 mirror = reflect(up, -nn);
		col = mix(water_glow(mirror, -1.0), sky * vec3(0.42, 0.80, 0.88), open);
		// Foam seen from beneath glows softly.
		float cap = clamp((s0.z * 1.15 + s1.z * 0.85) * sea_state.x + ship_foam, 0.0, 1.0);
		float t = texture(foam_tex, (flat_xz + sea_origin_a.zw) / 11.125).r;
		col = mix(col, down_light * vec3(0.10, 0.19, 0.20), smoothstep(1.0 - cap, 1.4 - cap, t) * 0.8);
		// Light has further to come down through dark water, so the ceiling dims with the eye's depth.
		float rise = max(-CAMERA_POSITION_WORLD.y, 0.0);
		col *= exp(-rise * WATER_K);
		col = through_water(col, -to_eye, CAMERA_POSITION_WORLD.y);
	} else {
		// At a low angle only the faces turned towards us can be seen.
		float facing = dot(n, v);
		float lean = sqrt(var + 0.0022 + 0.02 * sea_state.y) * 0.95;
		float shown = 0.5 * (facing + sqrt(facing * facing + lean * lean * 1.8));
		n = normalize(n + v * (shown - facing));
		float c = max(dot(n, v), 0.001);
		float fr = fresnel_rough(c, var);
		vec3 r = reflect(-v, n);
		r.y = abs(r.y) + 0.002;
		float sig = sqrt(var);
		float lod = clamp(log2(1.0 + sig * 170.0), 0.0, 5.0);
		vec3 refl = sky_light(r, lod) * 0.4
			+ sky_light(normalize(r + vec3(sig * 0.8, sig * 1.3, sig * 0.4)), lod + 0.8) * 0.35
			+ sky_light(normalize(r + vec3(-sig * 1.4, sig * 2.9, -sig * 0.8)), lod + 1.4) * 0.25;
		// Sea water takes a little of the warmth out of what it mirrors.
		refl *= vec3(0.84, 0.95, 1.04);
		// A red sky and a blue one do not add up to a purple sea: the odd light between them goes to grey.
		refl.g = mix(refl.g, max(refl.g, min(refl.r, refl.b) * 0.97), 0.85);
		if (mirror_ships) {
			vec3 nr = normalize(vec3(-slope.x * 0.45, 1.0, -slope.y * 0.45));
			vec3 rr = reflect(-v, nr);
			rr.y = max(rr.y, 0.02);
			vec3 p = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
			vec3 rv = mat3(VIEW_MATRIX) * normalize(rr);
			float reach = clamp(dist * 0.12, 12.0, 140.0);
			float jit = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
			for (int i = 0; i < 14; i++) {
				float f = (float(i) + jit) / 14.0;
				vec3 q = p + rv * reach * f * f;
				vec4 clip = PROJECTION_MATRIX * vec4(q, 1.0);
				vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
				if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) break;
				float sd = scene_depth(uv, INV_PROJECTION_MATRIX);
				float gap = -q.z - sd;
				if (gap > 0.0 && gap < 25.0 + reach * 0.4) {
					vec3 hit = textureLod(screen_tex, uv, 1.0 + lod * 0.4).rgb;
					vec2 edge = smoothstep(vec2(0.0), vec2(0.06), uv) * smoothstep(vec2(0.0), vec2(0.06), 1.0 - uv);
					refl = mix(refl, hit, edge.x * edge.y * 0.85 * (1.0 - f * 0.6));
					break;
				}
			}
		}
		// Sunlight glowing through the backs of the crests.
		float crest = clamp(world.y / max(sea_patch.w, 0.2) + 0.35 + dot(slope, slope) * 2.0, 0.0, 2.0);
		float toward = pow(clamp(dot(-v, normalize(light_dir + vec3(0.0, 0.25, 0.0))) * 0.5 + 0.5, 0.0, 1.0), 3.0);
		vec3 glow = sea_sun_col.rgb * vec3(0.010, 0.060, 0.055) * crest * toward * (1.0 - 0.5 * v.y);
		vec3 body = deep * (0.75 + 0.25 * crest) + glow;
		// Shallow things show through: the casing, a hull below its waterline.
		float d_scene = scene_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
		float thick = d_scene - (-(VIEW_MATRIX * vec4(world, 1.0)).z);
		if (thick > 0.0 && thick < 40.0) {
			vec2 bend = slope * clamp(thick * 0.05, 0.0, 0.05) * clamp(30.0 / dist, 0.0, 1.0);
			vec2 uv2 = SCREEN_UV + bend;
			float d2 = scene_depth(uv2, INV_PROJECTION_MATRIX);
			if (d2 < d_scene - thick) uv2 = SCREEN_UV; else thick = d2 - (d_scene - thick);
			vec3 below_col = textureLod(screen_tex, uv2, 0.0).rgb;
			body = mix(body, below_col, exp(-thick * vec3(0.55, 0.20, 0.16)));
		}
		// Sun or moon glitter.
		vec3 h = normalize(v + light_dir);
		float vh = max(dot(v, h), 0.0);
		float f_h = 0.02 + 0.98 * pow(1.0 - vh, 5.0);
		// The moon is a small lamp: a slender broken path, never a white sheet.
		float by_moon = 1.0 - smoothstep(0.004, 0.012, sea_sun_col.g);
		float lobe = beckmann(h, n, max(var * mix(1.0, 0.45, by_moon), 0.0009)) * mix(1.0, 0.09, by_moon);
		float shade = 1.0 / (1.0 + sig * 2.0 / max(light_dir.y, 0.05) * 0.25);
		vec3 glitter = sea_sun_col.rgb * 3.14159 * f_h * lobe * shade / (4.0 * max(c, 0.12)) * step(0.0, light_dir.y);
		glitter = min(glitter, vec3(mix(60.0, 9.0, by_moon)) * max(sea_sun_col.rgb, vec3(0.0)));
		for (int i = 0; i < lamp_count; i++) {
			vec3 to_lamp = lamps[i].xyz - world;
			float far = length(to_lamp);
			vec3 lh = normalize(v + to_lamp / far);
			float lf = 0.02 + 0.98 * pow(1.0 - max(dot(v, lh), 0.0), 5.0);
			glitter += (lamps[i].w < 0.0 ? vec3(1.0, 0.09, 0.04) : vec3(1.0, 0.66, 0.34)) * abs(lamps[i].w) * lf * beckmann(lh, n, max(var, 0.0012)) / (4.0 * max(c, 0.12) * (1.0 + far * far));
		}
		col = mix(body, refl, fr) + glitter;

		// Whitecaps, streaks blown downwind, and churned water round ships and explosions.
		float cap = s0.z * 1.15 + s1.z * 0.85 + s2.z * 0.25 * (s0.z + s1.z + 0.1);
		float boil = 0.0;
		for (int i = 0; i < boil_count; i++) {
			float bd = length(flat_xz - boils[i].xy);
			float br = boils[i].z;
			boil = max(boil, boils[i].w * (1.0 - smoothstep(br * 0.55, br, bd)));
		}
		float want = clamp((cap * sea_state.x + ship_foam + boil) * (1.0 - 0.8 * oil), 0.0, 1.0);
		vec2 fuv = flat_xz + sea_origin_a.zw;
		float tex_near = texture(foam_tex, fuv / 11.125).r;
		float tex_far = texture(foam_tex, fuv / 44.5).r;
		float tex = mix(tex_near * 0.6 + tex_far * 0.4, 0.5 + (tex_far - 0.5) * 0.6, smoothstep(60.0, 900.0, dist));
		float cover = smoothstep(1.0 - want, 1.0 - want + 0.5, tex) * smoothstep(0.02, 0.2, want);
		float thin = smoothstep(0.75 - want * 0.8, 1.15 - want * 0.6, tex) * 0.22 * smoothstep(0.05, 0.5, want);
		// Streaks in strong winds.
		float streak = textureLod(foam_tex, vec2(along.x / 160.0, along.y / 13.0), 1.5).b * texture(foam_tex, fuv / 22.25).r;
		cover = max(cover, smoothstep(0.36, 0.66, streak) * smoothstep(0.5, 0.95, sea_state.y) * 0.8);
		float lace = texture(foam_tex, fuv / 5.56).r;
		cover *= mix(0.55 + 0.45 * lace, 0.8, smoothstep(40.0, 300.0, dist));
		float bubbles = 0.72 + 0.28 * texture(foam_tex, fuv / 2.78).g;
		vec3 white = down_light * 0.92 * bubbles + sea_sun_col.rgb * 0.12 * max(dot(n, light_dir), 0.0);
		col = mix(col, white, clamp(cover + thin, 0.0, 0.96));
		col = through_air(col, -to_eye);
	}
	ALBEDO = col;
	ALPHA = 1.0;
}
