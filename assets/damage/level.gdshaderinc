// Height of the flood water in one compartment, and the noise shared by water, fire and spray. DamageRoom.height_at() is the same sum.
uniform sampler2D noise_tex : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform vec4 pool;      // height in the middle, middle z, fore end z, after end z
uniform vec4 joins;     // how much higher the water stands at the fore and after ends, and how far in each step reaches
uniform vec2 tilt;      // rise for each metre to starboard and aft
uniform float stir;     // 0 still, 1 heaving

float pool_height(vec2 p) {
	float h = pool.x + tilt.x * p.x + tilt.y * (p.y - pool.y);
	h += joins.x * (1.0 - smoothstep(0.0, joins.z, p.y - pool.z)) + joins.y * (1.0 - smoothstep(0.0, joins.w, pool.w - p.y));
	return h;
}

float swell(vec2 p, float t) {
	return (sin(p.x * 2.3 + p.y * 1.1 + t * 1.7) + sin(p.y * 2.9 - p.x * 0.7 - t * 2.1) * 0.7) * 0.009 * (0.35 + stir);
}
