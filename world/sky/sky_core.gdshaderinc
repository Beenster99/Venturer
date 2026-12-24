// Shared by the visible sky (Godot shader) and the panorama the sea reflects (compute shader).
// Only functions that are valid in both languages.

const float SKY_PI = 3.14159265359;
const float R_GROUND = 6360000.0;
const float R_TOP = 6460000.0;
const vec3 BETA_R = vec3(5.802e-6, 13.558e-6, 33.1e-6);
const float BETA_M = 3.996e-6;
const vec3 BETA_O = vec3(0.650e-6, 1.881e-6, 0.085e-6);

float ray_sphere_far(float r, float mu, float radius) {
	float d = r * r * (mu * mu - 1.0) + radius * radius;
	return d < 0.0 ? -1.0 : -r * mu + sqrt(d);
}

vec3 air_density(float h, float haze) {
	return vec3(exp(-h / 8000.0), exp(-h / 1200.0) * haze, max(0.0, 1.0 - abs(h - 25000.0) / 15000.0));
}

vec3 optical_depth(float r, float mu, float haze) {
	float len = ray_sphere_far(r, mu, R_TOP);
	vec3 sum = vec3(0.0);
	float last = 0.0;
	for (int i = 1; i <= 12; i++) {
		float f = float(i) / 12.0;
		float t = len * f * f;
		float m = 0.5 * (t + last);
		float h = sqrt(r * r + m * m + 2.0 * r * m * mu) - R_GROUND;
		sum += air_density(max(h, 0.0), haze) * (t - last);
		last = t;
	}
	return sum;
}

vec3 transmittance(vec3 depth) {
	return exp(-(BETA_R * depth.x + vec3(BETA_M * 1.11) * depth.y + BETA_O * depth.z));
}

// Sunlight scattered towards an observer near sea level. sun = unit vector.
vec3 atmosphere(vec3 dir, vec3 sun, float haze) {
	float r0 = R_GROUND + 20.0;
	float mu = max(dir.y, 0.0005);
	float len = ray_sphere_far(r0, mu, R_TOP);
	float cos_s = dot(dir, sun);
	float ph_r = 3.0 / (16.0 * SKY_PI) * (1.0 + cos_s * cos_s);
	float g = 0.78;
	float ph_m = 3.0 / (8.0 * SKY_PI) * ((1.0 - g * g) * (1.0 + cos_s * cos_s)) / ((2.0 + g * g) * pow(1.0 + g * g - 2.0 * g * cos_s, 1.5));
	vec3 depth = vec3(0.0);
	vec3 sum = vec3(0.0);
	float last = 0.0;
	for (int i = 1; i <= 28; i++) {
		float f = float(i) / 28.0;
		float t = len * f * f;
		float dt = t - last;
		float m = last + dt * 0.5;
		last = t;
		vec3 p = vec3(0.0, r0, 0.0) + dir * m;
		float r = length(p);
		float h = r - R_GROUND;
		vec3 dens = air_density(h, haze);
		vec3 here = depth + dens * dt * 0.5;
		depth += dens * dt;
		float mu_s = dot(p, sun) / r;
		// Soft edge to the Earth's shadow.
		float horizon = -sqrt(max(1.0 - (R_GROUND / r) * (R_GROUND / r), 0.0));
		float lit = smoothstep(horizon - 0.01, horizon + 0.01, mu_s);
		vec3 view_t = transmittance(here);
		vec3 sun_t = lit > 0.0 ? transmittance(optical_depth(r, max(mu_s, horizon + 0.0005), haze)) * lit : vec3(0.0);
		vec3 scat = BETA_R * dens.x;
		vec3 mie = vec3(BETA_M * dens.y);
		// Light that has bounced more than once, spread evenly.
		float up = clamp(mu_s * 2.2 + 0.32, 0.0, 1.0);
		vec3 multi = (scat + mie) * vec3(0.028, 0.034, 0.040) * up * up * 1.9;
		sum += view_t * ((scat * ph_r + mie * ph_m) * sun_t + multi) * dt;
	}
	return sum * 20.0;
}

// The lookup squeezes most of its rows close to the horizon.
vec2 sky_lut_uv(vec3 dir, vec3 sun) {
	float az = atan(dir.z, dir.x) - atan(sun.z, sun.x);
	float el = asin(clamp(dir.y, -1.0, 1.0));
	return vec2(fract(az / (2.0 * SKY_PI)), sqrt(clamp(el / (0.5 * SKY_PI), 0.0, 1.0)) * 0.992 + 0.004);
}

vec2 pano_uv(vec3 dir) {
	float el = asin(clamp(dir.y, -1.0, 1.0)) / (0.5 * SKY_PI);
	return vec2(fract(atan(dir.z, dir.x) / (2.0 * SKY_PI)), 0.5 + 0.5 * sign(el) * sqrt(abs(el)));
}

vec3 pano_dir(vec2 uv) {
	float s = uv.y * 2.0 - 1.0;
	float el = sign(s) * s * s * 0.5 * SKY_PI;
	float az = uv.x * 2.0 * SKY_PI;
	return vec3(cos(az) * cos(el), sin(el), sin(az) * cos(el));
}

float remap01(float v, float lo, float hi) { return clamp((v - lo) / (hi - lo), 0.0, 1.0); }

const float CLOUD_BASE = 900.0;

// cover 0..1, kind 0 = flat grey layer, 1 = heaped fair-weather cloud
float cloud_density(sampler3D shape, sampler3D detail, vec3 p, float cover, float kind, float top, float lod, bool rough, int sizes) {
	float wide = textureLod(shape, vec3(p.xz / 34000.0, 0.31), 0.0).r;
	float middle = textureLod(shape, vec3(p.zx / 12700.0, 0.77), 0.0).r;
	// Gatherings and gaps at two sizes, and bases that are not all at one height.
	float base = CLOUD_BASE + (middle - 0.5) * 180.0 * kind;
	float h = clamp((p.y - base) / (top * (0.80 + 0.4 * middle) - base), 0.0, 1.0);
	if (h <= 0.0 || h >= 1.0) return 0.0;      // under its foot or over its head: nothing more to look up
	float local = clamp(cover + ((wide - 0.5) * 0.75 + (middle - 0.5) * 0.65 * kind) * (1.0 - abs(cover * 2.0 - 1.0) * 0.6) * (1.0 - 0.8 * smoothstep(0.75, 0.95, cover)), 0.0, 1.0);
	// Layer cloud and heaped cloud each keep their own pattern and are blended. One pattern of changing size would race across the sky.
	vec3 slant = vec3(0.0, 0.0, p.x / 41000.0);
	float s = kind < 0.999 ? textureLod(shape, vec3(p.xz / 7800.0, p.y / 2600.0) + slant, lod).r : 0.0;
	if (kind > 0.001) {
		float heap = textureLod(shape, vec3(p.xz / 5200.0, p.y / 6500.0) + slant, lod).r;
		s = 0.5 + (mix(s, heap, kind) - 0.5) / sqrt(kind * kind + (1.0 - kind) * (1.0 - kind));
	}
	// A sky that is meant to be closed has no holes in it.
	s = max(s, 0.62 * smoothstep(0.78, 0.96, cover));
	float profile_heap = 1.0 - smoothstep(0.25, 1.0, h);      // its flat foot is cut at the end
	float profile_flat = smoothstep(0.0, 0.25, h) * (1.0 - smoothstep(0.55, 1.0, h));
	float profile = mix(profile_flat, profile_heap, kind);
	float d = remap01(s * (0.55 + 0.45 * profile), min(1.0 - local * mix(0.86, 0.84, kind) + 0.24 * h * h * kind, 0.98), 1.0) * profile;
	// The rough answer only says whether there might be cloud here.
	if (d <= 0.0 || rough) return d;
	// Heaps on heaps: three sizes of knuckle, the smallest only where it can be told apart.
	float e = textureLod(detail, p / vec3(1700.0, 1450.0, 1700.0), lod).r * 0.55;
	e += sizes > 1 && lod < 2.6 ? textureLod(detail, p / vec3(530.0, 470.0, 530.0) + 0.37, lod).r * 0.30 : 0.15;
	e += sizes > 2 && lod < 1.0 ? textureLod(detail, p / vec3(170.0, 150.0, 170.0) + 0.71, lod).r * 0.15 : 0.075;
	e = mix(mix(1.0 - e, e, clamp(h * 5.0, 0.0, 1.0)), e, smoothstep(0.3, 0.7, kind));
	// Eat into the edges and leave the thick middle alone.
	d = remap01(d, (1.0 - e) * mix(0.62, 0.72, kind) * (1.0 - local * 0.35), 1.0);
	// Heaped cloud is hollowed between its knuckles right through.
	float knuckles = mix(1.0, smoothstep(0.26, 0.50, e), kind);
	return knuckles * smoothstep(0.0, mix(0.42, 0.30, kind), d) * mix(1.0, smoothstep(0.0, 0.10, h - (1.0 - e) * 0.20), kind) * mix(0.55 + 0.45 * h, 1.0, 1.0 - kind);
}

float hg(float c, float g) { return (1.0 - g * g) / (4.0 * SKY_PI * pow(1.0 + g * g - 2.0 * g * c, 1.5)); }

vec3 cloud_point(vec3 dir, float t, vec2 drift) {
	vec3 q = dir * t;
	return vec3(q.x + drift.x, length(q + vec3(0.0, R_GROUND, 0.0)) - R_GROUND, q.z + drift.y);
}

// Thin ice cloud far above the rest, combed out by the wind up there. rgb = light, a = how much sky shows through.
vec4 high_cloud(sampler3D shape, vec3 dir, vec3 light_dir, vec3 light_col, vec3 amb, vec2 drift, float cover) {
	if (dir.y < 0.01) return vec4(0.0, 0.0, 0.0, 1.0);
	float t = ray_sphere_far(R_GROUND, dir.y, R_GROUND + 8200.0);
	vec2 p = dir.xz * t + drift * 0.4;
	vec2 q = vec2(p.x * 0.92 + p.y * 0.39, p.y * 0.92 - p.x * 0.39);
	float bend = textureLod(shape, vec3(q / 150000.0, 0.13), 0.0).r;
	q.y += (bend - 0.5) * 6000.0;
	float lod = clamp(log2(t / 30000.0), 0.0, 3.0);
	float veil = textureLod(shape, vec3(q / vec2(90000.0, 47000.0), 0.55), 0.0).r;
	float comb = textureLod(shape, vec3(q / vec2(37000.0, 5200.0), 0.25), lod).r * 0.6
		+ textureLod(shape, vec3(q / vec2(15000.0, 1700.0), 0.85), lod + 0.5).r * 0.4;
	float d = smoothstep(0.42, 0.95, comb * 0.75 + veil * 0.55 - 0.12) * smoothstep(0.30, 0.62, veil + cover * 0.15);
	d *= 0.55 * smoothstep(0.01, 0.12, dir.y);
	float c = dot(dir, light_dir);
	vec3 lit = light_col * (hg(c, 0.6) * 0.9 + 0.10) + amb * 0.9;
	return vec4(lit * d, 1.0 - d);
}

// Northern lights: curtains hanging between 100 and 250 km up, folded by slow noise and combed into rays.
vec3 aurora(sampler3D shape, vec3 dir, float strength, float time, float jitter) {
	if (strength <= 0.0 || dir.y < 0.03) return vec3(0.0);
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 22; i++) {
		float k = (float(i) + jitter) / 22.0;
		float h = 100.0 + k * 150.0;
		vec2 p = dir.xz * h / (dir.y + 0.10);
		float fold = textureLod(shape, vec3(p / 1300.0, time * 0.0012), 1.0).r;
		float sheet = textureLod(shape, vec3(p.x / 2600.0 + fold * 0.35, p.y / 900.0 + 0.2, 0.4 + time * 0.0007), 1.0).r;
		float edge = sheet - 0.52;
		// Sharp on one side, trailing off on the other, with a second fainter fold behind.
		float curtain = exp(-max(edge, 0.0) * 75.0) * exp(-max(-edge, 0.0) * 16.0) + 0.35 * exp(-abs(sheet - 0.60) * 60.0);
		float rays = 0.15 + 1.7 * smoothstep(0.35, 0.7, textureLod(shape, vec3(p / 150.0, 0.7 + time * 0.004), 0.0).r);
		float up = k;
		vec3 tint = mix(vec3(0.16, 1.0, 0.42), vec3(0.42, 0.20, 0.75), smoothstep(0.25, 0.9, up)) * exp(-up * 2.6) * smoothstep(0.0, 0.08, up + 0.02);
		sum += tint * curtain * rays;
	}
	float place = smoothstep(-0.5, 0.5, -dir.z) * smoothstep(0.03, 0.16, dir.y);
	return sum * strength * place * 0.0013;
}

// The heaped and layered clouds, before any light is put on them: how much they take of the sun's light, of the light
// from above and of the light from below, and how much sky shows through.
vec4 march_low_clouds(sampler3D shape, sampler3D detail, vec3 dir, vec3 light_dir,
		vec2 drift, float cover, float kind, float top, int steps, float jitter) {
	const vec4 nothing = vec4(0.0, 0.0, 0.0, 1.0);
	if (cover < 0.01 || dir.y < 0.012) return nothing;
	float r0 = R_GROUND;
	float t0 = ray_sphere_far(r0, dir.y, R_GROUND + CLOUD_BASE - 95.0);      // the lowest foot of any cloud
	float t1 = ray_sphere_far(r0, dir.y, R_GROUND + top);
	if (t0 > 60000.0) return nothing;
	t1 = min(t1, t0 + 14000.0);
	float dt = (t1 - t0) / float(steps) * 0.7;
	float c = dot(dir, light_dir);
	// Fewer steps draw plainer cloud: one or two sizes of knuckle instead of three, and shorter work for the shadows.
	int sizes = steps < 14 ? 1 : (steps < 30 ? 2 : 3);
	int sun_steps = steps < 14 ? 2 : (steps < 30 ? 3 : 6);
	float stretch = steps < 14 ? 6.0 : (steps < 30 ? 4.0 : 1.9);
	float phase = min(mix(hg(c, 0.68), hg(c, -0.18), 0.45), 0.24) + 0.02;
	float trans = 1.0;
	vec3 sum = vec3(0.0);
	// Long cheap strides through clear air, short full ones wherever there might be cloud.
	float stride = dt * 0.6;
	float t = t0 + stride * jitter;
	float fine = dt * 0.5;
	bool near_cloud = false;
	bool inside = false;
	int clear = 0;
	for (int i = 0; i < steps * 4; i++) {
		if (t > t1) break;
		vec3 p = cloud_point(dir, t, drift);
		float lod = clamp(log2(t / 24000.0), 0.0, 2.0);
		if (!near_cloud) {
			if (cloud_density(shape, detail, p, cover, kind, top, lod, true, sizes) > 0.0) {
				near_cloud = true;
				clear = 0;
				// Find where it begins, so neighbouring pixels start from the same place.
				float a = max(t - stride, t0);
				float b = t;
				for (int j = 0; j < 4; j++) {
					float mid = 0.5 * (a + b);
					if (cloud_density(shape, detail, cloud_point(dir, mid, drift), cover, kind, top, lod, true, sizes) > 0.0) b = mid;
					else a = mid;
				}
				t = b;
			} else {
				t += stride;
			}
			continue;
		}
		float d = cloud_density(shape, detail, p, cover, kind, top, lod, false, sizes);
		if (d > 0.004) {
			if (!inside) {
				// Close in on the cloud's face, so its outline is crisp instead of dithered.
				inside = true;
				float near = max(t - fine, t0);
				float far = t;
				for (int j = 0; j < 4; j++) {
					float mid = 0.5 * (near + far);
					if (cloud_density(shape, detail, cloud_point(dir, mid, drift), cover, kind, top, lod, false, sizes) > 0.004) far = mid;
					else near = mid;
				}
				t = far + fine * 0.35;
				p = cloud_point(dir, t, drift);
				d = max(cloud_density(shape, detail, p, cover, kind, top, lod, false, sizes), d * 0.5);
			}
			clear = 0;
			float sigma = d * mix(0.030, 0.045, kind);
			float to_sun = 0.0;
			float ls = 30.0;
			vec3 lp = p;
			// Close by the fine detail counts; further into the cloud its rough shape is enough, at half the price.
			for (int j = 0; j < sun_steps; j++) {
				lp += light_dir * ls;
				float ld = cloud_density(shape, detail, lp, cover, kind, top, lod + float(j), j > 1 || sizes < 2, sizes);
				if (j > 1 || sizes < 2) ld = smoothstep(0.02, 0.85, ld) * (j > 3 ? 0.6 : 1.0);
				to_sun += ld * ls * 0.030;
				ls *= stretch;
			}
			// Three softer copies of the same light stand in for light bouncing inside the cloud.
			float powder = 1.0 - 0.75 * exp(-(d * 2.0 + to_sun * 1.6));
			float lit = (exp(-to_sun) * phase * powder + 0.42 * exp(-to_sun * 0.30) * 0.10 + 0.34 * exp(-to_sun * 0.07) * 0.055) * mix(4.2, 3.6, kind);
			float h = clamp((p.y - CLOUD_BASE) / (top - CLOUD_BASE), 0.0, 1.0);
			float up = 0.25 + 0.75 * h;
			float amb = mix(0.55 + 0.45 * h, 0.42 + 0.58 * h, kind);
			float step_t = exp(-sigma * fine);
			sum += trans * (1.0 - step_t) * vec3(lit, amb * up, amb * (1.0 - up));
			trans *= step_t;
			if (trans < 0.01) { trans = 0.0; break; }
		} else {
			inside = false;
			clear++;
			if (clear > 4) near_cloud = false;
		}
		t += fine;
	}
	return vec4(sum, trans);
}

// rgb = light from the cloud, a = how much sky shows through
vec4 march_clouds(sampler3D shape, sampler3D detail, vec3 dir, vec3 light_dir, vec3 light_col, vec3 amb_top, vec3 amb_low,
		vec2 drift, float cover, float kind, float top, int steps, float jitter) {
	vec4 high = high_cloud(shape, dir, light_dir, light_col, amb_top, drift, cover);
	vec4 low = march_low_clouds(shape, detail, dir, light_dir, drift, cover, kind, top, steps, jitter);
	return vec4(light_col * low.r + amb_top * low.g + amb_low * low.b + high.rgb * low.a, low.a * high.a);
}
