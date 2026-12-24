shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx, ambient_light_disabled;
#include "res://world/ocean/sea.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.5);
uniform vec3 camo : source_color = vec3(0.3);
uniform float camo_on = 0.0;
uniform vec4 camo_shape = vec4(0.05, 0.12, 0.0, 0.5); // along, up, seed, threshold
uniform vec3 boot : source_color = vec3(0.06, 0.06, 0.06);
uniform vec3 under : source_color = vec3(0.30, 0.07, 0.05);
uniform float boot_top = -100.0;      // height where the boot-topping ends
uniform float wear = 0.5;
uniform float salt = 1.0;             // dried spray above the waterline
uniform float rough = 0.62;
uniform float metal = 0.0;
uniform float plates = 0.0;           // strength of plate seams
uniform float planks = 0.0;           // wooden deck planking
uniform float masonry = 0.0;          // height of a course of stone; 0 = not stone
uniform float ragged = 0.0;           // 0 = sawn blocks, 1 = rough field stone
uniform float snow = 0.0;             // snow lying on level surfaces
uniform float glow = 0.0;
uniform float lit = 0.0;              // 1 = her lamps are burning
uniform float flood = 0.0;            // how much of that lamplight falls on this paint
uniform float burn = 0.0;             // how brightly this shines itself: lamps and cabin windows
uniform sampler2D ao_tex : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler3D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float dissolve = 0.0;
uniform float wash = 0.0;             // metres a second through the water, for the foam that climbs her side
uniform float half_len = 45.0;
uniform float edges = 0.0;            // paint rubbed off the corners; needs the worn edges in the green of ao_tex
uniform float tread = 0.0;            // raised lozenges of a tread plate, on what lies level
uniform float growth = 0.0;           // weed, silt and shells on a wreck

const float LAMPLIGHT = 0.03;

varying vec3 op;
varying vec3 on;
varying float curve_drop;

void vertex() {
	op = VERTEX;
	on = NORMAL;
}

float n3(vec3 p, float lod) { return textureLod(noise_tex, p, lod).r; }

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to = wp - CAMERA_POSITION_WORLD;
	float dist = length(to);
	float px = dist * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y); // metres per pixel
	vec2 baked = texture(ao_tex, UV).rg;
	float ao = baked.r;
	vec3 col = paint;
	float side = 1.0 - abs(on.y);
	if (camo_on > 0.5) {
		float m = n3(vec3(op.z * camo_shape.x + op.y * camo_shape.x * 1.4, op.y * camo_shape.y, camo_shape.z), 0.0);
		col = mix(col, camo, smoothstep(camo_shape.w - 0.006, camo_shape.w + 0.006, m) * camo_on);
	}
	float r = rough;
	float big = n3(op / 37.0, 0.0);
	float mid = n3(op / 6.3 + 0.3, 0.0);
	float small = n3(op / 1.1, clamp(log2(px * 60.0), 0.0, 5.0));
	// Weathered paint is never one colour.
	col *= 1.0 + (big - 0.5) * 0.22 * wear + (mid - 0.5) * 0.18 * wear + (small - 0.5) * 0.12 * wear;
	vec3 bump = vec3(0.0);
	if (plates > 0.0) {
		float w = max(0.018, px * 0.7);
		float sy = abs(fract(op.y / 1.75 + 0.2) - 0.5) * 1.75;
		float row = floor(op.y / 1.75 + 0.7);
		float sz = abs(fract(op.z / 6.1 + row * 0.43) - 0.5) * 6.1;
		float seam = max(1.0 - smoothstep(0.0, w, 0.875 - sy), 1.0 - smoothstep(0.0, w, 3.05 - sz)) * min(0.018 / w * 1.6, 1.0);
		col *= 1.0 - seam * 0.35 * plates * side;
		// Plates dished between their frames show as soft bands in raking light.
		float frame = sin(op.z * 6.2832 / 0.61);
		bump.z += frame * 0.012 * plates * side * (1.0 - smoothstep(0.05, 0.25, px));
	}
	if (planks > 0.0) {
		float w = max(0.012, px * 0.7);
		float e = abs(fract(op.x / 0.17) - 0.5) * 0.17;
		float idx = floor(op.x / 0.17);
		col *= 0.88 + 0.24 * fract(sin(idx * 12.9898 + floor(op.z / 4.0 + fract(idx * 0.37)) * 4.1) * 43758.5);
		col *= 1.0 - (1.0 - smoothstep(0.0, w, 0.085 - e)) * min(0.012 / w, 1.0) * 0.6 * planks;
	}
	float block = 0.5;
	if (masonry > 0.0) {
		// Courses on a wall, setts underfoot.
		bool flat_top = abs(on.y) > 0.7;
		float along = abs(on.x) > abs(on.z) || flat_top ? op.z : op.x;
		float up = flat_top ? op.x : op.y;
		vec2 stray = (vec2(n3(op / 2.3 + 0.17, 0.0), n3(op / 2.3 + 0.61, 0.0)) - 0.5) * ragged * 0.5;
		float row = floor(up / masonry + stray.x);
		float len = masonry * (flat_top ? 1.5 : 2.1) * (0.8 + 0.5 * fract(sin(row * 91.7) * 437.5));
		vec2 at = vec2(along / len + row * 0.47 + stray.y, up / masonry + stray.x);
		vec2 e = (0.5 - abs(fract(at) - 0.5)) * vec2(len, masonry);
		float hold = mix(0.010, 0.022, ragged);
		float w = max(hold, px * 0.8);
		float joint = (1.0 - smoothstep(0.3 * w, w, min(e.x, e.y))) * min(hold / w * 1.4, 1.0);
		block = fract(sin(dot(floor(at), vec2(12.99, 78.23))) * 43758.5);
		float seen = 1.0 - smoothstep(0.15, 0.5, px / masonry);
		col *= 1.0 + (block - 0.5) * mix(0.22, 0.55, ragged) * seen;
		col *= 1.0 - joint * 0.42;
		// Weather eats the soft stone and streaks it below every ledge.
		col *= 1.0 - 0.28 * smoothstep(0.45, 0.95, n3(vec3(op.x / 1.7, op.y / 19.0, op.z / 1.7), 0.0)) * side;
		bump.xy = (vec2(small, n3(op / 1.1 + 0.4, clamp(log2(px * 60.0), 0.0, 5.0))) - 0.5) * 0.35 * seen;
	}
	// Rust runs down from edges and fittings, and gathers where water sits.
	float thread = n3(vec3(op.x / 0.61, op.y / 13.0, op.z / 0.61), clamp(log2(px * 110.0), 0.0, 5.0));
	float run = clamp(mix(0.5, thread, 0.8) * 0.62 + n3(vec3(op.x / 4.3, op.y / 31.0, op.z / 4.3), 0.0) * 0.40 + (small - 0.5) * 0.1, 0.0, 1.0);
	float patch_n = n3(op / 11.0 + 0.7, 0.0);
	float rust = smoothstep(0.70, 1.0, run * 0.65 + patch_n * 0.45) * side;
	rust = max(rust, smoothstep(0.78, 0.98, small * 0.4 + mid * 0.65) * 0.7);
	if (masonry > 0.0) rust *= 0.25;
	float tiny = 0.5;
	bool close_to = px < 0.004;
	if (close_to) {
		// An arm's length off, a stain has a broken edge and paint a grain.
		tiny = n3(op / 0.23, clamp(log2(px * 300.0), 0.0, 5.0));
		float show = 1.0 - smoothstep(0.0015, 0.004, px);
		rust = mix(rust, smoothstep(0.30, 0.62, rust + (tiny - 0.5) * 0.9) * min(rust * 2.0, 1.0), show);
		col *= 1.0 + (tiny - 0.5) * 0.18 * wear * show;
		r += (tiny - 0.5) * 0.16 * show;
	}
	float bare = 0.0;
	if (edges > 0.0) {
		bare = smoothstep(0.35, 0.75, baked.g * (0.55 + 0.9 * small) + (tiny - 0.5) * 0.5) * smoothstep(0.35, 0.8, ao) * edges * (1.0 - metal);
		col = mix(col, vec3(0.24, 0.245, 0.25), bare * 0.7);
		r = mix(r, 0.36, bare * 0.7);
		col += baked.g * metal * 0.12;
	}
	vec3 lozenge = vec3(0.0);
	if (tread > 0.0 && on.y > 0.7) {
		// Short bars, each square to its neighbours.
		vec2 at = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * op.xz / 0.034;
		vec2 cell = floor(at);
		vec2 q = fract(at) - 0.5;
		if (mod(cell.x + cell.y, 2.0) > 0.5) q = vec2(q.y, -q.x);
		float shape = length(vec2(max(abs(q.x) - 0.26, 0.0), q.y) / vec2(1.0, 1.0));
		float seen = (1.0 - smoothstep(0.004, 0.013, px)) * tread;
		float w = max(0.05, px / 0.034);
		float up = 1.0 - smoothstep(0.13 - w, 0.13 + w, shape);
		float rim = up * (1.0 - up) * 4.0 * sign(q.y);
		vec2 lean = mod(cell.x + cell.y, 2.0) > 0.5 ? vec2(-rim, 0.0) : vec2(0.0, rim);
		lean = lean * mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071));
		lozenge = vec3(lean.x, 0.0, lean.y) * 0.55 * seen;
		// Boots polish the tops, and dirt lies between.
		float worn = up * smoothstep(0.35, 0.7, mid * 0.7 + small * 0.4);
		col = mix(col * mix(1.0, 0.72, seen * (1.0 - up)), vec3(0.20, 0.205, 0.21), worn * 0.45 * seen);
		r = mix(r, 0.40, worn * 0.6 * seen);
	}
	rust = clamp(rust * wear * (0.35 + 1.2 * (1.0 - ao)), 0.0, 1.0);
	vec3 rust_col = mix(vec3(0.105, 0.050, 0.028), vec3(0.155, 0.080, 0.042), small);
	col = mix(col, masonry > 0.0 ? col * 0.6 : rust_col, rust * (1.0 - metal));
	r = mix(r, 0.9, rust);
	if (op.y < boot_top + 3.0 && boot_top > -50.0) {
		float edge = boot_top + (mid - 0.5) * 0.05;
		float wet = 1.0 - smoothstep(boot_top, boot_top + 1.5 + mid * 1.2, op.y);
		col = mix(col, col * 0.62, wet * 0.7);
		r = mix(r, 0.28, wet * 0.6);
		col = mix(col, boot * (0.8 + 0.4 * mid), 1.0 - smoothstep(edge - 0.02, edge + 0.02, op.y));
		// Salt and weed along the waterline.
		float weed = (1.0 - smoothstep(-0.5, 0.35, op.y)) * smoothstep(0.35, 0.7, run);
		col = mix(col, vec3(0.022, 0.033, 0.020), weed * 0.5);
		col = mix(col, under * (0.7 + 0.6 * mid), 1.0 - smoothstep(-0.75, -0.65, op.y));
		col = mix(col, vec3(0.42), smoothstep(0.55, 0.8, run) * smoothstep(0.0, 0.3, op.y - boot_top) * (1.0 - smoothstep(0.3, 1.1, op.y - boot_top)) * 0.25 * wear * salt);
	}
	if (snow > 0.0) {
		float lies = smoothstep(0.55, 0.8, on.y + (small - 0.5) * 0.3) * smoothstep(1.0 - snow, 1.12 - snow, mid * 0.6 + big * 0.4 + 0.2);
		col = mix(col, vec3(0.74, 0.78, 0.83), lies);
		r = mix(r, 0.9, lies);
	}
	// The bow wave climbs her side, falls away and rises again a wavelength further aft.
	float foam = 0.0;
	if (wash > 0.4 && op.y < 5.0 && op.y > -3.0) {
		float aft = op.z + half_len;
		float crest = 1.3 * min(wash, 14.0);
		float high = 0.036 * min(wash * wash, 150.0);
		float swell = cos(aft * 9.81 / max(wash * wash, 4.0)) * exp(-aft / (half_len * 1.2));
		float bow = (aft - crest * 0.55) / crest;
		float top = high * (exp(-bow * bow * (bow < 0.0 ? 2.6 : 1.0)) + 0.13 + 0.12 * swell) + 0.10;
		float run_t = sea_air.y * wash * 0.8;
		float torn = n3(vec3(op.y * 0.22, sign(op.x) * 0.3 + sea_air.y * 0.05, (op.z - run_t) / 9.0), 0.0) * 0.6 + n3(vec3(op.y * 0.8, 0.5, (op.z - run_t) / 2.1), clamp(log2(px * 30.0), 0.0, 4.0)) * 0.6;
		foam = 1.0 - smoothstep(top * (torn * 1.5 - 0.25), top * (torn * 1.5 - 0.25) + 0.12 + 0.35 * top, op.y);
		foam *= smoothstep(0.25, 0.60, torn + 0.45 * exp(-bow * bow) + 0.1) * smoothstep(0.4, 2.0, wash) * (1.0 - smoothstep(0.92, 1.0, aft / (2.0 * half_len)) * 0.5);
		col = mix(col, vec3(0.70, 0.74, 0.75), foam);
		r = mix(r, 0.9, foam);
	}
	// Rain and spray darken and shine.
	float rain = sea_air.z;
	col *= 1.0 - 0.25 * rain * (0.4 + 0.6 * clamp(on.y, 0.0, 1.0));
	r = mix(r, 0.16, rain * 0.7);
	if (growth > 0.0) {
		float g = smoothstep(0.30, 0.62, mid * 0.6 + small * 0.4 + 0.25 * on.y) * growth;
		col = mix(col, mix(vec3(0.10, 0.075, 0.045), vec3(0.12, 0.13, 0.07), big), g);
		col = mix(col, mix(vec3(0.115, 0.10, 0.075), vec3(0.06, 0.055, 0.04), small), smoothstep(0.45, 0.95, on.y) * growth * smoothstep(0.25, 0.6, big + mid * 0.4) * 0.85);
		col *= 0.5;
		r = mix(r, 0.97, g);
	}
	// How far above the water this is, here and now: a trough bares what lies below the mean level.
	float above = wp.y;
	if (dist < 500.0 && CAMERA_POSITION_WORLD.y > -0.15 && abs(wp.y) < sea_patch.w * 1.5) above -= min(sea_displace(wp.xz, 0.5).y, 0.0);
	// Daylight fades with depth, and the waves above focus what is left.
	vec3 sunk = exp(min(above, 0.0) * WATER_K);
	vec3 sunk_direct = sunk * (above < -0.2 ? 0.55 + caustics(wp) : 1.0);
	vec3 dry = col * mix(1.0, ao, 0.35);
	ALBEDO = dry * sunk_direct;
	ROUGHNESS = clamp(r + (small - 0.5) * 0.12, 0.05, 1.0);
	METALLIC = metal * smoothstep(-0.6, 0.0, above);
	SPECULAR = 0.45 * smoothstep(-0.6, 0.0, above);
	if (masonry > 0.0) NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bump.x, 0.0, bump.y, 0.0)).xyz);
	if (tread > 0.0) NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(lozenge, 0.0)).xyz);
	if (plates > 0.0) NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, bump.z, 0.0)).xyz);

	// Light from the sky all round, and from the sea below.
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 amb = sky_ambient(wn);
	vec3 wv = normalize(to);
	vec3 rr = reflect(wv, wn);
	float fr = 0.04 + 0.96 * pow(1.0 - clamp(dot(-wv, wn), 0.0, 1.0), 5.0) * (1.0 - ROUGHNESS * 0.85);
	// A dull surface sees sea and sky together, so its horizon is soft.
	float soft = 0.004 + 0.5 * ROUGHNESS * ROUGHNESS;
	vec3 sea_seen = sea_deep.rgb * sea_amb.rgb * 3.0 + sky_light(vec3(rr.x, 0.15, rr.z), 5.0) * 0.12;
	vec3 mirror = mix(sea_seen, sky_light(vec3(rr.x, max(rr.y, 0.0), rr.z), 1.0 + ROUGHNESS * 5.0), smoothstep(-soft, soft, rr.y));
	if (masonry > 0.0) mirror *= 0.2; // stone hardly shines, even at a glance along it
	mirror *= smoothstep(-0.25, 0.05, above); // no shine under water
	vec3 f0 = mix(vec3(fr), ALBEDO, metal);
	EMISSION = paint * glow + (dry * (1.0 - metal * 0.7) * amb * sunk + mirror * f0) * ao;
	if (lit > 0.0) {
		// Lamps hang every six metres under the edge of each deck and throw overlapping pools down her side.
		float pool = 0.5 + 0.5 * cos(op.z * 6.2832 / 6.1);
		pool = mix(mix(0.16, 1.0, pool * pool), 0.8, smoothstep(1.6, 2.4, flood)) * mix(0.35, 1.0, smoothstep(0.0, 6.0, op.y));
		float some = burn > 2.0 ? 1.0 : step(0.3, n3(floor(op / 1.55) * 0.377, 0.0)) * (0.6 + 0.8 * small);
		EMISSION += lit * vec3(1.0, 0.66, 0.33) * LAMPLIGHT * (dry * flood * pool * (0.4 + 0.6 * side) * ao * smoothstep(-0.5, 0.3, wp.y) + burn * some);
	}
	if (dissolve > 0.0 && dissolve > small) discard;
	if (CAMERA_POSITION_WORLD.y > -0.15) {
		float t = air_clear(dist);
		FOG = vec4(sky_light(vec3(to.x, abs(to.y) * 0.2 + dist * 0.006, to.z), 3.0), 1.0 - t);
	} else {
		EMISSION *= exp(-dist * WATER_SIDE);
		ALBEDO *= exp(-dist * WATER_SIDE);
		FOG = vec4(water_glow(wv, CAMERA_POSITION_WORLD.y + wv.y * 15.0), 1.0 - exp(-dist * water_loss(CAMERA_POSITION_WORLD.y)));
	}
}
