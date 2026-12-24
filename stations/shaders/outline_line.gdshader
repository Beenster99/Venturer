shader_type spatial;
// A thin line round a fitting, the same width on the screen near or far.
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
stencil_mode read, compare_not_equal, 61;

uniform vec3 colour : source_color = vec3(0.78, 0.6, 0.3);
uniform float strength = 0.0;
uniform float width_px = 2.4;

void vertex() {
	vec4 at = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 out_to = PROJECTION_MATRIX * vec4(MODELVIEW_NORMAL_MATRIX * NORMAL, 0.0);
	vec2 way = out_to.xy * VIEWPORT_SIZE;
	float far = length(way);
	if (far > 0.0001) {
		at.xy += way / far * width_px * (VIEWPORT_SIZE.y / 1080.0) * 2.0 / VIEWPORT_SIZE * at.w;
	}
	POSITION = at;
}

void fragment() {
	ALBEDO = colour;
	ALPHA = strength;
}
