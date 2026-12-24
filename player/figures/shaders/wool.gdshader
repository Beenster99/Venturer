shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// A knitted hat: ribs run up it, UV.x once round.

uniform vec3 colour : source_color = vec3(0.05, 0.06, 0.09);

void fragment() {
	vec2 at = vec2(UV.x * 58.0, UV.y * 46.0);
	float seen = 1.0 - smoothstep(0.35, 1.0, max(fwidth(at.x), fwidth(at.y)));
	float rib = abs(sin(at.x * PI));
	float stitch = 0.5 + 0.5 * sin(at.y * TAU + abs(fract(at.x) - 0.5) * 5.0);
	NORMAL_MAP = vec3(0.5 + 0.42 * cos(at.x * PI) * sign(sin(at.x * PI)) * seen, 0.5 + 0.08 * cos(at.y * TAU) * seen, 1.0);
	ALBEDO = colour * mix(0.75, (0.35 + 0.65 * sqrt(rib)) * (0.88 + 0.12 * stitch), seen);
	ROUGHNESS = 0.96;
	SPECULAR = 0.15;
	RIM = 0.25;
	RIM_TINT = 0.8;
}
