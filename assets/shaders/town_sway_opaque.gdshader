shader_type spatial;
// p0010 Town life sway - opaque, single-sided surfaces (trunks, stems). See town_sway.gdshaderinc.
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
#include "res://assets/shaders/town_sway.gdshaderinc"
