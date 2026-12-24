shader_type sky;
render_mode use_half_res_pass;
#include "sky_core.gdshaderinc"

uniform sampler2D lut : filter_linear, repeat_enable, hint_default_black;
uniform sampler2D pano : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform sampler3D shape_tex : filter_linear_mipmap, repeat_enable;
// One small float image instead of plain uniforms: changing a uniform would redraw the engine's own reflection map.
uniform sampler2D live : filter_nearest, repeat_disable, hint_default_black;
uniform sampler2D stars : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
// The low clouds as the camera sees them, kept from frame to frame by CloudView. Its camera is in live, 13 to 15.
uniform sampler2D clouds : filter_linear, repeat_disable, hint_default_black;

vec4 v(int i) { return texelFetch(live, ivec2(i, 0), 0); }

float hash12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Stars as true points: always a little over a pixel across, whatever the magnification, so that none blinks
// as it slides from one pixel to the next.
vec3 star_points(vec3 d, float pixel, float time) {
	vec3 a = abs(d);
	float face = a.x > a.y && a.x > a.z ? (d.x > 0.0 ? 0.0 : 1.0) : (a.y > a.z ? (d.y > 0.0 ? 2.0 : 3.0) : (d.z > 0.0 ? 4.0 : 5.0));
	vec2 q = face < 2.0 ? d.yz / a.x : (face < 4.0 ? d.xz / a.y : d.xy / a.z);
	float scale = 1.0 + dot(q, q);
	vec3 sum = vec3(0.0);
	for (int layer = 0; layer < 2; layer++) {
		float n = layer == 0 ? 16.0 : 64.0;
		vec2 g = q * n;
		vec2 cell = floor(g);
		vec2 key = cell + face * 71.0 + float(layer) * 313.0;
		float pick = hash12(key + 5.1);
		if (pick > (layer == 0 ? 0.5 : 0.34)) continue;
		vec2 at = cell + 0.15 + 0.7 * vec2(hash12(key), hash12(key.yx + 17.7));
		float dist = length(g - at) / n / sqrt(scale);
		float bright = 0.62 * (layer == 0 ? 1.2 + 9.0 * pow(hash12(key + 31.3), 5.0) : 0.12 + 0.9 * pow(hash12(key + 31.3), 4.0));
		float hue = hash12(key + 57.0);
		vec3 tint = mix(vec3(1.0, 0.82, 0.65), vec3(0.75, 0.86, 1.0), smoothstep(0.15, 0.6, hue));
		float twinkle = 0.75 + 0.25 * sin(time * (6.0 + hue * 7.0) + hue * 80.0);
		sum += tint * bright * twinkle * exp(-dist * dist / (pixel * pixel));
	}
	return sum;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	if (AT_CUBEMAP_PASS) {
		COLOR = textureLod(pano, pano_uv(dir), 2.0).rgb;
	} else {
		vec4 sun = v(0);
		vec4 light_dir = v(1);
		vec4 cloud = v(6);
		vec3 up = vec3(dir.x, max(dir.y, 0.0), dir.z);
		if (AT_HALF_RES_PASS) {
			float jitter = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
			vec4 c = high_cloud(shape_tex, up, light_dir.xyz, v(2).rgb, v(3).rgb, v(7).xy, cloud.x);
			COLOR = c.rgb + aurora(shape_tex, up, v(7).z, v(7).w, jitter) * c.a;
			ALPHA = c.a;
		} else {
			vec3 base = textureLod(lut, sky_lut_uv(up, sun.xyz), 0.0).rgb * sun.w;
			vec4 night = v(5);
			vec4 haze = v(8);
			base += night.rgb * (0.5 + 0.5 * exp(-up.y * 3.0));
			// Stars, dimmed low down and by daylight.
			vec4 star = v(9);
			if (star.x > 0.001) {
				vec3 s = dir;
				float ca = cos(star.y); float sa = sin(star.y);
				s = vec3(s.x, s.y * 0.8 - s.z * 0.6, s.y * 0.6 + s.z * 0.8);
				s.xz = mat2(vec2(ca, sa), vec2(-sa, ca)) * s.xz;
				vec2 uv = vec2(atan(s.z, s.x) / (2.0 * PI), acos(clamp(s.y, -1.0, 1.0)) / PI);
				vec2 g1 = dFdx(uv); vec2 g2 = dFdy(uv);
				g1.x -= round(g1.x); g2.x -= round(g2.x);
				float pixel = max(max(length(dFdx(dir)), length(dFdy(dir))) * 0.8, 0.00025);
				vec3 st = textureGrad(stars, uv, g1 * 200.0, g2 * 200.0).rgb + star_points(s, pixel, star.z);
				base += st * star.x * smoothstep(0.0, 0.35, up.y);
			}
			vec4 c = HALF_RES_COLOR;
			vec3 right = v(13).xyz; vec3 over = v(14).xyz; vec3 back = v(15).xyz;
			float ahead = -dot(up, back);
			if (ahead > 0.0) {
				vec2 at = vec2(dot(up, right) / v(13).w, -dot(up, over) / v(14).w) / ahead;
				vec4 low = textureLod(clouds, clamp(at * 0.5 + 0.5, 0.0, 1.0), 0.0);
				c = vec4(v(2).rgb * low.r + v(3).rgb * low.g + v(4).rgb * low.b + c.rgb * low.a, c.a * low.a);
			}
			// Sun and moon discs.
			vec3 disc = v(10).rgb * smoothstep(0.0049, 0.0044, length(cross(dir, sun.xyz))) * step(0.0, dot(dir, sun.xyz)) * 1.0;
			disc += v(10).rgb * 0.0016 * pow(max(dot(dir, sun.xyz), 0.0), 900.0);
			vec4 moon = v(11);
			float dm = dot(dir, moon.xyz);
			if (dm > 0.9999) {
				vec3 mx = normalize(cross(vec3(0.0, 1.0, 0.0), moon.xyz));
				vec3 my = cross(moon.xyz, mx);
				vec2 q = vec2(dot(dir, mx), dot(dir, my)) / 0.0068;
				float rr = dot(q, q);
				if (rr < 1.0) {
					vec3 n = vec3(q, sqrt(1.0 - rr));
					float ph = v(12).x;
					// Her bright side is turned to the sun, wherever that is.
					vec3 to_sun = normalize(sun.xyz - moon.xyz * dot(sun.xyz, moon.xyz) + vec3(1e-5));
					float lit = smoothstep(-0.02, 0.12, dot(n, vec3(vec2(dot(to_sun, mx), dot(to_sun, my)) * sin(ph), cos(ph))));
					float seas = 0.72 + 0.28 * smoothstep(0.35, 0.6, textureLod(shape_tex, vec3(q * 0.35 + 0.2, 0.7), 0.0).r);
					disc += v(12).yzw * lit * seas * smoothstep(1.0, 0.94, rr);
				}
			}
			base += disc * step(0.0, dir.y + 0.03);
			// Low cloud is seen through a great depth of haze.
			float far = max(exp(-max(up.y, 0.0) * 26.0), 1.0 - smoothstep(0.008, 0.075, up.y));
			c.rgb = mix(c.rgb, base * (1.0 - c.a), far * 0.92);
			vec3 col = base * c.a + c.rgb;
			col = mix(col, haze.rgb, clamp(night.w * exp(-up.y * haze.w), 0.0, 1.0));
			COLOR = col;
		}
	}
}
