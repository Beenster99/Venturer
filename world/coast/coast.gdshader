shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, ambient_light_disabled;
#include "res://world/ocean/sea.gdshaderinc"
// In Norway: wet dark rock at the tide line, thin birch and heather, bare grey rock, then snow wherever it can lie.
// In the south: pale limestone, thorn scrub, olive terraces held up by dry stone walls. Trees and houses are CoastDetail's.
uniform sampler2D ground_tex : filter_linear_mipmap_anisotropic, repeat_enable;     // rock, scrub, stones, soft patches
uniform sampler2D shore_tex : filter_linear, repeat_disable, hint_default_black;    // metres inland of the mean line where the shore runs, over the fine stretch
uniform float snow_line = 420.0;
uniform float dry = 0.0;          // 1 = Mediterranean
uniform vec4 hole = vec4(0.0);    // the stretch that is drawn finely instead: middle along the coast, half its length, from and to metres inland of the shore
uniform vec4 lie = vec4(0.0);     // the ways along the shore and inland, east and north
uniform float mean_line = 0.0;    // metres inland of zero where the mean shoreline lies
uniform float fine = 0.0;
uniform float plain_from = 1e9;    // metres off from which half as many pictures are looked up: everywhere on Low, past the near hills on Medium
uniform vec4 farms[6];            // houses near by: x, z, how far their fields reach
uniform vec4 pads[8];             // ground dug or heaped level: x, z, height (0 for none), how far it slopes off across
uniform vec4 pad_size[8];         // half its depth and length, then the way out to sea, east and south
uniform vec4 blast = vec4(0.0);   // an explosion lighting the hill: where, how bright
varying vec3 w;
varying vec3 place;
varying vec3 n;
varying float dug;
varying flat float simple;

void vertex() {
	place = VERTEX;
	n = NORMAL;
	dug = 0.0;
	for (int i = 0; i < 8; i++) {
		if (pads[i].z <= 0.0) break;
		if (VERTEX.y < 1.5) break;
		vec2 q = VERTEX.xz - pads[i].xy;
		vec2 at = abs(vec2(dot(q, pad_size[i].zw), dot(q, vec2(-pad_size[i].w, pad_size[i].z)))) - pad_size[i].xy;
		float level = 1.0 - smoothstep(0.0, 1.0, length(max(at, 0.0) / vec2(pads[i].w, 18.0)));
		place.y = mix(place.y, pads[i].z, level);
		dug = max(dug, level);
	}
	w = (MODEL_MATRIX * vec4(place, 1.0)).xyz;
	simple = step(plain_from, length(w));
	w.y -= earth_drop(w.xz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

float g2w(vec3 p) {
	return texture(ground_tex, p.xz / 240.0).a;
}

// The way a surface faces once its small heights are counted, from how they change across the screen.
vec3 roughen(vec3 nn, float h) {
	vec3 px = dFdx(w);
	vec3 py = dFdy(w);
	vec3 a = cross(py, nn);
	vec3 b = cross(nn, px);
	float det = dot(px, a);
	vec3 g = sign(det) * (dFdx(h) * a + dFdy(h) * b);
	return normalize(max(abs(det), 1e-6) * nn - g);
}

void fragment() {
	if (hole.y > 0.0) {
		vec2 q = vec2(place.x, -place.z);
		float along = dot(q, lie.xy) - hole.x;
		float off = dot(q, lie.zw) - mean_line - textureLod(shore_tex, vec2(along / hole.y * 0.5 + 0.5, 0.5), 0.0).r;
		if (abs(along) < hole.y && off > hole.z && off < hole.w) discard;
	}
	if (CAMERA_POSITION_WORLD.y < -0.15 && w.y < 0.5) discard;
	float dist = length(w);
	bool plain = simple > 0.5;
	vec3 nn = normalize(n);
	if (dug > 0.01) {      // moved earth: the way it faces now, not the way the hill did
		vec3 f = normalize(cross(dFdx(w), dFdy(w)));
		nn = normalize(mix(nn, f.y < 0.0 ? -f : f, smoothstep(0.01, 0.1, dug)));
	}
	float slope = nn.y;
	// Rock is looked up on the upright planes, everything that lies on the ground from above.
	vec2 side = abs(nn.xz) + 0.001;
	float east = smoothstep(0.35, 0.65, side.x / (side.x + side.y));
	// Limestone lies in beds, granite is cracked every way.
	vec2 bed_m = mix(vec2(40.0, 31.0), vec2(66.0, 21.0), dry);
	float warp = g2w(place) * 9.0;
	vec4 r1;
	vec4 r2;
	if (plain) {
		r1 = east > 0.5 ? texture(ground_tex, vec2(place.z, warp - place.y) / bed_m) : texture(ground_tex, vec2(place.x, warp - place.y) / bed_m);
		r2 = r1;
	} else {
		r1 = mix(texture(ground_tex, vec2(place.x, warp - place.y) / bed_m), texture(ground_tex, vec2(place.z, warp - place.y) / bed_m), east);
		r2 = mix(texture(ground_tex, vec2(place.x, -place.y * 1.3) / 150.0 + 0.4), texture(ground_tex, vec2(place.z, -place.y * 1.3) / 150.0 + 0.4), east);
	}
	// On a hillside seen from the sea, bushes stand up: the same picture laid from above would smear.
	// Seen along the slope real bushes hide the ground between them, so the picture goes soft instead of drawing out into hairs.
	float blur = clamp(log2(0.42 / max(abs(dot(nn, normalize(w - CAMERA_POSITION_WORLD))), 0.02)), 0.0, 3.5);
	float up = smoothstep(0.80, 0.95, slope);
	vec4 g1;
	vec4 g2;
	if (plain) {
		g1 = texture(ground_tex, place.xz / 26.0, blur);
		g2 = texture(ground_tex, place.zx / 118.0 + 0.3, blur);
	} else {
		g1 = mix(mix(texture(ground_tex, vec2(place.x, -place.y * 1.5) / 26.0, blur), texture(ground_tex, vec2(place.z, -place.y * 1.5) / 26.0, blur), east), texture(ground_tex, place.xz / 26.0, blur), up);
		g2 = mix(mix(texture(ground_tex, vec2(place.x, -place.y * 1.8) / 118.0 + 0.3, blur), texture(ground_tex, vec2(place.z, -place.y * 1.8) / 118.0 + 0.3, blur), east), texture(ground_tex, place.zx / 118.0 + 0.3, blur), up);
	}
	float broad = texture(ground_tex, place.xz / 1900.0).a;            // CoastDetail plants its woods by this same picture
	float patchy = texture(ground_tex, place.zx / 430.0 + 0.6).a;
	float rock_h = r1.r * 0.45 + r2.r * 0.55;
	float bare = 1.0 - smoothstep(0.60, 0.84, slope + (patchy - 0.5) * 0.30 + (g2.g - 0.5) * 0.12 - (rock_h - 0.5) * 0.16);
	bare = max(bare, 1.0 - smoothstep(3.0, 9.0, place.y + (g2.r - 0.5) * 7.0));
	// --- rock ---
	vec3 granite = mix(vec3(0.045, 0.047, 0.052), vec3(0.205, 0.200, 0.192), rock_h) * mix(vec3(1.0), vec3(1.10, 0.97, 0.80), smoothstep(0.55, 0.8, r2.a));
	vec3 lime = mix(vec3(0.14, 0.100, 0.068), vec3(0.47, 0.41, 0.325), rock_h) * mix(vec3(1.0), vec3(1.12, 0.86, 0.62), smoothstep(0.5, 0.8, r2.a) * 0.8);
	vec3 rock = mix(granite, lime, dry);
	// Water has run down the faces and left dark streaks.
	float streak = plain ? 0.6 : texture(ground_tex, vec2(mix(place.x, place.z, east) / 21.0, place.y / 260.0)).g;
	rock *= mix(1.0, 0.62 + 0.55 * streak, (1.0 - smoothstep(0.45, 0.75, slope)) * mix(1.0, 0.5, dry));
	// --- what grows ---
	vec3 heath = mix(vec3(0.026, 0.029, 0.015), vec3(0.105, 0.086, 0.040), g1.g * 0.55 + g2.g * 0.45);
	heath = mix(heath, vec3(0.085, 0.098, 0.034), smoothstep(0.52, 0.72, patchy) * 0.7);
	vec3 thorn = mix(vec3(0.034, 0.040, 0.018), vec3(0.235, 0.190, 0.108), smoothstep(0.25, 0.75, 1.0 - (g1.g * 0.5 + g2.g * 0.5)) * 0.75 + 0.25 * patchy);
	vec3 grown = mix(heath, thorn, dry);
	// Woods far off are only a darker colour; close to there are trees standing in it.
	float wood = smoothstep(0.50, 0.60, broad) * smoothstep(5.0, 18.0, place.y) * (1.0 - smoothstep(0.5, 0.8, place.y / min(snow_line, 420.0)));
	grown = mix(grown, vec3(0.020, 0.028, 0.014) * (0.6 + g2.g), wood * mix(0.85, 0.35, dry));
	float soil_h = g1.g * 0.55 + g2.g * 0.6;
	// Loose stones under the steep places.
	float scree = smoothstep(0.62, 0.70, slope) * (1.0 - smoothstep(0.76, 0.84, slope)) * smoothstep(0.42, 0.62, patchy);
	vec3 loose = mix(granite, lime, dry) * (0.45 + 0.9 * g1.b);
	grown = mix(grown, loose, scree * 0.85);
	// --- what people have made of it ---
	float farm = 0.0;
	for (int i = 0; i < 6; i++) if (farms[i].z > 0.0) farm = max(farm, 1.0 - smoothstep(0.55, 1.0, length(place.xz - farms[i].xy) / farms[i].z + (patchy - 0.5) * 0.5));
	float easy = smoothstep(0.80, 0.90, slope) * smoothstep(4.0, 7.0, place.y);
	if (farm > 0.01 && dry < 0.5) {
		// Small hayfields with stone walls between.
		vec2 f = (place.xz + (vec2(patchy, broad) - 0.5) * 90.0) * mat2(vec2(0.86, 0.5), vec2(-0.5, 0.86)) / vec2(64.0, 41.0);
		vec2 cell = floor(f);
		float kind = fract(sin(dot(cell, vec2(12.99, 78.2))) * 43758.5);
		vec2 e = min(fract(f), 1.0 - fract(f)) * vec2(64.0, 41.0);
		vec3 field = mix(vec3(0.075, 0.105, 0.030), vec3(0.150, 0.130, 0.055), kind) * (0.85 + 0.3 * g1.g);
		field = mix(granite * 1.1, field, smoothstep(0.7, 1.5, min(e.x, e.y)));
		grown = mix(grown, field, farm * easy);
		bare *= 1.0 - farm * easy;
	}
	float walls = 0.0;
	if (dry > 0.5) {
		float t = max(farm, smoothstep(0.56, 0.64, broad)) * smoothstep(0.36, 0.50, texture(ground_tex, place.xz / 610.0 + 0.15).a) * smoothstep(9.0, 14.0, place.y) * (1.0 - smoothstep(170.0, 230.0, place.y)) * smoothstep(0.66, 0.76, slope) * (1.0 - smoothstep(0.975, 0.992, slope));
		float band = fract((place.y + (g2.a - 0.5) * 5.0 + (patchy - 0.5) * 9.0) / 4.4);
		float soft = clamp(fwidth(place.y) / 4.4, 0.02, 0.5);
		walls = t * (1.0 - smoothstep(0.26 - soft, 0.26 + soft, band + (g1.b - 0.5) * 0.22)) * (1.0 - smoothstep(0.35, 0.5, soft));
		vec3 bed = mix(vec3(0.27, 0.185, 0.105), vec3(0.17, 0.16, 0.070), smoothstep(0.35, 0.65, patchy)) * (0.75 + 0.5 * g1.g);
		grown = mix(grown, bed, t * 0.8);
		grown = mix(grown, lime * (0.65 + 0.5 * g1.b), walls);
		bare *= 1.0 - t * 0.85;
	}
	// --- the shore ---
	vec3 sand = mix(vec3(0.105, 0.102, 0.096), vec3(0.42, 0.345, 0.235), dry) * (0.70 + 0.55 * mix(g1.b, g2.b, 0.4));
	float beach = smoothstep(0.93, 0.97, slope) * (1.0 - smoothstep(2.6, 5.0, place.y + (g2.a - 0.5) * 3.0)) * mix(0.8, 1.0, dry) * max(fine, 0.4);
	vec3 col = mix(grown, rock, bare);
	col = mix(col, sand, beach);
	float h = mix(soil_h * 0.7, r1.r * 1.25 + r2.r * 4.2, bare) + walls * 0.5;
	h = mix(h, g1.b * 0.35, beach);
	vec3 face = dist > 15000.0 ? nn : mix(nn, roughen(nn, h * mix(0.55, 1.0, fine)), 1.0 - smoothstep(6000.0, 15000.0, dist));
	// Snow lies where it is high or shaded and not too steep.
	float white = smoothstep(-70.0, 90.0, place.y - snow_line + (patchy - 0.5) * 260.0 + (g2.g - 0.5) * 60.0) * smoothstep(0.50, 0.70, slope + (rock_h - 0.5) * -0.25 + (face.y - slope) * 0.6);
	col = mix(col, vec3(0.78, 0.81, 0.86), white);
	// The tide leaves black lichen and brown weed; above it the spray keeps the rock dark.
	float tide = place.y + (g2.r - 0.5) * 1.1;
	float wet = 1.0 - smoothstep(0.7, 2.4, tide);
	vec3 weed = mix(vec3(0.020, 0.016, 0.007), vec3(0.055, 0.042, 0.012), g1.g) * mix(1.0, 1.6, dry);
	col = mix(col, mix(weed, col * 0.42, mix(smoothstep(0.35, 1.0, tide), 1.0, max(dry * 0.6, beach))), wet);
	float hollow = mix(0.55 + 0.6 * soil_h, 0.45 + 0.75 * rock_h, bare);
	vec3 sun = sea_sun_col.rgb * clamp(dot(face, sea_sun_dir.xyz), 0.0, 1.0) * smoothstep(-0.05, 0.12, dot(nn, sea_sun_dir.xyz));
	vec3 light = sky_ambient(face) * min(hollow, 1.0) + sun;
	vec3 lit = col * light;
	if (blast.w > 0.0) {
		vec3 to = blast.xyz - place;
		float far = length(to);
		lit += col * vec3(1.0, 0.50, 0.20) * blast.w * (0.15 + 0.85 * max(dot(face, to / max(far, 0.1)), 0.0)) / (1.0 + far * far / 900.0);
	}
	vec3 ray = w - CAMERA_POSITION_WORLD;
	vec3 look = normalize(ray);
	if (wet > 0.0) lit += wet * (1.0 - beach * 0.6) * (sky_light(reflect(look, face), 4.0) * 0.05 + sea_sun_col.rgb * pow(max(dot(reflect(look, face), sea_sun_dir.xyz), 0.0), 60.0) * 0.8);
	// Every swell climbs the rock a little and runs off white.
	float beat = texture(ground_tex, place.xz / 95.0 + 0.2).a * 14.0 + sea_air.y * 0.85;
	float reach = 0.25 + sea_patch.w * (0.35 + 0.45 * sin(beat)) + 0.5 * g2.g * sea_patch.w;
	float surf = (1.0 - smoothstep(reach * 0.55, reach + 0.05, place.y)) * smoothstep(0.22, 0.60, g1.b * 0.5 + g1.g * 0.5 + 0.22 * sin(beat + 0.8)) * (1.0 - smoothstep(9000.0, 16000.0, dist));
	lit = mix(lit, vec3(0.72, 0.75, 0.76) * light, surf * 0.9);
	lit = through_air(lit, ray);
	// In thick weather the heights must vanish into the very piece of sky behind them.
	ALBEDO = mix(lit, sky_light(ray, 1.0), 1.0 - smoothstep(0.0, 0.22, air_clear(length(ray))));
}
