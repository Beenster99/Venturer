// Houses, boathouses, jetties and lighthouses ashore. Vertex colour a = 1 takes the house's own paint, 0.5 is glass.
uniform sampler2D ground_tex : filter_linear_mipmap, repeat_enable;
uniform float snow_line = 420.0;
uniform float soot = 0.0;      // how badly it has been hit
uniform float glow = 0.0;      // fire at its foot
uniform float mark = 0.0;     // 1 = a landmark: its paint takes light from all round and stands clear of the haze, or nobody would find it
varying vec3 w;
varying vec3 n;
varying vec3 local;
varying flat vec4 paint;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w.y -= earth_drop(w.xz);
	n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	local = VERTEX;
	SET_AIR(n, (w - CAMERA_POSITION_WORLD) * (1.0 - 0.70 * mark));
	paint = INSTANCE_CUSTOM;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	vec3 nn = normalize(n);
	vec3 col = COLOR.a > 0.8 ? paint.rgb : COLOR.rgb;
	float stain = texture(ground_tex, vec2(local.x + local.z, local.y) / 11.0).g;
	float board = nn.y < 0.3 && COLOR.a > 0.8 && paint.a > 0.5 ? 0.90 + 0.10 * step(0.18, fract((local.x + local.z) * 4.0)) : 1.0;
	col *= (0.80 + 0.35 * stain) * board;
	if (nn.y > 0.4 && snow_line < 300.0) col = mix(col, vec3(0.74, 0.78, 0.83), 0.55 + 0.35 * smoothstep(0.3, 0.5, stain));
	float black = texture(ground_tex, vec2(local.x * 0.6 + local.z, local.y) / 37.0).g;
	col *= mix(1.0, 0.16 + 0.25 * black, smoothstep(-0.25, 0.45, soot * 1.15 - black));
	vec3 ray = w - CAMERA_POSITION_WORLD;
	float under = 0.65 + 0.35 * smoothstep(0.0, 2.5, local.y);
	vec3 lit = col * (land_ambient(nn) * under + sea_sun_col.rgb * clamp(dot(nn, sea_sun_dir.xyz), 0.0, 1.0));
	if (mark > 0.0) {
		vec3 open = land_ambient(vec3(0.0, 1.0, 0.0)) + sea_sun_col.rgb * 0.70 * smoothstep(0.0, 0.2, sea_sun_dir.y);
		lit = max(lit, col * open * (0.86 + 0.14 * dot(nn, sea_sun_dir.xyz)) * under);
	}
	lit += col * vec3(1.0, 0.36, 0.08) * glow * 0.9 * exp(-length(local - vec3(0.0, 4.0, -6.0)) / 9.0) * (0.4 + 0.6 * clamp(-nn.y + 0.6, 0.0, 1.0));
	if (COLOR.a > 0.3 && COLOR.a < 0.8) lit = col * 0.3 * land_ambient(nn) + sky_light(reflect(normalize(ray), nn), 3.0) * 0.18;
	ALBEDO = land_air(lit, ray * (1.0 - 0.70 * mark));
}
