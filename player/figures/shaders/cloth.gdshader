shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Jersey or working dress. Soaked wool and cotton go dark and shine, up to the line where the water reached.

uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D folds : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform vec2 soaked = vec2(0.0);   // how high, in metres from his feet, and how wet, 0 to 1

varying float height;

void vertex() {
	height = VERTEX.y;
}

void fragment() {
	vec4 c = texture(cloth, UV);
	// Wool draws the water up unevenly, a few centimetres past where it stood.
	float ragged = (texture(cloth, UV * 1.7).g - 0.4) * 0.10 + sin(UV.x * 61.0) * 0.012;
	float wet = soaked.y * (1.0 - smoothstep(soaked.x - 0.03, soaked.x + 0.09, height + ragged));
	ALBEDO = c.rgb * mix(1.0, 0.42, wet);
	NORMAL_MAP = texture(folds, UV).xyz;
	ROUGHNESS = mix(0.93, 0.42, wet);
	SPECULAR = mix(0.2, 0.55, wet);
	RIM = mix(0.18, 0.04, wet);
	RIM_TINT = 0.8;
}
