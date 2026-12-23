// Everything outside the boat includes this: the air, the light and the shape of the water.
global uniform sampler2D sea_pano : filter_linear_mipmap, repeat_enable, hint_default_black;
global uniform sampler2DArray sea_disp : filter_linear, repeat_enable;
global uniform sampler2DArray sea_slope : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform vec4 sea_air;       // extinction per metre in air, time, rain 0..1, lightning
global uniform vec4 sea_sun_dir;   // towards the sun or moon, w = sun disc visible 0..1
global uniform vec4 sea_sun_col;   // direct light (irradiance / pi)
global uniform vec4 sea_amb;       // mean light from the sky (radiance)
global uniform vec4 sea_patch;     // sizes of the three wave patches, w = wave height
global uniform vec4 sea_origin_a;  // where the boat is, inside each patch
global uniform vec4 sea_origin_b;  // xy = third patch, zw = wind direction
global uniform vec4 sea_state;     // foam amount, wind 0..1, small-wave roughness, eye height
global uniform vec4 sea_deep;      // colour of deep water per unit of light, w = extinction per metre in water

const float EARTH_R = 7400000.0;   // enlarged a little, as light bends round the sea

float earth_drop(vec2 xz) { return dot(xz, xz) / (2.0 * EARTH_R); }

vec2 pano_uv_of(vec3 dir) {
	float el = asin(clamp(dir.y, -1.0, 1.0)) / (0.5 * 3.14159265);
	return vec2(fract(atan(dir.z, dir.x) / (2.0 * 3.14159265)), 0.5 + 0.5 * sign(el) * sqrt(abs(el)));
}

vec3 sky_light(vec3 dir, float lod) {
	dir.y = max(dir.y, 0.0004);
	dir = normalize(dir);
	vec2 uv = pano_uv_of(dir);
	uv.y = max(uv.y, 0.503);
	// Overhead the picture is stretched sideways, so a soft look needs a coarser copy there.
	if (lod > 0.5) lod = min(lod - log2(max(sqrt(max(1.0 - dir.y * dir.y, 0.0)), 0.06)), 7.0);
	return textureLod(sea_pano, uv, lod).rgb;
}

// Air between the eye and a point: the far view melts into the sky right behind it.
vec3 through_air(vec3 col, vec3 from_eye) {
	float d = length(from_eye);
	float t = exp(-d * sea_air.x);
	vec3 back = sky_light(vec3(from_eye.x, abs(from_eye.y) * 0.2 + d * 0.006, from_eye.z), 3.0);
	return mix(back, col, t);
}

vec3 sea_displace(vec2 xz, float spacing) {
	vec3 d = textureLod(sea_disp, vec3((xz + sea_origin_a.xy) / sea_patch.x, 0.0), 0.0).xyz * (1.0 - smoothstep(14.0, 60.0, spacing));
	float w1 = 1.0 - smoothstep(1.6, 6.0, spacing);
	if (w1 > 0.0) d += textureLod(sea_disp, vec3((xz + sea_origin_a.zw) / sea_patch.y, 1.0), 0.0).xyz * w1;
	float w2 = 1.0 - smoothstep(0.25, 0.9, spacing);
	if (w2 > 0.0) d += textureLod(sea_disp, vec3((xz + sea_origin_b.xy) / sea_patch.z, 2.0), 0.0).xyz * w2;
	return d;
}

// Soft light arriving at a surface that faces n, from the sky and off the water.
vec3 sky_ambient(vec3 n) {
	vec3 side = sky_light(normalize(vec3(n.x, 0.35, n.z) + vec3(0.0001)), 6.0);
	vec3 over = sky_light(vec3(0.25, 0.95, 0.1), 6.0);
	vec3 up = mix(side, over, 0.35 + 0.35 * clamp(n.y, 0.0, 1.0));
	vec3 low = (sea_deep.rgb * 2.0 + 0.07) * (sea_amb.rgb + sea_sun_col.rgb * max(sea_sun_dir.y, 0.0) * 0.5);
	return mix(low, up, clamp(0.5 + 0.5 * n.y, 0.0, 1.0));
}
