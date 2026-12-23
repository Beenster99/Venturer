shader_type canvas_item;
// Daltonising: work out what the player would lose, and move that difference into channels they see.
uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
uniform int mode = 0;          // 1 red-weak, 2 green-weak, 3 blue-weak
uniform float strength = 0.6;
vec3 seen(vec3 c) {
	if (mode == 1) return vec3(dot(c, vec3(0.152286, 1.052583, -0.204868)), dot(c, vec3(0.114503, 0.786281, 0.099216)), dot(c, vec3(-0.003882, -0.048116, 1.051998)));
	if (mode == 2) return vec3(dot(c, vec3(0.367322, 0.860646, -0.227968)), dot(c, vec3(0.280085, 0.672501, 0.047413)), dot(c, vec3(-0.011820, 0.042940, 0.968881)));
	return vec3(dot(c, vec3(1.255528, -0.076749, -0.178779)), dot(c, vec3(-0.078411, 0.930809, 0.147602)), dot(c, vec3(0.004733, 0.691367, 0.303900)));
}
void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	vec3 lost = c - clamp(seen(c), 0.0, 1.0);
	vec3 shift = mode == 3 ? vec3(lost.r + 0.7 * lost.b, lost.g + 0.7 * lost.b, 0.0) : vec3(0.0, lost.g + 0.7 * lost.r, lost.b + 0.7 * lost.r);
	COLOR = vec4(clamp(c + shift * strength, 0.0, 1.0), 1.0);
}
