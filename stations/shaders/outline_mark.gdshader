shader_type spatial;
// Marks where the fitting itself is drawn, so that the line round it stays outside. Shows nothing.
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;
stencil_mode write, compare_always, 61;

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
