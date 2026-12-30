extends CanvasLayer










var main: Node
var label: Label
var _t: = 0.0
var _legs: = {}
var _prev: = {}
var _snaps: = {}
var _track: Array = []

func _ready() -> void :
	layer = 120
	var panel: = PanelContainer.new()
	var sb: = StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.62)
	sb.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	panel.position = Vector2(8, 120)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	label = Label.new()
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)
	var net = get_node_or_null("/root/Net")
	if net != null and net.has_signal("frame"):
		net.frame.connect(_on_frame)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)

func _exit_tree() -> void :
	var b = get_node_or_null("/root/Bench")
	if b == null or not bool(b.get("p21q_gpu")):
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), false)

func _on_frame(t: String, d) -> void :
	if not visible or not (d is Dictionary):
		return
	if t == "entity.move" and d.get("id") != null:
		_legs[int(d.id)] = {"fx": float(d.get("fx", 0.0)), "fz": float(d.get("fz", 0.0)), "tx": float(d.get("tx", d.get("fx", 0.0))), 
			"tz": float(d.get("tz", d.get("fz", 0.0))), "sp": float(d.get("speed", 7.5)), "at": Time.get_ticks_msec(), "stop": false}
	elif t == "entity.stop" and d.get("id") != null:
		_legs[int(d.id)] = {"fx": float(d.get("x", 0.0)), "fz": float(d.get("z", 0.0)), "tx": float(d.get("x", 0.0)), 
			"tz": float(d.get("z", 0.0)), "sp": 0.0, "at": Time.get_ticks_msec(), "stop": true}
	if d.get("id") != null and t in ["entity.move", "entity.stop", "entity.teleport"]:
		var ev: = t.trim_prefix("entity.")
		if t == "entity.teleport" and bool(d.get("blink", false)):
			ev = "blink"
		p_sn_last[int(d.id)] = [ev, Time.get_ticks_msec()]

func _server_pos(l: Dictionary) -> Vector2:
	var f: = Vector2(float(l.fx), float(l.fz))
	var to: = Vector2(float(l.tx), float(l.tz))
	if bool(l.stop) or f.distance_to(to) < 0.001:
		return to
	var run: = float(l.sp) * float(Time.get_ticks_msec() - int(l.at)) / 1000.0
	return f + (to - f).normalized() * minf(run, f.distance_to(to))

func _pick() -> Array:

	var out: Array = []
	if main == null or not (main.get("ents") is Dictionary):
		return out
	var ur = UiRoot.instance
	if ur != null and ur.get("party_members") is Array:
		for m in ur.party_members:
			if m is Dictionary and m.get("entityId") != null and main.ents.has(int(m.entityId)) and not out.has(int(m.entityId)):
				out.append(int(m.entityId))
	var tg: = int(main.get("target_id")) if main.get("target_id") != null else -1
	if tg >= 0 and main.ents.has(tg) and not out.has(tg):
		out.append(tg)
	if out.size() < 8 and main.get("self_ent") != null:
		var me: = Vector2(float(main.self_ent.bx), float(main.self_ent.bz))
		var now: = Time.get_ticks_msec()
		for want in ["player", "monster"]:
			var near: Array = []
			for id in _legs:
				var e = main.ents.get(id)
				if e == null or not is_instance_valid(e) or int(id) == int(main.self_id) or out.has(int(id)) or str(e.kind) != want:
					continue
				if now - int(_legs[id].at) > 5000:
					continue
				near.append([me.distance_squared_to(Vector2(float(e.bx), float(e.bz))), int(id)])
			near.sort_custom( func(a, b): return a[0] < b[0])
			for n in near.slice(0, (5 if want == "player" else 8) - out.size()):
				out.append(int(n[1]))
	return out

func _process(dt: float) -> void :
	if not visible or main == null:
		return
	var now: = Time.get_ticks_msec()
	p_hitch_tick(dt, now)
	for id in _track:
		if not main.ents.has(id) or not is_instance_valid(main.ents[id]):
			continue
		var e = main.ents[id]
		var p: = Vector2(float(e.bx), float(e.bz))
		if _prev.has(id):
			var jump: float = (p - _prev[id]).length()
			if jump > maxf(2.5, float(e.speed) * dt * 3.0):
				(_snaps.get_or_add(id, []) as Array).append(now)
				p_sn_note(e, id, jump, now)
		_prev[id] = p
	_t += dt
	if _t < 0.5:
		return
	_t = 0.0
	_track = _pick()
	for pid in _prev.keys():
		if not _track.has(pid):
			_prev.erase(pid)
	label.text = _text(now)

func _text(now: int) -> String:
	var L: Array = []
	var b = get_node_or_null("/root/Bench")
	var net = get_node_or_null("/root/Net")
	var bl: Dictionary = b.get("_last") if b != null and b.get("_last") is Dictionary else {}
	var ss = load("res://scripts/settings_store.gd").instance
	var spv = ss.get_value("show_players") if ss != null and is_instance_valid(ss) else "-"
	var fq: = int(ss.get_value("fx_quality")) if ss != null and is_instance_valid(ss) else -1
	var sk: = int(ss.get_value("skill_fx")) if ss != null and is_instance_valid(ss) else -1
	L.append("%s | Show players %s | Effects %s (skills %s)" % [str(Engine.get_meta(&"jobsro_version", "?")), str(spv), 
		["Low", "Medium", "High", "Custom"][clampi(fq, 0, 3)] if fq >= 0 else "-", ["None", "Mine", "All"][clampi(sk, 0, 2)] if sk >= 0 else "-"])
	L.append("LIVE PERF  fps %d | frame p50 %.0f  p95 %.0f  max %.0f ms" % [int(Engine.get_frames_per_second()), float(bl.get("p50", 0)), 
		float(bl.get("p95", 0)), float(bl.get("max", 0))])
	var vr: = get_viewport().get_viewport_rid()
	var anim_n: = 0
	var off_n: = 0
	for id in main.ents:
		var e2 = main.ents[id]
		if not is_instance_valid(e2):
			continue
		if e2.get("p_vis_on") == false:
			off_n += 1
		if e2.get("mob_anim") != null and is_instance_valid(e2.mob_anim) and e2.mob_anim.active and (e2.mob_anim as AnimationPlayer).is_playing():
			anim_n += 1
		elif e2.get("anim") != null and e2.anim != null and e2.anim.get("ap") != null and is_instance_valid(e2.anim.ap) and e2.anim.ap.active and e2.anim.ap.is_playing():
			anim_n += 1
		elif e2.get("p_drop_ap") != null and is_instance_valid(e2.p_drop_ap) and e2.p_drop_ap.is_playing():
			anim_n += 1
	L.append("engine: process %.1f  physics %.1f  render cpu %.1f gpu %.1f ms | draws %d  prims %dk  objs %d | animating %d (off screen %d)" % [
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 
		RenderingServer.viewport_get_measured_render_time_cpu(vr), RenderingServer.viewport_get_measured_render_time_gpu(vr), 
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000), 
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)), anim_n, off_n])
	var pp: Dictionary = b.get("p_pb_prof") if b != null and b.get("p_pb_prof") is Dictionary else {}
	var ks: Array = pp.keys()
	ks.sort_custom( func(x, y): return float(pp[x]) > float(pp[y]))
	var tot: = 0.0
	var parts: Array = []
	for k in ks:
		if not str(k).begins_with("st."):
			tot += float(pp[k])
	for k in ks.slice(0, 7):
		parts.append("%s %.1f" % [k, float(pp[k])])
	L.append("scripts %.1f ms/frame: %s" % [tot, ", ".join(parts)])
	if net != null and net.get("p_pb_last") is Dictionary:
		var r: Dictionary = net.p_pb_last
		L.append("RX %.1f ms/frame (worst %.0f) | oldest waiting %d ms | queued %d | lane moves %d" % [float(r.ms_per_frame), float(r.ms_max), 
			int(r.age_max), int(r.left_max), int(net.get("p_lane_n")) if net.get("p_lane_n") != null else -1])
		var tl: Dictionary = net.get("p_rx_types_last") if net.get("p_rx_types_last") is Dictionary else {}
		var tk: Array = tl.keys()
		tk.sort_custom( func(x, y): return int(tl[x][1]) > int(tl[y][1]))
		var tp: Array = []
		for k in tk.slice(0, 5):
			tp.append("%s %d/%.0fms" % [k, int(tl[k][0]), float(tl[k][1]) / 1000.0])
		L.append("RX 10s: " + (", ".join(tp) if not tp.is_empty() else "-"))
	var kinds: = {}
	var lite: = 0
	for id in main.ents:
		var e = main.ents[id]
		if is_instance_valid(e):
			kinds[str(e.kind)] = int(kinds.get(str(e.kind), 0)) + 1
			if bool(e.get("p398_lite")):
				lite += 1
	var kp: Array = []
	for k in kinds:
		kp.append("%s %d" % [k, int(kinds[k])])
	L.append("ents %d: %s | name tags %d" % [main.ents.size(), ", ".join(kp), lite])
	var med: = -1
	if b != null and b.get("_rtts") is Array and not (b._rtts as Array).is_empty():
		med = int(round(b._pct(b._rtts, 0.5)))
	L.append("ping median %d ms | last %d ms" % [med, int(net.rtt_ms) if net != null else -1])
	L.append(p_hitch_text(now))
	for sn in p_sn_log:
		L.append("snap %s: %.1f u, %.0f s ago, before it: %s" % [sn[0], float(sn[1]), (now - int(sn[2])) / 1000.0, sn[3]])
	L.append("MOVEMENT (party first): wait = queue ms, off = drawn vs server now, snaps/min")
	for id in _track:
		var e = main.ents.get(id)
		if e == null or not is_instance_valid(e):
			continue
		var arr: Array = _snaps.get(id, [])
		while not arr.is_empty() and now - int(arr[0]) > 60000:
			arr.pop_front()
		var nm: = str(e.get("ename")).left(14) + (" (mob)" if str(e.kind) == "monster" else "")
		if not _legs.has(id) or (bool(_legs[id].stop) and now - int(_legs[id].at) > 3000) or now - int(_legs[id].at) > 10000:
			L.append("  %s: standing, snaps %d" % [nm, arr.size()])
			continue
		var off: = Vector2(float(e.bx), float(e.bz)).distance_to(_server_pos(_legs[id]))
		var wait: = int(net.p_pb_mv_wait.get(id, -1)) if net != null and net.get("p_pb_mv_wait") is Dictionary else -1
		var clip: = ""
		if str(e.kind) == "monster" and e.get("anim") != null and e.anim != null:
			clip = " clip %s x%.2f" % [str(e.anim.get("cur")).get_file().left(12), float(e.anim.ap.speed_scale) if e.anim.get("ap") != null else 0.0]
		L.append("  %s: wait %d ms, off %.1f u, snaps %d%s" % [nm, wait, off, arr.size(), clip])
	return "\n".join(L)





var p_h_prev_prof: = {}
var p_h_prev_rx: = {}
var p_h_prev_ents: = 0
var p_h_best: = {}
var p_h_last_us: = 0

func p_hitch_tick(_dt: float, now: int) -> void :
	var us: = Time.get_ticks_usec()
	var wall: = (us - p_h_last_us) / 1000.0 if p_h_last_us > 0 else 0.0
	p_h_last_us = us
	var b = get_node_or_null("/root/Bench")
	var net = get_node_or_null("/root/Net")
	var prof: Dictionary = b.get("prof") if b != null and b.get("prof") is Dictionary else {}
	var parts: Array = []
	for k in prof:
		var d: = float(prof[k]) - float(p_h_prev_prof.get(k, 0.0))
		if d < 0.0:
			d = float(prof[k])
		if d > 500.0 and not str(k).begins_with("st."):
			parts.append([str(k), d / 1000.0])
	p_h_prev_prof = prof.duplicate()
	var rx: Dictionary = net.get("p_rx_types") if net != null and net.get("p_rx_types") is Dictionary else {}
	var rparts: Array = []
	for k in rx:
		var r: Array = rx[k]
		var pr = p_h_prev_rx.get(k)
		var dn: = int(r[0]) - (int(pr[0]) if pr != null else 0)
		var du: = int(r[1]) - (int(pr[1]) if pr != null else 0)
		if dn < 0 or du < 0:
			dn = int(r[0])
			du = int(r[1])
		if du > 500:
			rparts.append([str(k), dn, du / 1000.0])
	p_h_prev_rx = {}
	for k in rx:
		p_h_prev_rx[k] = [int(rx[k][0]), int(rx[k][1])]
	var pk: Array = []
	for nm in ["DRAW", "CANVAS", "SPECIALIZATION", "SURFACE", "MESH"]:
		var cn: String = "PIPELINE_COMPILATIONS_" + nm
		if ClassDB.class_has_integer_constant("Performance", cn):
			var v: = int(Performance.get_monitor(ClassDB.class_get_integer_constant("Performance", cn)))
			var d: int = v - int(p_h_prev_pk.get(nm, v))
			p_h_prev_pk[nm] = v
			if d > 0:
				pk.append("%s %d" % [nm.to_lower(), d])
	var pipes: = ", ".join(pk) if not pk.is_empty() else "0"
	var sl: = ""
	if b != null and str(b.get("p_sl_last")) != "" and parts.any( func(x): return x[0] == "load_sync"):
		sl = str(b.get("p_sl_last"))
	var vb: = int(load("res://scripts/entity.gd").p_vis_back)
	var back: = vb - p_h_prev_back if p_h_prev_back >= 0 else 0
	p_h_prev_back = vb
	var ne: = int(main.ents.size()) if main.get("ents") is Dictionary else 0
	var spawn: = ne - p_h_prev_ents
	p_h_prev_ents = ne
	var bl: Dictionary = b.get("_last") if b != null and b.get("_last") is Dictionary else {}
	var med: = maxf(10.0, float(bl.get("p50", 16.0)))
	if wall > 2.0 * med and (p_h_best.is_empty() or wall >= float(p_h_best.ms) or now - int(p_h_best.at) > 10000):
		parts.sort_custom( func(x, y): return x[1] > y[1])
		rparts.sort_custom( func(x, y): return x[2] > y[2])
		p_h_best = {"ms": wall, "at": now, "parts": parts.slice(0, 4), "rx": rparts.slice(0, 4), "spawn": spawn, "pipes": pipes, "back": back, "sl": sl}

func p_hitch_text(now: int) -> String:
	if p_h_best.is_empty() or now - int(p_h_best.at) > 10000:
		return "worst frame 10s: no hitch"
	var ps: Array = []
	var sum: = 0.0
	for x in p_h_best.parts:
		ps.append("%s %.0f" % [x[0], x[1]])
		sum += float(x[1])
	var rs: Array = []
	for x in p_h_best.rx:
		rs.append("%s x%d %.0f" % [x[0], int(x[1]), x[2]])
	return "worst frame 10s: %.0f ms (%.0f s ago) | scripts %s%s | RX %s | ents %+d | pipelines %s | bodies back on screen %d | engine / other ~%.0f ms" % [float(p_h_best.ms), 
		(now - int(p_h_best.at)) / 1000.0, ", ".join(ps) if not ps.is_empty() else "-", 
		(" (loaded " + str(p_h_best.sl) + ")") if str(p_h_best.get("sl", "")) != "" else "", ", ".join(rs) if not rs.is_empty() else "-", 
		int(p_h_best.spawn), str(p_h_best.get("pipes", "0")), int(p_h_best.get("back", 0)), maxf(0.0, float(p_h_best.ms) - sum)]





var p_sn_last: = {}
var p_sn_log: Array = []

func p_sn_note(e, id: int, jump: float, now: int) -> void :
	var cause: = "none"
	var lv = p_sn_last.get(id)
	if lv is Array and now - int(lv[1]) <= 600:
		cause = "%s %d ms" % [str(lv[0]), now - int(lv[1])]
	var nm: = str(e.get("ename")).left(14) + (" (mob)" if str(e.kind) == "monster" else "")
	p_sn_log.push_front([nm, jump, now, cause])
	if p_sn_log.size() > 4:
		p_sn_log.pop_back()
var p_h_prev_pc: = -1
var p_h_prev_back: = -1
var p_h_prev_pk: = {}
