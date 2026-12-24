shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, ambient_light_disabled;
#include "res://world/ocean/sea.gdshaderinc"
// A burning tracer: a hot core with a faint glow, turned to the eye about its own line of flight. Never thinner than a hundredth of the picture, glow and all, whatever the screen.
uniform float bright = 10.0;
varying float dim;
varying float flame;                   // the wink at the muzzle, marked by no alpha in its colour
varying float ahead;                   // 0 at the back, 1 at the head
varying vec3 wpos;
void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	vec3 along = MODEL_MATRIX[2].xyz;       // as long as the streak
	vec3 eye = CAMERA_POSITION_WORLD - mid;
	vec3 side = normalize(cross(along, eye) + vec3(1e-6));
	float high = length(eye) * 2.0 / abs(PROJECTION_MATRIX[1][1]);       // the height of the picture out there
	float wide = length(MODEL_MATRIX[0].xyz);
	float want = max(wide, high * 0.010);
	dim = clamp(wide * 3.0 / want, 0.65, 1.0);
	// Seen from behind it is still a spark, as long as it is wide.
	vec3 rise = normalize(cross(eye, side));
	rise *= dot(rise, along) < 0.0 ? -want : want;
	flame = 1.0 - COLOR.a;
	ahead = VERTEX.y + 0.5;
	rise *= 1.0 - flame * 0.4;
	wpos = mid + side * VERTEX.x * want + (along + rise) * VERTEX.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wpos, 1.0);
}
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float there = (exp(-x * x * 5.0) - 0.007) * smoothstep(0.0, 0.7, UV.y) * smoothstep(0.0, 0.06, 1.0 - UV.y);
	// Red at the rim: over a white cloud that is what is seen, by night the heart is.
	vec3 hot = mix(vec3(1.0, 0.16, 0.03) * 0.45, vec3(1.0, 0.50, 0.20), exp(-x * x * 14.0));
	if (flame > 0.5) {
		// A soft tongue, fullest just ahead of the muzzle, with no edge anywhere.
		vec2 q = vec2(x * mix(1.0, 1.5, ahead), (ahead - 0.38) / (ahead < 0.38 ? 0.38 : 0.62));
		float d = clamp(1.0 - dot(q, q), 0.0, 1.0);
		hot = mix(vec3(1.0, 0.30, 0.07), vec3(1.0, 0.66, 0.34), d * d);
		there = d * d;
	}
	ALBEDO = hot * COLOR.rgb * bright;
	ALPHA = clamp(there * 1.4, 0.0, 1.0) * dim * air_clear(length(wpos - CAMERA_POSITION_WORLD));
}
