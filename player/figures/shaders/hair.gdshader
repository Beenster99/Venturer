shader_type spatial;
render_mode depth_prepass_alpha, cull_disabled, diffuse_burley;
// The longer hair on top. It thins out strand by strand towards its edge. UV2.x: distance from the edge, 1 is 3 cm. UV2.y: openness.

uniform sampler2D strands : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 hair : source_color = vec3(0.1, 0.07, 0.05);
uniform float grey = 0.0;

void fragment() {
	vec4 t = texture(strands, UV);
	float light = dot(t.rgb, vec3(0.3333)) / 0.25;       // about 1 on average
	float edge = clamp(UV2.x, 0.0, 1.0);
	ALPHA = t.a * smoothstep(0.0, 0.42, edge + (light - 0.95) * 0.16);
	// Dark between the locks, light along them
	float lock = mix(0.38, 1.12, smoothstep(0.2, 1.7, light));
	float old = clamp(grey * (1.4 - 1.1 * edge) * smoothstep(0.1, 1.5, light) * 1.4, 0.0, 1.0);
	ALBEDO = mix(hair, vec3(0.27, 0.26, 0.25), old) * lock;
	ROUGHNESS = mix(0.72, 0.44, smoothstep(0.5, 1.6, light));
	SPECULAR = 0.22 * smoothstep(0.2, 1.0, light);
	ANISOTROPY = 0.55;
	AO = UV2.y * mix(0.55, 1.0, smoothstep(0.2, 1.0, light));
	AO_LIGHT_AFFECT = 0.55;
	BACKLIGHT = hair * 0.25;
}
