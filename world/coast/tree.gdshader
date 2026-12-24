shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, ambient_light_disabled;
#include "res://world/ocean/sea.gdshaderinc"
// One tree on one card that turns to the eye. trees_n.png tells which way each spray of leaves faces, so the sun still shapes it.
uniform sampler2D tree_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D face_tex : filter_linear_mipmap, repeat_disable;
uniform float snow_line = 420.0;
uniform float winter = 0.0;
varying vec3 w;
varying flat vec4 kind;          // cell in the picture, tint, height above the sea
varying flat vec3 right;
varying flat vec3 back;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	kind = vec4(INSTANCE_CUSTOM.xyz, INSTANCE_CUSTOM.w);
	back = normalize(vec3(CAMERA_POSITION_WORLD.x - foot.x, 0.0, CAMERA_POSITION_WORLD.z - foot.z) + 1e-5);
	right = vec3(back.z, 0.0, -back.x);
	float size = length(MODEL_MATRIX[0].xyz);
	w = foot + (right * VERTEX.x * (kind.y > 0.5 ? 1.0 : -1.0) + vec3(0.0, VERTEX.y + 0.48, 0.0)) * size;
	w.y -= earth_drop(foot.xz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	vec2 uv = (vec2(mod(kind.x, 4.0), floor(kind.x / 4.0 + 0.01)) + clamp(UV, 0.004, 0.996)) / vec2(4.0, 2.0);
	vec4 t = texture(tree_tex, uv);
	// Seen small, a crown must not thin away to nothing.
	vec2 px = fwidth(UV) * 256.0;
	float far = clamp(log2(max(max(px.x, px.y), 1.0)), 0.0, 6.0);
	bool bare = kind.x < 1.5 && winter > 0.5;
	// A bare birch lets the hill show between its twigs.
	float thin = bare ? 0.22 + 0.62 * fract(sin(dot(floor(UV * mix(150.0, 46.0, clamp(far * 0.3, 0.0, 1.0))) + kind.z * 60.0, vec2(12.99, 78.23))) * 43758.5) * smoothstep(1.0, 0.72, UV.y) : 0.42;
	if (t.a * (1.0 + far * 0.22) < thin) discard;
	vec3 f = texture(face_tex, uv).xyz * 2.0 - 1.0;
	vec3 nn = normalize(right * f.x * (kind.y > 0.5 ? 1.0 : -1.0) + vec3(0.0, f.y, 0.0) + back * f.z);
	vec3 col = t.rgb * mix(vec3(0.75, 0.80, 0.80), vec3(1.25, 1.15, 0.95), kind.z);
	// Birches stand bare in winter: only a purple-brown haze of twigs.
	if (kind.x < 1.5) col = mix(col, vec3(0.012) + vec3(dot(col, vec3(0.33))) * mix(vec3(0.44, 0.35, 0.34), vec3(0.62, 0.60, 0.57), smoothstep(0.62, 0.8, UV.y)), winter);
	else col *= mix(vec3(1.0), vec3(0.45, 0.50, 0.56), smoothstep(0.01, 0.06, col.r - col.g));    // trunks are greyer than the picture has them
	col = mix(col, vec3(0.72, 0.76, 0.82), smoothstep(-60.0, 60.0, kind.w - snow_line) * smoothstep(0.15, 0.5, nn.y) * 0.8);
	float d = dot(nn, sea_sun_dir.xyz);
	float through = pow(max(dot(normalize(w - CAMERA_POSITION_WORLD), sea_sun_dir.xyz), 0.0), 4.0) * 0.35;
	vec3 lit = col * (sky_ambient(nn) * (0.45 + 0.5 * (1.0 - UV.y)) + sea_sun_col.rgb * (clamp(d * 0.75 + 0.25, 0.0, 1.0) + through));
	vec3 ray = w - CAMERA_POSITION_WORLD;
	ALBEDO = mix(through_air(lit, ray), sky_light(ray, 1.0), 1.0 - smoothstep(0.0, 0.22, air_clear(length(ray))));
}
