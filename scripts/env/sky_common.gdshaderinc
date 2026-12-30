// Shared helpers for the sky port (sky.gd). Everything here mirrors a Babylon mesh with
// infiniteDistance = true: the mesh follows the camera (rotation-only view matrix), so it is
// always centred on the eye, is never fogged (fog_disabled) and writes no depth.
// Colours are the web client's gamma-space values; u_linear_out re-linearises them for the
// Mobile/Forward renderers exactly like splat.gdshader (Compatibility outputs them as-is).

vec3 sky_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

// Camera-relative position (Godot frame) -> clip space, translation ignored (infiniteDistance).
vec4 sky_clip(mat4 proj, mat4 view, vec3 rel) {
	return proj * vec4(mat3(view) * rel, 1.0);
}
