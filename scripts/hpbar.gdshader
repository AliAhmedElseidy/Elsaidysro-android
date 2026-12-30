shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, fog_disabled;
instance uniform float frac = 1.0;
void vertex() {
	// camera-facing billboard
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	ALBEDO = UV.x < frac ? vec3(0.85, 0.12, 0.1) : vec3(0.12, 0.12, 0.12);
}
