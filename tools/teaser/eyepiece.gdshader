shader_type canvas_item;
// The periscope's round field and graticule laid over a picture that fills a wide screen. After stations/periscope.gdshader.

uniform sampler2D picture : hint_screen_texture, filter_linear, repeat_disable;

void fragment() {
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 p = (SCREEN_UV - 0.5) * vec2(size.x / size.y, 1.0) * 2.0;
	float r = length(p) / 1.18;
	float edge = smoothstep(0.45, 1.0, r);
	vec2 split = (SCREEN_UV - 0.5) * 0.004 * edge;
	vec3 c = vec3(texture(picture, SCREEN_UV + split).r, texture(picture, SCREEN_UV).g, texture(picture, SCREEN_UV - split).b);
	c *= vec3(0.93, 1.0, 0.95) * mix(1.0, 0.5, smoothstep(0.5, 1.0, r));
	vec2 px = fwidth(p);
	float line = smoothstep(px.x * 1.4, px.x * 0.4, abs(p.x));
	line = max(line, smoothstep(px.y * 1.4, px.y * 0.4, abs(p.y)));
	vec2 n = p * 20.0;
	vec2 near_tick = abs(fract(n + 0.5) - 0.5) / 20.0;
	vec2 whole = abs(mod(round(n) + 2.5, 5.0) - 2.5);
	line = max(line, smoothstep(px.x * 1.3, px.x * 0.4, near_tick.x) * step(0.0, p.y) * step(p.y, whole.x < 0.5 ? 0.034 : 0.016));
	line = max(line, smoothstep(px.y * 1.3, px.y * 0.4, near_tick.y) * step(0.0, p.x) * step(p.x, whole.y < 0.5 ? 0.034 : 0.016));
	c = mix(c, vec3(0.02, 0.025, 0.02), line * 0.7 * smoothstep(0.03, 0.05, r) * step(r, 0.96));
	COLOR = vec4(c * (1.0 - smoothstep(0.985, 1.0, r)), 1.0);
}
