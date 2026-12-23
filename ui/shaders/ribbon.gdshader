shader_type canvas_item;
// Black silk ribbon with a ribbed weave and stitched edges.
uniform vec2 size = vec2(900.0, 110.0);
uniform float fade_from = 0.75;
void fragment() {
	vec2 p = UV * size;
	float rib = 0.5 + 0.5 * sin(p.y * 2.4);
	float light = 0.5 + 0.5 * sin(UV.x * 5.0 + 0.6);
	vec3 c = mix(vec3(0.012, 0.016, 0.022), vec3(0.055, 0.065, 0.08), rib * (0.35 + 0.65 * light));
	float edge = min(p.y, size.y - p.y);
	c *= mix(0.45, 1.0, smoothstep(0.0, 7.0, edge));
	c += vec3(0.035) * step(3.0, edge) * step(edge, 5.0) * step(0.5, fract(p.x / 7.0));
	COLOR = vec4(c, (1.0 - smoothstep(fade_from, 1.0, UV.x)) * 0.96 * COLOR.a);
}
