shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, blend_add;
// Small lights on the far shore. Never smaller than a couple of pixels, so they do not flicker.
varying float power;
void vertex() {
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	float px = -c.z * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	POSITION = PROJECTION_MATRIX * (c + vec4(VERTEX.xy * px * 7.0, 0.0, 0.0));
	power = INSTANCE_CUSTOM.x * (0.85 + 0.15 * sin(TIME * (2.0 + INSTANCE_CUSTOM.y * 5.0) + INSTANCE_CUSTOM.z * 40.0));
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(1.0, 0.70, 0.38) * power * exp(-r * r * 9.0) * 0.05;
}
