shader_type canvas_item;
// The picture at the eyepiece: a round field with a graticule, softer and slightly tinted towards its edge.

uniform sampler2D sea : source_color, filter_linear, repeat_disable;
uniform float dark : hint_range(0.0, 1.0) = 0.0;   // 1 while the scope is housed
uniform float wet : hint_range(0.0, 1.0) = 0.0;    // water running off the top glass
uniform float shake = 0.0;
uniform float ticks = 8.0;                          // graticule divisions across the half field
uniform vec3 lines : source_color = vec3(0.02, 0.025, 0.02);
uniform float night = 0.0;                          // lines are lit when it is dark outside

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 at = p * (1.0 + 0.035 * r * r) / 1.035;
	at += shake * vec2(sin(TIME * 61.0), cos(TIME * 47.0)) * 0.004;
	// Water sheets down the glass, then breaks into drops.
	float sheet = noise(vec2(p.x * 5.0, p.y * 2.0 - TIME * 1.6)) + 0.5 * noise(vec2(p.x * 13.0, p.y * 4.0 - TIME * 2.7));
	vec2 cell = floor(p * 9.0);
	vec2 inside = fract(p * 9.0) - 0.5 - (vec2(hash(cell), hash(cell + 7.0)) - 0.5) * 0.5;
	float drop = smoothstep(0.24, 0.1, length(inside)) * step(1.0 - wet * 0.6, hash(cell + 3.0));
	at += wet * wet * (sheet - 0.75) * vec2(0.05, 0.12) + drop * inside * 0.35;
	vec2 uv = at * 0.5 + 0.5;
	float edge = smoothstep(0.45, 1.0, r);
	vec2 split = p * 0.0035 * edge;
	vec3 c = vec3(texture(sea, uv + split).r, texture(sea, uv).g, texture(sea, uv - split).b);
	vec2 soft = vec2(0.004 * edge);
	c = mix(c, (texture(sea, uv + soft).rgb + texture(sea, uv - soft).rgb + texture(sea, uv + vec2(soft.x, -soft.y)).rgb
		+ texture(sea, uv + vec2(-soft.x, soft.y)).rgb) * 0.25, edge * 0.8);
	c *= vec3(0.93, 1.0, 0.95) * mix(1.0, 0.5, smoothstep(0.55, 1.0, r));

	// Graticule: a cross, longer every fifth division. Marks hang below and to the right, and the middle is left clear,
	// so nothing hides a ship on the horizon.
	vec2 px = fwidth(p);
	float line = smoothstep(px.x * 1.4, px.x * 0.4, abs(p.x)) * step(r, 0.96);
	line = max(line, smoothstep(px.y * 1.4, px.y * 0.4, abs(p.y)) * step(r, 0.96));
	vec2 n = p * ticks * 5.0;
	vec2 near_tick = abs(fract(n + 0.5) - 0.5) / (ticks * 5.0);
	vec2 whole = abs(mod(round(n) + 2.5, 5.0) - 2.5);
	float long_x = whole.x < 0.5 ? 0.034 : 0.016;
	float long_y = whole.y < 0.5 ? 0.034 : 0.016;
	line = max(line, smoothstep(px.x * 1.3, px.x * 0.4, near_tick.x) * step(0.0, p.y) * step(p.y, long_x) * step(abs(p.x), 0.9));
	line = max(line, smoothstep(px.y * 1.3, px.y * 0.4, near_tick.y) * step(0.0, p.x) * step(p.x, long_y) * step(abs(p.y), 0.9));
	c = mix(c, mix(lines, vec3(0.75, 0.16, 0.08), night), line * mix(0.7, 0.55, night) * smoothstep(0.03, 0.05, r));

	c *= 1.0 - dark;
	float field = 1.0 - smoothstep(1.0 - 3.0 * px.x, 1.0, r);
	// A faint reflection on the brass lip around the glass.
	float lip = smoothstep(1.0, 1.004, r) * (1.0 - smoothstep(1.012, 1.03, r));
	vec3 brass = vec3(0.23, 0.17, 0.08) * (0.35 + 0.65 * smoothstep(-0.6, 1.0, -p.y + p.x * 0.4));
	COLOR = vec4(mix(brass * lip * 0.5, c, field), 1.0);
}
