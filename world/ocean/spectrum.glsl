#[compute]
#version 450
// Starting wave spectrum for one sea. Run again whenever the wind or the sea height changes.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba32f, set = 0, binding = 0) uniform restrict writeonly image2DArray h0_image;
layout(std430, set = 0, binding = 1) restrict readonly buffer Params {
	vec4 cascade[3];   // patch length, lowest wavenumber, highest wavenumber, unused
	vec4 wind_sea;     // significant height, peak angular frequency, direction, spread
	vec4 swell;
	vec4 misc;         // seed, loop period
} p;

const float PI = 3.14159265359;
const float G = 9.81;

uvec3 pcg3(uvec3 v) {
	v = v * 1664525u + 1013904223u;
	v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y;
	v ^= v >> 16u;
	v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y;
	return v;
}

vec2 gauss(ivec2 n, int layer) {
	uvec3 r = pcg3(uvec3(uint(n.x + 1024), uint(n.y + 1024), uint(layer) + uint(p.misc.x) * 16u));
	float a = (float(r.x >> 8u) + 1.0) / 16777217.0;
	float b = float(r.y >> 8u) / 16777216.0;
	return sqrt(-2.0 * log(a)) * vec2(cos(2.0 * PI * b), sin(2.0 * PI * b));
}

float energy(vec4 sea, float w, float theta, float peak_gamma) {
	if (sea.x <= 0.0001) return 0.0;
	float wp = sea.y;
	float sigma = w <= wp ? 0.07 : 0.09;
	float r = exp(-pow((w - wp) / (sigma * wp), 2.0) * 0.5);
	float s = 0.3125 * sea.x * sea.x * pow(wp, 4.0) * pow(w, -5.0) * exp(-1.25 * pow(wp / w, 4.0));
	s *= pow(peak_gamma, r) * (1.0 - 0.287 * log(peak_gamma));
	// Narrow around the peak, wide for the short waves.
	float ratio = w / wp;
	float spread = sea.w * (ratio < 1.0 ? pow(ratio, 5.0) : pow(ratio, -2.5)) + 0.35;
	float c = abs(cos((theta - sea.z) * 0.5));
	float norm = (0.5 / sqrt(PI)) * sqrt(spread + 0.32);   // close to the exact gamma-function ratio
	return s * norm * pow(c, 2.0 * spread);
}

float power(vec2 k, float len) {
	float w = sqrt(G * len * (1.0 + pow(len / 370.0, 2.0)));
	float dw = (G + 3.0 * G * pow(len / 370.0, 2.0)) / (2.0 * w);
	float theta = atan(k.y, k.x);
	float e = energy(p.wind_sea, w, theta, 3.3) + energy(p.swell, w, theta, 5.0);
	return e * dw / len;
}

vec2 h0(ivec2 n, int layer) {
	vec4 c = p.cascade[layer];
	float dk = 2.0 * PI / c.x;
	vec2 k = vec2(n) * dk;
	float len = length(k);
	if (len < c.y || len >= c.z || len < 1e-5) return vec2(0.0);
	return gauss(n, layer) * 0.5 * sqrt(max(power(k, len), 0.0)) * dk;
}

void main() {
	ivec3 id = ivec3(gl_GlobalInvocationID);
	int size = imageSize(h0_image).x;
	ivec2 n = ivec2(id.x < size / 2 ? id.x : id.x - size, id.y < size / 2 ? id.y : id.y - size);
	vec2 a = h0(n, id.z);
	vec2 b = h0(-n, id.z);
	imageStore(h0_image, id, vec4(a, b.x, -b.y));
}
