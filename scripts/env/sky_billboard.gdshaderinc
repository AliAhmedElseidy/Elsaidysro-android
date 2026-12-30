// Sun / moon: Babylon plane size 1, BILLBOARDMODE_ALL, StandardMaterial with disableLighting:
// colour = clamp(emissiveColor * emissiveTex.rgb), alpha = opacityTex.a (same texture).
#include "res://scripts/env/sky_common.gdshaderinc"

uniform sampler2D tex : filter_linear_mipmap, repeat_disable;
uniform vec3 u_center = vec3(0.0, 1000.0, 0.0);   // camera-relative, Godot frame
uniform float u_size = 1.0;
uniform vec3 u_color = vec3(1.0);                 // emissiveColor
uniform bool u_linear_out = false;
uniform float u_fade = 1.0;                       // p21x: sun horizon / occlusion fade (env/sun_occl.gd)

void vertex() {
	vec3 c = mat3(VIEW_MATRIX) * u_center;
	vec3 p = c + vec3(VERTEX.x * u_size, VERTEX.y * u_size, 0.0);
	POSITION = PROJECTION_MATRIX * vec4(p, 1.0);
	UV = vec2(VERTEX.x + 0.5, 0.5 - VERTEX.y);        // image upright, not mirrored
}

void fragment() {
	vec4 t = texture(tex, UV);
	vec3 col = clamp(u_color * t.rgb, 0.0, 1.0);
	ALBEDO = u_linear_out ? sky_to_linear(col) : col;
	ALPHA = t.a * u_fade;
}
