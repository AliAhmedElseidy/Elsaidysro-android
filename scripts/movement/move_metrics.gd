extends RefCounted













const P_CLK: = preload("res://scripts/movement/move_clock.gd")
const WIN_MS: = 10000.0
const CAP: = 6000

static var on: = false
static var _t0: = 0.0
static var _frame: = -1
static var _off: = NAN

static var r_smooth: Array = []
static var r_lag: Array = []
static var r_delay: Array = []
static var r_overshoot: Array = []
static var r_frames: = 0
static var r_mvframes: = 0
static var r_extrap: = 0
static var r_jumps: = 0
static var r_back: = 0
static var r_back_u: = 0.0
static var r_walkback: = 0
static var r_snapback: = 0
static var r_stops: = 0
static var r_late_stops: = 0
static var r_late_max: = 0.0
static var r_rback: = 0
static var r_rback_ms: = 0.0
static var r_m3_n: = 0
static var r_m3_out: = 0
static var r_glide: = 0
static var r_inplace: = 0
static var r_ents: = {}
static var clk_steps: Array = []

static var s_echo_fe: Array = []
static var s_echo_snap: = 0
static var s_echo_blend: = 0
static var s_stop_err: Array = []
static var s_rev: = 0
static var s_frames: = 0
static var s_m3_n: = 0
static var s_m3_out: = 0
static var s_glide: = 0
static var s_inplace: = 0
static var s_jumps: = 0
static var s_clicks: = 0
static var s_stops_tx: = 0
static var s_tx_bytes: = 0
static var s_mv_ms: = 0.0
static var s_echoes: = 0
static var _s: = {}

static var bodies: = {}
static var fx_att: Array = []
static var fx_att_srv: Array = []
static var fx_world: Array = []
static var fx_far: = 0

static func _push(a: Array, v: float) -> void :
	if a.size() < CAP:
		a.append(v)

static func _pct(a: Array, p: float) -> float:
	if a.is_empty():
		return 0.0
	var s: Array = a.duplicate()
	s.sort()
	return float(s[mini(s.size() - 1, int(p * (s.size() - 1)))])

static func _mx(a: Array) -> float:
	var m: = 0.0
	for v in a:
		m = maxf(m, float(v))
	return m


static func path_at(smp: Array, t: float) -> Vector2:
	if smp.is_empty():
		return Vector2.ZERO
	var k: = -1
	for i in range(smp.size() - 1, -1, -1):
		if float(smp[i].t) <= t:
			k = i
			break
	if k < 0:
		return Vector2(float(smp[0].x), float(smp[0].z))
	var s: Dictionary = smp[k]
	var p: = Vector2(float(s.x), float(s.z))
	if bool(s.get("stop", false)):
		return p
	var v: = Vector2(float(s.vx), float(s.vz))
	if v.length() < 0.01:
		return p
	var dist: = v.length() * (t - float(s.t)) / 1000.0
	if s.has("ex"):
		dist = minf(dist, Vector2(float(s.ex) - p.x, float(s.ez) - p.y).length())
	return p + v.normalized() * dist


static func _frame_tick(net: Node, delay: float) -> void :
	var f: = Engine.get_process_frames()
	if f == _frame:
		return
	_frame = f
	var off: = float(net.server_time0) - float(net.local_time0)
	if not is_nan(P_CLK._off):
		off = P_CLK._off
	if not is_nan(_off) and absf(off - _off) > 0.5:
		_push(clk_steps, off - _off)
	_off = off
	_push(r_delay, delay)
	var now: = float(Time.get_ticks_msec())
	if _t0 <= 0.0:
		_t0 = now
	elif now - _t0 >= WIN_MS:
		_print(now)


static func remote_push(r_now: float, t: float, stop: bool) -> void :
	if not on or not stop:
		return
	r_stops += 1
	if r_now > t:
		r_late_stops += 1
		r_late_max = maxf(r_late_max, r_now - t)


static func remote_frame(e: Node3D, net: Node, dt: float, smp: Array, r: float, srv_now: float, delay: float, mv: bool, pace: float, base: float, riding: bool) -> void :
	if not on or smp.is_empty() or dt <= 0.0:
		return
	_frame_tick(net, delay)
	var id: = e.get_instance_id()
	bodies[id] = weakref(e)
	var st: Dictionary = r_ents.get(id, {})
	if st.is_empty():
		st = {"px": e.bx, "pz": e.bz, "r": r, "vs": 0.0, "stop_t": -1.0, "back": false, "jump": false}
		r_ents[id] = st
	var cur: = Vector2(e.bx, e.bz)
	var step: = cur - Vector2(float(st.px), float(st.pz))
	st.px = cur.x
	st.pz = cur.y
	var last: Dictionary = smp[-1]

	if r < float(st.r) - 0.5:
		r_rback += 1
		r_rback_ms += float(st.r) - r
	st.r = r
	var recent: = srv_now - float(last.t) < 3000.0 or step.length() > 0.001
	if not recent:
		return
	r_frames += 1

	_push(r_smooth, cur.distance_to(path_at(smp, r)))
	_push(r_lag, cur.distance_to(path_at(smp, srv_now)))

	var sv: = Vector2.ZERO
	for i in range(smp.size() - 1, -1, -1):
		if float(smp[i].t) <= r:
			sv = Vector2(float(smp[i].vx), float(smp[i].vz))
			break
	var spd: = maxf(sv.length(), float(e.speed))

	var jump: = step.length() > maxf(0.25, 2.0 * spd * dt)
	if jump and not bool(st.jump):
		r_jumps += 1
	st.jump = jump
	var back: = sv.length() > 0.5 and step.length() > 0.02 and step.dot(sv.normalized()) < -0.01
	if back:
		r_back_u += step.length()
		if not bool(st.back):
			r_back += 1
	st.back = back

	if bool(last.get("stop", false)) and r >= float(last.t) and float(st.stop_t) != float(last.t):
		st.stop_t = float(last.t)
		var fwd: = Vector2.ZERO
		if smp.size() >= 2:
			var pv: Dictionary = smp[-2]
			fwd = Vector2(float(pv.vx), float(pv.vz)).normalized()
		var rem: = Vector2(float(last.x), float(last.z)) - cur
		var past: = - rem.dot(fwd) if fwd.length() > 0.5 else 0.0
		_push(r_overshoot, maxf(0.0, past))
		if past >= 1.0:
			r_walkback += 1
		elif past > 0.05:
			r_snapback += 1

	if mv:
		r_mvframes += 1
		if r > float(last.t) and not bool(last.get("stop", false)):
			r_extrap += 1

	var vraw: = step.length() / dt
	st.vs = lerpf(float(st.vs), vraw, minf(1.0, dt / 0.1))
	if e.get("kind") == "player" and not riding:
		if mv:
			r_m3_n += 1
			var ratio: = float(st.vs) / maxf(0.1, base * pace)
			if ratio < 0.8 or ratio > 1.2:
				r_m3_out += 1
			if float(st.vs) < 0.45:
				r_inplace += 1
		elif vraw > 0.45:
			r_glide += 1


static func self_echo(fe: float, snapped: bool, blended: bool) -> void :
	if not on:
		return
	s_echoes += 1
	_push(s_echo_fe, fe)
	if snapped:
		s_echo_snap += 1
	elif blended:
		s_echo_blend += 1

static func self_stop(err: float) -> void :
	if on:
		_push(s_stop_err, err)

static func self_tx(t: String, d: Dictionary) -> void :
	if not on:
		return
	var bytes: = JSON.stringify({"t": t, "d": d, "q": 99999}).length() + 28
	if t == "move.click":
		s_clicks += 1
	else:
		s_stops_tx += 1
	s_tx_bytes += bytes


static func self_frame(net: Node, delay: float, dt: float, x: float, z: float, rot_y: float, moving: bool, speed: float, pace: float, base: float, riding: bool, joy: float, self_node: Node3D = null) -> void :
	if not on or dt <= 0.0:
		return
	_frame_tick(net, delay)
	var now: = float(Time.get_ticks_msec())
	if self_node != null and is_instance_valid(self_node):
		bodies[self_node.get_instance_id()] = weakref(self_node)
	if _s.is_empty():
		_s = {"x": x, "z": z, "vs": 0.0, "h": [], "rev": false, "jump": false}
	var step: = Vector2(x - float(_s.x), z - float(_s.z))
	_s.x = x
	_s.z = z
	var vraw: = step.length() / dt
	_s.vs = lerpf(float(_s.vs), vraw, minf(1.0, dt / 0.1))
	s_frames += 1
	if moving:
		s_mv_ms += dt * 1000.0
	var jump: = step.length() > maxf(0.25, 2.0 * maxf(speed, 1.0) * dt)
	if jump and not bool(_s.jump):
		s_jumps += 1
	_s.jump = jump

	var h: Array = _s.h
	h.append([now, rot_y, joy])
	while h.size() > 2 and now - float(h[0][0]) > 200.0:
		h.pop_front()
	var rev: = false
	if not is_nan(joy) and moving and not is_nan(float(h[0][2])):
		var body: = absf(wrapf(rot_y - float(h[0][1]), - PI, PI))
		var stick: = absf(wrapf(joy - float(h[0][2]), - PI, PI))
		rev = body > PI * 0.5 and stick < 0.2
	if rev and not bool(_s.rev):
		s_rev += 1
	_s.rev = rev
	if not riding:
		if moving:
			s_m3_n += 1
			var ratio: = float(_s.vs) / maxf(0.1, base * pace)
			if ratio < 0.8 or ratio > 1.2:
				s_m3_out += 1
			if float(_s.vs) < 0.45:
				s_inplace += 1
		elif vraw > 0.45:
			s_glide += 1

static func _print(now: float) -> void :
	var win: = (now - _t0) / 1000.0
	var sb: = 0
	var sm: = 0
	var bg: = 0
	for v in s_stop_err:
		if float(v) <= 3.0:
			sb += 1
		elif float(v) <= 30.0:
			sm += 1
		else:
			bg += 1
	var big: = 0
	var cabs: Array = []
	for v in clk_steps:
		cabs.append(absf(float(v)))
		if absf(float(v)) > 5.0:
			big += 1
	if r_frames > 0:
		print("JOBSRO M rem %.0fs ents %d fr %d | M1 smooth p50 %.2f p95 %.2f max %.2f lag p50 %.2f p95 %.2f max %.2f | M2 jumps %d back %d (%.2f u) overshoot p95 %.2f max %.2f walkback %d snapback %d stops %d | M3 out %.1f%% glide %d inplace %d | M4 delay p50 %.0f p95 %.0f extrap %.1f%% late stops %d max %.0f ms | M5 clk steps %d >5ms %d p95 %.1f max %.1f rback %d (%.0f ms)" % [
			win, r_ents.size(), r_frames, 
			_pct(r_smooth, 0.5), _pct(r_smooth, 0.95), _mx(r_smooth), _pct(r_lag, 0.5), _pct(r_lag, 0.95), _mx(r_lag), 
			r_jumps, r_back, r_back_u, _pct(r_overshoot, 0.95), _mx(r_overshoot), r_walkback, r_snapback, r_stops, 
			100.0 * r_m3_out / maxf(1, r_m3_n), r_glide, r_inplace, 
			_pct(r_delay, 0.5), _pct(r_delay, 0.95), 100.0 * r_extrap / maxf(1, r_mvframes), r_late_stops, r_late_max, 
			clk_steps.size(), big, _pct(cabs, 0.95), _mx(cabs), r_rback, r_rback_ms])
	if not fx_att.is_empty() or not fx_world.is_empty():
		print("JOBSRO M fx %.0fs | attached n %d body p50 %.2f p95 %.2f max %.2f | remote owner vs server p50 %.2f p95 %.2f | world n %d nearest p50 %.2f p95 %.2f max %.2f | > 2 u %d" % [
			win, fx_att.size(), _pct(fx_att, 0.5), _pct(fx_att, 0.95), _mx(fx_att), _pct(fx_att_srv, 0.5), _pct(fx_att_srv, 0.95), 
			fx_world.size(), _pct(fx_world, 0.5), _pct(fx_world, 0.95), _mx(fx_world), fx_far])
	if s_frames > 0:
		var mvs: = maxf(0.001, s_mv_ms / 1000.0)
		print("JOBSRO M self %.0fs moving %.1fs | echo n %d fe p50 %.2f p95 %.2f max %.2f snap %d blend %d | stop err n %d <=3 %d 3-30 %d >30 %d max %.2f | jumps %d rev %d | M3 out %.1f%% glide %d inplace %d | tx click %d (%.1f/s moving) stop %d bytes %d (%.0f B/s moving) | M5 clk steps %d >5ms %d max %.1f" % [
			win, s_mv_ms / 1000.0, s_echoes, _pct(s_echo_fe, 0.5), _pct(s_echo_fe, 0.95), _mx(s_echo_fe), s_echo_snap, s_echo_blend, 
			s_stop_err.size(), sb, sm, bg, _mx(s_stop_err), s_jumps, s_rev, 
			100.0 * s_m3_out / maxf(1, s_m3_n), s_glide, s_inplace, 
			s_clicks, s_clicks / mvs, s_stops_tx, s_tx_bytes, s_tx_bytes / mvs, clk_steps.size(), big, _mx(cabs)])
	reset(now, false)

static func reset(now: float, clk: = true) -> void :
	_t0 = now
	if clk:
		_off = NAN
	fx_far = 0
	bodies.clear()
	for a in [r_smooth, r_lag, r_delay, r_overshoot, clk_steps, s_echo_fe, s_stop_err, fx_att, fx_att_srv, fx_world]:
		(a as Array).clear()
	r_frames = 0;r_mvframes = 0;r_extrap = 0;r_jumps = 0;r_back = 0;r_back_u = 0.0;r_walkback = 0;r_snapback = 0
	r_stops = 0;r_late_stops = 0;r_late_max = 0.0;r_rback = 0;r_rback_ms = 0.0;r_m3_n = 0;r_m3_out = 0;r_glide = 0
	r_inplace = 0;r_ents.clear()
	s_echo_snap = 0;s_echo_blend = 0;s_rev = 0;s_frames = 0;s_m3_n = 0;s_m3_out = 0;s_glide = 0;s_inplace = 0
	s_jumps = 0;s_clicks = 0;s_stops_tx = 0;s_tx_bytes = 0;s_mv_ms = 0.0;s_echoes = 0


static func flush() -> void :
	_print(float(Time.get_ticks_msec()))


static func fx_spawn(path: String, root: Node3D, owner, net: Node) -> void :
	if not on or root == null or not is_instance_valid(root) or not root.is_inside_tree():
		return
	var rp: = root.global_position
	var r2: = Vector2(rp.x, - rp.z)
	if owner != null and is_instance_valid(owner) and owner is Node3D:
		var op: Vector3 = (owner as Node3D).global_position
		var d: = Vector2(rp.x - op.x, rp.z - op.z).length()
		_push(fx_att, d)
		if d > 2.0:
			fx_far += 1
		var smp = owner.get("_p18s")
		if not bool(owner.get("is_self")) and smp is Array and not (smp as Array).is_empty():
			_push(fx_att_srv, r2.distance_to(path_at(smp, net.server_now())))
		return
	var best: = INF
	for k in bodies.keys():
		var b = (bodies[k] as WeakRef).get_ref()
		if b == null or not is_instance_valid(b):
			continue
		var bp: Vector3 = (b as Node3D).global_position
		best = minf(best, Vector2(rp.x - bp.x, rp.z - bp.z).length())
	if best < 15.0:
		_push(fx_world, best)
		if best > 2.0:
			fx_far += 1
