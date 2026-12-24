#include "res://assets/damage/level.gdshaderinc"
// Bilge water with oil on it. It bends what lies under it, hides it within a metre, and mirrors the lit room.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 murk : source_color = vec3(0.17, 0.16, 0.115);
uniform vec4 falls[6];          // where water comes down: x, z, how hard, unused
uniform vec3 waders[4];         // people moving through it: x, z, how hard
uniform float dripping = 0.0;
uniform float wide = 2.6;
uniform int walk = 22;          // steps taken along a reflected ray; fewer on Low and Medium
uniform float stretch = 1.17;   // and how much longer each is than the last

varying vec3 at;

void vertex() {
	VERTEX.y = pool_height(VERTEX.xz) + swell(VERTEX.xz, TIME);
	at = VERTEX;
}

float ripples(vec2 p) {
	float t = TIME;
	float h = textureLod(noise_tex, p * 0.23 + vec2(t * 0.021, -t * 0.013), 2.5).r * 0.030 + textureLod(noise_tex, p * 0.57 + vec2(-t * 0.034, t * 0.027), 2.5).r * 0.0055;
	h *= 0.5 + 1.5 * stir;
	for (int i = 0; i < 6; i++) {
		if (falls[i].z <= 0.0) continue;
		float d = length(p - falls[i].xy);
		if (d > 5.0) continue;
		h += sin(d * 24.0 - t * 15.0) * 0.010 * falls[i].z * exp(-d * 1.1) * smoothstep(0.0, 0.1, d);
		if (d < 1.0) h += (textureLod(noise_tex, p * 1.7 + t * vec2(0.5, -0.4), 2.0).r - 0.5) * 0.08 * falls[i].z * exp(-d * d * 7.0);
	}
	for (int i = 0; i < 4; i++) {
		if (waders[i].z <= 0.0) continue;
		float d = length(p - waders[i].xy);
		h += sin(d * 17.0 - t * 9.0) * 0.016 * waders[i].z * exp(-d * 1.3) * smoothstep(0.05, 0.25, d);
	}
	if (dripping > 0.0) {
		// Rings from single drops, one to a square, each on its own beat.
		vec2 cell = floor(p * 1.7);
		float luck = fract(sin(dot(cell, vec2(12.99, 78.2))) * 43758.5);
		float beat = fract(t * (0.35 + 0.4 * luck) + luck * 7.0);
		float d = length(fract(p * 1.7) - 0.5) / 1.7;
		h += sin(d * 70.0 - beat * 40.0) * 0.004 * dripping * exp(-pow((d - beat * 0.28) * 14.0, 2.0)) * (1.0 - beat) * step(luck, dripping);
	}
	return h;
}

vec3 seen_at(vec2 uv, mat4 inv) {
	float d = texture(depth_tex, uv).r;
	vec4 v = inv * vec4(uv * 2.0 - 1.0, d, 1.0);
	return v.xyz / v.w;
}

// How far off the picture is there, as a view-space z.
float depth_at(vec2 uv, mat4 inv) {
	float d = textureLod(depth_tex, uv, 0.0).r;
	return inv[3][2] / (inv[2][3] * d + inv[3][3]);
}

void fragment() {
	if (abs(at.x) > wide) discard;
	float e = 0.02 + 0.004 * length(VERTEX);
	float h = ripples(at.xz);
	vec3 n = normalize(vec3(h - ripples(at.xz + vec2(e, 0.0)), e, h - ripples(at.xz + vec2(0.0, e))));
	n = normalize(n - vec3(tilt.x, 0.0, tilt.y));
	bool from_below = !FRONT_FACING;
	vec3 up = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	vec3 flat_up = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(-tilt.x, 1.0, -tilt.y, 0.0)).xyz);
	NORMAL = from_below ? -up : up;
	float straight = max(-VERTEX.z - 0.0, 0.0);
	vec3 bottom = seen_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	float through = max(length(bottom) - length(VERTEX), 0.0);
	vec2 bend = (up.xy - flat_up.xy) * 0.10 * clamp(through * 3.0, 0.0, 1.0) / max(straight, 0.4);
	vec3 bent = seen_at(SCREEN_UV + bend, INV_PROJECTION_MATRIX);
	if (length(bent) < length(VERTEX)) { bend = vec2(0.0); bent = bottom; }
	through = max(length(bent) - length(VERTEX), 0.0);
	// Oil: a film in long torn patches, thick enough to see here and there.
	vec2 slide = at.xz + (vec2(textureLod(noise_tex, at.xz * 0.19 + TIME * 0.004, 2.0).r, textureLod(noise_tex, at.zx * 0.23 - TIME * 0.005, 2.0).r) - 0.5) * 1.3;
	float patchy = textureLod(noise_tex, slide * vec2(0.21, 0.13), 2.0).r * 0.7 + textureLod(noise_tex, slide * 0.45, 1.0).r * 0.3;
	float film = smoothstep(0.50, 0.66, patchy);
	float thick = textureLod(noise_tex, slide * vec2(0.35, 0.21) + 0.4, 2.5).r;
	vec3 clear = exp(-through * vec3(2.9, 2.5, 2.9));
	vec3 under = textureLod(screen_tex, SCREEN_UV + bend, clamp(through * 3.0, 0.0, 2.5)).rgb * clear;
	float c = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float mirror = 0.03 + 0.97 * pow(1.0 - c, 4.2);
	mirror = mix(mirror, 0.07 + 0.93 * pow(1.0 - c, 3.4), film);
	// The room in the water: a short walk along the reflected ray through what is on the screen.
	vec3 seen = vec3(0.0);
	if (!from_below) {
		vec3 ray = reflect(-VIEW, NORMAL);
		float step_m = 0.05 + 0.02 * straight;
		vec3 p = VERTEX + ray * step_m * (0.7 + 0.6 * fract(52.9829 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.00584)))));
		vec2 last = SCREEN_UV;
		float sure = 0.0;
		for (int i = 0; i < walk; i++) {
			vec4 s = PROJECTION_MATRIX * vec4(p, 1.0);
			vec2 uv = s.xy / s.w * 0.5 + 0.5;
			if (s.w <= 0.0 || uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) break;
			last = uv;
			float gap = depth_at(uv, INV_PROJECTION_MATRIX) - p.z;
			if (gap > 0.0) { sure = gap < step_m * 2.5 + 0.12 ? 1.0 : 0.35; break; }
			step_m *= stretch;
			p += ray * step_m;
		}
		if (sure == 0.0) sure = 0.5;
		vec2 edge = smoothstep(vec2(0.0), vec2(0.08), last) * smoothstep(vec2(0.0), vec2(0.08), 1.0 - last);
		seen = min(textureLod(screen_tex, last, 1.0).rgb, vec3(4.0)) * sure * mix(0.35, 1.0, edge.x * edge.y);
	}
	// A film a few hundred millionths of a millimetre thick colours what it mirrors.
	vec3 rainbow = 0.5 + 0.5 * cos(6.2832 * (thick * 3.2 + c * 0.8) + vec3(0.0, 2.1, 4.2));
	seen *= mix(vec3(1.0), 0.45 + 1.1 * rainbow, film * 0.45);
	// Scum: a brown line where the water meets anything, and flecks of dirt.
	float touch = 1.0 - smoothstep(0.0, 0.035, through * max(c, 0.12));
	float fleck = smoothstep(0.70, 0.78, texture(noise_tex, slide * 1.9).a) * 0.5;
	float foam = 0.0;
	for (int i = 0; i < 6; i++) if (falls[i].z > 0.0) {
		vec2 o = at.xz - falls[i].xy;
		if (dot(o, o) > 1.0) continue;
		// It runs outwards. Two copies take turns, each starting afresh before the running has drawn it out into rays.
		vec2 out_way = o / (length(o) + 0.12);
		float turn = TIME * 1.3 + float(i) * 0.37;
		vec2 part = fract(vec2(turn, turn + 0.5));
		float one = textureLod(noise_tex, at.xz * 2.1 - out_way * part.x * 0.30 + floor(turn) * vec2(0.37, 0.61), 1.0).r;
		float two = textureLod(noise_tex, at.xz * 2.1 - out_way * part.y * 0.30 + floor(turn + 0.5) * vec2(0.53, 0.29), 1.0).r;
		float bubbles = mix(one, two, abs(part.x * 2.0 - 1.0)) * 0.5 + texture(noise_tex, at.zx * 5.3 + TIME * 0.21).a * 0.6;
		foam += falls[i].z * exp(-dot(o, o) * 7.0) * smoothstep(0.42, 0.75, bubbles);
	}
	for (int i = 0; i < 4; i++) if (waders[i].z > 0.0) {
		vec2 o = at.xz - waders[i].xy;
		if (dot(o, o) > 0.6) continue;
		foam += waders[i].z * 0.7 * exp(-dot(o, o) * 14.0) * smoothstep(0.45, 0.8, texture(noise_tex, at.xz * 2.7 + TIME * 0.11).r * 0.6 + texture(noise_tex, at.zx * 5.1 - TIME * 0.17).a * 0.5);
	}
	float steep = clamp((abs(joins.x) * (1.0 - smoothstep(0.0, joins.z, at.z - pool.z)) + abs(joins.y) * (1.0 - smoothstep(0.0, joins.w, pool.w - at.z))) * 3.0 - 0.1, 0.0, 1.0);
	foam = clamp(foam + steep * texture(noise_tex, at.xz * vec2(3.0, 1.2) + vec2(0.0, TIME * 0.8)).r * 1.2, 0.0, 1.0);
	float solid = max(1.0 - clear.g, max(touch * 0.7, foam));
	vec3 dirt = mix(murk * (1.0 - 0.25 * film), vec3(0.30, 0.25, 0.17), clamp(touch * 0.5 + fleck, 0.0, 1.0));
	ALBEDO = mix(dirt, vec3(0.62, 0.60, 0.54), foam * 0.8) * solid;
	EMISSION = under * (1.0 - max(touch * 0.7, foam)) * (1.0 - mirror) + seen * mirror * (1.0 - foam * 0.8);
	ROUGHNESS = mix(0.07 + 0.05 * film, 0.7, max(foam, fleck));
	SPECULAR = 0.5;
	METALLIC = 0.0;
	if (from_below) { ALBEDO = murk; EMISSION = textureLod(screen_tex, SCREEN_UV + up.xy * 0.05, 1.5).rgb * 0.7; }
}
