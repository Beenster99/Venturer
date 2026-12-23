shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, ambient_light_disabled;
#include "res://world/ocean/sea.gdshaderinc"
// Falling rain. The streaks fill a box that travels with the eye and wraps round, so there is always the same number.
const vec3 BOX = vec3(20.0, 14.0, 20.0);
uniform vec3 drift;       // the boat's true place, wrapped to the box
uniform float fall = 0.0; // how far the rain has fallen, wrapped to the box
uniform float share = 1.0;
varying float shine;
void vertex() {
	vec3 r = MODEL_MATRIX[3].xyz;
	vec2 lean = sea_origin_b.zw * (0.06 + sea_state.y * 0.9);
	float down = r.y * BOX.y - fall * (1.0 + floor(INSTANCE_CUSTOM.x * 1.99));
	vec3 p = vec3(r.x * BOX.x, down, r.z * BOX.z);
	p = mod(p - drift - CAMERA_POSITION_WORLD, BOX) - BOX * 0.5;
	p.xz -= lean * p.y;
	vec3 c = CAMERA_POSITION_WORLD + p;
	float d = length(p);
	vec3 dir = normalize(vec3(lean.x, -1.0, lean.y));
	vec3 side = normalize(cross(dir, -p));
	float px = d * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float wide = max(0.0032, px * 0.6);
	vec3 w = c + side * VERTEX.x * 2.0 * wide + dir * VERTEX.y * 0.8;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	shine = min(0.0032 / wide * 3.0, 1.0) * smoothstep(0.5, 2.5, d) * (1.0 - smoothstep(BOX.x * 0.34, BOX.x * 0.5, d)) * step(INSTANCE_CUSTOM.y, share);
	if (w.y < 0.0) shine = 0.0;
}
void fragment() {
	ALBEDO = sea_amb.rgb * 2.0;
	ALPHA = 0.75 * shine * (1.0 - abs(UV.y * 2.0 - 1.0));
}
