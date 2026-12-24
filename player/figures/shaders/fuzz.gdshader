shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Beards, cropped heads and the short hair at the edge of a haircut: a few layers standing off the skin, thinner outwards.
// Vertex colour: beard, scalp. UV2.x: which layer, 0 at the skin to 1 at the tips. UV2.y: how open to the room.

uniform sampler2D tufts : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 hair : source_color = vec3(0.1, 0.07, 0.05);
uniform float grey = 0.0;
uniform vec2 own = vec2(0.0);

void fragment() {
	float layer = UV2.x;
	vec3 lock = texture(tufts, UV * 8.0 + own).rgb;
	vec3 fine = texture(tufts, UV * 13.0 + own.yx).rgb;
	float density = max(COLOR.r, COLOR.g);
	float tall = density * 0.75 + (lock.r - 0.5) * 1.1 + (fine.g - 0.5) * 1.2 + 0.18;
	ALPHA = smoothstep(layer * 0.80 - 0.10, layer * 0.80 + 0.28, tall) * smoothstep(0.02, 0.75, density) * mix(0.92, 0.55, layer);
	vec3 c = mix(hair, vec3(0.27, 0.26, 0.25), clamp(grey * (0.3 + 1.6 * fine.g * lock.b), 0.0, 1.0));
	ALBEDO = c * (0.45 + 1.15 * layer) * (0.55 + 0.9 * fine.g);
	ROUGHNESS = 0.62;
	SPECULAR = 0.25;
	AO = UV2.y;
	AO_LIGHT_AFFECT = 0.5;
}
