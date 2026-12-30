// Port of the web client's sroSplatFragmentShader (bundle L30805, mode "v6ndl").
// All math is done in the Babylon/server frame (x, z) = (world.x, -world.z) and in gamma
// space like the web client (raw texel bytes, no sRGB decode), converted to linear only at the
// end because Godot's output stage re-encodes to sRGB.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_opaque;

uniform sampler2D splat_meta : filter_nearest, repeat_disable;
uniform sampler2DArray tiles : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 u_origin;
uniform float u_cell = 3.0;
uniform vec2 u_grid_max;
uniform float u_tile_span = 8.0;
uniform vec3 u_sun_dir = vec3(-0.35, -0.8, 0.45);   // Babylon frame, points FROM the sun
uniform vec3 u_terrain_factor = vec3(1.0);
uniform float u_ndl_floor = 0.75;
uniform vec3 u_fog_color = vec3(0.62, 0.70, 0.78);
uniform vec2 u_fog_range = vec2(250.0, 900.0);
uniform int debug_mode = 0;
// p241 (VSRO WORLD_LIGHTING_RULES §3): the original 2-pass terrain = tile x v6 x 2 (MODULATE2X) x saturate(.t lightmap + v7)
uniform bool u_lm_on = false;
uniform sampler2D u_lightmap : filter_linear, repeat_disable;
uniform vec4 u_lm_rect = vec4(0.0, 0.0, 1.0, 1.0);   // Babylon-frame x / z of pixel (0,0), size x / z
uniform vec3 u_terrain_lm_add = vec3(0.0);
// Compatibility renderer: the web client's gamma-space value matches when written as-is
// (measured: web (39,36,15) vs godot (35,32,8)); the Mobile renderer re-encodes, so linearise there.
uniform bool u_linear_out = false;
// p297 (SilkroadMobile "Path B", VSRO SROMOBILE_LIGHT decode): lit = albedo x clamp(ambient + N.L x sun) x min(lightmap x 2, 1.5),
// all in gamma space like the original (no x 2 on the light, no v7 add)
uniform bool u_pathb = false;
uniform vec3 u_pb_amb = vec3(0.4);
uniform vec3 u_pb_diff = vec3(0.4);

varying vec3 v_world;
varying vec3 v_normal;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

vec2 rot_uv(vec2 f, float rot) {
	if (rot < 0.5) return f;
	if (rot < 1.5) return vec2(f.y, 1.0 - f.x);
	if (rot < 2.5) return vec2(1.0 - f.x, 1.0 - f.y);
	return vec2(1.0 - f.y, f.x);
}

// the derivative of rot_uv(f) for a derivative d of f (the rotation without the 1.0 offsets)
vec2 rot_d(vec2 d, float rot) {
	if (rot < 0.5) return d;
	if (rot < 1.5) return vec2(d.y, -d.x);
	if (rot < 2.5) return -d;
	return vec2(-d.y, d.x);
}

// 2026-11-12 (review A9): textureGrad with the continuous derivative of g (cells) - the UV itself wraps every
// u_tile_span cells and turns with the tile rotation, which made the 2x2 block derivative jump to the smallest mip (1-px seams)
vec3 corner(ivec2 v, vec2 cell_f, vec2 f, vec2 gdx, vec2 gdy) {
	vec4 m = texelFetch(splat_meta, v, 0);
	float idx = floor(m.r * 255.0 + 0.5);
	float rot = floor(m.g * 255.0 + 0.5);
	vec2 uv = (mod(cell_f, u_tile_span) + rot_uv(f, rot)) / u_tile_span;
	return textureGrad(tiles, vec3(uv, idx), rot_d(gdx, rot) / u_tile_span, rot_d(gdy, rot) / u_tile_span).rgb;
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void fragment() {
	vec2 bxz = vec2(v_world.x, -v_world.z);
	vec2 g = (bxz - u_origin) / u_cell;
	vec2 cell_f = clamp(floor(g), vec2(0.0), u_grid_max - 1.0);
	vec2 f = clamp(g - cell_f, 0.0, 1.0);
	ivec2 c = ivec2(cell_f);
	vec2 gdx = dFdx(g);
	vec2 gdy = dFdy(g);
	vec3 t00 = corner(c, cell_f, f, gdx, gdy);
	vec3 t10 = corner(c + ivec2(1, 0), cell_f, f, gdx, gdy);
	vec3 t01 = corner(c + ivec2(0, 1), cell_f, f, gdx, gdy);
	vec3 t11 = corner(c + ivec2(1, 1), cell_f, f, gdx, gdy);
	vec3 albedo = mix(mix(t00, t10, f.x), mix(t01, t11, f.x), f.y);
	vec3 n = normalize(vec3(v_normal.x, v_normal.y, -v_normal.z));
	float ndl = max(dot(n, -normalize(u_sun_dir)), 0.0);
	// 2026-11-12 review: the lightmap is sampled once and only the active path runs (the old path's result was computed and
	// then overwritten by path B on every terrain pixel) - same output
	vec3 lm = u_lm_on ? texture(u_lightmap, (bxz - u_lm_rect.xy) / u_lm_rect.zw).rgb : vec3(0.0);
	vec3 lit;
	if (u_pathb) {
		// p298: SilkroadMobile's WORLD path ("Path A", VSRO v2): lit = clamp((N.L x v3 x 0.8 + v6) x 0.58),
		// out = clamp(tile x lit x 2) x clamp(lightmap + v7) - u_pb_amb = v6, u_pb_diff = v3 x 0.8
		vec3 lita = clamp((ndl * u_pb_diff + u_pb_amb) * 0.58, 0.0, 1.0);
		lit = clamp(albedo * lita * 2.0, 0.0, 1.0);
		if (u_lm_on) {
			lit *= clamp(lm + u_terrain_lm_add, 0.0, 1.0);
		}
	} else {
		lit = albedo * u_terrain_factor * mix(u_ndl_floor, 1.0, ndl);
		if (u_lm_on) {
			lit = clamp(albedo * u_terrain_factor * 2.0, 0.0, 1.0) * clamp(lm + u_terrain_lm_add, 0.0, 1.0);   // p296: per-stage clamp like the original TSS (FUN_00a18740 pass 1 clamps before the pass-2 lightmap multiply)
		}
	}
	float eye_z = -VERTEX.z;
	float fog_f = clamp((u_fog_range.y - eye_z) / (u_fog_range.y - u_fog_range.x), 0.0, 1.0);
	vec3 outc = clamp(mix(u_fog_color, lit, fog_f), 0.0, 1.0);
	ALBEDO = u_linear_out ? to_linear(outc) : outc;
	if (debug_mode == 1) ALBEDO = albedo;
	if (debug_mode == 6) ALBEDO = lit;
	if (debug_mode == 7) ALBEDO = u_terrain_factor;
	if (debug_mode == 8) ALBEDO = u_fog_color;
	if (debug_mode == 2) ALBEDO = vec3(texelFetch(splat_meta, c, 0).rg * 20.0, 0.0);
	if (debug_mode == 3) ALBEDO = vec3(fract(g * 0.1), 0.0);
	if (debug_mode == 4) ALBEDO = vec3(fog_f, ndl, eye_z / 200.0);
	if (debug_mode == 5) ALBEDO = texture(tiles, vec3(UV, 0.0)).rgb + texture(tiles, vec3(fract(bxz / 24.0), 3.0)).rgb;
}
