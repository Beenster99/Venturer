shader_type canvas_item;
uniform float aspect = 1.777;  // Width over height, so the moon stays round
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5453); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float s = 0.0, a = 0.5; for (int i = 0; i < 5; i++) { s += a * noise(p); p = p * 2.03 + 11.7; a *= 0.5; } return s; }
void fragment() {
	vec2 p = vec2(UV.x * aspect, UV.y);
	vec2 moon = vec2(aspect * 0.75, 0.20);
	float horizon = 0.56;
	float d = distance(p, moon);
	vec3 sky = mix(vec3(0.025, 0.05, 0.075), vec3(0.09, 0.14, 0.17), smoothstep(0.0, horizon, p.y));
	float cloud = fbm(vec2(p.x * 2.2 + TIME * 0.006, p.y * 6.0));
	sky += vec3(0.42, 0.45, 0.42) * exp(-d * 5.5) * (0.35 + 0.8 * cloud);
	sky += vec3(0.95, 0.93, 0.82) * smoothstep(0.034, 0.030, d) * smoothstep(0.75, 0.4, cloud);
	sky = mix(sky, vec3(0.05, 0.075, 0.09), smoothstep(0.5, 0.85, cloud) * 0.65);
	float hill = horizon - 0.055 * fbm(vec2(p.x * 2.6 + 4.0, 1.0)) - 0.03 * noise(vec2(p.x * 9.0, 3.0));
	sky = mix(sky, vec3(0.018, 0.03, 0.036), smoothstep(hill - 0.002, hill + 0.002, p.y));
	vec3 c = sky;
	if (p.y > horizon) {
		float depth = (p.y - horizon) + 0.004;
		vec2 w = vec2((p.x - aspect * 0.5) / depth * 0.35, 0.10 / depth);
		float wave = fbm(w * vec2(3.0, 9.0) + vec2(TIME * 0.05, TIME * 0.22)) * 0.55 + fbm(w * vec2(13.0, 34.0) + vec2(TIME * 0.11, TIME * 0.4)) * 0.45;
		float glint = pow(clamp(wave * 1.35, 0.0, 1.0), 7.0) * exp(-abs(p.x - moon.x) * (5.0 - depth * 6.0));
		c = mix(vec3(0.045, 0.075, 0.09), vec3(0.012, 0.022, 0.028), smoothstep(0.0, 0.3, depth));
		c += vec3(0.02, 0.03, 0.035) * wave + vec3(0.9, 0.88, 0.75) * glint * 1.7;
	}
	COLOR = vec4(c + (hash(UV * 1900.0 + fract(TIME)) - 0.5) * 0.012, 1.0);
}
