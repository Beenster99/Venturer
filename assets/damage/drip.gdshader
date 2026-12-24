shader_type spatial;
render_mode depth_draw_never, cull_disabled, shadows_disabled, specular_schlick_ggx;
// Every drip in a room in one mesh. CUSTOM0: where it lets go (xyz) and how far it falls; COLOR.r its beat, COLOR.g how soon it joins in.
uniform float amount = 0.0;
varying vec2 card;
varying float shows;

void vertex() {
	float every = mix(2.4, 0.35, clamp(amount, 0.0, 1.0)) * (0.7 + 0.6 * COLOR.r);
	float t = fract(TIME / every + COLOR.r * 7.0) * every;
	float fallen = 4.905 * t * t;
	shows = step(COLOR.g, amount) * step(fallen, CUSTOM0.w);
	card = UV;
	float longer = 0.006 + 0.02 * min(9.81 * t, 5.0) / 5.0;
	vec3 to = CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(CUSTOM0.xyz, 1.0)).xyz;
	vec3 side = normalize(vec3(to.z, 0.0, -to.x) + vec3(1e-5));
	VERTEX = CUSTOM0.xyz - vec3(0.0, fallen, 0.0) + (side * (UV.x - 0.5) * 0.007 + vec3(0.0, (UV.y - 0.5) * longer * 2.0, 0.0)) * shows;
	NORMAL = normalize(to);
}

void fragment() {
	if (shows < 0.5) discard;
	float r = length((card - 0.5) * 2.0);
	NORMAL = normalize(NORMAL + vec3((card - 0.5) * 1.6, 0.0));
	ALBEDO = vec3(0.35, 0.36, 0.34);
	ROUGHNESS = 0.08;
	ALPHA = smoothstep(1.0, 0.6, r) * 0.85;
}
