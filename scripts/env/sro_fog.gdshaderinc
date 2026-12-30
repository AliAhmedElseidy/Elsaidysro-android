// The web client's ONE fog metric (retail D3D table fog), used by sroSplat, sroWater and - via the
// global SroFog material plugin (bundle ~18,799,238) - every PBR/Standard material:
//     color.rgb = mix(fogColor, color.rgb, clamp((fogEnd - eyeZ) / (fogEnd - fogStart), 0, 1))
// eyeZ = view-space depth (Babylon vFogDistance.z), NOT radial distance; linear, no curve, no
// density, no gamma. In a Godot fragment() eyeZ = -VERTEX.z. Use with render_mode fog_disabled.
float sro_fog_factor(float eye_z, vec2 fog_range) {
	return clamp((fog_range.y - eye_z) / (fog_range.y - fog_range.x), 0.0, 1.0);
}
vec3 sro_apply_fog(vec3 color, vec3 fog_color, float eye_z, vec2 fog_range) {
	return mix(fog_color, color, sro_fog_factor(eye_z, fog_range));
}
