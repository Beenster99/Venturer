shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// One tongue of an oil fire on an upright card. Each card has its own beat.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float beat = 0.0;
uniform float size = 0.6;
uniform float bright = 1.0;
uniform float smoke = 0.0;     // how fast the smoke swallows it, per metre

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - c;
	vec3 s = normalize(vec3(to.z, 0.0, -to.x) + vec3(1e-5));
	VERTEX = transpose(mat3(MODEL_MATRIX)) * (s * VERTEX.x * size * 0.72 + vec3(0.0, (VERTEX.y + 0.46) * size, 0.0) + normalize(vec3(to.x, 0.0, to.z)) * 0.05);
}

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y);
	float t = TIME * 1.15 + beat;
	float rise = p.y;
	float w1 = textureLod(noise_tex, vec2(p.x * 0.45 + beat, p.y * 0.42 - t * 0.62), 1.6).r - 0.5;
	float w2 = textureLod(noise_tex, vec2(p.x * 1.1 - beat, p.y * 0.85 - t * 1.05), 1.6).a - 0.5;
	p.x += (w1 * 0.55 + w2 * 0.20) * rise * 1.1;
	float lean = sin(t * 2.1 + beat * 5.0) * 0.06 * rise;
	float tall = 0.72 + 0.36 * textureLod(noise_tex, vec2(beat * 3.1, t * 0.31), 1.6).r;
	float y = rise / tall;
	float half_w = 0.37 * pow(max(1.0 - y, 0.0), 0.75) * smoothstep(-0.05, 0.16, y);
	float body = 1.0 - smoothstep(half_w * 0.15, half_w + 0.02, abs(p.x + lean));
	float lick = textureLod(noise_tex, vec2(p.x * 1.5 + beat, p.y * 0.55 - t * 0.95), 1.6).r * 0.65 + textureLod(noise_tex, vec2(p.x * 3.1 - beat, p.y * 1.2 - t * 1.6), 1.6).r * 0.35;
	float holes = smoothstep(0.30, 0.68, lick + 0.16 - y * 0.16);
	// Burning vapour is nearly clear just over the oil and brightest a third of the way up.
	float heat = body * holes * (1.0 - smoothstep(0.70, 1.0, y)) * smoothstep(-0.02, 0.32, y + (lick - 0.5) * 0.3);
	vec3 c = mix(vec3(0.50, 0.030, 0.002), vec3(1.0, 0.17, 0.010), smoothstep(0.05, 0.45, heat));
	c = mix(c, vec3(1.0, 0.31, 0.045), smoothstep(0.45, 0.95, heat * (1.12 - y * 0.55)));
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float soft = clamp((VERTEX.z - v.z / v.w) / 0.08, 0.0, 1.0);
	float sides = 1.0 - smoothstep(0.42, 0.5, abs(UV.x - 0.5));
	float far = exp(-smoke * length(VERTEX));
	float there = smoothstep(0.03, 0.5, heat) * bright * soft * sides * far;
	ALBEDO = c * (0.5 + 1.9 * heat * heat) * there;
	ALPHA = there * heat * 0.7;
}
