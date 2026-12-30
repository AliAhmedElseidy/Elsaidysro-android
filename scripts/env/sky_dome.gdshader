// Port of sroSkyDomeVertexShader / sroSkyDomeFragmentShader (bundle ~18,811,000).
// Mesh: sphere radius G0 = 5000 (native units), BACKSIDE, scaled to 0.96 * cameraFar.
// Gouraud like the web: colour + halo per VERTEX, interpolated.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, cull_front, shadows_disabled;
#include "res://scripts/env/sky_common.gdshaderinc"

uniform vec3 u_v9;              // v9  = horizon colour     (d.v[24..26])
uniform vec3 u_v2;              // v2  = zenith colour      (d.v[3..5])
uniform vec3 u_v5;              // v5  = sun glow colour    (d.v[12..14])
uniform float u_s2_half = 0.5;  // (1 - clamp(s2,-1,1)) / 2
uniform float u_glow_radius = 40000.0;          // (s1+1)/2 * 80000, native units
uniform vec3 u_sun_pos_native = vec3(0.0, 20000.0, 0.0);  // Babylon frame, sunPos * 20000
uniform vec3 u_fog_color;
uniform float u_scale = 0.1;    // 0.96 * far / 5000
uniform bool u_linear_out = false;

varying vec3 v_color;
varying float v_haze;

void vertex() {
	vec3 p = vec3(VERTEX.x, VERTEX.y, -VERTEX.z);   // Babylon local position
	float g = clamp((p.y / 5000.0) * u_s2_half, 0.0, 1.0);
	vec3 base = mix(u_v9, u_v2, g);
	float d = distance(p, u_sun_pos_native);
	float halo = clamp(1.0 - d / max(u_glow_radius, 1.0), 0.0, 1.0);
	v_color = mix(base, u_v5, halo);
	float elev = normalize(p).y;
	v_haze = 1.0 - smoothstep(-0.02, 0.20, elev);
	POSITION = sky_clip(PROJECTION_MATRIX, VIEW_MATRIX, VERTEX * u_scale);
}

void fragment() {
	vec3 c = mix(v_color, u_fog_color, v_haze);
	ALBEDO = u_linear_out ? sky_to_linear(c) : c;
}
