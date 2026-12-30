shader_type spatial;
// p0010 Town life sway - alpha-scissor, double-sided surfaces (glTF alphaMode MASK + doubleSided:
// grass, reeds, leaves). See town_sway.gdshaderinc.
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
#define TL_SCISSOR
#include "res://assets/shaders/town_sway.gdshaderinc"
