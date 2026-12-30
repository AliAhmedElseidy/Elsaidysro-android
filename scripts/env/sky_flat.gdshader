// Port of sroSkyFlat (skyV8Layer): flat v8 colour, alpha 0.5, radius 0.955 * far. Off by default.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, cull_front, shadows_disabled, blend_mix;
#include "res://scripts/env/sky_common.gdshaderinc"

uniform vec4 u_color = vec4(0.0, 0.0, 0.0, 0.5);
uniform float u_scale = 0.1;
uniform bool u_linear_out = false;

void vertex() {
	POSITION = sky_clip(PROJECTION_MATRIX, VIEW_MATRIX, VERTEX * u_scale);
}

void fragment() {
	ALBEDO = u_linear_out ? sky_to_linear(u_color.rgb) : u_color.rgb;
	ALPHA = u_color.a;
}
