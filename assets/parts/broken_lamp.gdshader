// What is left of a lamp's glass after it has burst: a ragged collar with sharp teeth round the holder.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float seed = 0.0;
uniform float rim_m = 0.03;   // how far the glass reaches from the holder, along the lamp's axis
uniform vec3 axis = vec3(0.0, 0.0, 1.0);
uniform float left = 0.45;    // share of the glass that still stands

varying vec3 at;

float hash(float n) {
	return fract(sin(n * 91.7 + seed * 17.3) * 43758.5);
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec3 side = abs(axis.y) > 0.5 ? vec3(at.x, 0.0, at.z) : vec3(at.x, at.y, 0.0);
	float turn = (atan(side.x, abs(axis.y) > 0.5 ? side.z : side.y) / TAU + 0.5) * 9.0;
	float tooth = abs(fract(turn) - 0.5) * 2.0;
	float reach = mix(hash(floor(turn)), hash(floor(turn) + 40.0), tooth) * left + tooth * 0.18;
	if (dot(at, axis) / rim_m > reach) {
		discard;
	}
	ALBEDO = vec3(0.30, 0.31, 0.29);
	ROUGHNESS = 0.12;
	SPECULAR = 0.8;
}
