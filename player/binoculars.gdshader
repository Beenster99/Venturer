shader_type canvas_item;
// Two round fields run together, as a pair of 7x50s shows them: soft black edges, a little dark and a little colour near the rim.

uniform sampler2D seen : hint_screen_texture, filter_linear, repeat_disable;
uniform float aspect = 1.7778;      // width over height
uniform float radius = 0.47;        // of one field, in heights
uniform float apart = 0.62;         // each centre's distance from the middle, in radii
uniform float dark = 1.0;           // the black round them, as they come up to the eyes

void fragment() {
	vec2 at = (UV - 0.5) * vec2(aspect, 1.0);
	vec2 left = at + vec2(apart * radius, 0.0);
	vec2 right = at - vec2(apart * radius, 0.0);
	vec2 near = dot(left, left) < dot(right, right) ? left : right;
	float out_by = length(near) / radius;      // 0 in the middle of a field, 1 at its rim
	float rim = smoothstep(0.72, 1.0, out_by);
	vec2 off = normalize(near + 1e-5) * vec2(1.0 / aspect, 1.0) * rim * 0.0022;
	vec3 light = vec3(textureLod(seen, SCREEN_UV + off, 0.0).r, textureLod(seen, SCREEN_UV, 0.0).g, textureLod(seen, SCREEN_UV - off, 0.0).b);
	light *= mix(1.0, 0.62, rim * rim);
	// The light spills a hair's breadth past the rim on to the inside of the tubes.
	float inside = 1.0 - smoothstep(0.978, 1.006, out_by);
	float spill = 0.018 * exp(-max(out_by - 1.0, 0.0) * 26.0);
	vec3 tube = light * spill;
	COLOR = vec4(mix(tube, light, inside), mix(dark, 1.0, inside));
}
