extends MeshInstance3D







const Sim: = preload("res://scripts/fx2/efp_sim.gd")
const Bin: = preload("res://scripts/fx2/efp_bin.gd")
const U: = 0.15
const TICK: = 0.05
const TEX_DIR: = "res://assets/fx/textures/"
static var particles_dir: = "res://assets/fx2/particles/"
static var _tex: = {}
static var _shaders: = {}
static var _mats: = {}
static var raw_tex_dir: = ""

var fx = null
var acc: = 0.0
var killed: = false
var on_end: Callable
var _im: = ArrayMesh.new()

static func p_play_body(parent: Node, efp_path: String, xform: Transform3D, scale: = 1.0, seed_v: = 1, group: = ""):
	if mute:
		return null
	if not _nat_tried:
		_native_boot()
	var f = null
	var nat_ready: bool = use_native and p_nat_rs.has(efp_path)
	if not nat_ready:
		f = Bin.load_efp(particles_dir + efp_path)
		if f == null:
			if not _load_fail.has(efp_path):
				_load_fail[efp_path] = true
				print("JOBSRO FX2 load fail ", particles_dir + efp_path)
			return null
	var n = load("res://scripts/fx2/fx2_effect.gd").new()
	if nat_ready:
		n.fx = p_native_setup(efp_path, scale, seed_v)
	else:
		n.fx = _native_sim(f, efp_path, scale, seed_v) if use_native else null
	n._native = n.fx != null
	if n._native:
		var pm = n.fx.take_pooled_mesh()
		if pm != null:
			n._im = pm
			n.visible = false
	if n.fx == null:
		if f == null:
			f = Bin.load_efp(particles_dir + efp_path)
			if f == null:
				n.free()
				return null
		n.fx = Sim.new(f, scale, 255, seed_v)
	n.efp_name = efp_path
	if phase_spread:
		n._phase_ms = float((_phase_n * 19) % 50)
		_phase_n += 1
	n._tick_idx = int(floor((clock_ms - n._phase_ms) / (TICK * 1000.0)))
	n.mesh = n._im
	var gk: = efp_path.to_lower().replace("\\", "/")
	var g2: = Vector2.ONE if gains_off or p_soft_unity() else Vector2(gain_of(gk, group) * (gain_x if group != "" else 1.0), mix_gain_of(group))
	n._gains_v = g2
	if not no_inst:
		n.set_instance_shader_parameter("fx_gains", g2)
	if n._native and global_batch and bool(_nat_pure.get(efp_path, false)) and not b_drop and p_batch_room():
		n._global = true
		if _batcher == null or not is_instance_valid(_batcher):
			_batcher = load("res://scripts/fx2/fx2_batch.gd").new()
			(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_batcher)
	if n._native and p_mc_on:
		p_mc_ensure()
	if n._native and p_mc_dbg:
		n.fx.set_dbg_id(p_mc_dbg_n)
		p_mc_dbg_n += 1
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	n.global_transform = xform
	return n


func set_world_pos(gp: Vector3) -> void :
	if fx == null:
		return
	var l: = global_transform.affine_inverse() * gp
	fx.set_world(Vector3(l.x, l.y, - l.z) / U)

func set_hold(h: bool) -> void :
	if fx != null:
		if fx.hold and not h:
			hold_until_ms = age_ms
		fx.hold = h


func set_fade(fade_in: float, fade_out: float) -> void :
	fade_in_ms = fade_in
	fade_out_ms = fade_out
	_apply_fade()

func _apply_fade() -> void :
	if fx == null or (fade_in_ms <= 0.0 and fade_out_ms <= 0.0):
		return
	var a: = 1.0
	if fade_in_ms > 0.0:
		a = minf(a, age_ms / fade_in_ms)
	if fade_out_ms > 0.0 and hold_until_ms >= 0.0 and age_ms > hold_until_ms:
		a = minf(a, 1.0 - (age_ms - hold_until_ms) / fade_out_ms)
		if age_ms >= hold_until_ms + fade_out_ms and not killed and is_inside_tree() and _alpha_hides_all():
			kill.call_deferred()
	fx.alpha = int(clampf(a, 0.0, 1.0) * 255.0 + 0.5)

func kill() -> void :
	killed = true
	if _global and fx != null:
		fx.leave_global()
	queue_free()

func p_process_body(dt: float) -> void :
	if fx == null or killed:
		return
	if p_orphan_check():
		return
	if owner_ent != null and _owner_hidden():
		if fx.hold:
			if _global:
				fx.leave_global()
			if visible:
				visible = false
				p_owner_hid = true
			_was_hidden = true
			return
		kill()
		return
	if p_owner_hid:
		p_owner_hid = false
		visible = true
	sync_clock(dt)
	var par: = get_parent() as Node3D
	if par != null and not par.is_visible_in_tree():
		if _global:
			fx.leave_global()
		_was_hidden = true
		return
	if _was_hidden:
		_was_hidden = false
		_tick_idx = maxi(_tick_idx, int(floor((clock_ms - _phase_ms) / (TICK * 1000.0))) - 1)
		_dirty = true
	if p_half:
		if (Engine.get_process_frames() + p_half_ofs) % 2 == 1:
			p_half_dt += dt
			return
		dt += p_half_dt
		p_half_dt = 0.0
	if driver.is_valid():
		driver.call(self)
		if killed:
			return
	age_ms += dt * 1000.0
	_apply_fade()
	if p_mc_on and _native and not b_drop and not dev_nodraw and p_mc_ok():
		p_mc_queue(int(floor((clock_ms - _phase_ms) / (TICK * 1000.0))))
		return
	var ticked: = false
	var pt0: = Time.get_ticks_usec()
	var target: = int(floor((clock_ms - _phase_ms) / (TICK * 1000.0)))
	while _tick_idx < target:
		_tick_idx += 1
		ticked = true
		if not fx.update():
			if on_end.is_valid():
				on_end.call()
			if _global:
				fx.leave_global()
			queue_free()
			return
	if ticked and _native:
		fx.set_tick_time((_tick_idx * TICK * 1000.0 + _phase_ms) / 1000.0)
	prof["tick_us"] = int(prof.get("tick_us", 0)) + Time.get_ticks_usec() - pt0
	_bp("fx2_sim", Time.get_ticks_usec() - pt0)
	if _global and global_transform != _gx_last:
		_gx_last = global_transform
		fx.set_global_xform(_gx_last)
	var moved: bool = fx.moved() if _native else (fx.el.moved or fx.el.rotated)
	if not ticked:
		fx.render_follow()


	var cam: = get_viewport().get_camera_3d()
	var cb: = (global_transform.basis.inverse() * cam.global_transform.basis) if cam != null else Basis.IDENTITY
	if draw_always or ticked or moved or _dirty or not cb.is_equal_approx(_last_cb):
		_dirty = true
		if dev_nodraw:
			if _im.get_surface_count() > 0:
				_im.clear_surfaces()
		elif cam == null or moved or _tick_idx % 10 == 0 or not _offscreen(cam):
			_last_cb = cb
			_dirty = false
			var pd0: = Time.get_ticks_usec()
			var why: = "tick" if ticked else ("moved" if moved else "cam")
			prof[why] = int(prof.get(why, 0)) + 1
			_draw_fx()
			prof["draw_us"] = int(prof.get("draw_us", 0)) + Time.get_ticks_usec() - pd0
			_bp("fx2_geo", Time.get_ticks_usec() - pd0)
			prof["draws"] = int(prof.get("draws", 0)) + 1
			prof["surf"] = int(prof.get("surf", 0)) + _im.get_surface_count()
			prof["parts"] = int(prof.get("parts", 0)) + (fx.count() if _native else fx.draw_order().size())


func _cam_native() -> Array:
	var cam: = get_viewport().get_camera_3d()
	if cam == null:
		return [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	var inv: = global_transform.basis.inverse()
	var r: = inv * cam.global_transform.basis.x
	var u: = inv * cam.global_transform.basis.y
	var f: = inv * - cam.global_transform.basis.z
	return [Vector3(r.x, r.y, - r.z).normalized(), Vector3(u.x, u.y, - u.z).normalized(), Vector3(f.x, f.y, - f.z).normalized()]


static func _xf33(v: Vector3, r0: Vector3, r1: Vector3, r2: Vector3) -> Vector3:
	return r0 * v.x + r1 * v.y + r2 * v.z

func _orient(nd, p, cam: Array) -> Array:
	var sb: Basis = p.srot.basis
	var sr0: = sb.x
	var sr1: = sb.y
	var sr2: = sb.z
	var b0: Vector3
	var b1: Vector3
	var b2: Vector3
	match nd.view:
		Sim.View.BILLBOARD:
			b0 = cam[0]
			b1 = cam[1]
			b2 = cam[2]
		Sim.View.YBILLBOARD:
			b0 = cam[0]
			b1 = Vector3.UP
			b2 = cam[2]
		Sim.View.VBILLBOARD:
			var vl: float = p.vel.length()
			var z: Vector3 = p.vel.cross(Vector3.UP)
			var zl: = z.length()
			if vl < 1e-09 or zl < 1e-09:
				return [sr0, sr1, sr2]
			b1 = p.vel / vl
			b2 = z / zl
			b0 = b1.cross(b2)
		_:
			var mb: Basis = (p.rot * p.srot).basis
			return [mb.x, mb.y, mb.z]

	return [_xf33(sr0, b0, b1, b2), _xf33(sr1, b0, b1, b2), _xf33(sr2, b0, b1, b2)]

static func _col(p) -> Color:
	return Color(p.diffuse[2] / 255.0, p.diffuse[1] / 255.0, p.diffuse[0] / 255.0, p.diffuse[3] / 255.0)

func _to_godot(v: Vector3) -> Vector3:
	return Vector3(v.x, v.y, - v.z) * U

const PLATE: = [Vector3(-0.5, 0.5, 0), Vector3(0.5, 0.5, 0), Vector3(0.5, -0.5, 0), Vector3(-0.5, -0.5, 0)]
const PLATE_UV: = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
const FACES: = [0, 1, 2, 0, 2, 3]

func _draw_fx() -> void :
	var s: float = fx.S()
	var cam: = _cam_native()
	if _global:
		fx.fill_global(global_transform, cam[0], cam[1], cam[2], s * U, s, U, _gains_v)
		_gx_last = global_transform
		return
	if _native and not b_drop:
		if int(fx.fill_mesh(_im, cam[0], cam[1], cam[2], s * U, s, U, no_inst, _gains_v)) == -1:

			_im = ArrayMesh.new()
			mesh = _im
			fx.fill_mesh(_im, cam[0], cam[1], cam[2], s * U, s, U, no_inst, _gains_v)
		if not visible:
			visible = true
		return
	_im.clear_surfaces()
	var batches: Array = []
	if _native:
		for nb in fx.fill(cam[0], cam[1], cam[2], s * U, s, U):
			batches.append({"key": nb[0], "mat": instance_from_id(nb[0]), "v": nb[1], "uv": nb[2], "c": nb[3]})
		_emit_batches(batches)
		return
	var order: Array = fx.draw_order()
	var cur_mat: ShaderMaterial = null
	var bv: = PackedVector3Array()
	var buv: = PackedVector2Array()
	var bc: = PackedColorArray()
	var bt: Dictionary = {}
	var k3: float = s * U
	for p in order:
		var nd = p.node
		if nd.render == Sim.Render.NONE or nd.hidden or _orig_missing(nd):
			continue
		if nd.mat_ref == null:
			nd.mat_ref = _material(nd)
		var mat: ShaderMaterial = nd.mat_ref
		if mat != cur_mat:
			if cur_mat != null:
				bt.v = bv
				bt.uv = buv
				bt.c = bc
			cur_mat = mat
			bv = PackedVector3Array()
			buv = PackedVector2Array()
			bc = PackedColorArray()
			bt = {"key": mat.get_instance_id(), "mat": mat, "v": bv, "uv": buv, "c": bc}
			batches.append(bt)
		if nd.render == Sim.Render.LINK_PIPE or nd.render == Sim.Render.LINK_DPIPE or nd.render == Sim.Render.LINK_OBJ:
			if not p.group.elems.is_empty() and p.group.elems[0] == p:
				bt.v = bv
				bt.uv = buv
				bt.c = bc
				_draw_link(nd, p.group, cam, s, bt)
				bv = bt.v
				buv = bt.uv
				bc = bt.c
			continue
		var mesh_data = null
		if nd.render == Sim.Render.MESH and nd.mesh != "":
			if nd.dk_mesh == "":
				nd.dk_mesh = particles_dir + "meshes/" + nd.mesh.get_file().to_lower()
			mesh_data = Bin.load_bms(nd.dk_mesh)
		var plate: bool = nd.render == Sim.Render.PLATE or (nd.render == Sim.Render.MESH and mesh_data == null and nd.mesh == "")
		if not plate and mesh_data == null:
			continue
		var R: = _orient(nd, p, cam)


		var sc: Vector3 = p.scale
		var c0: Vector3 = R[0] * (sc.x * k3)
		var c1: Vector3 = R[1] * (sc.y * k3)
		var c2: Vector3 = R[2] * (sc.z * k3)
		var pp: Vector3 = p.pos * k3
		var T: = Transform3D(Basis(Vector3(c0.x, c0.y, - c0.z), Vector3(c1.x, c1.y, - c1.z), Vector3(c2.x, c2.y, - c2.z)), Vector3(pp.x, pp.y, - pp.z))
		var T2: = Transform2D(Vector2(p.uv[2], 0.0), Vector2(0.0, p.uv[3]), Vector2(p.uv[0], p.uv[1]))
		var ex: Array = _PLATE_EX if plate else _expand(mesh_data, nd.mesh)
		var vpos: PackedVector3Array = ex[0]
		var nv: = vpos.size()
		bv.append_array(T * vpos)
		buv.append_array(T2 * (ex[1] as PackedVector2Array))
		if _cfill.size() != nv:
			_cfill.resize(nv)
		_cfill.fill(_col(p))
		bc.append_array(_cfill)
	if cur_mat != null:
		bt.v = bv
		bt.uv = buv
		bt.c = bc
	_emit_batches(batches)

func _emit_batches(batches: Array) -> void :
	var arr: = []
	arr.resize(Mesh.ARRAY_MAX)
	for b in batches:
		if (b.v as PackedVector3Array).is_empty():
			continue
		if b_drop:
			_b_drop(b)
			if (b.v as PackedVector3Array).is_empty():
				continue
		arr[Mesh.ARRAY_VERTEX] = b.v
		arr[Mesh.ARRAY_TEX_UV] = b.uv
		arr[Mesh.ARRAY_COLOR] = b.c
		if no_inst:
			var g2v: = PackedVector2Array()
			g2v.resize((b.v as PackedVector3Array).size())
			g2v.fill(_gains_v)
			arr[Mesh.ARRAY_TEX_UV2] = g2v
		_im.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		_im.surface_set_material(_im.get_surface_count() - 1, b.mat)

func _draw_link(nd, g, cam: Array, s: float, bt: Dictionary) -> void :
	var P: Array = []
	for q in g.elems:
		if P.is_empty():
			P.append(q)
			continue
		var d: Vector3 = q.pos - P[-1].pos
		if d.length_squared() > 1e-12:
			P.append(q)
	if P.size() < 2:
		return
	var pts: Array = []
	for q in P:
		var c: = _col(q)
		pts.append([q.pos * s, q.scale.x * s, Vector4(c.r, c.g, c.b, c.a)])
	if nd.render != Sim.Render.LINK_DPIPE and pts.size() >= 3:
		var ext: Array = [pts[0]]
		ext.append_array(pts)
		ext.append(pts[-1])
		var sp: Array = []
		for i in ext.size() - 3:
			for t in [0.0, 1.0 / 3.0, 2.0 / 3.0]:
				var b: = [pow(1 - t, 3) / 6.0, (3 * pow(t, 3) - 6 * pow(t, 2) + 4) / 6.0, 
					(-3 * pow(t, 3) + 3 * pow(t, 2) + 3 * t + 1) / 6.0, pow(t, 3) / 6.0]
				var o_p: Vector3 = ext[i][0] * b[0] + ext[i + 1][0] * b[1] + ext[i + 2][0] * b[2] + ext[i + 3][0] * b[3]
				var o_w: float = ext[i][1] * b[0] + ext[i + 1][1] * b[1] + ext[i + 2][1] * b[2] + ext[i + 3][1] * b[3]
				var o_c: Vector4 = ext[i][2] * b[0] + ext[i + 1][2] * b[1] + ext[i + 2][2] * b[2] + ext[i + 3][2] * b[3]
				sp.append([o_p, o_w, o_c])
		sp.append(pts[-1])
		pts = sp
	var n: = pts.size()
	var u0: float = P[0].uv[0]
	var v0: float = P[0].uv[1]
	var du: float = P[0].uv[2]
	var dv: float = P[0].uv[3]
	var fwd: Vector3 = cam[2]
	for i in n - 1:
		var a: Vector3 = pts[i][0]
		var bpos: Vector3 = pts[i + 1][0]
		var side: = (bpos - a).cross(fwd)
		var ln: = side.length()
		if ln < 1e-09:
			continue
		side /= ln
		var quad: = [a + side * pts[i][1] / 2.0, bpos + side * pts[i + 1][1] / 2.0, bpos - side * pts[i + 1][1] / 2.0, a - side * pts[i][1] / 2.0]
		var ua: = u0 + du * float(i) / float(n - 1)
		var ub: = u0 + du * float(i + 1) / float(n - 1)
		var UV: = [Vector2(ua, v0), Vector2(ub, v0), Vector2(ub, v0 + dv), Vector2(ua, v0 + dv)]
		var c4: Vector4 = (pts[i][2] + pts[i + 1][2]) / 2.0
		var col: = Color(c4.x, c4.y, c4.z, c4.w)
		for k in FACES:
			bt.v.append(_to_godot(quad[k]))
			bt.uv.append(UV[k])
			bt.c.append(col)


static func _texture(name: String) -> Texture2D:
	var stem: = name.get_file().get_basename().to_lower()
	if _tex.has(stem):
		return _tex[stem]
	var p: = TEX_DIR + stem + ".png"
	var t: Texture2D = null
	if raw_tex_dir != "":
		var img: = Image.load_from_file(raw_tex_dir + stem + ".png")
		if img != null and not img.is_empty():
			t = ImageTexture.create_from_image(img)
	if t == null:
		t = load(p) if ResourceLoader.exists(p) else null
	_tex[stem] = t
	return t

static func _blend_key(src: int, dst: int) -> String:
	if src == 12:
		src = 5
		dst = 6
	elif src == 13:
		return "invmix"
	match [src, dst]:
		[5, 2]:
			return "add_a"
		[2, 2]:
			return "add_1"
		[5, 6]:
			return "mix"
		[9, 1]:
			return "mul"
		[1, 6]:
			return "darken"
		[2, 6]:
			return "premul"
		[2, 1]:
			return "opaque"
	return "add_a"

static func _shader(bk: String) -> Shader:
	if _shaders.has(bk):
		return _shaders[bk]
	_glow_param()
	var rm: String = {"add_a": "blend_add", "add_1": "blend_add", "mix": "blend_mix", "invmix": "blend_mix", "mul": "blend_mul", 
		"darken": "blend_premul_alpha", "premul": "blend_premul_alpha", "opaque": "blend_mix"}[bk]
	var code: = "shader_type spatial;\nrender_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never, cull_disabled, %s;\n" % rm
	for k2 in ["add_a", "add_1", "mix", "invmix", "mul", "darken", "premul", "opaque"]:
		code += "#define BK_%s %d\n" % [k2.to_upper(), 1 if k2 == bk else 0]
	code += "#define FX_SRGB %d\n" % (1 if srgb_blend else 0)
	code += "#define FX_SOFT %d\n" % soft_mode
	if no_inst:
		code += "#define fx_gains UV2\n"
	code += "\nuniform sampler2D tex : filter_linear, repeat_enable;\nuniform bool has_tex = false;\nuniform ivec3 cs = ivec3(2, 0, 2);   // colour arg1, arg2, op (D3DTA / D3DTOP)\nuniform ivec3 as_ = ivec3(2, 0, 2);  // alpha arg1, arg2, op\nFX_GAINS_DECL  // x: additive calibration vs B (> 1 = HDR, clips white-hot); y: mix-layer source\nglobal uniform float fx_glow_boost;    // fx2_effect.set_glow_boost: additive fragments already >= 1 feed the effects-only glow\nglobal uniform float fx2_clock;        // owner 2026-10-25 smooth motion: CUSTOM0 = (motion over the last 50 ms tick, tick time s) -\nvoid vertex() {                        // the picture slides from the previous tick's state to the current one (C++ effects only)\n\tVERTEX -= CUSTOM0.xyz * (1.0 - clamp((fx2_clock - CUSTOM0.w) * 20.0, 0.0, 1.0));\n}\nvec4 arg4(int code, vec4 t, vec4 d) {\n\tint base = code & 15;\n\tvec4 x;\n\tif (base == 2) x = t; else if (base <= 1) x = d; else if (base == 3) x = vec4(1.0); else x = vec4(0.0);\n\treturn x;\n}\nvec3 arg_rgb(int code, vec4 t, vec4 d) {\n\tvec4 x = arg4(code, t, d);\n\tif ((code & 32) != 0) x = vec4(x.a);\n\tif ((code & 16) != 0) x = vec4(1.0) - x;\n\treturn x.rgb;\n}\nfloat arg_a(int code, vec4 t, vec4 d) {\n\tvec4 x = arg4(code, t, d);\n\treturn (code & 16) != 0 ? 1.0 - x.a : x.a;\n}\nvec3 top3(int op, vec3 a, vec3 b, vec3 fb) {\n\tif (op == 2) return a; if (op == 3) return b; if (op == 4) return a * b; if (op == 5) return a * b * 2.0;\n\tif (op == 6) return a * b * 4.0; if (op == 7) return a + b; if (op == 8) return a + b - 0.5;\n\tif (op == 9) return (a + b - 0.5) * 2.0; if (op == 10) return a - b; if (op == 11) return a + b - a * b;\n\treturn fb;\n}\nfloat top1(int op, float a, float b, float fb) {\n\tif (op == 2) return a; if (op == 3) return b; if (op == 4) return a * b; if (op == 5) return a * b * 2.0;\n\tif (op == 6) return a * b * 4.0; if (op == 7) return a + b; if (op == 8) return a + b - 0.5;\n\tif (op == 9) return (a + b - 0.5) * 2.0; if (op == 10) return a - b; if (op == 11) return a + b - a * b;\n\treturn fb;\n}\nvec3 to_lin(vec3 c) { return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045))); }\n#if FX_SOFT == 1\nuniform sampler2D fx_screen : hint_screen_texture, filter_nearest, repeat_disable;\n#elif FX_SOFT == 2\nglobal uniform float fx2_bg;\n#elif FX_SOFT == 3\nglobal uniform vec2 fx2_bgv;           // (ground linear, ground sRGB): the cheap fixed-ground gamma add\n#endif\n#if FX_SOFT\nvec3 to_srgb(vec3 c) { c = max(c, vec3(0.0)); return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, lessThan(c, vec3(0.0031308))); }\n// D3D9 adds in gamma space: dst' = srgb(bg) + s. Linear blending adds to_lin(s) only - right over a black ground, too weak over a\n// bright one (faint tails vanish, only the hot core stays). Ratio of the gamma-space add to the linear add over this ground (1 on black).\nvec3 soft_k(vec3 s, vec3 l0, vec3 bg) {\n\tvec3 d = to_lin(clamp(to_srgb(bg) + s, 0.0, 1.0)) - min(bg, vec3(1.0));\n\treturn clamp(d / max(l0, vec3(1e-5)), vec3(1.0), vec3(48.0));\n}\n#endif\nvoid fragment() {\n\tvec4 t = has_tex ? texture(tex, UV) : vec4(1.0);\n\tvec4 d = COLOR;\n\tvec3 rgb = clamp(top3(cs.z, arg_rgb(cs.x, t, d), arg_rgb(cs.y, t, d), d.rgb), 0.0, 1.0);\n\tfloat al = clamp(top1(as_.z, arg_a(as_.x, t, d), arg_a(as_.y, t, d), d.a), 0.0, 1.0);\n#if FX_SRGB\n\t// the renderer converts ALBEDO to sRGB BEFORE blending: the D3D9 states map 1:1 (to_lin only undoes that conversion)\n#if BK_ADD_A\n\tALBEDO = to_lin(rgb * al) * fx_gains.x;\n\tALPHA = 1.0;\n#elif BK_ADD_1\n\tALBEDO = to_lin(rgb) * fx_gains.x;\n\tALPHA = 1.0;\n#elif BK_DARKEN\n\tALBEDO = vec3(0.0);\n\tALPHA = al;\n#elif BK_INVMIX\n\tALBEDO = to_lin(rgb);\n\tALPHA = 1.0 - al;\n#elif BK_OPAQUE\n\tALBEDO = to_lin(rgb);\n\tALPHA = 1.0;\n#elif BK_PREMUL\n\tALBEDO = to_lin(rgb);\n\tALPHA = al;\n#else\n\tALBEDO = to_lin(rgb) * fx_gains.y;\n\tALPHA = al;\n#endif\n\tALBEDO *= max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b)) >= 1.0 ? fx_glow_boost : 1.0;\n#else\n#if BK_ADD_A || BK_ADD_1\n#if BK_ADD_A\n\tvec3 s0 = rgb * al;                       // SRCALPHA, ONE in gamma, exact over a dark ground (x the calibration)\n#else\n\tvec3 s0 = rgb;\n#endif\n\tvec3 l0 = to_lin(s0);\n\tALBEDO = l0 * fx_gains.x;\n#if FX_SOFT == 1\n\tALBEDO *= soft_k(s0, l0, textureLod(fx_screen, SCREEN_UV, 0.0).rgb);\n#elif FX_SOFT == 2\n\tALBEDO *= soft_k(s0, l0, vec3(fx2_bg));\n#elif FX_SOFT == 3\n\tvec3 xg = min(vec3(fx2_bgv.y) + s0, vec3(1.0));   // D3D9 add over a typical ground, sRGB->linear by a cubic (< 1 %)\n\tALBEDO = max(l0, xg * (xg * (xg * 0.305306 + 0.682171) + 0.012523) - vec3(fx2_bgv.x)) * fx_gains.x;\n#endif\n\tALBEDO *= max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b)) >= 1.0 ? fx_glow_boost : 1.0;\n\tALPHA = 1.0;\n#elif BK_DARKEN\n\tALBEDO = vec3(0.0);\n\tALPHA = 1.0 - pow(1.0 - al, 2.2);      // ONE, INVSRCALPHA with src 0: the background dims as in gamma space\n#elif BK_INVMIX\n\tfloat a2 = 1.0 - pow(al, 2.2);          // INVSRCALPHA, SRCALPHA: dst x a (gamma) = dst x a^2.2 (linear)\n\tALBEDO = to_lin(rgb * (1.0 - al)) / max(a2, 1e-4);\n\tALPHA = a2;\n#elif BK_OPAQUE\n\tALBEDO = to_lin(rgb);\n\tALPHA = 1.0;\n#elif BK_PREMUL\n\tALBEDO = to_lin(rgb);                   // ONE, INVSRCALPHA: src + dst x (1 - a), the dimming in gamma space\n\tALPHA = 1.0 - pow(1.0 - al, 2.2);\n#else\n\tfloat a1 = 1.0 - pow(1.0 - al, 2.2);    // SRCALPHA, INVSRCALPHA in gamma space (D3D): dst x (1 - a) + src x a\n\tALBEDO = to_lin(rgb * al) / max(a1, 1e-4) * fx_gains.y;\n\tALPHA = a1;\n#endif\n#endif\n}\n"





























































































































	code = code.replace("FX_GAINS_DECL", "" if no_inst else "instance uniform vec2 fx_gains = vec2(1.0);")
	var sh: = Shader.new()
	sh.code = code
	_shaders[bk] = sh
	return sh

func _material(nd) -> ShaderMaterial:
	var key: = "%s|%d,%d,%d|%d,%d,%d|%d|%d" % [nd.tex.to_lower(), nd.cstage[0], nd.cstage[1], nd.cstage[2], nd.astage[0], nd.astage[1], nd.astage[2], nd.blend[0], nd.blend[1]]
	if dev_flat:
		key = "flat|" + key
	if _mats.has(key):
		return _mats[key]
	var m: = ShaderMaterial.new()
	if dev_flat:
		if _flat_shader == null:
			_flat_shader = Shader.new()
			_flat_shader.code = "shader_type spatial;\nrender_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never, cull_disabled, blend_add;\nuniform sampler2D tex : filter_linear, repeat_enable;\nvoid fragment() { ALBEDO = texture(tex, UV).rgb * COLOR.rgb * COLOR.a; }\n"




		m.shader = _flat_shader
		var tf: = _texture(nd.tex) if nd.tex != "" else null
		if tf != null:
			m.set_shader_parameter("tex", tf)
		_mats[key] = m
		return m
	var t: = _texture(nd.tex) if nd.tex != "" else null
	m.shader = _shader_v(_blend_key(int(nd.blend[0]), int(nd.blend[1])), Vector3i(int(nd.cstage[0]), int(nd.cstage[1]), int(nd.cstage[2])), 
		Vector3i(int(nd.astage[0]), int(nd.astage[1]), int(nd.astage[2])), t != null)
	m.set_meta(&"fx2v", [_blend_key(int(nd.blend[0]), int(nd.blend[1])), Vector3i(int(nd.cstage[0]), int(nd.cstage[1]), int(nd.cstage[2])), 
		Vector3i(int(nd.astage[0]), int(nd.astage[1]), int(nd.astage[2])), t != null])
	m.set_shader_parameter("has_tex", t != null)
	if t != null:
		m.set_shader_parameter("tex", t)
	m.set_shader_parameter("cs", Vector3i(int(nd.cstage[0]), int(nd.cstage[1]), int(nd.cstage[2])))
	m.set_shader_parameter("as_", Vector3i(int(nd.astage[0]), int(nd.astage[1]), int(nd.astage[2])))
	m.render_priority = mat_priority
	_mats[key] = m
	return m


var age_ms: = 0.0
var fade_in_ms: = 0.0
var fade_out_ms: = 0.0
var hold_until_ms: = -1.0





static var clock_ms: = 0.0
static var _clock_frame: = -1
var _tick_idx: = 0

static func sync_clock(dt: float) -> void :
	var f: = Engine.get_process_frames()
	if f != _clock_frame:
		_clock_frame = f
		clock_ms += dt * 1000.0
		if _glow_param_ok:
			RenderingServer.global_shader_parameter_set(&"fx2_clock", clock_ms / 1000.0)





static var gain_all: = -1.0
static var _gain_tab: = {}
static var _gain_loaded: = false

static func _gains() -> Dictionary:
	if not _gain_loaded:
		_gain_loaded = true
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/fx2_gain.json")) if FileAccess.file_exists("res://data/fx2_gain.json") else null
		if j is Dictionary and j.get("gain") is Dictionary:
			_gain_tab = j.gain
		if j is Dictionary and j.get("skill") is Dictionary:
			_gain_skill = j.skill
	return _gain_tab


static func gain_of(efp_key: String, group: String) -> float:
	if gain_all > 0.0:
		return gain_all
	var t: = _gains()
	if pilot and group.begins_with("wizard_") and t.has(efp_key):
		return float(t[efp_key])
	var sk = _gain_skill.get(group) if group != "" else null
	if sk is Dictionary:
		if sk.has(efp_key):
			return float(sk[efp_key])
		if sk.has("*"):
			return float(sk["*"])
	elif sk != null:
		return float(sk)
	if group != "" and not t.has(efp_key):
		return default_gain
	return float(t.get(efp_key, 1.0))


func stop() -> void :
	kill()

func is_alive() -> bool:
	return not killed and fx != null


static var mute: = false
static var _gain_skill: = {}


var driver: Callable



static var _warm_q: Array = []
static var _warm_done: = {}
static var _warm_node: Node = null
static var warm_per_frame: = 3

static func warm(paths: Array, any: Node) -> int:
	if not _nat_tried:
		_native_boot()
	for p in paths:
		var k: = str(p)
		if k != "" and not _warm_done.has(k) and not _warm_q.has(k):
			_warm_q.append(k)
	if (_warm_node == null or not is_instance_valid(_warm_node)) and any != null and is_instance_valid(any) and any.is_inside_tree():
		_warm_node = Node.new()
		_warm_node.name = "Fx2Warm"
		_warm_node.set_script(null)
		any.get_tree().root.add_child(_warm_node)
		var tm: = Timer.new()
		tm.wait_time = 0.02
		tm.autostart = true
		tm.timeout.connect( func(): _warm_step())
		_warm_node.add_child(tm)
		_warm_shaders(any)
	return _warm_q.size()

static func _warm_step() -> void :
	var pbg = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("/root/Bench")
	if pbg != null and pbg.has_method("p_bg_allow") and not pbg.p_bg_allow():
		return
	var n: = 0
	var p_cap: = 1 if pbg != null and not bool(pbg.get("p_bg_cover")) else warm_per_frame * 2
	while not _warm_q.is_empty() and n < p_cap:
		var p: String = _warm_q.pop_front()
		_warm_done[p] = true
		n += 1
		if use_native and p_nat_rs.has(p):
			continue
		var f = Bin.load_efp(particles_dir + p)
		if f == null:
			continue
		var tpl = Sim._template(f)
		_warm_tree(tpl)
		if use_native:
			p_native_register(p, f)
	if _warm_q.is_empty() and _warm_node != null and is_instance_valid(_warm_node):
		_warm_variants(_warm_node)
		_warm_node.queue_free()
		_warm_node = null

static func _warm_tree(nd) -> void :
	if nd.render != Sim.Render.NONE:
		if nd.tex != "":
			_texture(nd.tex)
		if nd.mesh != "":
			Bin.load_bms(particles_dir + "meshes/" + nd.mesh.get_file().to_lower())
		var tmp = load("res://scripts/fx2/fx2_effect.gd").new()
		nd.mat_ref = tmp._material(nd)
		tmp.free()
	for c in nd.children:
		_warm_tree(c)


static func _warm_shaders(any: Node) -> void :
	var cam: = any.get_viewport().get_camera_3d() if any.is_inside_tree() else null
	if cam == null:
		return
	var holder: = Node3D.new()
	any.get_tree().root.add_child(holder)
	holder.global_transform = cam.global_transform.translated_local(Vector3(0, 0, -1.0))
	for bk in ["add_a", "add_1", "mix", "invmix", "mul", "darken", "premul", "opaque"]:
		var am: = ArrayMesh.new()
		var arr: = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0), Vector3(0.001, 0, 0), Vector3(0, 0.001, 0)])
		arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		arr[Mesh.ARRAY_COLOR] = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0)])
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var m: = ShaderMaterial.new()
		m.shader = _shader(bk)
		am.surface_set_material(0, m)
		var mi: = MeshInstance3D.new()
		mi.mesh = am
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)
	any.get_tree().create_timer(0.3).timeout.connect( func(): if is_instance_valid(holder): holder.queue_free())


var _dirty: = true
var _last_cb: = Basis()


func _offscreen(cam: Camera3D) -> bool:
	if _im.get_surface_count() == 0:
		return false
	if _native and p_box_ok() and not fx.has_last_box():
		return false
	var bb: = global_transform * p_box().grow(1.0)
	for pl in cam.get_frustum():
		var out: = true
		for i in 8:
			if not pl.is_point_over(bb.get_endpoint(i)):
				out = false
				break
		if out:
			return true
	return false
static var draw_always: = false



static var _PLATE_EX: Array = _plate_ex()
static var _mesh_ex: = {}

static func _plate_ex() -> Array:
	var v: = PackedVector3Array()
	var t: = PackedVector2Array()
	for k in FACES:
		v.append(PLATE[k])
		t.append(PLATE_UV[k])
	return [v, t]

static func _expand(md, key: String) -> Array:
	if _mesh_ex.has(key):
		return _mesh_ex[key]
	var v: = PackedVector3Array()
	var t: = PackedVector2Array()
	var idx: PackedInt32Array = md.idx
	var mp: PackedVector3Array = md.pos
	var muv: PackedVector2Array = md.uv
	for i in range(0, idx.size() - 2, 3):
		for k in 3:
			v.append(mp[idx[i + k]])
			t.append(muv[idx[i + k]])
	_mesh_ex[key] = [v, t]
	return _mesh_ex[key]




static var b_drop: = false

func _b_drop(b: Dictionary) -> void :
	var cam: = get_viewport().get_camera_3d()
	if cam == null:
		return
	var to_view: = cam.global_transform.affine_inverse() * global_transform
	var v: PackedVector3Array = b.v
	var uv: PackedVector2Array = b.uv
	var c: PackedColorArray = b.c
	var nv: = PackedVector3Array()
	var nuv: = PackedVector2Array()
	var nc: = PackedColorArray()
	var lim: = -0.001 * U
	for i in range(0, v.size() - 2, 3):
		if (to_view * v[i]).z >= lim or (to_view * v[i + 1]).z >= lim or (to_view * v[i + 2]).z >= lim:
			continue
		for k in 3:
			nv.append(v[i + k])
			nuv.append(uv[i + k])
			nc.append(c[i + k])
	b.v = nv
	b.uv = nuv
	b.c = nc


static var _glow_param_ok: = false

static func _glow_param() -> void :
	if _glow_param_ok:
		return
	_glow_param_ok = true
	RenderingServer.global_shader_parameter_add(&"fx_glow_boost", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 1.0)
	RenderingServer.global_shader_parameter_add(&"fx2_clock", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	if not _bg_ok:
		_bg_ok = true
		var sb0: = 1.055 * pow(SOFT_BG, 1.0 / 2.4) - 0.055
		RenderingServer.global_shader_parameter_add(&"fx2_bg", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, SOFT_BG)
		RenderingServer.global_shader_parameter_add(&"fx2_bgv", RenderingServer.GLOBAL_VAR_TYPE_VEC2, Vector2(SOFT_BG, sb0))

static func set_glow_boost(v: float) -> void :
	_glow_param()
	RenderingServer.global_shader_parameter_set(&"fx_glow_boost", v)


static func mix_gain_of(group: String) -> float:
	if gain_all > 0.0 or group == "":
		return 1.0
	_gains()
	var sk = _gain_skill.get(group)
	return float(sk.get("mix", 1.0)) if sk is Dictionary else 1.0



func set_world_xform(gx: Transform3D) -> void :
	if fx == null:
		return
	if p_rigid_on():
		p_rigid_move(gx.origin)
	var l: = global_transform.affine_inverse() * gx
	var b: = _FLIPZ * l.basis.orthonormalized() * _FLIPZ
	fx.set_world(Vector3(l.origin.x, l.origin.y, - l.origin.z) / U, 
		PackedFloat64Array([b.x.x, b.x.y, b.x.z, 0.0, b.y.x, b.y.y, b.y.z, 0.0, b.z.x, b.z.y, b.z.z, 0.0]))

const _FLIPZ: = Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1))




static var mat_priority: = 0


static var _shaders_v: = {}
static var _variants_warmed: = {}

static func _shader_v(bk: String, cs: Vector3i, as_: Vector3i, has_tex: bool) -> Shader:
	var key: = "%s|%d,%d,%d|%d,%d,%d|%d" % [bk, cs.x, cs.y, cs.z, as_.x, as_.y, as_.z, 1 if has_tex else 0]
	if _shaders_v.has(key):
		return _shaders_v[key]
	var code: = _shader(bk).code
	code = code.replace("uniform bool has_tex = false;", "const bool has_tex = %s;" % ("true" if has_tex else "false"))
	code = code.replace("uniform ivec3 cs = ivec3(2, 0, 2);", "const ivec3 cs = ivec3(%d, %d, %d);" % [cs.x, cs.y, cs.z])
	code = code.replace("uniform ivec3 as_ = ivec3(2, 0, 2);", "const ivec3 as_ = ivec3(%d, %d, %d);" % [as_.x, as_.y, as_.z])
	var sh: = Shader.new()
	sh.code = code
	_shaders_v[key] = sh
	return sh


static func _warm_variants(any: Node) -> void :
	if any == null or not is_instance_valid(any) or not any.is_inside_tree():
		return
	var cam: = any.get_viewport().get_camera_3d()
	if cam == null:
		return
	var holder: = Node3D.new()
	any.get_tree().root.add_child(holder)
	holder.global_transform = cam.global_transform.translated_local(Vector3(0, 0, -1.0))
	for key in _shaders_v.keys():
		if _variants_warmed.has(key):
			continue
		_variants_warmed[key] = true
		var am: = ArrayMesh.new()
		var arr: = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0), Vector3(0.001, 0, 0), Vector3(0, 0.001, 0)])
		arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		arr[Mesh.ARRAY_COLOR] = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0)])
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var m: = ShaderMaterial.new()
		m.shader = _shaders_v[key]
		m.render_priority = mat_priority
		am.surface_set_material(0, m)
		var mi: = MeshInstance3D.new()
		mi.mesh = am
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)
	any.get_tree().create_timer(0.3).timeout.connect( func(): if is_instance_valid(holder): holder.queue_free())

static var _load_fail: = {}


static var dev_nodraw: = false
static var dev_flat: = false
static var _flat_shader: Shader = null
var efp_name: = ""

static var srgb_blend: = RenderingServer.get_current_rendering_method() == "gl_compatibility"
static var gains_off: = RenderingServer.get_current_rendering_method() == "gl_compatibility"

static func set_srgb_blend(on: bool) -> void :
	srgb_blend = on
	_shaders.clear()
	_shaders_v.clear()
	_variants_warmed.clear()
	_mats.clear()
static var no_inst: = RenderingServer.get_current_rendering_method() == "gl_compatibility"
var _gains_v: = Vector2.ONE
static var pilot: = true
static var gain_x: = 2.0
static var prof: = {}
static var _cfill: = PackedColorArray()
static var phase_spread: = true
static var _phase_n: = 0
var _phase_ms: = 0.0


static var use_native: = false
static var _nat_tex: = {}
static var _nat_st: = {}

static func native_available() -> bool:
	return ClassDB.class_exists("EfpNative")

static func _native_sim(f: Dictionary, key: String, scale: float, seed_v: int):
	if not native_available():
		return null
	var NC = ClassDB.instantiate("EfpNative")
	if NC == null:
		return null
	if not ClassDB.class_call_static("EfpNative", "has_template", key):
		p_crumb("fx2 native register " + key)
		ClassDB.class_call_static("EfpNative", "register_template", key, _native_desc(f))
		_nat_pure[key] = _native_pure(Sim._template(f))
	var rs: = float(f.rootScale) if bool(f.hasRootScale) else 1.0
	p_nat_keep(key, f, rs)
	if not NC.setup(key, (rs if rs > 0.0 else 1.0) * scale, 255, seed_v):
		return null
	return NC

static func _native_desc(f: Dictionary) -> Dictionary:
	var tmp = load("res://scripts/fx2/fx2_effect.gd").new()
	var root: Dictionary = _native_node(Sim._template(f), tmp)
	tmp.free()
	return {"root": root, "last_only": str(f.version) == "0013" and (int(f.ints0013[0]) & 1) != 0}

static func _native_pure(nd) -> bool:
	if nd.render != Sim.Render.NONE and not (_blend_key(int(nd.blend[0]), int(nd.blend[1])) in ["add_a", "add_1"]):
		return false
	for c in nd.children:
		if not _native_pure(c):
			return false
	return true

static func _native_node(nd, tmp) -> Dictionary:
	var ops: Array = []
	var oi: = {}
	for op in nd.ops:
		oi[op] = ops.size()
		var quads: Array = []
		for q in op.quads:
			quads.append(PackedFloat64Array(q))
		ops.append({"name": int(op.name), "v": op.v, "val": op.val, "cone": PackedFloat64Array(op.cone), "f": op.f, 
			"has_mat": op.has_mat, "mat": op.mat, "mats": op.mats, "vecs": op.vecs, "quads": quads})
	var table: Array = []
	for row in nd.table:
		var pr: = PackedInt32Array()
		for e in row:
			pr.append(int(oi[e[0]]))
			pr.append(int(e[1]))
		table.append(pr)
	var tl: String = nd.tex.to_lower()
	if not _nat_tex.has(tl):
		_nat_tex[tl] = _nat_tex.size()
	var sk: = str([nd.cull, nd.blend[0], nd.blend[1], nd.cstage[0], nd.cstage[1], nd.cstage[2], nd.astage[0], nd.astage[1], nd.astage[2]])
	if not _nat_st.has(sk):
		_nat_st[sk] = _nat_st.size()
	var mid: = 0
	if nd.render != Sim.Render.NONE:
		if nd.mat_ref == null:
			nd.mat_ref = tmp._material(nd)
		mid = (nd.mat_ref as Object).get_instance_id()
	var md = null
	if nd.render == Sim.Render.MESH and nd.mesh != "":
		md = Bin.load_bms(particles_dir + "meshes/" + nd.mesh.get_file().to_lower())
	var plate: bool = nd.render == Sim.Render.PLATE or (nd.render == Sim.Render.MESH and md == null and nd.mesh == "")
	var ex: Array = _PLATE_EX if plate else (_expand(md, nd.mesh) if md != null else [PackedVector3Array(), PackedVector2Array()])
	var ch: Array = []
	for c in nd.children:
		ch.append(_native_node(c, tmp))
	return {"L": nd.L, "life": int(nd.life), "has_emit": nd.has_emit, "em_start": nd.em_start, "em_dur": nd.em_dur, 
		"em_int": nd.em_int, "em_per": nd.em_per, "em_max": nd.em_max, "save_rot": nd.save_rot, "save_pos": nd.save_pos, 
		"has_rvel": nd.has_rvel, "has_srv": nd.has_srv, "lk_trans": nd.lk_trans, "lk_orbit": nd.lk_orbit, "lk_rot": nd.lk_rot, 
		"lk_vel": nd.lk_vel, "view": int(nd.view), "render": int(nd.render), "hidden": nd.hidden or _orig_missing(nd), 
		"has_scale_graph": nd.has_scale_graph, "scale_graph": nd.scale_graph, "ops": ops, "table": table, "children": ch, 
		"mid": mid, "tex_id": int(_nat_tex[tl]), "st_id": int(_nat_st[sk]), "plate": plate, 
		"skip": ( not plate) and md == null, "ex_v": ex[0], "ex_uv": ex[1]}


const NATIVE_BIN: = {"android": ["res://native/efpnative.android.arm64.so.bin", "e0916c2604fdf026440e6bf93fc342b040fcf777b59505e4ddbcff8930da690c", ".so", "android.arm64"], 
	"windows": ["res://native/efpnative.windows.x86_64.dll.bin", "203393d0c5299d5fa9c8d2cb4d63086530e1b23b8df35bb1f037c150a4467d5c", ".dll", "windows.x86_64"], 
	"android_x86_64": ["res://native/efpnative.android.x86_64.so.bin", "9986b787b1b9365a9705c46ea5bdd3457f83e25cf0c410867d35e7765cd87a0e", ".so", "android.x86_64"]}
static var _nat_tried: = false
static var native_loaded: = false

static func _native_boot() -> void :
	_nat_tried = true
	if not native_force:
		if not OS.has_feature("template"):
			print("JOBSRO fx2 native: not tried (editor binary)")
			return
	var key: = ""
	if OS.get_name() == "Android" and OS.has_feature("arm64"):
		key = "android"
	elif OS.get_name() == "Android" and OS.has_feature("x86_64"):
		key = "android_x86_64"
	elif OS.get_name() == "Windows" and OS.has_feature("x86_64"):
		key = "windows"
	if key == "" or native_available():
		native_loaded = native_available() and p_native_api_ok()
		use_native = native_loaded
		if native_loaded:
			ClassDB.class_call_static("EfpNative", "set_interp", interp_on)
			print("JOBSRO fx2 native: C++ preloaded (api %d)" % p_native_api())
		elif key == "" and not native_available():
			print("JOBSRO fx2 native: no library for this platform (%s)" % OS.get_name())
		return
	if key == "android" and Engine.has_meta(&"jobsro_apk_native"):
		p6_native_apk()
		return
	var info: Array = NATIVE_BIN[key]
	if not FileAccess.file_exists(info[0]):
		print("JOBSRO fx2 native: no library in the packs")
		return
	var data: = FileAccess.get_file_as_bytes(info[0])
	var hc: = HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(data)
	var sha: = hc.finish().hex_encode()
	if sha != str(info[1]):
		print("JOBSRO fx2 native: checksum mismatch - GDScript FX2")
		return
	DirAccess.make_dir_recursive_absolute("user://native")
	var lib: = "user://native/efpnative_%s%s" % [sha.substr(0, 12), info[2]]
	if not FileAccess.file_exists(lib) or FileAccess.get_file_as_bytes(lib).size() != data.size():
		var fw: = FileAccess.open(lib, FileAccess.WRITE)
		if fw == null:
			print("JOBSRO fx2 native: cannot write ", lib)
			return
		fw.store_buffer(data)
		fw.close()
	var cfg: = "user://native/efpnative_%s.gdextension" % sha.substr(0, 12)
	var fc: = FileAccess.open(cfg, FileAccess.WRITE)
	if fc == null:
		return
	fc.store_string("[configuration]\nentry_symbol = \"efpnative_init\"\ncompatibility_minimum = \"4.4\"\n\n[libraries]\n%s = \"%s\"\n" % [info[3], ProjectSettings.globalize_path(lib)])
	fc.close()
	p_crumb("fx2 native load %s" % lib.get_file())
	var err = GDExtensionManager.load_extension(cfg)
	p_crumb("fx2 native load done err %s class %s" % [str(err), str(native_available())])
	native_loaded = native_available() and p_native_api_ok()
	use_native = native_loaded
	if native_loaded:
		ClassDB.class_call_static("EfpNative", "set_interp", interp_on)
	print("JOBSRO fx2 native: ", "C++ loaded" if native_loaded else "load failed (%s) - GDScript FX2" % str(err))
static var native_force: = false
var _native: = false
static var _bench: Node = null

static func _bp(key: String, us: int) -> void :
	if _bench == null:
		var ml: = Engine.get_main_loop() as SceneTree
		_bench = ml.root.get_node_or_null("Bench") if ml != null else null
		if _bench == null:
			return
	_bench.padd(key, us)


static var global_batch: = true
static var _nat_pure: = {}
static var _batcher: Node = null
static var _gmats: = {}
var _global: = false
var _gx_last: = Transform3D()

func _exit_tree() -> void :
	if _global and fx != null:
		fx.leave_global()


static func _gmat(mid: int) -> Material:
	if _gmats.has(mid):
		return _gmats[mid]
	var src = instance_from_id(mid)
	if not (src is ShaderMaterial):
		return null
	var m: ShaderMaterial = (src as ShaderMaterial).duplicate()
	var code: String = m.shader.code
	if code.find("instance uniform vec2 fx_gains") >= 0:
		var sh: = Shader.new()
		sh.code = code.replace("instance uniform vec2 fx_gains = vec2(1.0);", "#define fx_gains UV2")
		m.shader = sh
	m.render_priority = (src as ShaderMaterial).render_priority + gmat_prio
	_gmats[mid] = m
	return m
static var gmat_prio: = 0



var owner_ent: Node = null

func _owner_hidden() -> bool:
	if not is_instance_valid(owner_ent):
		owner_ent = null
		return false
	if bool(owner_ent.get("p398_lite")) or bool(owner_ent.get("p398_hidden")):
		return true
	return owner_ent is Node3D and not (owner_ent as Node3D).is_visible_in_tree()
var _was_hidden: = false
static var default_gain: = 3.0



static var _alpha_all: = {}

func _alpha_hides_all() -> bool:
	if _alpha_all.has(efp_name):
		return _alpha_all[efp_name]
	var ok: = p_alpha_of(Bin.load_efp(particles_dir + efp_name))
	_alpha_all[efp_name] = ok
	return ok

static func p_alpha_of(f) -> bool:
	var ok: = true
	if f == null:
		ok = false
	else:
		var stack: Array = [Sim._template(f)]
		while ok and not stack.is_empty():
			var nd = stack.pop_back()
			if nd.render != Sim.Render.NONE:
				var has_diff: = false
				for op in nd.ops:
					if op.name == Sim.Cmd.SET_GRAPH_DIFFUSE:
						has_diff = true
						break
				if not has_diff:
					ok = false
			stack.append_array(nd.children)
	return ok




static var soft_mode: = 3
const SOFT_BG: = 0.09
static var interp_on: = true
static var _bg_ok: = false
static func set_soft(mode: int, bg: = 0.15) -> void :
	var sb: = 1.055 * pow(maxf(bg, 0.0), 1.0 / 2.4) - 0.055 if bg > 0.0031308 else bg * 12.92
	if not _bg_ok:
		_bg_ok = true
		RenderingServer.global_shader_parameter_add(&"fx2_bg", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, bg)
		RenderingServer.global_shader_parameter_add(&"fx2_bgv", RenderingServer.GLOBAL_VAR_TYPE_VEC2, Vector2(bg, sb))
	RenderingServer.global_shader_parameter_set(&"fx2_bg", bg)
	RenderingServer.global_shader_parameter_set(&"fx2_bgv", Vector2(bg, sb))
	if mode == soft_mode:
		return
	soft_mode = mode
	_shaders.clear()
	_shaders_v.clear()
	_variants_warmed.clear()
	for m in _mats.values():
		var v = (m as Material).get_meta(&"fx2v", null)
		if v is Array:
			(m as ShaderMaterial).shader = _shader_v(v[0], v[1], v[2], v[3])
	for mid in _gmats.keys():
		var src = instance_from_id(mid)
		if src is ShaderMaterial:
			var sh: = Shader.new()
			sh.code = (src as ShaderMaterial).shader.code.replace("instance uniform vec2 fx_gains = vec2(1.0);", "#define fx_gains UV2")
			(_gmats[mid] as ShaderMaterial).shader = sh




const ORIG_MISSING_TEX: = {"sb_01": true, "sb_02": true, "sb_03": true, "ab": true, "c-p256-wr": true, "c-r": true}
static func _orig_missing(nd) -> bool:
	return nd.tex != "" and ORIG_MISSING_TEX.has(str(nd.tex).get_file().get_basename().to_lower())







static func p_soft_unity() -> bool:
	return soft_mode != 0





const P_NATIVE_API: = 3

static func p_native_api() -> int:
	if not native_available():
		return 0
	if ClassDB.class_has_method("EfpNative", "api_version"):
		return int(ClassDB.class_call_static("EfpNative", "api_version"))
	return 1

static func p_native_api_ok() -> bool:
	var v: = p_native_api()
	if v != P_NATIVE_API and not (v in [1, 2] and OS.get_name() == "iOS"):
		print("JOBSRO fx2 native: library api %d != script api %d - GDScript FX2" % [v, P_NATIVE_API])
		return false
	return true







static var p_nat_rs: = {}
static var p_nat_mats: = {}

static func p_nat_keep(key: String, f: Dictionary, rs: float) -> void :
	if p_nat_rs.has(key):
		return
	p_nat_rs[key] = rs if rs > 0.0 else 1.0
	if not _alpha_all.has(key):
		_alpha_all[key] = p_alpha_of(f)
	var stack: Array = [Sim._template(f)]
	while not stack.is_empty():
		var nd = stack.pop_back()
		if nd.mat_ref != null:
			p_nat_mats[(nd.mat_ref as Object).get_instance_id()] = nd.mat_ref
		stack.append_array(nd.children)
		nd.children = []
		nd.parent = null
	f.erase("__tpl")
	Bin._cache.erase(particles_dir + key)

static func p_native_register(key: String, f: Dictionary) -> void :
	if not native_available() or p_nat_rs.has(key):
		return
	if not ClassDB.class_call_static("EfpNative", "has_template", key):
		p_crumb("fx2 native register " + key)
		ClassDB.class_call_static("EfpNative", "register_template", key, _native_desc(f))
		_nat_pure[key] = _native_pure(Sim._template(f))
	p_nat_keep(key, f, float(f.rootScale) if bool(f.hasRootScale) else 1.0)

static func p_native_setup(key: String, scale: float, seed_v: int):
	var NC = ClassDB.instantiate("EfpNative")
	if NC == null:
		return null
	if not NC.setup(key, float(p_nat_rs[key]) * scale, 255, seed_v):
		return null
	return NC


static func p_crumb(s: String) -> void :
	var b = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Bench") if Engine.get_main_loop() is SceneTree else null
	if b != null and b.has_method("p20zf_crumb"):
		b.p20zf_crumb(s)


func _notification(what: int) -> void :
	if what == NOTIFICATION_ENTER_TREE:
		p_live_n += 1
		add_to_group(&"fx2_live")
	elif what == NOTIFICATION_EXIT_TREE:
		p_live_n = maxi(0, p_live_n - 1)
	if what == NOTIFICATION_PREDELETE and fx != null and not _native and fx.has_method("dispose"):
		fx.dispose()


static func p_zone_flush() -> void :
	if not use_native or not ClassDB.class_has_method("EfpNative", "trim_pool"):
		return
	p_crumb("fx2 pool trim")
	var freed: = int(ClassDB.class_call_static("EfpNative", "trim_pool"))
	print("JOBSRO fx2 pool trim %.1f MB, C++ templates %d, efp parses kept %d" % [freed / 1048576.0, p_nat_rs.size(), Bin._cache.size()])






const P_BATCH_MAX: = 192

static func p_batch_room() -> bool:
	if _batcher == null or not is_instance_valid(_batcher):
		return true
	var bm = _batcher.get("mesh")
	return bm == null or (bm as Mesh).get_surface_count() < P_BATCH_MAX


var p_half: = false
var p_half_ofs: = 0
var p_half_dt: = 0.0



func _process(dt: float) -> void :
	var p_t0: = Time.get_ticks_usec()
	p_process_body(dt)
	_bp("fx2_node", Time.get_ticks_usec() - p_t0)


static func play(parent: Node, efp_path: String, xform: Transform3D, scale: = 1.0, seed_v: = 1, group: = ""):
	var p_t0: = Time.get_ticks_usec()
	var n = p_play_body(parent, efp_path, xform, scale, seed_v, group)
	_bp("fx2_spawn", Time.get_ticks_usec() - p_t0)
	if p_spawnlog:
		print("JOBSRO fxspawn fx2 %s t=%d ok=%s" % [efp_path.get_file(), Time.get_ticks_msec(), str(n != null)])
	return n









static var p_mc_on: = true
static var p_mc_dbg: = false
static var p_mc_dbg_n: = 0
static var p_mc_list: Array = []
static var p_mc_fx: Array = []
static var p_mc_frame: = -1
static var _p_mc_ok: = -1
static var _p_mc_drv: Node = null
static var _p_mc_started: = false
var _p_mc_cb: = Basis()

static func p_mc_ok() -> bool:
	if _p_mc_ok < 0:
		_p_mc_ok = 1 if ClassDB.class_exists("EfpNative") and ClassDB.class_has_method("EfpNative", "run_frame") else 0
	return _p_mc_ok == 1


static func p_mc_workers() -> int:
	return clampi(OS.get_processor_count() - 2, 0, 4)





static func p_mc_pool() -> Array:
	if OS.get_name() != "Android":
		return [p_mc_workers(), 0]
	var fq: Array = []
	for c in mini(OS.get_processor_count(), 32):
		var f: = FileAccess.open("/sys/devices/system/cpu/cpu%d/cpufreq/cpuinfo_max_freq" % c, FileAccess.READ)
		var v: = int(f.get_line().strip_edges()) if f != null else 0
		if v <= 0:
			return [p_mc_workers(), 0]
		fq.append(v)
	if fq.is_empty() or fq.min() == fq.max():
		return [p_mc_workers(), 0]
	var lo: int = fq.min()
	var mask: = 0
	var n: = 0
	for c in fq.size():
		if fq[c] == lo:
			mask |= 1 << c
			n += 1
	return [clampi(n, 1, 6), mask]

static func p_mc_ensure() -> void :
	if not p_mc_ok():
		return
	if not _p_mc_started:
		_p_mc_started = true
		var pool: = p_mc_pool()
		ClassDB.class_call_static("EfpNative", "set_workers", int(pool[0]), int(pool[1]))
		print("JOBSRO fx2 mt workers %d mask 0x%x (cpus %d)" % [int(pool[0]), int(pool[1]), OS.get_processor_count()])
	if _p_mc_drv == null or not is_instance_valid(_p_mc_drv):
		_p_mc_drv = load("res://scripts/fx2/fx2_mc.gd").new()
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_p_mc_drv)

func p_mc_queue(target: int) -> void :
	var pf: = Engine.get_process_frames()
	if pf != p_mc_frame:
		if not p_mc_list.is_empty():
			p_mc_drive()
		p_mc_frame = pf
		var cam0: = get_viewport().get_camera_3d()
		ClassDB.class_call_static("EfpNative", "set_frustum", cam0.get_frustum() if cam0 != null else [])
	var k: = maxi(target - _tick_idx, 0)
	_tick_idx = maxi(_tick_idx, target)
	if k > 0:
		fx.set_tick_time((_tick_idx * TICK * 1000.0 + _phase_ms) / 1000.0)
	if _global and global_transform != _gx_last:
		_gx_last = global_transform
		fx.set_global_xform(_gx_last)
	var cam: = get_viewport().get_camera_3d()
	var cb: = (global_transform.basis.inverse() * cam.global_transform.basis) if cam != null else Basis.IDENTITY
	var fl: = 0
	if draw_always or _dirty or not cb.is_equal_approx(_last_cb):
		fl |= 1
	if cam == null:
		fl |= 2
	if _tick_idx % 10 == 0:
		fl |= 4
	var bb: = AABB()
	if _im.get_surface_count() > 0 and not (p_box_ok() and not fx.has_last_box()):
		fl |= 8
		bb = global_transform * p_box().grow(1.0)
	var s: float = fx.S()
	var c: = _cam_native()
	fx.queue_frame(k, 2 if _global else 1, c[0], c[1], c[2], s * U, s, U, _im, no_inst, _gains_v, global_transform, fl, bb)
	_p_mc_cb = cb
	p_mc_list.append(self)
	p_mc_fx.append(fx)


static func p_mc_drive() -> void :
	if p_mc_list.is_empty():
		return
	var t0: = Time.get_ticks_usec()
	var nodes: Array = []
	var fxs: Array = []
	for i in p_mc_list.size():
		var n = p_mc_list[i]
		if is_instance_valid(n) and not n.killed and not n.is_queued_for_deletion():
			nodes.append(n)
			fxs.append(p_mc_fx[i])
	p_mc_list.clear()
	p_mc_fx.clear()
	var res: Array = ClassDB.class_call_static("EfpNative", "run_frame", fxs) if not fxs.is_empty() else []
	for i in nodes.size():
		var n = nodes[i]
		var r = res[i]
		if r is bool:
			if n.on_end.is_valid():
				n.on_end.call()
			if n._global:
				n.fx.leave_global()
			n.queue_free()
			continue
		if r is ArrayMesh:
			n._im = r
			n.mesh = r
		elif int(r) == -3:
			continue
		elif int(r) == -2:
			n._dirty = true
			continue
		n._last_cb = n._p_mc_cb
		n._dirty = false
		if n._global:
			n._gx_last = n.global_transform
		elif not n.visible:
			n.visible = true
		prof["draws"] = int(prof.get("draws", 0)) + 1
	_bp("fx2_mc", Time.get_ticks_usec() - t0)




static var _p_box_ok: = -1

static func p_box_ok() -> bool:
	if _p_box_ok < 0:
		_p_box_ok = 1 if ClassDB.class_exists("EfpNative") and ClassDB.class_has_method("EfpNative", "get_last_box") else 0
	return _p_box_ok == 1

func p_box() -> AABB:
	if _native and p_box_ok() and fx.has_last_box():
		return fx.get_last_box()
	return _im.get_aabb()






const P_RIGID: = ["skill_cast_foot_heal_a.efp", "skill_cast_foot_earth_a.efp"]
var _p_rigid: = -1
var _p_rigid_o: = Vector3.INF
var _p_rigid_n: = Vector3.ZERO

func p_rigid_on() -> bool:
	if _p_rigid < 0:
		_p_rigid = 1 if P_RIGID.has(String(efp_name).get_file().to_lower()) else 0
	return _p_rigid == 1


func p_rigid_move(o: Vector3) -> void :
	if _p_rigid_o == Vector3.INF:
		_p_rigid_o = o
		_p_rigid_n = global_position
		_p_rigid_wait = Vector2(o.x - _p_rigid_n.x, o.z - _p_rigid_n.z).length() > P_RIGID_AT
		return
	if _p_rigid_wait:
		if Vector2(o.x - _p_rigid_n.x, o.z - _p_rigid_n.z).length() > P_RIGID_AT:
			return
		_p_rigid_wait = false
		_p_rigid_o = Vector3(_p_rigid_n.x, o.y, _p_rigid_n.z)
	var p: = _p_rigid_n + (o - _p_rigid_o)
	if p != global_position:
		global_position = p





const P_RIGID_AT: = 0.3
var _p_rigid_wait: = false


static var p_spawnlog: = false
var p_owner_hid: = false







static var p_live_n: = 0
static var p_orphan_kills: = 0
var p_owner_set: = false
var p_driver_set: = false

func p_orphan_check() -> bool:
	if not p_owner_set and owner_ent != null:
		p_owner_set = true
	if not p_driver_set and driver.is_valid():
		p_driver_set = true
	if fx == null or not fx.hold:
		return false
	var gone: = false
	if p_owner_set and (owner_ent == null or not is_instance_valid(owner_ent) or not (owner_ent as Node).is_inside_tree()):
		gone = true
	elif p_driver_set and not driver.is_valid() and not has_meta(&"fx2r_keep"):
		gone = true
	if gone:
		p_orphan_kills += 1
		kill()
	return gone




static func p6_native_apk() -> void :
	var m: Dictionary = Engine.get_meta(&"jobsro_apk_native", {})
	var lib: = str(m.get("path", ""))
	if lib == "" or not FileAccess.file_exists(lib):
		print("JOBSRO fx2 native: the APK copy is missing - GDScript FX2")
		return
	var cfg: = "user://native/apk_efpnative_%s.gdextension" % str(m.get("sha", "x")).substr(0, 12)
	var fc: = FileAccess.open(cfg, FileAccess.WRITE)
	if fc == null:
		return
	fc.store_string("[configuration]\nentry_symbol = \"efpnative_init\"\ncompatibility_minimum = \"4.4\"\n\n[libraries]\nandroid.arm64 = \"%s\"\n" % ProjectSettings.globalize_path(lib))
	fc.close()
	p_crumb("fx2 native load %s (apk)" % lib.get_file())
	var err = GDExtensionManager.load_extension(cfg)
	p_crumb("fx2 native load done err %s class %s" % [str(err), str(native_available())])
	native_loaded = native_available() and p_native_api_ok()
	use_native = native_loaded
	if native_loaded:
		ClassDB.class_call_static("EfpNative", "set_interp", interp_on)
	print("JOBSRO fx2 native: ", "C++ loaded from the APK" if native_loaded else "APK load failed (%s) - GDScript FX2" % str(err))
