shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// With the eye under the flood: everything beyond an arm's length is lost.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float line;                 // height of the surface above the eye, in metres
uniform vec3 murk : source_color = vec3(0.10, 0.095, 0.06);

void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	vec3 p = v.xyz / v.w;
	vec3 w = mat3(INV_VIEW_MATRIX) * p;
	if (line < 0.12 && w.y * 0.12 / length(w) > line) discard;
	vec2 sway = vec2(sin(TIME * 1.3 + SCREEN_UV.y * 9.0), cos(TIME * 1.1 + SCREEN_UV.x * 8.0)) * 0.004;
	float far = min(length(p), w.y > 0.0 ? line / max(w.y / length(p), 0.02) + 0.6 : 1e3);
	vec3 seen = textureLod(screen_tex, SCREEN_UV + sway, 1.5).rgb;
	ALBEDO = mix(murk * (0.05 + dot(textureLod(screen_tex, vec2(0.5), 7.0).rgb, vec3(0.5))), seen, exp(-far * 1.5));
}
