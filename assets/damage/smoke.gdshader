shader_type fog;
// Smoke hangs under the deckhead, thickest at the top, and comes lower as there is more of it.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 span;             // z of the fore and after ends, height of the deck and the deckhead
uniform vec4 load;             // smoke here, at the fore end, at the after end, and how close it reaches to the ends (m)
uniform vec4 seats[4];         // fires: x, y, z, size
uniform vec3 tone : source_color = vec3(0.42, 0.385, 0.35);

void fog() {
	vec3 p = WORLD_POSITION;
	float here = load.x;
	here = mix(load.y, here, smoothstep(0.0, load.w, p.z - span.x));
	here = mix(load.z, here, smoothstep(0.0, load.w, span.y - p.z));
	float up = clamp((p.y - span.z) / (span.w - span.z), 0.0, 1.0);
	float t = TIME;
	float roll = texture(noise_tex, vec2(p.z * 0.13 + t * 0.012, p.x * 0.17 + p.y * 0.21 - t * 0.008)).r;
	float curl = texture(noise_tex, vec2(p.x * 0.33 - t * 0.02, p.y * 0.41 + p.z * 0.37 + t * 0.015)).a;
	float n = roll * 0.6 + curl * 0.4;
	float foot = 1.0 - 1.15 * sqrt(clamp(here, 0.0, 1.0)) + (n - 0.5) * 0.35;
	float d = here * (0.35 + 1.25 * here) * smoothstep(foot, foot + 0.45, up) * (0.45 + 1.1 * n) + here * here * 0.07;
	for (int i = 0; i < 4; i++) {
		if (seats[i].w <= 0.0 || p.y < seats[i].y) continue;
		float h = p.y - seats[i].y;
		vec2 o = p.xz - seats[i].xz + (vec2(roll, curl) - 0.5) * h * 0.5;
		d += seats[i].w * 3.0 * exp(-dot(o, o) / (0.02 + 0.05 * h)) * smoothstep(0.1, 0.5, h) * (0.3 + 1.2 * curl);
	}
	DENSITY = d;
	ALBEDO = tone;
}
