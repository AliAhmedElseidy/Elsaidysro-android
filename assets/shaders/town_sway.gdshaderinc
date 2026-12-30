// p0010 Town life: vertex sway for the static grass / reeds / flowers / trees (scripts/town_life.gd).
// The static GLB keeps its mesh; only the vertex stage moves it. The motion copies the vSRO clip of the
// same model (TOWN_LIFE package GLBs, measured offline by skinning the clip): amplitude at the top of the
// swaying part, where the sway starts (y0), its height (h), how it grows with height (exp; 0 = the
// whole mesh drifts, e.g. floating water plants), the clip's main direction and its period.
// Everything below the fragment line reproduces the StandardMaterial3D the static had (glTF import +
// MatFix: albedo texture x colour, metallic 0, specular 0.5, roughness 0.9, anisotropic filter).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform vec3 uv1_scale = vec3(1.0);
uniform vec3 uv1_offset = vec3(0.0);
uniform float metallic_v = 0.0;
uniform float specular_v = 0.5;
uniform float roughness_v = 0.9;
uniform float alpha_scissor = 0.5;

uniform float sway_amp = 0.0;          // mesh-local units (SRO units; the static node scales them x0.15)
uniform float sway_y0 = 0.0;
uniform float sway_h = 1.0;
uniform float sway_exp = 2.0;
uniform vec2 sway_dir = vec2(1.0, 0.0);
uniform float sway_period = 10.0;      // seconds (the clip length)
uniform float sway_far = 110.0;        // world units: no sway beyond (fades out over the last quarter)

void vertex() {
	UV = UV * uv1_scale.xy + uv1_offset.xy;
	vec3 org = MODEL_MATRIX[3].xyz;
	float dcam = length(org - INV_VIEW_MATRIX[3].xyz);
	float fade = 1.0 - smoothstep(sway_far * 0.75, sway_far, dcam);
	if (fade > 0.0 && sway_amp > 0.0) {
		float k = clamp((VERTEX.y - sway_y0) / max(sway_h, 0.001), 0.0, 1.0);
		float w = sway_exp <= 0.0 ? 1.0 : pow(k, sway_exp);
		float t = TIME * (6.2831853 / max(sway_period, 0.1)) + dot(org.xz, vec2(0.0713, 0.1131));
		float s = sin(t) * 0.8 + sin(t * 2.37 + 1.3) * 0.2;
		VERTEX.xz += sway_dir * (sway_amp * w * s * fade);
	}
}

void fragment() {
	vec4 a = texture(albedo_tex, UV) * albedo_color;
	ALBEDO = a.rgb;
#ifdef TL_SCISSOR
	ALPHA = a.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
#endif
	METALLIC = metallic_v;
	SPECULAR = specular_v;
	ROUGHNESS = roughness_v;
}
