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

// How much of a thing shows through the haze. A shape stays a shape until close to the limit of sight.
float air_clear(float d) {
	float far = d * sea_air.x;
	return exp(-0.10 * far - 0.26 * far * far);
}

// Air between the eye and a point: the far view melts into the sky right behind it.
vec3 through_air(vec3 col, vec3 from_eye) {
	float d = length(from_eye);
	float t = air_clear(d);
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


// --- Under water --------------------------------------------------------------

// Clear blue Mediterranean at one end, cold green northern water full of life at the other. sea_deep.w tells which.
#define COLD_WATER clamp((sea_deep.w - 0.0175) / 0.0055, 0.0, 1.0)
#define WATER_K mix(vec3(0.110, 0.034, 0.027), vec3(0.120, 0.039, 0.043), COLD_WATER)            // daylight lost per metre of depth
#define WATER_TINT mix(vec3(0.0070, 0.0240, 0.0340), vec3(0.0085, 0.0290, 0.0280), COLD_WATER)   // what the water sends back of the light in it
#define WATER_SIDE mix(vec3(0.050, 0.005, 0.0), vec3(0.050, 0.0, 0.006), COLD_WATER)             // colour lost on the way to the eye

vec3 daylight_at(float y) {
	return (sea_sun_col.rgb * max(sea_sun_dir.y, 0.0) + sea_amb.rgb) * exp(min(y, 0.0) * WATER_K);
}

// The way sunbeams run once they have bent into the water, pointing back up at the sun.
vec3 sun_in_water() {
	vec3 s = sea_sun_dir.xyz;
	vec2 h = s.xz * 0.75;
	return vec3(h.x, sqrt(max(1.0 - dot(h, h), 0.05)), h.y);
}

// The glow of open water in a direction, for an eye at height y.
vec3 water_glow(vec3 dir, float y) {
	vec3 l = daylight_at(y) * WATER_TINT;
	float up = smoothstep(-1.0, 1.0, dir.y);
	float sun = pow(max(dot(dir, sun_in_water()), 0.0), 9.0);
	return l * (0.12 + 0.85 * up * up + 1.3 * pow(max(dir.y, 0.0), 3.0)) + l * sun * 2.2 * clamp(sea_sun_col.g / max(sea_amb.g, 0.0001) * 0.4, 0.0, 1.0);
}

// How fast things are lost to sight, per metre. Sight closes in as the light goes.
float water_loss(float eye_y) {
	return sea_deep.w * (1.0 + 0.9 * smoothstep(12.0, 60.0, -eye_y));
}

vec3 through_water(vec3 col, vec3 from_eye, float eye_y) {
	float d = length(from_eye);
	vec3 dir = from_eye / max(d, 0.001);
	vec3 glow = water_glow(dir, eye_y + dir.y * 15.0);
	return mix(glow, col * exp(-d * WATER_SIDE), exp(-d * water_loss(eye_y)));
}

// Bright threads thrown on things by the waves above.
float caustics(vec3 wp) {
	vec3 s = sun_in_water();
	vec2 p = wp.xz - s.xz / s.y * wp.y;
	float lod = clamp(1.0 - wp.y * 0.12, 1.0, 5.0);
	vec2 a = textureLod(sea_slope, vec3((p + sea_origin_a.zw) / sea_patch.y, 1.0), lod).xy;
	vec2 b = textureLod(sea_slope, vec3((p + sea_origin_b.xy) / sea_patch.z, 2.0), lod).xy;
	float k = length(a * 1.2 + b);
	return pow(clamp(1.0 - k * 5.0, 0.0, 1.0), 2.5) * 2.6 * exp(min(wp.y, 0.0) / 22.0);
}
