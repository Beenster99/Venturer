shader_type sky;
render_mode use_half_res_pass;
#include "sky_core.gdshaderinc"

uniform sampler2D lut : filter_linear, repeat_enable, hint_default_black;
uniform sampler2D pano : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform sampler3D shape_tex : filter_linear_mipmap, repeat_enable;
uniform sampler3D detail_tex : filter_linear_mipmap, repeat_enable;
// One small float image instead of plain uniforms: changing a uniform would redraw the engine's own reflection map.
uniform sampler2D live : filter_nearest, repeat_disable, hint_default_black;
uniform sampler2D stars : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform int cloud_steps = 40;

vec4 v(int i) { return texelFetch(live, ivec2(i, 0), 0); }

float hash12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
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
			vec4 c = march_clouds(shape_tex, detail_tex, up, light_dir.xyz, v(2).rgb, v(3).rgb, v(4).rgb,
				v(7).xy, cloud.x, cloud.y, cloud.z, cloud_steps, jitter);
			COLOR = c.rgb;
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
				vec3 st = textureGrad(stars, uv, g1, g2).rgb;
				float twinkle = 0.8 + 0.2 * sin(star.z * 9.0 + hash12(floor(uv * vec2(4096.0, 2048.0))) * 80.0);
				base += st * star.x * twinkle * smoothstep(0.0, 0.35, up.y);
			}
			vec4 c = HALF_RES_COLOR;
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
					float lit = smoothstep(-0.02, 0.12, dot(n, vec3(sin(ph), 0.0, -cos(ph))));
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
