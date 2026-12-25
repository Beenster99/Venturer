shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, blend_add;
#include "res://world/ocean/sea.gdshaderinc"
// A lighthouse's lamp miles off: the same size on any screen, and lost in thick weather like the rest of the shore.
uniform float power = 0.0;
varying float clear;
void vertex() {
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	c.xyz *= 1.0 - min(20.0 / length(c.xyz), 0.5);      // in front of the lantern it burns in
	float high = -c.z * 2.0 / abs(PROJECTION_MATRIX[1][1]);      // the height of the picture out there
	POSITION = PROJECTION_MATRIX * (c + vec4(VERTEX.xy * high * 0.035, 0.0, 0.0));
	clear = air_clear(length(c.xyz) * 0.45);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(1.0, 0.80, 0.52) * power * clear * (exp(-r * r * 60.0) + 0.12 * exp(-r * r * 9.0)) * (1.0 - r) * 0.2;
}
