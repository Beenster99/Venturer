shader_type canvas_item;
// Brightness and contrast for the 3D picture, drawn under the menus.
uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
uniform float brightness = 1.0;
uniform float contrast = 1.0;
void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	c = pow(max(c, 0.0), vec3(1.0 / brightness));
	c = (c - 0.5) * contrast + 0.5;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
