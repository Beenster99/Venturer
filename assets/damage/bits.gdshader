shader_type spatial;
render_mode cull_disabled;
#include "res://assets/damage/level.gdshaderinc"
// Crumbs of cork, paint and litter lying on the flood. Each instance stands at x, z; its y is a number of its own.
uniform float deck = 0.0;
varying vec3 tone;

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	float own = COLOR.a;
	vec2 p = c.xz + vec2(sin(TIME * 0.11 + own * 40.0), cos(TIME * 0.09 + own * 60.0)) * 0.14;
	float h = max(pool_height(p) + swell(p, TIME), deck);
	float a = own * 30.0 + sin(TIME * 0.2 + own * 20.0) * 0.6;
	VERTEX = vec3(cos(a) * VERTEX.x - sin(a) * VERTEX.z, VERTEX.y, sin(a) * VERTEX.x + cos(a) * VERTEX.z) * (0.5 + own);
	VERTEX += vec3(p.x - c.x, h + 0.004 - c.y, p.y - c.z);
	tone = COLOR.rgb;
}

void fragment() { ALBEDO = tone; ROUGHNESS = 0.6; }
