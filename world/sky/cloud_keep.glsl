#[compute]
#version 450
// Puts the points just drawn into the picture of the clouds, and carries the rest over from the last frame to where
// they are seen now: the camera has turned and the wind has moved them on. See cloud_view.gd.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image2D picture;
layout(set = 0, binding = 1) uniform sampler2D fresh;
layout(set = 0, binding = 2) uniform sampler2D last;
layout(std430, set = 0, binding = 3) restrict readonly buffer Params {
	vec4 right; vec4 up; vec4 back;
	vec4 was_right; vec4 was_up; vec4 was_back;      // was_back.w: 0 start, 1 keep, 2 add, 3 fill
	vec4 light_dir; vec4 cloud; vec4 drift;
	ivec4 size;
} p;

const float HEIGHT = 1300.0;       // where most of what is seen of a cloud hangs
const float GROUND = 6360000.0;

// A sharper look-up than the card's own, so that the clouds do not go soft while the camera turns.
vec4 crisp(vec2 uv) {
	vec2 size = vec2(p.size.xy);
	vec2 at = uv * size;
	vec2 mid = floor(at - 0.5) + 0.5;
	vec2 f = at - mid;
	vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f));
	vec2 w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
	vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f));
	vec2 w3 = f * f * (-0.5 + 0.5 * f);
	vec2 w12 = w1 + w2;
	vec2 t0 = (mid - 1.0) / size;
	vec2 t3 = (mid + 2.0) / size;
	vec2 t12 = (mid + w2 / w12) / size;
	vec4 sum = textureLod(last, vec2(t12.x, t0.y), 0.0) * w12.x * w0.y
		+ textureLod(last, vec2(t0.x, t12.y), 0.0) * w0.x * w12.y
		+ textureLod(last, t12, 0.0) * w12.x * w12.y
		+ textureLod(last, vec2(t3.x, t12.y), 0.0) * w3.x * w12.y
		+ textureLod(last, vec2(t12.x, t3.y), 0.0) * w12.x * w3.y;
	float all = w12.x * w0.y + w0.x * w12.y + w12.x * w12.y + w3.x * w12.y + w12.x * w3.y;
	sum /= all;
	// Never beyond what is there, or edges would ring.
	vec4 a = textureLod(last, mid / size, 0.0);
	vec4 b = textureLod(last, (mid + vec2(1.0, 0.0)) / size, 0.0);
	vec4 c = textureLod(last, (mid + vec2(0.0, 1.0)) / size, 0.0);
	vec4 d = textureLod(last, (mid + vec2(1.0, 1.0)) / size, 0.0);
	return clamp(sum, min(min(a, b), min(c, d)), max(max(a, b), max(c, d)));
}

void main() {
	ivec2 id = ivec2(gl_GlobalInvocationID.xy);
	if (any(greaterThanEqual(id, p.size.xy))) return;
	int what = int(p.was_back.w + 0.5);
	if (what == 3) {
		// A picture begun anew has every other point of every other row. The rest lie between them.
		ivec2 odd = id % 2;
		if (odd == ivec2(0)) return;
		ivec2 most = (p.size.xy - 1) / 2 * 2;
		ivec2 a = min(id - odd, most);
		ivec2 b = min(id + odd, most);
		imageStore(picture, id, 0.25 * (texelFetch(last, a, 0) + texelFetch(last, b, 0) + texelFetch(last, ivec2(a.x, b.y), 0) + texelFetch(last, ivec2(b.x, a.y), 0)));
		return;
	}
	if (id % 4 == p.size.zw) {
		imageStore(picture, id, texelFetch(fresh, id / 4, 0));
		return;
	}
	if (what != 1) return;
	vec2 q = (vec2(id) + 0.5) / vec2(p.size.xy) * 2.0 - 1.0;
	vec3 dir = normalize(p.right.xyz * q.x * p.right.w - p.up.xyz * q.y * p.up.w - p.back.xyz);
	{
		vec3 was = dir;
		if (dir.y > 0.0) {
			// How far off cloud is in this direction, over a round Earth.
			float b = GROUND * dir.y;
			float t = (2.0 * GROUND * HEIGHT) / (b + sqrt(b * b + 2.0 * GROUND * HEIGHT));
			was.xz += (p.drift.xy - p.drift.zw) / t;
		}
		float ahead = -dot(was, p.was_back.xyz);
		vec2 uv = vec2(dot(was, p.was_right.xyz) / p.was_right.w, -dot(was, p.was_up.xyz) / p.was_up.w) / max(ahead, 1e-6) * 0.5 + 0.5;
		if (ahead > 0.0 && all(greaterThan(uv, vec2(0.0))) && all(lessThan(uv, vec2(1.0)))) {
			// Held still, a point is kept exactly as it was.
			vec2 off = abs(uv * vec2(p.size.xy) - (vec2(id) + 0.5));
			imageStore(picture, id, max(off.x, off.y) < 0.002 ? texelFetch(last, id, 0) : crisp(uv));
			return;
		}
	}
	// Sky that was out of the picture: a soft look at the points just drawn, until its own turn comes.
	imageStore(picture, id, textureLod(fresh, (vec2(id - p.size.zw) / 4.0 + 0.5) / vec2(textureSize(fresh, 0)), 0.0));
}
