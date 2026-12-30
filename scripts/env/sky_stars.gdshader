// Port of sroStarsVertexShader / sroStarsFragmentShader: 1100 points, 11 twinkle batches,
// gl_PointSize 2, faded into the horizon haze band by elevation.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled, blend_mix;
#include "res://scripts/env/sky_common.gdshaderinc"

uniform float u_batch_alpha[11];
uniform float u_scale = 0.1;   // 0.95 * far / 5000

varying float v_alpha;

void vertex() {
	float elev = normalize(VERTEX).y;
	v_alpha = u_batch_alpha[int(UV.x + 0.5)] * smoothstep(-0.02, 0.20, elev);
	POINT_SIZE = 2.0;
	POSITION = sky_clip(PROJECTION_MATRIX, VIEW_MATRIX, VERTEX * u_scale);
}

void fragment() {
	ALBEDO = vec3(1.0);
	ALPHA = v_alpha;
}
