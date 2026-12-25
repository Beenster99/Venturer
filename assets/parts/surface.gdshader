// Every painted, bare-metal, wooden and cloth surface in a boat. Textures are laid on from three sides in the
// part's own space, so parts need no unwrapping. Vertex colour: R occlusion, G edge wear, B random tint.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.7);
uniform float roughness : hint_range(0.0, 1.0) = 0.5;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float roughness_variation : hint_range(0.0, 1.0) = 0.35;
uniform float tint_variation : hint_range(0.0, 0.5) = 0.06;
uniform bool use_pattern = false;
uniform sampler2D pattern_tex : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float pattern_strength : hint_range(0.0, 1.5) = 1.0;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.5;
uniform float texture_size_m = 0.5;
uniform sampler2D noise_tex : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 worn_color : source_color = vec3(0.3);
uniform float worn_roughness : hint_range(0.0, 1.0) = 0.35;
uniform float worn_metallic : hint_range(0.0, 1.0) = 0.9;
uniform float wear : hint_range(0.0, 1.0) = 0.4;
uniform vec3 grime_color : source_color = vec3(0.085, 0.063, 0.042);
uniform float grime : hint_range(0.0, 1.0) = 0.5;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform float sheen : hint_range(0.0, 1.0) = 0.0;

varying vec3 object_pos;
varying vec3 object_normal;

void vertex() {
	object_pos = VERTEX;
	object_normal = NORMAL;
}

// Most of a boat faces one way at a time, so only the sides that show are looked up. The sizes of the steps between
// pixels are worked out first, because a lookup that some pixels skip cannot find them for itself.
vec4 tri(sampler2D tex, vec3 p, vec3 w, vec3 dx, vec3 dy) {
	vec4 sum = vec4(0.0);
	if (w.x > 0.0) {
		sum += textureGrad(tex, p.zy, dx.zy, dy.zy) * w.x;
	}
	if (w.y > 0.0) {
		sum += textureGrad(tex, p.xz, dx.xz, dy.xz) * w.y;
	}
	if (w.z > 0.0) {
		sum += textureGrad(tex, p.xy, dx.xy, dy.xy) * w.z;
	}
	return sum;
}

void fragment() {
	// Normals can cancel out across a thin edge; a length of nothing would poison the reflection probes.
	vec3 n = dot(object_normal, object_normal) > 1e-6 ? normalize(object_normal) : vec3(0.0, 1.0, 0.0);
	vec3 w = pow(abs(n), vec3(6.0));
	w /= w.x + w.y + w.z;
	w = max(w - 0.004, 0.0);         // less than one step in 255 of any colour
	w /= w.x + w.y + w.z;
	vec3 dx = dFdx(object_pos);
	vec3 dy = dFdy(object_pos);
	vec3 p = object_pos / texture_size_m;
	vec3 pdx = dx / texture_size_m;
	vec3 pdy = dy / texture_size_m;

	// Whiteout-blended normals from three sides.
	vec3 bent = n;
	if (w.x > 0.0) {
		vec2 t = (textureGrad(normal_tex, p.zy, pdx.zy, pdy.zy).xy * 2.0 - 1.0) * normal_strength;
		bent += vec3(0.0, t.y, t.x) * w.x;
	}
	if (w.y > 0.0) {
		vec2 t = (textureGrad(normal_tex, p.xz, pdx.xz, pdy.xz).xy * 2.0 - 1.0) * normal_strength;
		bent += vec3(t.x, 0.0, t.y) * w.y;
	}
	if (w.z > 0.0) {
		vec2 t = (textureGrad(normal_tex, p.xy, pdx.xy, pdy.xy).xy * 2.0 - 1.0) * normal_strength;
		bent += vec3(t, 0.0) * w.z;
	}
	bent = dot(bent, bent) > 1e-6 ? normalize(bent) : n;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(bent, 0.0)).xyz);

	vec4 broad = tri(noise_tex, object_pos * 0.55 + 0.37 * COLOR.b, w, dx * 0.55, dy * 0.55);
	vec4 fine = tri(noise_tex, object_pos * 2.9 + COLOR.b, w, dx * 2.9, dy * 2.9);

	vec3 color = base_color * (1.0 + (COLOR.b - 0.5) * 2.0 * tint_variation);
	float rough = roughness;
	float metal = metallic;
	if (use_pattern) {
		vec3 pat = tri(pattern_tex, p, w, pdx, pdy).rgb;
		color *= mix(1.0, pat.r * 2.0, pattern_strength);
		rough = mix(rough, pat.g, 0.35);
	}
	rough += (fine.a - 0.5) * roughness_variation + (broad.r - 0.5) * roughness_variation * 0.9 + fine.g * 0.06;
	color *= 0.93 + 0.14 * fine.a;

	// Grime gathers where little light reaches, runs downwards, and stains flat paint in patches.
	float hidden = 1.0 - COLOR.r;
	float streak = texture(noise_tex, vec2((object_pos.x + object_pos.z) * 1.9, object_pos.y * 0.16)).r;
	float dirt = clamp(hidden * 1.25 * (0.55 + broad.r) + smoothstep(0.52, 0.80, broad.r) * 0.45 + smoothstep(0.55, 0.85, streak) * 0.35, 0.0, 1.0) * grime;
	color = mix(color, color * grime_color * 3.2 + grime_color * 0.25, dirt * 0.85);
	rough = mix(rough, 0.78, dirt * 0.6);
	metal *= 1.0 - dirt * 0.45;

	// Paint rubbed through on edges, with ragged borders.
	float edge = COLOR.g * wear * 1.35 - 0.10;
	float chip = smoothstep(0.0, 0.10, edge - (1.0 - fine.b) * 0.62) + smoothstep(0.76, 0.80, fine.b) * wear * 0.45;
	chip = clamp(chip, 0.0, 1.0);
	color = mix(color, worn_color, chip);
	rough = mix(rough, worn_roughness + (fine.a - 0.5) * 0.3, chip);
	metal = mix(metal, worn_metallic, chip);

	// Condensation: a slick film in patches.
	float wet = smoothstep(0.42, 0.62, broad.a * 0.5 + broad.r * 0.5) * wetness;
	rough = mix(rough, 0.12, wet * 0.8);
	color *= 1.0 - wet * 0.12;

	ALBEDO = color;
	ROUGHNESS = clamp(rough, 0.08, sheen > 0.0 ? 0.93 : 1.0);     // the rim of cloth breaks up into speckles at a roughness of 1
	METALLIC = clamp(metal, 0.0, 1.0);
	SPECULAR = 0.5;
	AO = mix(1.0, COLOR.r, 0.9);
	AO_LIGHT_AFFECT = 0.35;
	if (sheen > 0.0) {
		RIM = sheen;
		RIM_TINT = 0.7;
	}
	// A sliver of a triangle can arrive with undefined values. One such pixel in a reflection probe spreads white and
	// black over everything the probe lights, so it is painted plain instead.
	float sum = dot(ALBEDO, vec3(1.0)) + dot(NORMAL, vec3(1.0)) + ROUGHNESS + METALLIC + AO;
	if (isnan(sum) || isinf(sum)) {
		ALBEDO = base_color * 0.3;
		NORMAL = vec3(0.0, 0.0, 1.0);
		ROUGHNESS = 1.0;
		METALLIC = 0.0;
		AO = 1.0;
	}
}
