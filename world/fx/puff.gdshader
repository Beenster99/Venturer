shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, ambient_light_disabled;
#include "res://world/ocean/sea.gdshaderinc"
// Smoke, steam and water thrown into the air. The two pictures hold light from six directions.
uniform sampler2D puff_a : filter_linear_mipmap, repeat_disable;
uniform sampler2D puff_b : filter_linear_mipmap, repeat_disable;
uniform sampler2D spray : filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float use_spray = 0.0;       // 0 = smoke, 1 = water
uniform float fire = 0.0;            // how brightly the heart of it burns
uniform float soft = 2.0;            // metres over which it fades into things
uniform float stretch = 1.0;         // drawn out along its flight
uniform bool under_water = false;
varying float seed;
varying float age;
varying vec4 tint;
varying vec3 wpos;
varying mat3 frame;
varying vec2 uvs;

void vertex() {
	seed = INSTANCE_CUSTOM.z * 16.0;
	age = INSTANCE_CUSTOM.y;
	tint = COLOR;
	float ang = INSTANCE_CUSTOM.x;
	vec3 c = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	vec3 fwd = normalize(CAMERA_POSITION_WORLD - c);
	vec3 up = abs(fwd.y) > 0.99 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	vec3 rt = normalize(cross(up, fwd));
	up = cross(fwd, rt);
	float ca = cos(ang); float sa = sin(ang);
	if (use_spray > 0.5) { ca = 1.0; sa = 0.0; }
	vec3 r2 = rt * ca + up * sa;
	vec3 u2 = -rt * sa + up * ca;
	frame = mat3(r2, u2, fwd);
	wpos = c + (r2 * VERTEX.x + u2 * VERTEX.y * stretch) * size;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wpos, 1.0);
	float cell = floor(seed);
	vec2 q = UV;
	if (use_spray > 0.5 && fract(seed * 7.3) > 0.5) q.x = 1.0 - q.x;
	uvs = (vec2(mod(cell, 4.0), floor(cell / 4.0)) + clamp(q, 0.01, 0.99)) / 4.0;
}

void fragment() {
	vec3 l = sea_sun_dir.xyz * frame;     // light seen from the sprite
	vec3 sun = sea_sun_col.rgb;
	vec3 amb = sea_amb.rgb;
	vec3 col;
	float a;
	if (use_spray > 0.5) {
		a = texture(spray, uvs).r;
		float back = 0.5 + 0.5 * clamp(-l.z, 0.0, 1.0);
		vec2 side = (fract(uvs * 4.0) - 0.5) * vec2(2.0, -2.0);
		float shade = clamp(0.72 + 0.5 * dot(side, l.xy) + 0.25 * side.y, 0.25, 1.2);
		col = tint.rgb * (amb * (0.75 + 0.2 * side.y) + sun * (0.35 + 0.6 * back) * shade);
	} else {
		vec4 pa = texture(puff_a, uvs);
		vec4 pb = texture(puff_b, uvs);
		a = pa.a;
		vec3 w = l * l;
		float lit = (l.x > 0.0 ? pa.r : pb.r) * w.x + (l.y > 0.0 ? pa.g : pb.g) * w.y + (l.z > 0.0 ? pa.b : pb.b) * w.z;
		vec3 au = vec3(0.0, 1.0, 0.0) * frame;
		float sky = (au.x > 0.0 ? pa.r : pb.r) * au.x * au.x + (au.y > 0.0 ? pa.g : pb.g) * au.y * au.y + (au.z > 0.0 ? pa.b : pb.b) * au.z * au.z;
		col = tint.rgb * (sun * lit + amb * (0.35 + 0.65 * sky));
		float heat = fire * pow(clamp(1.0 - age * 1.7, 0.0, 1.0), 2.0) * pow(pa.b, 1.3);
		// Eyes used to the dark are not blinded as a camera would be.
		heat *= pow(clamp((amb.g + sun.g * 0.35) * 3.0, 0.0004, 1.0), 0.55);
		col += vec3(1.0, 0.32, 0.07) * heat + vec3(1.0, 0.75, 0.35) * heat * heat * 0.4;
	}
	a *= tint.a;
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float gap = -v.z / v.w - (-(VIEW_MATRIX * vec4(wpos, 1.0)).z);
	a *= clamp(gap / soft, 0.0, 1.0);
	float near = length(wpos - CAMERA_POSITION_WORLD);
	a *= smoothstep(0.5, 4.0, near);
	if (under_water) {
		vec3 here = daylight_at(wpos.y);
		// A cloud of gas and bubbles is bright on top, where the daylight strikes it, and dark in its folds and below.
		float mass = clamp(col.g / max((amb.g + sun.g) * max(tint.g, 0.01), 0.0001), 0.0, 1.0);
		vec2 on = fract(uvs * 4.0) - 0.5;
		float crown = clamp(0.5 + 0.9 * dot(vec2(on.x, -on.y), vec2(frame[0].y, frame[1].y)), 0.0, 1.0);
		col = here * tint.rgb * (0.02 + 1.25 * pow(mass, 2.0) * (0.25 + 1.1 * crown)) + vec3(1.0, 0.75, 0.45) * fire * pow(clamp(1.0 - age * 3.0, 0.0, 1.0), 2.0);
		col = through_water(col, wpos - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD.y);
	} else {
		// What flies above the sea is not seen from below it, and the other way round.
		if (wpos.y < -0.4 || CAMERA_POSITION_WORLD.y < -0.3) a = 0.0;
		col = through_air(col, wpos - CAMERA_POSITION_WORLD);
	}
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
