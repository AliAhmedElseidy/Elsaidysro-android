// p22h PvP head marker (PVP_CAPE package s2, freebattle_<colour>_keep.efp): 3 camera-facing plates of 1.35 u at
// one point, drawn in ONE premultiplied pass:
//   1 shortsword_gray_02 additive x c1 (gray: alpha blend, untinted)   2 shortsword_gray_02 alpha blend x c2
//   3 shortsword_glow_02 additive x c3, alpha pulsing lo -> hi -> lo over 1.5 s (linear, looping)
// dst = dst*(1-a2) + L2*a2 + L1 + L3 (additive plates drawn after the alpha plate) == blend_premul_alpha.
// Position (owner): above the 2D name / guild lines - the node sits at the name anchor (entity.label_y()); the
// plate centre is raised by `text_frac` of the screen height (the nameplate text block, CPU-side from its px)
// plus half the plate, so it never covers the text at any zoom; the size stays 1.35 u.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, blend_premul_alpha, skip_vertex_transform, shadows_disabled;

uniform sampler2D t_sword : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D t_glow : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 c1 = vec3(1.0);
uniform vec3 c2 = vec3(1.0);
uniform vec3 c3 = vec3(1.0);
uniform float l1_alpha = 0.0;       // 1 = layer 1 is an alpha blend (gray), 0 = additive
uniform float glow_lo = 0.3137;
uniform float glow_hi = 1.0;
uniform float size = 1.35;
uniform float text_frac = 0.06;     // the name block's height / the screen height
uniform bool linear_out = false;

void vertex() {
	vec3 c = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float units_per_frac = 2.0 * max(0.1, -c.z) / abs(PROJECTION_MATRIX[1][1]);   // Vulkan: [1][1] < 0
	c.y += text_frac * units_per_frac + size * 0.5;
	VERTEX = c + vec3(VERTEX.x * size, VERTEX.y * size, 0.0);
}

vec3 to_lin(vec3 x) {
	return mix(x / 12.92, pow((x + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), x));
}

void fragment() {
	vec4 s = texture(t_sword, UV);
	vec4 g = texture(t_glow, UV);
	float ph = fract(TIME / 1.5);
	float ga = mix(glow_lo, glow_hi, 1.0 - abs(ph * 2.0 - 1.0));
	float a1 = s.a;
	float a2 = s.a;
	// stage colour TEXTURE MODULATE2X DIFFUSE (all 3), layer 3 alpha MODULATE2X as well (efp spec)
	vec3 l1 = min(s.rgb * c1 * 2.0, vec3(1.0)) * a1;
	vec3 l2 = min(s.rgb * c2 * 2.0, vec3(1.0));
	if (l1_alpha > 0.5) {               // gray: two alpha blends of the same untinted plate
		a2 = 1.0 - (1.0 - a1) * (1.0 - a1);
		l1 = vec3(0.0);
	}
	vec3 l3 = min(g.rgb * c3 * 2.0, vec3(1.0)) * min(1.0, g.a * ga * 2.0);
	vec3 rgb = l2 * a2 + l1 + l3;          // the additive plates after the alpha plate (the Viewer frames: silver swords)
	ALBEDO = linear_out ? to_lin(clamp(rgb, 0.0, 1.0)) : clamp(rgb, 0.0, 1.0);
	ALPHA = a2;
}
