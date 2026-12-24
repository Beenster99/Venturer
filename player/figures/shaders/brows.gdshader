shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Eyebrows, a little fuller than they were drawn.

uniform sampler2D strands : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 hair : source_color = vec3(0.1, 0.07, 0.05);

void fragment() {
	ALPHA = clamp(pow(texture(strands, UV).a, 0.8) * 1.15, 0.0, 0.85);
	ALBEDO = hair * 0.75;
	ROUGHNESS = 0.8;
	SPECULAR = 0.15;
}
