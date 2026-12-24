shader_type spatial;
render_mode cull_disabled, depth_draw_always, specular_schlick_ggx, diffuse_burley, ambient_light_disabled;
// For Low and Medium: the walk through the picture is mirror enough. Asking the reflection probes as well cost more than all the rest.
#include "res://assets/damage/water.gdshaderinc"
