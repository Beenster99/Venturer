shader_type canvas_item;
// Gold wire lettering on a naval cap ribbon: fine upright stitches that catch the light.
uniform vec4 gold : source_color = vec4(0.80, 0.63, 0.30, 1.0);
varying vec2 at;
void vertex() { at = VERTEX; }
void fragment() {
	float a = texture(TEXTURE, UV).a * COLOR.a;
	float stitch = 0.5 + 0.5 * sin(at.x * 1.55 + at.y * 0.22);
	float sheen = 0.5 + 0.5 * sin(at.x * 0.012 - at.y * 0.05 + TIME * 0.35);
	vec3 c = gold.rgb * mix(0.74, 1.08, stitch);
	c += vec3(0.38, 0.32, 0.18) * pow(sheen, 6.0) * stitch;
	COLOR = vec4(c, a);
}
