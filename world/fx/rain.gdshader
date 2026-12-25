shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, ambient_light_disabled;
#include "res://world/ocean/sea.gdshaderinc"
// Falling rain. The streaks fill a box that travels with the eye and wraps round, so there is always the same number.
uniform vec3 box = vec3(20.0, 14.0, 20.0);
uniform vec3 drift;       // the boat's true place, wrapped to the box
uniform float fall = 0.0; // how far the rain has fallen, wrapped to the box
uniform float share = 1.0;
uniform float snow = 0.0; // 1 = flakes instead of streaks
varying float shine;
void vertex() {
	vec3 r = MODEL_MATRIX[3].xyz;
	vec2 lean = sea_origin_b.zw * (0.06 + sea_state.y * mix(0.9, 4.0, snow));
	float down = r.y * box.y - fall * (1.0 + floor(INSTANCE_CUSTOM.x * 1.99));
	vec3 p = vec3(r.x * box.x, down, r.z * box.z);
	p.xz += snow * 0.5 * vec2(sin(sea_air.y * 1.3 + INSTANCE_CUSTOM.x * 40.0), cos(sea_air.y * 1.1 + INSTANCE_CUSTOM.y * 40.0));
	p = mod(p - drift - CAMERA_POSITION_WORLD, box) - box * 0.5;
	p.xz -= lean * p.y * (1.0 - snow);      // snow is carried along instead, see drift
	vec3 c = CAMERA_POSITION_WORLD + p;
	float d = length(p);
	vec3 dir = normalize(vec3(lean.x, -1.0, lean.y));
	vec3 side = normalize(cross(dir, -p));
	float px = d * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float thin = mix(0.0028, 0.009 + 0.008 * INSTANCE_CUSTOM.x, snow);
	float wide = max(thin, px * mix(0.75, 0.9, snow));
	// Blown flakes smear a little along their path.
	vec3 w = c + side * VERTEX.x * 2.0 * wide + dir * VERTEX.y * mix(0.55 + 0.35 * INSTANCE_CUSTOM.x, 2.0 * wide + 0.10 * sea_state.y, snow);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	shine = min(thin / wide * mix(5.0, 1.6, snow), 1.0) * smoothstep(mix(0.5, 1.2, 1.0 - step(0.5, snow)), mix(2.5, 4.0, 1.0 - step(0.5, snow)), d) * (1.0 - smoothstep(box.x * 0.34, box.x * 0.5, d)) * step(INSTANCE_CUSTOM.y, share);
	// Through a glass the drops close to it would be great white bars. They are far out of its focus.
	float zoom = abs(PROJECTION_MATRIX[1][1]);
	shine *= mix(1.0, 0.5 * smoothstep(4.0, 7.5, d), smoothstep(3.0, 9.0, zoom));
	if (w.y < 0.0) shine = 0.0;
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	ALBEDO = mix(sea_amb.rgb * 2.6, sea_amb.rgb * 2.2 + sea_sun_col.rgb * 0.4, snow);
	ALPHA = shine * mix(0.55 * (1.0 - abs(q.y)) * (1.0 - q.x * q.x), 0.9 * smoothstep(1.0, 0.35, length(q)), snow);
}
