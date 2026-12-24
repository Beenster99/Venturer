shader_type spatial;
render_mode sss_mode_skin, diffuse_burley;
// A man's skin. One picture is shared by several men; stubble, sweat, dirt and colour are his own.
// Vertex colour: beard, scalp hair, where sweat gathers. UV2.x: how open to the room this point is.

uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D folds : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D detail : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tone = vec3(0.90, 0.86, 0.84);
uniform vec3 hair : source_color = vec3(0.1, 0.07, 0.05);
uniform float stubble = 0.5;    // 0 newly shaved, 1 four or five days
uniform float ruddy = 0.3;
uniform float sweat = 0.3;
uniform float grime = 0.3;
uniform vec2 own = vec2(0.0);   // shifts the pattern, so that no two men have the same marks

const float CLOSE = 9.0;        // repeats of the close-up picture over the whole sheet

void fragment() {
	vec4 near = texture(detail, UV * CLOSE);
	vec4 far = texture(detail, UV.yx * 2.3 + own);
	vec3 raw = texture(skin, UV).rgb;
	float lips = smoothstep(0.50, 0.64, (raw.r - raw.g) / max(raw.r, 0.01));
	vec3 c = raw * tone;
	// Blood close to the skin, in patches
	c *= mix(vec3(1.0), vec3(1.07, 0.86, 0.83), ruddy * (0.35 + 0.9 * far.a) * (0.4 + COLOR.b));
	// Cut hairs: single dots close to, a shadow from further off
	float beard = COLOR.r * stubble * (1.0 - lips);
	c = mix(c, mix(c * vec3(0.55, 0.57, 0.62), hair, 0.45), clamp(beard * (0.42 + 1.1 * near.b), 0.0, 0.88));
	float ragged = COLOR.g + (texture(detail, UV * 5.0 + own).a - 0.5) * 0.5 * (1.0 - COLOR.g);
	float roots = smoothstep(0.12, 0.95, ragged);
	c = mix(c, hair * 0.5, clamp(roots * (0.72 + 0.6 * near.b), 0.0, 0.96));
	// Oil and coal dust, thicker in the creases
	float smudge = smoothstep(0.52, 0.86, texture(detail, UV * 3.1 + own.yx).a * 0.6 + far.a * 0.45);
	float dirt = grime * clamp(smudge * 0.75 + (1.0 - UV2.x) * 0.30, 0.0, 1.0);
	c = mix(c, c * vec3(0.30, 0.27, 0.25), dirt);
	ALBEDO = c;

	vec3 fold = texture(folds, UV).xyz * 2.0 - 1.0;
	vec2 pore = (near.rg * 2.0 - 1.0) * (1.0 - 0.6 * lips);
	vec2 broad = (texture(detail, UV * 3.7 + own).rg * 2.0 - 1.0) * 0.13;
	NORMAL_MAP = vec3(clamp((fold.xy + pore * 0.38 + broad) * 0.5 + 0.5, 0.0, 1.0), 1.0);
	NORMAL_MAP_DEPTH = 0.9;

	float wet = clamp(COLOR.b * sweat * 1.5 * (0.55 + 0.7 * far.a), 0.0, 1.0);
	float beads = smoothstep(0.62, 0.85, texture(detail, UV * 6.3 + own).b) * smoothstep(0.35, 0.8, wet);
	ROUGHNESS = clamp(mix(0.60, 0.33, wet) - 0.16 * beads - 0.10 * lips + 0.10 * near.b * beard + 0.15 * roots, 0.12, 0.9);
	SPECULAR = 0.42 + 0.12 * wet;
	SSS_STRENGTH = 0.30 * (1.0 - 0.6 * roots);
	AO = UV2.x;
	AO_LIGHT_AFFECT = 0.45;
}
