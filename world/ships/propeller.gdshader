shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// The blur of three turning blades.

#include "res://world/ocean/sea.gdshaderinc"

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float blade = 0.5 + 0.5 * cos(atan(p.y, p.x) * 3.0);
	float far = length(VERTEX);
	ALBEDO = sky_ambient(vec3(0.0, 1.0, 0.0)) * 0.12;
	ALPHA = (1.0 - smoothstep(0.96, 1.0, r)) * smoothstep(0.08, 0.2, r) * mix(0.10, 0.26, blade * blade) * air_clear(far);
}
