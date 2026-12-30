class_name FxInstance
extends RefCounted












const V1: = 50.0
const SORT_STEP: = 50.0
const F: = 20


static func rnd() -> float:
	return FxRand.next()

static func ball(r: Vector3) -> Vector3:
	var i: = 0.0
	var a: = 0.0
	var o: = 0.0
	var ok: = false
	for e in 16:
		i = rnd() * 2.0 - 1.0
		a = rnd() * 2.0 - 1.0
		o = rnd() * 2.0 - 1.0
		if i * i + a * a + o * o <= 1.0:
			ok = true
			break
	if not ok:
		var l: = sqrt(i * i + a * a + o * o)
		if l == 0.0:
			l = 1.0
		i /= l
		a /= l
		o /= l
	return Vector3(i * r.x, a * r.y, - o * r.z)

static func cone(c: Dictionary) -> Vector3:
	var n: float = rnd() * (c.maxR - c.minR) + c.minR
	var r: float = rnd() * c.angle
	var i: = rnd() * TAU
	var a: = - n * sin(r)
	var o: = n * cos(r)
	return Vector3(a * cos(i), o, - a * sin(i))


static func win_disp(is_force: bool, first: float, span: float, r: float) -> float:
	if is_force:
		var e: = minf(maxf(r - first, 0.0), span)
		return 0.5 * e * (e + 1.0) + span * maxf(0.0, r - first - span)
	return maxf(0.0, r - first)


static func win_rate(is_force: bool, first: float, span: float, r: float) -> float:
	if is_force:
		return minf(maxf(r - first, 0.0), span)
	return 1.0 if r >= first else 0.0


class LeafRt:
	var L: FxGraph.LeafT
	var T: FxGraph.LeafTables
	var node: Node3D
	var mmi: MultiMeshInstance3D
	var mm: MultiMesh
	var mm_rid: RID
	var view: = 0
	var bb: = false
	var vbill: = false
	var is_plate: = true
	var births: = PackedFloat32Array()
	var n: = 0
	var life: = 1
	var cycle: = PackedInt32Array()
	var vis: = PackedByteArray()
	var pos0: = PackedVector3Array()
	var vel0: = PackedVector3Array()
	var force: = PackedVector3Array()
	var held: = PackedVector3Array()
	var vrot: Array = []
	var nw: = 0
	var wop: = PackedInt32Array()
	var wfirst: = PackedFloat32Array()
	var wspan: = PackedFloat32Array()
	var wforce: = PackedByteArray()
	var wvec: = PackedVector3Array()
	var buf: = PackedFloat32Array()
	var alive: = 0
	var last_d: = PackedInt32Array()
	var mov: = PackedByteArray()
	var last_basis: = Basis()
	var last_alpha: = -1.0
	var last_tick: = -1
	var moving_alive: = 0

	var spin_tab: = PackedVector4Array()
	var mrot_tab: Array = []
	var slide_tab: = PackedVector4Array()
	var tint_tab: = PackedColorArray()
	var scale_tab: = PackedVector3Array()
	var hd: = false
	var hs: = false
	var rs: = false
	var att: = 0.0


	var gpu: = false
	var stride: = 12
	var last_xf: = Transform3D()
	var last_b: = Vector4(-1, -1, -1, -1)

	func gpu_setup() -> void :
		var flags: = 0
		if T.has_diffuse:
			flags |= 1
		if T.has_scale:
			flags |= 2
		if L.random_scale:
			flags |= 4
		if is_plate and not T.spin.is_empty():
			flags |= 8
		if not T.slide.is_empty():
			flags |= 16
		var use_mrot: = ( not is_plate) and ( not vbill) and not T.mesh_rot.is_empty()
		if use_mrot:
			flags |= 32
		var wd: = Vector4.ZERO
		for w in mini(nw, 2):
			flags |= 256 << w
			if wforce[w] == 1:
				flags |= 64 << w
			wd[w * 2] = wfirst[w]
			wd[w * 2 + 1] = wspan[w]
		if p128_follow:
			flags |= 512
		if p225_wb:
			flags |= 1024 | (2048 if p225_q == 1 else 0) | (4096 if p225_q == 2 else 0) | (8192 if p225_o == 2 else 0)
			if p227_anc != null:
				flags |= 32768
		elif p226_m3:
			flags |= 16384 | (2048 if p225_q == 1 else 0) | (4096 if p225_q == 2 else 0)
		var base: = FxMat.table_base(T, is_plate, use_mrot)
		FxMat.iparam(mmi, &"fx_c", Vector4(base, flags, 0, 0))
		FxMat.iparam(mmi, &"fx_d", wd)
		for k in n:
			buf[k * stride + 3] = births[k]
			buf[k * stride + 2] = 1.0
			buf[k * stride + 6] = 1.0
			buf[k * stride + 10] = 1.0

	func gpu_start(start_ticks: float, loop: bool, frz: = false) -> void :
		FxMat.iparam(mmi, &"fx_a", Vector4(start_ticks, life, 1.0 if loop else (2.0 if frz else 0.0), L.attraction))
		last_xf = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
		last_b = Vector4(-1, -1, -1, -1)

	func gpu_update(t: float, loop: bool, flip_x: bool, alpha_mul: float, cm, frz: = false) -> void :
		var ng: = node.global_transform
		if ng != last_xf:
			last_xf = ng
			var b: = ng.basis
			FxMat.iparam(mmi, &"fx_r0", Vector4(b.x.x, b.y.x, b.z.x, ng.origin.x))
			FxMat.iparam(mmi, &"fx_r1", Vector4(b.x.y, b.y.y, b.z.y, ng.origin.y))
			FxMat.iparam(mmi, &"fx_r2", Vector4(b.x.z, b.y.z, b.z.z, ng.origin.z))
			mmi.global_transform = Transform3D(Basis.IDENTITY, ng.origin)
		if p227_anc != null and is_instance_valid(p227_anc):
			var fo: = p227_anc.global_transform.origin
			if fo != p227_last:
				p227_last = fo
				pass
		var bv: = Vector4(alpha_mul, 1, 1, 1) if cm == null else Vector4(alpha_mul, cm.r, cm.g, cm.b)
		if bv != last_b:
			last_b = bv
			FxMat.iparam(mmi, &"fx_b", bv)

		var tick: = int(floor(t))
		if tick == last_tick:
			return
		last_tick = tick
		if p247_anc != null:
			p247_live(ng)
		var lf: = float(life)
		var cnt: = 0
		var dirty: = false
		for k in n:
			var c: float = t - births[k]
			if c < 0.0:
				continue
			var l: = 0
			if loop:
				l = int(floor(c / lf))
			elif c >= lf and not frz:
				continue
			cnt += 1
			if l != cycle[k]:
				cycle[k] = l
				reseed(k, flip_x)
				var p0: Vector3 = pos0[k]
				var vf: Vector3 = vel0[k] + force[k]
				var h: Vector3 = held[k]
				var base: = k * stride
				var cb: = Basis.IDENTITY
				if p226_m3 and k < p226_cp.size() and p226_cp[k] > 0 and p226_cp[k] < p226_C.size():

					var cj: Transform3D = p226_C[p226_cp[k]]
					p0 = cj * p0
					vf = cj.basis * vf
					cb = cj.basis
				var bw: = Basis.IDENTITY
				if p225_wb:



					bw = ng.basis
					vf = bw * vf
					var ao: = Vector3.ZERO
					if p227_anc != null and is_instance_valid(p227_anc):
						ao = p227_anc.global_transform.origin
					if p225_o == 2:
						p0 = bw * p0
						buf[base + 16] = ng.origin.x - ao.x
						buf[base + 17] = ng.origin.y - ao.y
						buf[base + 18] = ng.origin.z - ao.z
					else:
						p0 = ng * p0 - ao
				if p225_q > 0:
					var qbb: = bw * cb
					var q: = qbb.orthonormalized().get_rotation_quaternion()


					if q.w < 0.0:
						q = - q
					if qbb.determinant() < 0.0:
						q = - q
						if q.w == 0.0:
							q.w = -1e-07
					var qb: = base + (12 if p225_q == 1 else 16)
					buf[qb] = q.x
					buf[qb + 1] = q.y
					buf[qb + 2] = q.z
					buf[qb + 3] = q.w
				bw = bw * cb
				if nw > 0:
					var w0: Vector3 = bw * wvec[k * nw]
					buf[base + 12] = w0.x
					buf[base + 13] = w0.y
					buf[base + 14] = w0.z
					if nw > 1:
						var w1: Vector3 = bw * wvec[k * nw + 1]
						buf[base + 16] = w1.x
						buf[base + 17] = w1.y
						buf[base + 18] = w1.z
				buf[base] = p0.x
				buf[base + 1] = vf.x
				buf[base + 2] = h.x
				buf[base + 4] = p0.y
				buf[base + 5] = vf.y
				buf[base + 6] = h.y
				buf[base + 8] = p0.z
				buf[base + 9] = vf.z
				buf[base + 10] = h.z
				if p128_follow:
					buf[base + 7] = atan2(ng.basis.z.x, ng.basis.z.z)
				dirty = true
		alive = cnt
		if dirty:
			RenderingServer.multimesh_set_buffer(mm_rid, buf)
		var vis_now: = cnt > 0
		if mmi.visible != vis_now:
			mmi.visible = vis_now

	func prepare() -> void :
		spin_tab = T.spin if is_plate else PackedVector4Array()
		mrot_tab = []
		if not is_plate and not vbill:
			for q in T.mesh_rot:
				mrot_tab.append(Basis(q))
		slide_tab = T.slide
		tint_tab = T.tint
		scale_tab = T.scale
		hd = T.has_diffuse
		hs = T.has_scale
		rs = L.random_scale
		att = L.attraction

	func reset() -> void :
		cycle.fill(-1)
		vis.fill(1)
		last_d.fill(-1)
		last_alpha = -1.0
		last_tick = -1
		moving_alive = 0


	func reseed(k: int, flip_x: bool) -> void :
		var p0: = Vector3.ZERO
		var v0: = Vector3.ZERO
		var f0: = Vector3.ZERO
		var slot: = 0
		var ops: Array = L.ops
		for i in ops.size():
			var op: Dictionary = ops[i]
			var typ: int = op.type
			var windowed: bool = slot < nw and wop[slot] == i
			match op.kind:
				"pos":
					if typ % 3 != 2:
						var v: Vector3 = op.vec
						if flip_x:
							v.x = - v.x
						if typ % 3 == 1:
							p0 = v
						else:
							p0 += v
				"sphere":
					var r: = FxInstance.ball(op.vec)
					if typ == 0:
						p0 = r
					else:
						p0 += r
				"conePos":
					p0 += FxInstance.cone(op.cone)
				"vel":
					if typ != 3:
						if windowed:
							wvec[k * nw + slot] = op.vec
						else:
							v0 = op.vec
				"coneVel":
					if typ != 3:
						var r2: = FxInstance.cone(op.cone)
						if windowed:
							wvec[k * nw + slot] = r2
						else:
							v0 = r2
				"force":
					if typ != 3:
						if windowed:
							wvec[k * nw + slot] = op.vec
						else:
							f0 += op.vec
				"coneForce":
					if typ != 3:
						var r3: = FxInstance.cone(op.cone)
						if windowed:
							wvec[k * nw + slot] = r3
						else:
							f0 += r3
			if windowed:
				slot += 1
		p0 += p237_s
		v0 += p237_v
		pos0[k] = p0
		vel0[k] = v0
		force[k] = f0
		mov[k] = 1 if (nw > 0 or L.attraction != 0.0 or v0 != Vector3.ZERO or f0 != Vector3.ZERO) else 0
		if L.random_scale:
			var s: = FxInstance.rnd()
			var h: = Vector3.ONE
			if L.scale_keys != null:
				h = Vector3(FxGraph._nz(FxGraph.key_scalar(L.scale_keys[0], s)), FxGraph._nz(FxGraph.key_scalar(L.scale_keys[1], s)), 
					FxGraph._nz(FxGraph.key_scalar(L.scale_keys[2], s)))
			elif L.scale_frames != null:
				var s4: = FxGraph.frames_vec(L.scale_frames, s, 1.0)
				h = Vector3(s4.x, s4.y, s4.z)
			held[k] = h


	func update(t: float, cam_pos, alpha_mul: float, loop: bool, cm, flip_x: bool, frz: = false) -> void :
		var ng: = Transform3D.IDENTITY
		var psx: = 1.0
		var psy: = 1.0
		var psz: = 1.0
		if bb or vbill:
			ng = node.global_transform
			psx = ng.basis.x.length()
			psy = ng.basis.y.length()
			psz = ng.basis.z.length()
		var full: = alpha_mul != last_alpha or vbill
		var reorigin: = false
		if bb and ng.basis != last_basis:
			if not ng.basis.get_scale().is_equal_approx(last_basis.get_scale()):
				full = true
			reorigin = true
			last_basis = ng.basis
		last_alpha = alpha_mul
		var tick: = int(floor(t))
		if tick == last_tick and not full and not reorigin and moving_alive == 0:
			if bb and alive > 0:
				mmi.global_transform = Transform3D(Basis.IDENTITY, ng.origin)
			return
		last_tick = tick
		var spin: = spin_tab
		var ns: = spin.size()
		var mrot: Array = mrot_tab
		var nm: = mrot.size()
		var slide: = slide_tab
		var nsl: = slide.size()
		var cmr: = 1.0
		var cmg: = 1.0
		var cmb: = 1.0
		if cm != null:
			cmr = cm.r
			cmg = cm.g
			cmb = cm.b
		var lf: = float(life)
		var cnt: = 0


		var dirty: = false
		var nmov: = 0
		for k in n:
			var base: = k * F
			var c: float = t - births[k]
			var l: = 0
			var u: = c
			var hide: = c < 0.0
			if not hide:
				if loop:
					l = int(floor(c / lf))
					u = c - l * lf
				elif u >= lf:
					if frz:
						u = lf - 0.001
					else:
						hide = true
			if hide:
				if vis[k] == 1:
					vis[k] = 0
					last_d[k] = -1
					dirty = true
					for q in 16:
						buf[base + q] = 0.0
				continue
			vis[k] = 1
			cnt += 1
			var fresh: = false
			if l != cycle[k]:
				cycle[k] = l
				reseed(k, flip_x)
				fresh = true
			if mov[k] == 1:
				nmov += 1
			var d: = clampi(int(floor(u)) - 1, 0, life - 1)
			if not full and not fresh and d == last_d[k]:
				if mov[k] == 0 and not reorigin:
					continue
				var mm2: = 1.0 if att == 0.0 else exp(att * u)
				var p2: Vector3 = (pos0[k] + (vel0[k] + force[k]) * u) * mm2
				for w in nw:
					var fs2: float = wfirst[w]
					var sp2: float = wspan[w]
					var r2: float
					if wforce[w] == 1:
						var e2: = minf(maxf(u - fs2, 0.0), sp2)
						r2 = 0.5 * e2 * (e2 + 1.0) + sp2 * maxf(0.0, u - fs2 - sp2)
					else:
						r2 = maxf(0.0, u - fs2)
					if r2 > 0.0:
						p2 += wvec[k * nw + w] * (r2 * mm2)
				if bb:
					p2 = ng.basis * p2
				buf[base + 3] = p2.x
				buf[base + 7] = p2.y
				buf[base + 11] = p2.z
				dirty = true
				continue
			last_d[k] = d
			dirty = true
			var m: = 1.0 if att == 0.0 else exp(att * u)
			var pos: Vector3 = (pos0[k] + (vel0[k] + force[k]) * u) * m
			for w in nw:
				var fs: float = wfirst[w]
				var spn: float = wspan[w]
				var r: float
				if wforce[w] == 1:
					var e: = minf(maxf(u - fs, 0.0), spn)
					r = 0.5 * e * (e + 1.0) + spn * maxf(0.0, u - fs - spn)
				else:
					r = maxf(0.0, u - fs)
				if r > 0.0:
					pos += wvec[k * nw + w] * (r * m)
			var tr: = 1.0
			var tg: = 1.0
			var tb: = 1.0
			var ta: = 1.0
			if hd:
				var tc: Color = tint_tab[d]
				tr = tc.r
				tg = tc.g
				tb = tc.b
				ta = tc.a
			tr *= cmr
			tg *= cmg
			tb *= cmb
			ta *= alpha_mul
			var sc: Vector3 = held[k] if rs else (scale_tab[d] if hs else Vector3.ONE)
			if sc.x == 0.0 and sc.y == 0.0 and sc.z == 0.0:
				ta = 0.0
				sc = Vector3(0.0001, 0.0001, 0.0001)
			else:
				if sc.x == 0.0:
					sc.x = 0.0001
				if sc.y == 0.0:
					sc.y = 0.0001
				if sc.z == 0.0:
					sc.z = 0.0001

			var x0: float
			var y0: float
			var z0: float
			var x1: float
			var y1: float
			var z1: float
			var x2: float
			var y2: float
			var z2: float
			if vbill or nm > 0:
				var rb: Basis
				if vbill:
					var vx: Vector3 = vel0[k] + force[k]
					for w in nw:
						var fs3: float = wfirst[w]
						var rt: float
						if wforce[w] == 1:
							rt = minf(maxf(u - fs3, 0.0), wspan[w])
						else:
							rt = 1.0 if u >= fs3 else 0.0
						vx += wvec[k * nw + w] * rt
					rb = _vbill(k, vx, cam_pos, ng * pos)
				else:
					rb = mrot[mini(d, nm - 1)]
				var bs: = Basis(rb.x * sc.x, rb.y * sc.y, rb.z * sc.z)
				if ns > 0:
					var sp: Vector4 = spin[mini(d, ns - 1)]
					bs = bs * Basis(Vector3(sp.x, sp.z, 0), Vector3(sp.y, sp.w, 0), Vector3(0, 0, 1))
				x0 = bs.x.x;y0 = bs.x.y;z0 = bs.x.z
				x1 = bs.y.x;y1 = bs.y.y;z1 = bs.y.z
				x2 = bs.z.x;y2 = bs.z.y;z2 = bs.z.z
			else:
				var a: = 1.0
				var b: = 0.0
				var cc: = 0.0
				var dd: = 1.0
				if ns > 0:
					var sp2: Vector4 = spin[mini(d, ns - 1)]
					a = sp2.x;b = sp2.y;cc = sp2.z;dd = sp2.w

				x0 = sc.x * a;y0 = sc.y * cc;z0 = 0.0
				x1 = sc.x * b;y1 = sc.y * dd;z1 = 0.0
				x2 = 0.0;y2 = 0.0;z2 = sc.z
			var ox: = pos.x
			var oy: = pos.y
			var oz: = pos.z
			if bb:

				x0 *= psx;x1 *= psx;x2 *= psx
				y0 *= psy;y1 *= psy;y2 *= psy
				z0 *= psz;z1 *= psz;z2 *= psz
				var wp: = ng.basis * pos
				ox = wp.x
				oy = wp.y
				oz = wp.z
			buf[base] = x0
			buf[base + 1] = x1
			buf[base + 2] = x2
			buf[base + 3] = ox
			buf[base + 4] = y0
			buf[base + 5] = y1
			buf[base + 6] = y2
			buf[base + 7] = oy
			buf[base + 8] = z0
			buf[base + 9] = z1
			buf[base + 10] = z2
			buf[base + 11] = oz
			buf[base + 12] = tr
			buf[base + 13] = tg
			buf[base + 14] = tb
			buf[base + 15] = ta
			if nsl > 0:
				var sl: Vector4 = slide[mini(d, nsl - 1)]
				buf[base + 16] = sl.x
				buf[base + 17] = sl.y
				buf[base + 18] = sl.z
				buf[base + 19] = sl.w
		alive = cnt
		moving_alive = nmov
		if cnt == 0:
			if mmi.visible:
				mmi.visible = false
			return
		if not mmi.visible:
			mmi.visible = true
		if bb:
			mmi.global_transform = Transform3D(Basis.IDENTITY, ng.origin)
		if dirty:
			RenderingServer.multimesh_set_buffer(mm_rid, buf)


	func _vbill(k: int, v: Vector3, cam_pos, pworld: Vector3) -> Basis:
		var ln: = v.length()
		if ln < 1e-06:
			return vrot[k]
		var vn: = v / ln
		var x: Vector3
		if FxMat.vbill_camera:
			var cd: = Vector3(0, 1, 0)
			if cam_pos != null:
				cd = cam_pos - pworld
			x = cd.cross(vn)
		else:

			var hz: = Vector3( - vn.z, 0.0, vn.x)
			x = vn.cross(hz.normalized()) if hz.length() > 1e-06 else Vector3(1, 0, 0)
		var g: = x.length()
		if g < 1e-06:
			return vrot[k]
		x /= g
		var b: = Basis(x, vn, x.cross(vn))
		vrot[k] = b
		return b





	var p128_follow: = false

	var p225_wb: = false
	var p225_q: = 0
	var p225_o: = 0

	var p226_m3: = false
	var p226_cp: = PackedInt32Array()
	var p226_C: Array = []

	var p227_anc: Node3D = null
	var p237_s: = Vector3.ZERO
	var p237_v: = Vector3.ZERO
	var p227_last: = Vector3(INF, INF, INF)

	var p247_anc: Node3D = null
	var p247_q: = Quaternion.IDENTITY
	var p247_n: = 0

	func p247_live(ng: Transform3D) -> void :
		if not is_instance_valid(p247_anc):
			return
		var B: = p247_anc.global_transform.affine_inverse() * ng
		var Bi: = B.affine_inverse()
		var qj: = Quaternion.IDENTITY
		for j in p247_n:
			p226_C[j] = Bi * Transform3D(Basis(qj), Vector3.ZERO) * B
			qj = p247_q * qj


	func p259_pos(k: int, t: float, loop: bool):
		var c: float = t - births[k]
		if c < 0.0:
			return null
		var lf: = float(life)
		var l: = 0
		var u: = c
		if loop:
			l = int(floor(c / lf))
			u = c - l * lf
		elif u >= lf:
			return null
		if l != cycle[k]:
			cycle[k] = l
			reseed(k, false)
		var m: = 1.0 if att == 0.0 else exp(att * u)
		var p: Vector3 = (pos0[k] + (vel0[k] + force[k]) * u) * m
		for w in nw:
			var fs: float = wfirst[w]
			var sp: float = wspan[w]
			var r: float
			if wforce[w] == 1:
				var e: = minf(maxf(u - fs, 0.0), sp)
				r = 0.5 * e * (e + 1.0) + sp * maxf(0.0, u - fs - sp)
			else:
				r = maxf(0.0, u - fs)
			if r > 0.0:
				p += wvec[k * nw + w] * (r * m)
		return [p, clampf(u / lf, 0.0, 1.0)]

class LinkRt:
	const LUT: = 128
	var p259_R = null
	var p259_bw: = {}
	var p259_kind: = ""
	var p259_t0: = -1.0
	var K: FxGraph.LinkT
	var emitter: Node3D
	var frame: Node3D
	var mi: MeshInstance3D
	var am: ArrayMesh
	var mat: ShaderMaterial
	var cycle_ms: = 1000.0
	var slide: = PackedVector4Array()
	var base: = PackedVector3Array()
	var pos: = PackedVector3Array()
	var vel: = PackedVector3Array()
	var phase: = PackedFloat32Array()
	var prev: = PackedFloat32Array()
	var par: = PackedFloat32Array()
	var col_lut: = PackedColorArray()
	var w_lut: = PackedFloat32Array()
	var has_col: = false
	var v_pos: = PackedVector3Array()
	var v_col: = PackedColorArray()
	var v_uv: = PackedVector2Array()
	var arrs: = []
	var drawn: = false

	func build_luts() -> void :
		col_lut.resize(LUT + 1)
		w_lut.resize(LUT + 1)
		has_col = K.diffuse_frames != null or K.diffuse_keys != null or K.alpha_keys != null
		for j in LUT + 1:
			var i: = float(j) / LUT
			var cl: = Color(1, 1, 1, 1)
			if K.diffuse_frames != null:
				var v4: = FxGraph.frames_vec(K.diffuse_frames, i, 255.0)
				cl = Color(v4.x / 255.0, v4.y / 255.0, v4.z / 255.0, v4.w / 255.0)
			elif K.diffuse_keys != null or K.alpha_keys != null:
				var c4: = Vector4(255, 255, 255, 255)
				if K.diffuse_keys != null:
					c4 = FxGraph.key_vec(K.diffuse_keys, i, 255.0)
				var al: = 255.0
				if K.alpha_keys != null:
					var av: = FxGraph.key_scalar(K.alpha_keys, i)
					al = 255.0 if is_nan(av) else av
				cl = Color(c4.x / 255.0, c4.y / 255.0, c4.z / 255.0, al / 255.0)
			col_lut[j] = cl
			var w: = 1.0
			if K.scale_frames != null:
				w = FxGraph.frames_vec(K.scale_frames, i, 1.0).x
			elif K.scale_keys_x != null:
				w = FxGraph._nz(FxGraph.key_scalar(K.scale_keys_x, i))
			w_lut[j] = w
		var c: = pos.size()
		v_pos.resize(c * 2)
		v_col.resize(c * 2)
		v_uv.resize(c * 2)
		arrs.resize(Mesh.ARRAY_MAX)

	func emitter_local() -> Vector3:

		return frame.global_transform.affine_inverse() * emitter.global_transform.origin

	func seed() -> void :
		var C: = emitter_local() if emitter.is_inside_tree() else Vector3.ZERO
		for e in base.size():
			base[e] = C + K.static_pos + FxInstance.ball(K.sphere)
			var v: = K.vel
			for cv in K.cone_vels:
				v += FxInstance.cone(cv)
			vel[e] = v
			prev[e] = -1.0

	func clear() -> void :
		if drawn:
			am.clear_surfaces()
			drawn = false


	func update(a: float, cam: Camera3D, loop: bool, cm) -> void :
		if p259_R != null:
			p259_update(a, cam, loop, cm)
			return
		if not loop and a >= cycle_ms:
			clear()
			return
		var r: = a / maxf(cycle_ms, 1.0)
		r = fmod(r, 1.0) if loop else clampf(r, 0.0, 1.0)
		var rc: = clampf(r, 0.0, 1.0)
		var s: = maxf(0.05, cycle_ms / 1000.0)
		var c: = pos.size()
		var have_c: = false
		var C: = Vector3.ZERO
		var frc: = K.force
		for e in c:
			var i: = clampf(fmod(r + phase[e], 1.0), 0.0, 1.0)
			if i < prev[e]:
				if not have_c:
					C = emitter_local()
					have_c = true
				base[e] = C + K.static_pos + FxInstance.ball(K.sphere)
			prev[e] = i
			par[e] = i
			var u: = i * s
			pos[e] = base[e] + vel[e] * u + frc * (0.5 * u * u)
		if cam == null:
			clear()
			return
		var uvo: = Vector4(0, 0, 1, 1)
		if not slide.is_empty():
			uvo = slide[clampi(int(floor(rc * slide.size())), 0, slide.size() - 1)]
		var tr: = 1.0
		var tg: = 1.0
		var tb: = 1.0
		if cm != null:
			tr = cm.r
			tg = cm.g
			tb = cm.b
		var W: = frame.global_transform
		var Wi: = W.affine_inverse()
		var cg: = cam.global_transform
		var cam_l: = Wi * cg.origin
		var right: = cg.basis.x.normalized()
		var up: = cg.basis.y.normalized()
		for e in c:
			var tn: Vector3 = pos[mini(c - 1, e + 1)] - pos[maxi(0, e - 1)]
			if tn.length_squared() < 1e-10:
				tn = Vector3(0, 1, 0)
			var fi: float = par[e] * LUT
			var j: = mini(int(fi), LUT - 1)
			var fr: = fi - j

			var half: = maxf(lerpf(w_lut[j], w_lut[j + 1], fr), 0.001) / (1.0 if FxMat.rules_new else 2.0)
			var cl: = Color(1, 1, 1, 1)
			if has_col:
				cl = col_lut[j].lerp(col_lut[j + 1], fr)
			cl.r *= tr
			cl.g *= tg
			cl.b *= tb
			var bw: = (W.basis * tn).normalized()
			var x: = up * bw.x - right * bw.y
			var y: Vector3
			if x.length_squared() > 1e-10:
				y = Wi.basis * x
			else:
				y = - tn.cross(cam_l - pos[e])
			if y.length_squared() < 1e-10:
				y = Vector3(1, 0, 0)
			y = y.normalized() * half
			var uu: = float(e) / (c - 1) * uvo.z + uvo.x
			var p: Vector3 = pos[e]
			v_pos[e * 2] = p + y
			v_pos[e * 2 + 1] = p - y
			v_col[e * 2] = cl
			v_col[e * 2 + 1] = cl
			v_uv[e * 2] = Vector2(uu, 1.0 - uvo.y - uvo.w)
			v_uv[e * 2 + 1] = Vector2(uu, 1.0 - uvo.y)
		am.clear_surfaces()
		arrs[Mesh.ARRAY_VERTEX] = v_pos
		arrs[Mesh.ARRAY_COLOR] = v_col
		arrs[Mesh.ARRAY_TEX_UV] = v_uv
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrs)
		arrs[Mesh.ARRAY_VERTEX] = null
		arrs[Mesh.ARRAY_COLOR] = null
		arrs[Mesh.ARRAY_TEX_UV] = null
		drawn = true


	func p259_update(a: float, cam: Camera3D, loop: bool, cm) -> void :
		var R: LeafRt = p259_R
		if cam == null or R == null:
			clear()
			return
		var t: = a / FxInstance.V1
		var Wn: = frame.global_transform.affine_inverse() * R.node.global_transform
		var ban = R.get_meta("p259_ban") if R.has_meta("p259_ban") else null
		if ban != null and R.node.get_parent() is Node3D:


			Wn = frame.global_transform.affine_inverse() * (R.node.get_parent() as Node3D).global_transform
		var groups = R.get_meta("p259_groups") if (FxInstance.p259b_on and R.has_meta("p259_groups")) else null
		var wb_on: bool = has_meta("p259_world") and bool(get_meta("p259_world"))
		var chains: Array = []
		var cur_g: = -1
		var P: = PackedVector3Array()
		var F: = PackedFloat32Array()
		var IT: Array = []
		for k in R.n:
			var gk: int = int(groups[k]) if groups != null else 0
			if gk != cur_g:
				var pf: Array = FxInstance.p266_flush(IT, loop)
				if (pf[0] as PackedVector3Array).size() >= 2:
					chains.append(pf)
				IT = []
				cur_g = gk
			var cyc_was: int = R.cycle[k]
			var q = R.p259_pos(k, t, loop)
			if q == null:
				continue
			var lq: Vector3 = q[0]
			var Wk: = Wn
			if wb_on:
				if R.cycle[k] != cyc_was or not p259_bw.has(k):
					p259_bw[k] = Wn
				Wk = p259_bw[k]
			if ban != null:
				lq += FxInstance.p259_ban_at(ban, float(q[1]))
			var lp: Vector3 = Wk * lq
			IT.append([float(q[1]), lp])
		var pf_last: Array = FxInstance.p266_flush(IT, loop)
		if (pf_last[0] as PackedVector3Array).size() >= 2:
			chains.append(pf_last)
		if chains.is_empty():
			clear()
			return
		var VP: = PackedVector3Array()
		var VC: = PackedColorArray()
		var VU: = PackedVector2Array()
		for ch in chains:
			p259_strip(ch[0], ch[1], cam, cm, VP, VC, VU)
		am.clear_surfaces()
		if VP.size() < 4:
			drawn = false
			return
		arrs[Mesh.ARRAY_VERTEX] = VP
		arrs[Mesh.ARRAY_COLOR] = VC
		arrs[Mesh.ARRAY_TEX_UV] = VU
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
		arrs[Mesh.ARRAY_VERTEX] = null
		arrs[Mesh.ARRAY_COLOR] = null
		arrs[Mesh.ARRAY_TEX_UV] = null
		drawn = true


	func p259_strip(P0: PackedVector3Array, F0: PackedFloat32Array, cam: Camera3D, cm, VP: PackedVector3Array, 
			VC: PackedColorArray, VU: PackedVector2Array) -> void :
		var P: = P0
		var F: = F0
		if p259_kind != "LinkDPipe" and P.size() >= 3:
			var sp: = FxInstance.p259_bspline(P, F)
			P = sp[0]
			F = sp[1]
		var c: = P.size()
		if c < 2:
			return
		var tr: = 1.0
		var tg: = 1.0
		var tb: = 1.0
		if cm != null:
			tr = cm.r
			tg = cm.g
			tb = cm.b
		var W: = frame.global_transform
		var Wi: = W.affine_inverse()
		var cg: = cam.global_transform
		var right: = cg.basis.x.normalized()
		var up: = cg.basis.y.normalized()
		var S: = PackedVector2Array()
		for e in c:
			S.append(cam.unproject_position(W * P[e]))
		var ax_obj: = (Wi.basis * (p259_R as LeafRt).node.global_transform.basis.y).normalized()
		var L0: = PackedVector3Array()
		var L1: = PackedVector3Array()
		var LC: = PackedColorArray()
		var LU: = PackedFloat32Array()
		for e in c:
			var fi: float = F[e] * LUT
			var j: = mini(int(fi), LUT - 1)
			var fr: = fi - j
			var half: = maxf(lerpf(w_lut[j], w_lut[j + 1], fr), 0.001)
			var cl: = Color(1, 1, 1, 1)
			if has_col:
				cl = col_lut[j].lerp(col_lut[j + 1], fr)
			cl.r *= tr
			cl.g *= tg
			cl.b *= tb
			var y: Vector3
			if p259_kind == "LinkObj":
				y = ax_obj * half
			else:
				var d: Vector2
				if e == 0:
					d = S[0] - S[1]
				elif e == c - 1:
					d = S[c - 2] - S[c - 1]
				else:
					d = S[e - 1] - S[e + 1]
				var dy: = - d.y
				var dx: = d.x
				var pw: = right * dy - up * dx
				if pw.length_squared() < 1e-12:
					pw = right
				y = (Wi.basis * pw).normalized() * half
			L0.append(P[e] + y)
			L1.append(P[e] - y)
			LC.append(cl)
			LU.append(float(e) / (c - 1))
		for e in c - 1:
			var a0: = L0[e]
			var a1: = L1[e]
			var b0: = L0[e + 1]
			var b1: = L1[e + 1]
			VP.append_array([a0, a1, b0, b0, a1, b1])
			VC.append_array([LC[e], LC[e], LC[e + 1], LC[e + 1], LC[e], LC[e + 1]])
			VU.append_array([Vector2(LU[e], 0.0), Vector2(LU[e], 1.0), Vector2(LU[e + 1], 0.0), Vector2(LU[e + 1], 0.0), 
				Vector2(LU[e], 1.0), Vector2(LU[e + 1], 1.0)])


var graph: FxGraph
var key: = ""
var root: Node3D
var frame: Node3D
var world_frame: Node3D = null
var wf_placed: = false
var loop: = false
var duration_ms: = 1000.0
var elapsed_ms: = 0.0
var end_ms: = 0.0
var fade_in_ms: = 0.0
var fade_out_ms: = 0.0
var color_mul = null
var flip_x: = false
var link_pos_only: = false
var on_ended: = Callable()
var alive: = false
var serial: = 0
var leaves: Array = []
var links: Array = []
var bans: Array = []
var rvels: Array = []
var motions: Array = []
var freezes: Array = []
var node_count: = 0
var slots: = 0
var inits: Array = []
var cull_radius: = 6.0
var start_ticks: = 0.0
var fresh: = false


func build(g: FxGraph, parent: Node3D, opts: Dictionary) -> void :
	var p240_save: = [p225_on, p226_on, p237_on]
	if not g.p240_ok:
		p225_on = false
		if not FxGraph.p245_m3_all:
			p226_on = false
		p237_on = false
	_p240_build(g, parent, opts)
	p225_on = p240_save[0]
	p226_on = p240_save[1]
	p237_on = p240_save[2]

func _p240_build(g: FxGraph, parent: Node3D, opts: Dictionary) -> void :
	graph = g
	loop = bool(opts.get("loop", false))
	duration_ms = maxf(100.0, float(opts.get("duration_ms", 1000.0)))
	flip_x = bool(opts.get("flip_x", false))
	link_pos_only = bool(opts.get("link_pos_only", false))
	p118_on = bool(opts.get("p118_links", false))
	root = Node3D.new()
	root.name = "fx_" + g.path.get_file().get_basename()
	parent.add_child(root)
	frame = root
	if bool(opts.get("world_space_links", false)):
		world_frame = Node3D.new()
		world_frame.top_level = true
		root.add_child(world_frame)
		frame = world_frame
	var p270_gr: Node3D = root
	if FxPlayer.p270_on and int(opts.get("frame", FxPlayer.Frame.AUTO)) != FxPlayer.Frame.BONE:
		p270_gr = Node3D.new()
		p270_gr.name = "p270_mirror"
		p270_node = p270_gr
		root.add_child(p270_gr)
	_build_node(g.root, p270_gr)
	var w: = 0.0
	var any: = false
	for R in leaves:
		var mb: = 0.0
		for b in R.births:
			mb = maxf(mb, b)
		w = maxf(w, (mb + R.life) * V1)
		any = true
	for K in links:
		w = maxf(w, K.cycle_ms)
		any = true
	for B in bans:
		w = maxf(w, B.cycle)
		any = true
	end_ms = w if any else duration_ms

func _life_ms(t: FxGraph.NodeT) -> float:
	return t.int0 * V1 if t.life_valid else duration_ms

func _p264_body(t: FxGraph.NodeT, parent: Node3D) -> void :
	node_count += 1
	var node: = Node3D.new()
	var lv: = p118_levels(t) if p118_on else PackedInt32Array()
	var is_leaf: = t.render == "Link" or t.leaf != null
	p128_next = t.leaf != null and not p118_frozen and lv.size() == 4 and lv[0] >= 1 and lv[1] <= 0 and lv[2] <= 0 and t.rvel == null and t.ban_rot.is_empty()
	if is_leaf and not p118_frozen:
		lv = PackedInt32Array()
	var frozen_was: = p118_frozen
	var p226_was = p226_ctx
	if t.p226_q != null and p226_on:
		p226_ctx = {"q": t.p226_q, "B": Transform3D.IDENTITY, "n": node}
		if p248_on and node.get_parent() is Node3D:


			var lb8: = Basis(t.rot0) if t.rot0 != null else Basis.IDENTITY
			p226_ctx.B = Transform3D(lb8, t.static_pos if t.render == "None" else Vector3.ZERO)
			p226_ctx.n = node.get_parent()
	elif p226_ctx != null:
		var lb: = Basis(t.rot0) if t.rot0 != null else Basis.IDENTITY
		p226_ctx = {"q": p226_ctx.q, "B": p226_ctx.B * Transform3D(lb, t.static_pos if t.render == "None" else Vector3.ZERO), 
			"s": p226_ctx.get("s", Vector3.ZERO), "v": p226_ctx.get("v", Vector3.ZERO), "d": int(p226_ctx.get("d", 99)) + 1, 
			"anim": bool(p226_ctx.get("anim", false)) or (t.leaf == null and p243_animated(t)), "n": p226_ctx.get("n"), 
			"comm": bool(p226_ctx.get("comm", true)) and (t.leaf != null or not p243_animated(t) or p247_commutes(t, p226_ctx.q))}
	var rot_anim: = t.rvel != null or not t.ban_rot.is_empty()
	if not lv.is_empty() and not is_leaf:
		p118_frozen = lv[1] <= 0 and lv[2] <= 0 and not rot_anim
	elif rot_anim or not lv.is_empty():
		p118_frozen = false
	if not lv.is_empty():
		var pv: = Node3D.new()
		pv.set_meta(&"p118_pivot", true)
		parent.add_child(pv)
		pv.add_child(node)
		p118_links.append({"pivot": pv, "node": node, "lv": lv, "life": _life_ms(t), "cyc": -1, 
			"pb": Transform3D(), "ab": Transform3D(), "anc": null})
	else:
		parent.add_child(node)
	var b: = _life_ms(t)
	if not t.ban_pos.is_empty() or not t.ban_rot.is_empty():
		bans.append({"node": node, "pos": t.ban_pos, "rot": t.ban_rot, "cycle": b, "ping": t.ban_ping, "t0": _p264_t0})
	if t.render == "None":
		var p: = t.static_pos
		node.position = p
		var lt: = maxi(1, int(round(b / V1)))
		var vel: = Vector3.ZERO
		var p237_v: = Vector3.ZERO
		if p237_on and t.p237_att != 0.0 and p.length_squared() > 1e-09:
			p237_v = p.normalized() * t.p237_att
		if p237_on and t.p226_q != null and t.p237_pm and p226_ctx != null:
			node.position = Vector3.ZERO
			p226_ctx["s"] = p
			p226_ctx["v"] = p237_v
			p226_ctx["d"] = 0
		else:
			vel += p237_v
		var frc: = Vector3.ZERO
		var wt: Array = []
		for c in t.cmds:
			var cmd: = str(c.get("cmd", ""))
			if cmd == "SetVelocity" or cmd == "Force" or cmd == "SetConeVel" or cmd == "ConeForce":
				var v: Vector3
				if cmd == "SetVelocity" or cmd == "Force":
					v = FxGraph._vec(c.get("param"))
				else:
					v = cone(FxGraph._cone(c.get("param")))
				var win = FxGraph.window(c, lt)
				var is_f: = cmd == "Force" or cmd == "ConeForce"
				if win != null:
					wt.append([is_f, v, float(win.first), float(win.span)])
				elif cmd == "SetVelocity" or cmd == "SetConeVel":
					vel = v
				else:
					frc += v
		if vel.length_squared() > 0.0 or frc.length_squared() > 0.0 or not wt.is_empty():
			motions.append({"node": node, "base": p, "vel": vel, "force": frc, "w": wt, "life": lt})
	if t.rot0 != null:
		node.quaternion = t.rot0
	inits.append([node, node.position, node.quaternion])
	if t.rvel != null:
		rvels.append({"node": node, "step": t.rvel, "applied": 0})
	if link_pos_only and t.link_ints.size() >= 4 and int(t.link_ints[0]) == 1 and int(t.link_ints[1]) == 0\
	and int(t.link_ints[2]) == 0 and int(t.link_ints[3]) == 0 and t.ban_rot.is_empty() and t.rvel == null:
		freezes.append({"node": node, "frozen": null})
	if t.render == "Link":
		_build_link(t, node, b)
	elif t.leaf != null:
		_build_leaf(t, node, b)
	var p259_pb_was: = _p259_parent_births
	_p259_parent_births = _p264_births(t)
	var p264_pb_was = _p264_pb
	if _p264_my != null:
		_p264_pb = _p264_my
	for ch in t.children:
		_build_node(ch, node)
	_p264_pb = p264_pb_was
	_p259_parent_births = p259_pb_was
	p118_frozen = frozen_was
	p226_ctx = p226_was




static func leaf_variant(res: Dictionary, L: FxGraph.LeafT, T: FxGraph.LeafTables, t = null) -> Array:
	var nwin: = 0
	for i in L.ops.size():
		if T.windows[i] != null:
			nwin += 1
	var gpu: = FxPlayer.gpu_particles and nwin <= 2
	var vbill: = L.view == "ViewVBillboard"
	var view: = FxMat.View.BILLBOARD if L.view == "ViewBillboard" else (FxMat.View.YBILLBOARD if L.view == "ViewYBillboard" else FxMat.View.PLAIN)
	if gpu and vbill:
		view = 4
	var extra: bool = gpu and t != null and int(p225_slots(t, nwin, view)[0]) > 0
	return [gpu, view, L.slide != null, ( not gpu) or nwin > 0 or extra]

func _build_leaf(t: FxGraph.NodeT, node: Node3D, b: float) -> void :
	var L: = t.leaf
	var R: = LeafRt.new()
	R.L = L
	R.node = node
	R.births = _p264_births(t)
	R.n = R.births.size()
	R.life = maxi(1, int(round(b / V1)))
	R.T = graph.leaf_tables(L, R.life, t.ctrls)
	R.vbill = L.view == "ViewVBillboard"
	R.view = FxMat.View.BILLBOARD if L.view == "ViewBillboard" else (FxMat.View.YBILLBOARD if L.view == "ViewYBillboard" else FxMat.View.PLAIN)
	R.bb = R.view != FxMat.View.PLAIN
	R.is_plate = not L.is_mesh
	var mesh: Mesh = null
	if L.is_mesh and L.mesh_name != "":
		mesh = FxMat.mesh(L.mesh_name)
	if mesh == null:
		mesh = FxMat.plate()
	if L.is_mesh and L.texture == "" and L.mesh_name.get_file().get_basename() == "sample":
		R.n = 0
	if R.n == 0:
		leaves.append(R)
		return

	var va: = leaf_variant(t.resource, L, R.T, t)
	R.gpu = va[0]
	R.nw = 0
	var mat: ShaderMaterial
	var real_mesh: = L.is_mesh and mesh != FxMat.plate()
	FxMat.p270_cull_flip = p270_node != null and (R.gpu or R.bb)
	if R.gpu:
		mat = FxMat.material_gpu(t.resource, L.texture, va[1], va[2], real_mesh)
	else:
		mat = FxMat.material(t.resource, L.texture, va[1], va[2], real_mesh)
	FxMat.p270_cull_flip = false
	R.mm = MultiMesh.new()
	R.mm.transform_format = MultiMesh.TRANSFORM_3D
	R.mm.use_colors = va[3]
	R.mm.use_custom_data = va[3]
	R.mm.mesh = mesh
	R.mm.instance_count = R.n
	R.mm.custom_aabb = AABB(Vector3(-300, -300, -300), Vector3(600, 600, 600))
	R.mm_rid = R.mm.get_rid()
	R.mmi = MultiMeshInstance3D.new()
	R.mmi.multimesh = R.mm
	R.mmi.material_override = mat.duplicate() if (FxMat.no_inst and R.gpu) else mat
	R.mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


	R.mmi.sorting_offset = leaves.size() * (SORT_STEP if FxMat.rules_new else 0.001)
	R.mmi.visible = false
	if R.bb or R.gpu:
		R.mmi.top_level = true
		R.mm.custom_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	node.add_child(R.mmi)
	R.cycle.resize(R.n)
	R.vis.resize(R.n)
	R.last_d.resize(R.n)
	R.mov.resize(R.n)
	R.pos0.resize(R.n)
	R.vel0.resize(R.n)
	R.force.resize(R.n)
	R.held.resize(R.n)
	R.held.fill(Vector3.ONE)
	if R.vbill:
		R.vrot.resize(R.n)
		R.vrot.fill(Basis.IDENTITY)
	for i in L.ops.size():
		var w = R.T.windows[i]
		if w != null:
			R.wop.append(i)
			R.wfirst.append(float(w.first))
			R.wspan.append(float(w.span))
			var k: String = L.ops[i].kind
			R.wforce.append(1 if (k == "force" or k == "coneForce") else 0)
	R.nw = R.wop.size()
	R.wvec.resize(R.n * R.nw)
	R.prepare()
	R.reset()
	if R.gpu:
		R.stride = 20 if R.mm.use_colors else 12
		R.buf.resize(R.n * R.stride)
		R.p128_follow = p128_next and R.gpu
		var ps: = p225_slots(t, R.nw, va[1])
		R.p225_wb = ps[1]
		R.p225_q = ps[2]
		R.p225_o = ps[3]
		if p237_on and p226_ctx != null and int(p226_ctx.get("d", 99)) == 1 and t.rot0 == null:
			R.p237_s = p226_ctx.get("s", Vector3.ZERO)
			R.p237_v = p226_ctx.get("v", Vector3.ZERO)
		if R.p225_wb and p227_follow(t):
			R.p227_anc = _p118_anc(node, p225_ch1(t))
			R.p128_follow = false
		if bool(ps[4]) and p226_ctx != null and (bool(p226_ctx.get("anim", false)) or p247_all) and p247_on and bool(p226_ctx.get("comm", true)) and p226_ctx.get("n") is Node3D:
			R.p226_m3 = true
			R.p226_cp = t.p226_cp
			R.p247_anc = p226_ctx.n
			R.p247_q = p226_ctx.q
			var mx7: = 0
			for j in t.p226_cp:
				mx7 = maxi(mx7, j)
			R.p247_n = mx7 + 1
			R.p226_C.resize(mx7 + 1)
			R.p226_C.fill(Transform3D.IDENTITY)
		elif bool(ps[4]) and p226_ctx != null and not bool(p226_ctx.get("anim", false)):
			R.p226_m3 = true
			R.p226_cp = t.p226_cp
			var mx: = 0
			for j in t.p226_cp:
				mx = maxi(mx, j)
			var B: Transform3D = p226_ctx.B
			var Bi: = B.affine_inverse()
			var qq: Quaternion = p226_ctx.q
			var qj: = Quaternion.IDENTITY
			for j in mx + 1:
				R.p226_C.append(Bi * Transform3D(Basis(qj), Vector3.ZERO) * B)
				qj = qq * qj
		if R.p225_wb:
			R.mm.custom_aabb = AABB(Vector3(-80, -80, -80), Vector3(160, 160, 160))
		R.gpu_setup()
	else:
		R.buf.resize(R.n * F)
		for k in R.n:
			R.buf[k * F + 18] = 1.0
			R.buf[k * F + 19] = 1.0
	slots += R.n
	leaves.append(R)

func _build_link(t: FxGraph.NodeT, node: Node3D, b: float) -> void :
	var K: = LinkRt.new()
	K.K = t.link
	K.emitter = node
	K.frame = frame
	if p225_on and p225_ribbons and p225_ch1(t) == 0 and frame != world_frame:


		if world_frame == null:
			world_frame = Node3D.new()
			world_frame.top_level = true
			root.add_child(world_frame)
		K.frame = world_frame
	K.cycle_ms = b
	var l: = maxi(2, t.births.size())
	K.base.resize(l)
	K.pos.resize(l)
	K.vel.resize(l)
	K.phase.resize(l)
	K.prev.resize(l)
	K.par.resize(l)
	for e in l:
		K.phase[e] = float(e) / l
	K.slide = FxGraph.slide_cells(t.link.slide, maxi(1, int(round(b / V1))))
	K.mat = FxMat.material(t.resource, t.link.texture, FxMat.View.RIBBON, false)
	K.am = ArrayMesh.new()
	K.mi = MeshInstance3D.new()
	K.mi.mesh = K.am
	K.mi.material_override = K.mat
	K.mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	K.mi.custom_aabb = AABB(Vector3(-300, -300, -300), Vector3(600, 600, 600))
	K.mi.sorting_offset = (leaves.size() + links.size()) * (SORT_STEP if FxMat.rules_new else 0.001)
	K.frame.add_child(K.mi)
	links.append(K)
	K.build_luts()
	K.seed()
	if p259_on and t.p259_leaf != null and t.births.size() >= 2:
		K.p259_R = _p259_sim(t, node, b)
		K.p259_kind = t.link.p259_kind
		K.set_meta("p259_world", p259d_on and p225_ch1(t) == 0)


func reset(parent: Node3D, opts: Dictionary) -> void :
	loop = bool(opts.get("loop", false))
	parent.add_child(root)
	for it in inits:
		it[0].position = it[1]
		it[0].quaternion = it[2]
	for rv in rvels:
		rv.applied = 0
	for fz in freezes:
		fz.frozen = null
	for E in p118_links:
		E.cyc = -1
		(E.pivot as Node3D).transform = Transform3D()
	wf_placed = false
	for R in leaves:
		if R.n > 0:
			R.reset()
	for K in links:
		K.seed()


func update(cam: Camera3D) -> void :
	if p270_lock:
		p270_lock_now()
	var a: = elapsed_ms
	var o: = a / V1
	var s: = _fade(a)
	for B in bans:
		_ban(B, a)
	for rv in rvels:
		var tgt: = int(floor(o))
		var nd: Node3D = rv.node
		while rv.applied < tgt:
			nd.quaternion = nd.quaternion * rv.step
			rv.applied += 1
	for M in motions:
		var lt: int = M.life
		var n: float = fmod(o, lt) if loop else minf(o, lt - 0.001)
		var v: Vector3 = M.vel + M.force
		var p: Vector3 = M.base + v * n
		for w in M.w:
			var r: = win_disp(w[0], w[2], w[3], n)
			if r > 0.0:
				p += w[1] * r
		M.node.position = p
	for fz in freezes:
		var nd: Node3D = fz.node
		var par: = nd.get_parent_node_3d()
		if par == null:
			continue
		var pq: = par.global_transform.basis.get_rotation_quaternion()
		if fz.frozen == null:
			fz.frozen = pq * nd.quaternion
		else:
			nd.quaternion = pq.inverse() * fz.frozen
	if not p118_links.is_empty():
		p118_tick(a)
	if world_frame and not wf_placed:
		world_frame.global_transform = root.global_transform
		wf_placed = true
		for K in links:
			K.seed()
	var cam_pos = cam.global_transform.origin if cam else null
	for R in leaves:
		if R.n > 0:
			if R.gpu:
				R.gpu_update(o, loop, flip_x, s, color_mul, _frz())
			else:
				R.update(o, cam_pos, s, loop, color_mul, flip_x, _frz())
	for K in links:
		K.update(a, cam, loop, color_mul)

func _fade(a: float) -> float:

	var r: = 1.0
	if fade_in_ms > 0.0 and a < fade_in_ms:
		r = maxf(0.0, a / fade_in_ms)
	if fade_out_ms > 0.0 and not loop:
		var n: = end_eff() - a
		if n < fade_out_ms:
			r = minf(r, maxf(0.0, n / fade_out_ms))
	if p93_kill_at >= 0.0:
		r = minf(r, maxf(0.0, 1.0 - (a - p93_kill_at) / maxf(1.0, p93_kill_ms)))
	return minf(1.0, r)

func _ban(B: Dictionary, a: float) -> void :
	a = maxf(0.0, a - float(B.get("t0", 0.0)))
	var cyc: float = B.cycle
	var n: = a / maxf(cyc, 1.0)
	n = fmod(n, 1.0) if loop else clampf(n, 0.0, 1.0)
	if loop and B.ping:
		var r: = fmod(a / maxf(cyc, 1.0), 2.0)
		n = r if r <= 1.0 else 2.0 - r
	var nd: Node3D = B.node
	var fr: Array = B.pos
	if not fr.is_empty():
		if fr.size() == 1:
			nd.position = fr[0]
		else:
			var r: = clampf(n, 0.0, 1.0) * (fr.size() - 1)
			var i: = mini(int(floor(r)), fr.size() - 2)
			nd.position = fr[i].lerp(fr[i + 1], r - i)
	var rq: Array = B.rot
	if not rq.is_empty():
		if rq.size() == 1:
			nd.quaternion = rq[0]
		else:
			var r2: = n * (rq.size() - 1)
			var i2: = mini(int(floor(r2)), rq.size() - 2)
			nd.quaternion = (rq[i2] as Quaternion).slerp(rq[i2 + 1], r2 - i2)



func gpu_start() -> void :
	for R in leaves:
		if R.n > 0 and R.gpu:
			R.gpu_start(start_ticks, loop, _frz())

func hide_all() -> void :
	for R in leaves:
		if R.n > 0 and R.mmi.visible:
			R.mmi.visible = false
	for K in links:
		K.clear()

func counts() -> Dictionary:
	var live: = 0
	var draws: = 0
	for R in leaves:
		live += R.alive
		if R.alive > 0:
			draws += 1
	for K in links:
		if K.drawn:
			draws += 1
	return {"nodes": node_count, "leaves": leaves.size(), "links": links.size(), "slots": slots, "live": live, "draws": draws}



func _frz() -> bool:
	return FxMat.freeze and not loop



var hold_ms: = 0.0

func end_eff() -> float:
	return maxf(end_ms, hold_ms)


var p99_mine: = true


var p93_kill_at: = -1.0
var p93_kill_ms: = 0.0










var p118_on: = false
var p118_links: Array = []
var p118_frozen: = false

static func p118_levels(t: FxGraph.NodeT) -> PackedInt32Array:
	if t.link_ints.size() < 4:
		return PackedInt32Array()
	var v: = PackedInt32Array()
	for i in 4:
		var x: = int(t.link_ints[i])
		if x > 2147483647:
			x -= 4294967296
		v.append(x)
	if v[0] == 1 and v[1] == 1 and v[2] == 1:
		return PackedInt32Array()
	return v


func _p118_anc(node: Node3D, n: int) -> Node3D:
	var cur: Node3D = node
	for i in maxi(1, n):
		if cur == root:
			break
		var p: = cur.get_parent_node_3d()
		while p != null and p.has_meta(&"p118_pivot"):
			p = p.get_parent_node_3d()
		if p == null:
			break
		cur = p
	return cur

func p118_tick(a: float) -> void :
	for E in p118_links:
		var pv: Node3D = E.pivot
		var nd: Node3D = E.node
		var lv: PackedInt32Array = E.lv
		var top: = maxi(1, maxi(lv[0], maxi(lv[1], lv[2])))
		if E.anc == null or not is_instance_valid(E.anc):
			E.anc = _p118_anc(nd, top)
		var anc: Node3D = E.anc
		var par: = pv.get_parent_node_3d()
		if par == null:
			continue
		var cyc: = int(floor(a / maxf(1.0, float(E.life)))) if loop else 0
		var an: = anc.global_transform
		var pg: = par.global_transform
		var lo: = nd.position
		if cyc != int(E.cyc):
			E.cyc = cyc
			E.pb = pg
			E.ab = an
		elif E.get("lan") == an and E.get("lpg") == pg and E.get("llo") == lo:
			continue
		E.lan = an
		E.lpg = pg
		E.llo = lo
		var pb: Transform3D = E.pb
		var ab: Transform3D = E.ab
		var drot: = (an.basis.orthonormalized() * ab.basis.orthonormalized().inverse())
		var pos: = pb * lo
		if lv[1] >= 1:
			pos = ab.origin + drot * (pos - ab.origin)
		if lv[0] >= 1:
			pos += an.origin - ab.origin
		var b: = pb.basis
		if lv[2] >= 1:
			b = drot * b
		pv.global_transform = Transform3D(b, pos - b * lo)

var p128_next: = false






static var p225_on: = true

static func p225_ch1(t: FxGraph.NodeT) -> int:
	if t.link_ints.size() < 1:
		return 0
	var x: = int(t.link_ints[0])
	return x - 4294967296 if x > 2147483647 else x


static func p225_slots(t: FxGraph.NodeT, nw: int, view: int) -> Array:
	if t.leaf == null:
		return [0, false, 0, 0, false]
	var m3: = p226_on and p226_has(t)
	var wb: = p225_on and (p225_ch1(t) == 0 or p227_follow(t)) and not (p236_on and t.p236_ban)
	if not wb and not m3:
		return [0, false, 0, 0, false]
	var q: = 0
	if view == FxMat.View.PLAIN:
		q = 1 if nw == 0 else (2 if nw == 1 else 0)
	var o: = 0
	if wb and t.leaf.attraction != 0.0:
		if nw == 0 or (nw == 1 and q != 2):
			o = 2
		else:
			wb = false
			if not m3:
				return [0, false, 0, 0, false]
	return [1 if (q > 0 or o > 0) else 0, wb, q, o, m3]




static var p226_on: = true
var p226_ctx = null

static func p226_has(t: FxGraph.NodeT) -> bool:
	for j in t.p226_cp:
		if j > 0:
			return true
	return false





static var p227_on: = false

static func p227_follow(t: FxGraph.NodeT) -> bool:
	if not p227_on or t.link_ints.size() < 3:
		return false
	var v: = PackedInt32Array()
	for i in 3:
		var x: = int(t.link_ints[i])
		v.append(x - 4294967296 if x > 2147483647 else x)
	return v[0] >= 1 and v[1] <= 0 and v[2] <= 0


static var p225_ribbons: = true



static var p236_on: = false





static var p237_on: = true




static func p243_animated(t: FxGraph.NodeT) -> bool:
	if t.rvel != null or not t.ban_pos.is_empty() or not t.ban_rot.is_empty():
		return true
	for c in t.cmds:
		var cmd: = str(c.get("cmd", ""))
		if cmd == "SetVelocity" or cmd == "Force" or cmd == "SetConeVel" or cmd == "ConeForce":
			return true
	return false







static var p247_on: = false
static var p247_all: = false


static var p248_on: = false



static func p247_commutes(t: FxGraph.NodeT, q: Quaternion) -> bool:
	if not t.ban_pos.is_empty() or not t.ban_rot.is_empty():
		return false
	if t.rvel == null:
		return true
	var a: Vector3 = (t.rvel as Quaternion).get_axis()
	var b: Vector3 = q.get_axis()
	return absf(a.normalized().dot(b.normalized())) > 0.999







static var p259_on: = true

func _p259_sim(t: FxGraph.NodeT, node: Node3D, b: float) -> LeafRt:
	var L: FxGraph.LeafT = t.p259_leaf
	var R: = LeafRt.new()
	R.L = L
	R.node = node
	R.births = _p264_births(t)
	R.n = R.births.size()
	if p259b_on and not t.p259_own.is_empty() and _p259_parent_births.size() >= 1:

		var bs: = PackedFloat32Array()
		var groups: = PackedInt32Array()
		for i in _p259_parent_births.size():
			for e in t.p259_own:
				bs.append(_p259_parent_births[i] + e)
				groups.append(i)
		if bs.size() <= 512:
			R.births = bs
			R.n = bs.size()
			R.set_meta("p259_groups", groups)
	R.life = maxi(1, int(round(b / V1)))
	R.T = graph.leaf_tables(L, R.life, t.ctrls)
	R.view = FxMat.View.PLAIN
	R.bb = false
	R.is_plate = true
	R.gpu = false
	R.cycle.resize(R.n)
	R.vis.resize(R.n)
	R.last_d.resize(R.n)
	R.mov.resize(R.n)
	R.pos0.resize(R.n)
	R.vel0.resize(R.n)
	R.force.resize(R.n)
	R.held.resize(R.n)
	R.held.fill(Vector3.ONE)
	for i in L.ops.size():
		var w = R.T.windows[i]
		if w != null:
			R.wop.append(i)
			R.wfirst.append(float(w.first))
			R.wspan.append(float(w.span))
			var k: String = L.ops[i].kind
			R.wforce.append(1 if (k == "force" or k == "coneForce") else 0)
	R.nw = R.wop.size()
	R.wvec.resize(R.n * R.nw)
	R.prepare()
	R.reset()
	if p259c_on and not t.ban_pos.is_empty():
		R.set_meta("p259_ban", t.ban_pos)
	return R


static func p259_bspline(P: PackedVector3Array, F: PackedFloat32Array) -> Array:
	var n: = P.size()
	var Q: = PackedVector3Array()
	var G: = PackedFloat32Array()
	Q.append(P[0])
	G.append(F[0])
	for i in n:
		Q.append(P[i])
		G.append(F[i])
	Q.append(P[n - 1])
	G.append(F[n - 1])
	var out: = PackedVector3Array()
	var of: = PackedFloat32Array()
	for i in range(1, Q.size() - 2):
		for s in 3:
			var u: = float(s) / 3.0
			var u2: = u * u
			var u3: = u2 * u
			var b0: = (1.0 - u) * (1.0 - u) * (1.0 - u) / 6.0
			var b1: = (3.0 * u3 - 6.0 * u2 + 4.0) / 6.0
			var b2: = (-3.0 * u3 + 3.0 * u2 + 3.0 * u + 1.0) / 6.0
			var b3: = u3 / 6.0
			out.append(Q[i - 1] * b0 + Q[i] * b1 + Q[i + 1] * b2 + Q[i + 2] * b3)
			of.append(lerpf(G[i], G[i + 1], u))
	out.append(P[n - 1])
	of.append(F[n - 1])
	return [out, of]


static var p259b_on: = true
var _p259_parent_births: = PackedFloat32Array([0.0])



static var p259c_on: = false

static func p259_ban_at(fr: Array, f: float) -> Vector3:
	if fr.size() == 1:
		return fr[0]
	var r: = clampf(f, 0.0, 1.0) * (fr.size() - 1)
	var i: = mini(int(floor(r)), fr.size() - 2)
	return (fr[i] as Vector3).lerp(fr[i + 1], r - i)


static var p259d_on: = true





static var p264_on: = true
var _p264_pb = null
var _p264_my = null
var _p264_t0: = 0.0
var _p264_split: = false

func _build_node(t: FxGraph.NodeT, parent: Node3D) -> void :
	var my_was = _p264_my
	if _p264_pb != null:
		_p264_my = _p264_combine(_p264_pb, t.p259_own)
	else:
		_p264_my = null
	var bs: PackedFloat32Array = _p264_births(t)
	if p264_on and not _p264_split and t.leaf == null and t.render != "Link" and ( not t.ban_pos.is_empty() or not t.ban_rot.is_empty())\
	and bs.size() > 1 and bs.size() <= 16 and not _p264_has_m3(t):
		_p264_split = true
		var t0_was: = _p264_t0
		for bi in bs:
			_p264_my = PackedFloat32Array([bi])
			_p264_t0 = bi * V1
			_p264_body(t, parent)
		_p264_t0 = t0_was
		_p264_split = false
	else:
		_p264_body(t, parent)
	_p264_my = my_was

func _p264_births(t: FxGraph.NodeT) -> PackedFloat32Array:
	return _p264_my if _p264_my != null else t.births

static func _p264_combine(pb: PackedFloat32Array, own: PackedFloat32Array) -> PackedFloat32Array:
	var out: = PackedFloat32Array()
	var o: = own if not own.is_empty() else PackedFloat32Array([0.0])
	for x in pb:
		for e in o:
			out.append(x + e)
	out.sort()
	return out

static func _p264_has_m3(t: FxGraph.NodeT) -> bool:
	if t.p226_q != null:
		return true
	for c in t.children:
		if _p264_has_m3(c):
			return true
	return false




static var p266_on: = true

static func p266_flush(IT: Array, loop: bool) -> Array:
	var P: = PackedVector3Array()
	var F: = PackedFloat32Array()
	if p266_on and loop:
		IT.sort_custom( func(x, y): return x[0] > y[0])
	for it in IT:
		var lp: Vector3 = it[1]
		if p259b_on and P.size() > 0 and (P[P.size() - 1] - lp).length_squared() < 1e-12:
			continue
		P.append(lp)
		F.append(float(it[0]))
	return [P, F]


var p270_node: Node3D = null


var p270_lock: = false
func p270_lock_now() -> void :
	if p270_node == null or not is_instance_valid(root) or not root.is_inside_tree():
		return
	var rb: = root.global_basis
	var sc: = rb.x.length()
	if sc < 1e-09:
		return
	p270_node.basis = rb.inverse() * Basis.from_scale(Vector3(sc, sc, - sc))
var p398_owner = null
