// Port of sroCloudsVertexShader / sroCloudsFragmentShader (bundle ~18,807,000).
// Mesh: disc radius 5000 in the horizontal plane (Babylon CreateDisc rotated x = PI/2), scaled to
// 0.9 * far and lifted 0.32 * 0.9 * far above the eye. Double sided, alpha blended.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled, blend_mix;
#include "res://scripts/env/sky_common.gdshaderinc"

uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 u_tint = vec3(1.0);    // v5 (d.v[12..14])
uniform float u_alpha = 0.5;        // cloudAlpha
uniform float u_phase = 0.0;        // elapsedSec % 500 / 500
uniform float u_scale = 0.1;        // 0.9 * far / 5000
uniform float u_height = 0.0;       // 0.32 * 0.9 * far
uniform bool u_linear_out = false;

varying vec2 v_local;

void vertex() {
	v_local = vec2(VERTEX.x, -VERTEX.z) / 5000.0;   // disc-local xy (Babylon), -1..1
	POSITION = sky_clip(PROJECTION_MATRIX, VIEW_MATRIX, VERTEX * u_scale + vec3(0.0, u_height, 0.0));
}

void fragment() {
	vec2 uv = v_local * 2.0 + vec2(u_phase, u_phase * 0.35);
	vec4 tex = texture(cloud_tex, vec2(uv.x, 1.0 - uv.y));   // Babylon invertY
	float rim = 1.0 - smoothstep(0.75, 1.0, length(v_local));
	vec3 c = tex.rgb * u_tint;
	ALBEDO = u_linear_out ? sky_to_linear(c) : c;
	ALPHA = tex.a * u_alpha * rim;
}
