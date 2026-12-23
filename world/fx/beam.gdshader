shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, ambient_light_disabled;
#include "res://world/ocean/sea.gdshaderinc"
// A searchlight's beam in the salt air.
varying float along;
varying vec3 w;
void vertex() { along = 0.5 - VERTEX.y / 1200.0; w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float rim = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.5);
	float dark = 1.0 / (1.0 + dot(sea_amb.rgb, vec3(40.0)));
	float a = rim * exp(-along * 3.2) * (1.0 - along) * dark;
	if (w.y < 0.0) a = 0.0;
	ALBEDO = vec3(0.80, 0.90, 1.0) * a * 0.012 * (1.0 + sea_air.x * 6000.0);
}
