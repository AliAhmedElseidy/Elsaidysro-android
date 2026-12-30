// skySun: lens2.png, emissiveColor = v1, alphaMode ALPHA_ADD (src*alpha + dst).
shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled, blend_add;
#include "res://scripts/env/sky_billboard.gdshaderinc"
