shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix, shadows_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
// Water under pressure from a split seam or a cracked pipe: a hard white rod that frays as it flies. The mesh is a tube, UV.y runs along it.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 way;              // speed at the hole
uniform float flight = 0.4;    // seconds to where it lands
uniform float thick = 0.012;
uniform float fray = 3.0;
uniform float force = 1.0;
uniform bool veil = false;     // the thin outer spray round the rod

varying float along;
varying float round_it;

void vertex() {
	float t = UV.y * flight;
	along = UV.y;
	round_it = UV.x;
	vec3 v = way + vec3(0.0, -9.81, 0.0) * t;
	vec3 f = normalize(v);
	vec3 s = normalize(cross(f, abs(f.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
	vec3 u = cross(s, f);
	float wob = textureLod(noise_tex, vec2(UV.x * 0.7, UV.y * 0.6 - TIME * 3.0), 0.0).r;
	float r = thick * (1.0 + fray * UV.y * (0.5 + wob)) * force;
	vec3 out_way = s * VERTEX.x + u * VERTEX.z;
	NORMAL = out_way;
	VERTEX = way * t + vec3(0.0, -4.905, 0.0) * t * t + out_way * r;
}

void fragment() {
	// Long threads torn apart more and more on the way.
	float a = texture(noise_tex, vec2(round_it * 1.6, along * 0.33 - TIME * 2.2)).r;
	float b = texture(noise_tex, vec2(round_it * 4.0 + 0.3, along * 0.55 - TIME * 3.1)).a;
	float c = texture(noise_tex, vec2(round_it * 7.0 + 0.7, along * 2.1 - TIME * 5.3)).r;
	float torn = smoothstep(0.30 + 0.32 * along, 0.62 + 0.25 * along, a * 0.45 + b * 0.35 + c * 0.35);
	float facing = abs(dot(normalize(NORMAL), VIEW));
	ALBEDO = vec3(0.72, 0.75, 0.74);
	ROUGHNESS = 0.12;
	NORMAL = normalize(NORMAL + (vec3(b, c, a) - 0.5) * 1.2);
	BACKLIGHT = vec3(0.25);
	float body = veil ? torn * 0.42 * facing : mix(0.55, torn, smoothstep(0.0, 0.3, along)) * smoothstep(0.05, 0.6, facing) * 0.8;
	ALPHA = clamp(body * (1.0 - 0.3 * along) * min(force + 0.2, 1.0), 0.0, 0.9);
}
