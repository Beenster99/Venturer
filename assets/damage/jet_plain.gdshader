shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix, shadows_disabled, diffuse_lambert_wrap, vertex_lighting, specular_disabled, ambient_light_disabled;
// For Low and Medium: lit at the corners by the lamps alone. Looking up the reflection probes for every scrap of water in the air cost more than the whole flood.
#include "res://assets/damage/jet.gdshaderinc"
