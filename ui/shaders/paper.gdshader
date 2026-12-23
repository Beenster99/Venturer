shader_type canvas_item;
// Printed wartime paper: soft mottling, fibres, darker worn edges and an optional fold.
uniform vec4 base : source_color = vec4(0.85, 0.81, 0.70, 1.0);
uniform vec4 shade : source_color = vec4(0.72, 0.66, 0.50, 1.0);
uniform vec2 size = vec2(800.0, 600.0);
uniform float fold = 0.0;     // 0 none, else x position 0..1 of the spine or fold
uniform float wear = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = UV * size;
	float mottle = noise(p / 170.0) * 0.55 + noise(p / 47.0) * 0.3 + noise(p / 11.0) * 0.15;
	float fibre = noise(vec2(p.x / 26.0, p.y / 1.7)) * 0.5 + noise(vec2(p.x / 1.9, p.y / 31.0)) * 0.5;
	float speck = step(0.9975, hash(floor(p / 1.6)));
	vec2 e = min(p, size - p);
	float edge = exp(-min(e.x, e.y) / 34.0) * (0.55 + 0.45 * noise(p / 60.0));
	float amount = clamp((mottle - 0.45) * 0.55 + (fibre - 0.5) * 0.16 + edge * 0.55 + speck * 0.35, 0.0, 1.0) * wear;
	vec3 c = mix(base.rgb, shade.rgb, amount);
	if (fold > 0.0) {
		float d = (UV.x - fold) * size.x;
		c *= 1.0 - 0.42 * exp(-abs(d) / 26.0) - 0.10 * exp(-abs(d) / 130.0);
	}
	COLOR = vec4(c, base.a * COLOR.a);
}
