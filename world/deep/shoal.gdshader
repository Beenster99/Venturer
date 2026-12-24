shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, ambient_light_disabled;
#include "res://world/ocean/sea.gdshaderinc"
// Fish: the shoal goes round in a wandering loop, each one keeping its place in the crowd and beating its tail.
instance uniform float reach = 20.0;
instance uniform float start = 0.0;
varying vec3 w;
varying vec3 n;
varying float belly;

vec3 path(float a) {
	return vec3(cos(a) * reach * (0.72 + 0.2 * sin(a * 2.0 + start)), sin(a * 1.7 + start * 2.0) * reach * 0.10, sin(a) * reach * (0.60 + 0.2 * cos(a * 3.0 + start)));
}

void vertex() {
	float t = sea_air.y;
	float own = INSTANCE_CUSTOM.w * 6.2832;
	float a = start + t * 1.1 / reach + INSTANCE_CUSTOM.x * 0.48 + 0.03 * sin(t * 0.7 + own);
	vec3 here = path(a);
	vec3 fwd = normalize(path(a + 0.02) - here);
	vec3 side = normalize(vec3(-fwd.z, 0.0, fwd.x));
	vec3 up = cross(side, fwd);
	// The crowd swells and tightens as it turns.
	float room = reach * 0.13 * (1.0 + 0.4 * sin(t * 0.23 + start));
	here += side * (INSTANCE_CUSTOM.y * room + 0.12 * sin(t * 1.3 + own)) + vec3(0.0, INSTANCE_CUSTOM.z * room * 0.6 + 0.08 * sin(t * 0.9 + own * 3.0), 0.0);
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 v = VERTEX;
	float beat = sin(t * 9.0 + own * 5.0 - v.z * 5.0);
	v.x += beat * 0.07 * smoothstep(-0.3, 0.5, v.z);
	vec3 centre = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	w = centre + here + (side * v.x + up * v.y - fwd * v.z) * size;
	n = normalize(side * NORMAL.x + up * NORMAL.y - fwd * NORMAL.z);
	belly = NORMAL.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	// Dark back, silver flank: a turning shoal flashes.
	vec3 col = mix(vec3(0.30, 0.33, 0.34), vec3(0.012, 0.018, 0.02), smoothstep(-0.1, 0.5, belly));
	vec3 look = normalize(w - CAMERA_POSITION_WORLD);
	float flash = pow(clamp(dot(reflect(look, n), vec3(0.0, 1.0, 0.0)), 0.0, 1.0), 3.0);
	col = col * daylight_at(w.y) * (0.6 + 0.35 * n.y + caustics(w) * 0.5) + daylight_at(w.y) * flash * 0.8 * pow(1.0 - abs(n.y), 2.0);
	ALBEDO = through_water(col, w - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD.y);
}
