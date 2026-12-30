// Port of the web client's sroWater shader (bundle @18816129): 30-frame flipbook (water101..130,
// 100 ms per frame), tiled every 24 u in world xz, tint = env waterTint, alpha 0.55, linear eye-Z
// fog; gamma-space maths like the web (see splat.gdshader for u_linear_out).
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, blend_mix;

uniform sampler2D water_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float u_tile = 24.0;
uniform float u_alpha = 0.55;
uniform vec3 u_tint = vec3(1.0);
uniform vec3 u_fog_color = vec3(0.6, 0.8, 0.8);
uniform vec2 u_fog_range = vec2(100.0, 180.0);
uniform bool u_linear_out = false;

varying vec2 v_uv;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_uv = vec2(wp.x, -wp.z) / u_tile;          // Babylon wp.xz
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void fragment() {
	vec3 lit = texture(water_tex, v_uv).rgb * u_tint;
	float eye_z = -VERTEX.z;
	float f = clamp((u_fog_range.y - eye_z) / (u_fog_range.y - u_fog_range.x), 0.0, 1.0);
	vec3 c = clamp(mix(u_fog_color, lit, f), 0.0, 1.0);
	ALBEDO = u_linear_out ? to_linear(c) : c;
	ALPHA = u_alpha;
}
