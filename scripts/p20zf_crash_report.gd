extends RefCounted
















const REPORT_PATH: = "/api/v1/client/crash"
const PREV: = "user://blackbox_prev.log"
const PENDING: = "user://p20zf_crash_pending.json"
const INSTALL_ID: = "user://p20zf_install_id.txt"
const LINES: = 60
const MAX_TRIES: = 5
const MAX_AGE_S: = 3 * 86400

static var _done: = false

static func run(main: Node) -> void :
	if _done or main == null:
		return
	_done = true
	var net = main.get_node_or_null("/root/Net")
	if net == null or bool(net.get("bridge_mode")):
		return
	var q: Array = p90_load_queue()
	var rep = _classify()
	if rep == null:
		print("JOBSRO crash report: previous run ended cleanly (nothing to send)")
	else:
		q.append({"rep": rep, "tries": 0, "firstAt": Time.get_unix_time_from_system()})
		while q.size() > P90_QUEUE_MAX:
			q.pop_front()
		p90_save_queue(q)
	if q.is_empty():
		return
	await p23o_wait_token(main, net)
	var keep: Array = []
	for pend in q:
		var ok: bool = await p90_send_one(main, net, pend)
		if not ok:
			keep.append(pend)
	p90_save_queue(keep)


static func p90_send_one(main: Node, net: Node, pend: Dictionary) -> bool:
	var rep2: Dictionary = pend.rep
	if str(net.get("token")) != "" and str(rep2.get("charName", "")) == "":
		var acc = net.get("account")
		if acc is Dictionary and acc.get("name") != null:
			rep2["account"] = str(acc.get("name"))
	print("JOBSRO crash report: sending (%s, scene %s, last crumb '%s', %d lines, try %d)" % [str(rep2.reason), 
		str(rep2.get("scene")), str(rep2.get("lastCrumb")), (rep2.lines as Array).size(), int(pend.tries) + 1])
	var code: int = await _post(main, net, rep2)
	print("JOBSRO crash report: server answered %d" % code)
	if (code >= 200 and code < 300) or code == 400 or code == 413:
		return true
	pend.tries = int(pend.tries) + 1
	if int(pend.tries) >= MAX_TRIES or Time.get_unix_time_from_system() - float(pend.firstAt) > MAX_AGE_S:
		print("JOBSRO crash report: given up after %d tries" % int(pend.tries))
		return true
	return false


static func _post(main: Node, net: Node, body: Dictionary) -> int:
	var req: = HTTPRequest.new()
	req.timeout = 0.0
	net.add_child(req)
	var headers: = PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	if str(net.get("token")) != "":
		headers.append("Authorization: Bearer " + str(net.token))
	var box: = [false, 0]
	req.request_completed.connect( func(_r, code, _h, _b) -> void :
		box[0] = true
		box[1] = code)
	if req.request(str(net.origin) + REPORT_PATH, headers, HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		req.queue_free()
		return 0
	var t0: = Time.get_ticks_msec()
	while not box[0] and Time.get_ticks_msec() - t0 < 10000:
		await (Engine.get_main_loop() as SceneTree).process_frame
	if not box[0]:
		req.cancel_request()
	req.queue_free()
	return int(box[1]) if box[0] else 0

static func _classify():
	if not FileAccess.file_exists(PREV):
		return null
	var text: = FileAccess.get_file_as_string(PREV)
	if not text.contains("CRUMB START"):
		return null
	var lines: = text.split("\n", false)
	var last: = ""
	var scene: = "boot"
	var zone: = ""
	var charname: = ""
	var x = null
	var z = null
	var p_build: = ""
	for ln in lines:
		var at: = ln.find("CRUMB ")
		if at < 0:
			continue
		var c: = ln.substr(at + 6)
		var cut: = c.find(" frames=")
		c = (c.left(cut) if cut >= 0 else c).strip_edges()
		if c.begins_with("BUILD "):
			p_build = c.substr(6)
			continue
		last = c
		if c.begins_with("scene "):
			scene = c.get_slice(" ", 1)
		elif c.begins_with("world "):
			scene = "world"
			if not c.begins_with("world frame") and not c.begins_with("world ready"):
				charname = c.substr(6).strip_edges()
		elif c.begins_with("zone ready "):
			var parts: = c.split(" ", false)
			zone = parts[2] if parts.size() > 2 else ""
			if parts.size() > 4:
				x = float(parts[3])
				z = float(parts[4])
		elif c.begins_with("zone switch "):
			var ps: = c.split(" ", false)
			zone = (ps[4] + " (loading)") if ps.size() > 4 else zone
		elif c.begins_with("world ready "):
			zone = c.get_slice(" ", 2)
		elif c.begins_with("world frame zone "):
			zone = c.get_slice(" ", 3)
	var wh: = p90_where(lines)
	if not wh.is_empty():
		if str(wh.get("zone", "")) != "" and not zone.ends_with("(loading)"):
			zone = str(wh.zone)
		if wh.has("x"):
			x = float(wh.x)
			z = float(wh.z)
	var kind_planned: = p90_planned_kind(lines)
	if kind_planned == "" and (last.begins_with("EXIT") or _p23o_planned(lines)):
		return null
	var wd: = p90_watchdog(lines)

	var kind: = "foreground"
	var lowmem: = false
	var mem_last: = {}
	var peak: = -1
	var pauses: = 0
	for ln in lines:
		if ln.contains("CRUMB LOW MEMORY") or ln.contains("CRUMB OS MEMORY WARNING") or ln.contains("CRUMB TRIM low memory"):
			lowmem = true
		if ln.contains("CRUMB PAUSED"):
			pauses += 1
		var mi: = ln.find(" MEM {")
		var ml: = 5
		if mi < 0:
			mi = ln.find(" MEMS {")
			ml = 6
		if mi >= 0:
			var js: = ln.substr(mi + ml)
			var cut2: = js.find("} frames=")
			var mm = JSON.parse_string(js.left(cut2 + 1) if cut2 >= 0 else js)
			if mm is Dictionary and (int(mm.get("rssMb", -1)) > 0 or int(mm.get("availMb", -1)) > 0):
				mm["at"] = _ms_of(ln)
				mem_last = mm
				peak = maxi(peak, int(mm.get("peakMb", mm.get("rssMb", -1))))
	if last == "PAUSED":
		kind = "background"
	if _p23o_last_real(lines).begins_with("UPDATE"):
		kind = "update"
	elif lowmem:
		kind = "memory_suspect"
	var bg: = p80_background(lines)
	if bg:
		kind = "background"
	var bench0 = Engine.get_main_loop().root.get_node_or_null("/root/Bench") if Engine.get_main_loop() is SceneTree else null
	if bench0 != null and bench0.has_method("p80_read_now"):
		bench0.p80_read_now()
	var tail: Array = []
	for i in range(maxi(0, lines.size() - LINES), lines.size()):
		tail.append(lines[i].left(300))
	var mem: Dictionary = OS.get_memory_info() if OS.has_method("get_memory_info") else {}
	var mem_now: = false
	if mem_last.is_empty():
		mem_last = _p23o_mem_now()
		mem_now = true

	var files: Array = []
	for f in DirAccess.get_files_at("user://"):
		var lf: = f.to_lower()
		if lf.contains("session") or lf.contains("token") or lf.contains("autologin") or lf.contains("secret") or files.size() >= 40:
			continue
		var fa: = FileAccess.open("user://" + f, FileAccess.READ)
		files.append({"name": f, "size": fa.get_length() if fa != null else -1})
	var method: = RenderingServer.get_current_rendering_method()
	var rep: = {
		"build": str(Engine.get_meta(&"jobsro_version", "")).get_slice(" ", 0), 
		"platform": OS.get_name().to_lower(), "installId": _install_id(), 
		"device": {"model": OS.get_model_name(), "os": OS.get_name(), "osVersion": OS.get_version(), 
			"ramMb": int(float(mem.get("physical", -1)) / 1048576.0) if float(mem.get("physical", -1)) > 0.0 else -1}, 
		"gpu": {"vendor": RenderingServer.get_video_adapter_vendor(), "renderer": RenderingServer.get_video_adapter_name(), 
			"driver": RenderingServer.get_video_adapter_api_version(), "api": "gles3" if method == "gl_compatibility" else ("metal" if RenderingServer.get_current_rendering_driver_name() == "metal" else "vulkan")}, 
		"startedAt": _ms_of(lines[0]) if not lines.is_empty() else null, 
		"lastSeenAt": _ms_of(lines[lines.size() - 1]) if not lines.is_empty() else null, 
		"scene": scene, "zone": zone, "x": x, "z": z, "charName": charname, 
		"reason": "unclean_exit", "lines": tail, "lastCrumb": last, "files": files, 
		"exitKind": kind, "lowMemory": lowmem, "pauses": pauses, "mem": mem_last, "memPeakMb": peak, 
		"background": bg, "inGameCrash": not bg and kind != "update", 
	}

	for mk in ["rssMb", "availMb", "totalMb", "peakMb"]:
		rep[mk] = int(mem_last.get(mk, -1))
	rep["memFromReport"] = mem_now
	if mem_now:
		rep["peakMb"] = -1

	if kind_planned != "":
		rep.exitKind = kind_planned
		rep.reason = kind_planned + "_relaunch"
		rep.inGameCrash = false
		rep["planned"] = true
	elif not wd.is_empty():
		rep.exitKind = "watchdog"
		rep.reason = str(wd.reason)
		rep.inGameCrash = false
		rep["watchdog"] = wd
	var sr: = p90_safe_reset()
	if sr != "":
		rep["safeReset"] = sr

	var bench = Engine.get_main_loop().root.get_node_or_null("/root/Bench") if Engine.get_main_loop() is SceneTree else null
	if bench != null and bench.has_method("p21d_mem"):
		var now_mem: Dictionary = bench.p21d_mem()
		if int(now_mem.get("totalMb", -1)) > 0:
			rep.device.ramMb = int(now_mem.totalMb)


	if p_build != "":
		var bp: = p_build.split(" ", false)
		rep.build = bp[0] if bp.size() > 0 else rep.build
		rep["app"] = " ".join(bp.slice(1))
		rep["buildFrom"] = "crashed_run"
	else:
		rep["buildFrom"] = "next_start"
	if str(rep.build) == "":
		rep.build = "unknown"
	var p67x = JSON.parse_string(FileAccess.get_file_as_string("user://p67_exit.json")) if FileAccess.file_exists("user://p67_exit.json") else null
	if p67x is Array and not (p67x as Array).is_empty():
		rep["androidExit"] = p67x
		DirAccess.remove_absolute("user://p67_exit.json")
	return rep


static func _ms_of(line: String):
	var dt: = line.get_slice(" ", 0)
	if dt.length() < 19:
		return null
	var bias: = int(Time.get_time_zone_from_system().get("bias", 0))
	return int((Time.get_unix_time_from_datetime_string(dt) - bias * 60) * 1000)

static func _install_id() -> String:
	if FileAccess.file_exists(INSTALL_ID):
		var s: = FileAccess.get_file_as_string(INSTALL_ID).strip_edges()
		if s.length() >= 16:
			return s
	var id: = ""
	for i in 32:
		id += "0123456789abcdef"[randi() % 16]
	var f: = FileAccess.open(INSTALL_ID, FileAccess.WRITE)
	if f:
		f.store_string(id)
		f.close()
	return id

static func _load_pending():
	if not FileAccess.file_exists(PENDING):
		return null
	var d = JSON.parse_string(FileAccess.get_file_as_string(PENDING))
	return d if d is Dictionary and d.get("rep") is Dictionary else null

static func _save_pending(p: Dictionary) -> void :
	var f: = FileAccess.open(PENDING, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(p))
		f.close()









static func _p23o_last_real(lines: Array) -> String:
	for i in range(lines.size() - 1, -1, -1):
		var ln: String = lines[i]
		var at: = ln.find("CRUMB ")
		if at < 0:
			continue
		var c: = ln.substr(at + 6)
		var cut: = c.find(" frames=")
		c = (c.left(cut) if cut >= 0 else c).strip_edges()
		if c == "PAUSED" or c == "RESUMED" or c.begins_with("LOW MEMORY") or c.begins_with("TRIM"):
			continue
		return c
	return ""

static func _p23o_planned(lines: Array) -> bool:
	return _p23o_last_real(lines).begins_with("EXIT")

static func _p23o_mem_now() -> Dictionary:
	var ml = Engine.get_main_loop()
	var bench = (ml as SceneTree).root.get_node_or_null("/root/Bench") if ml is SceneTree else null
	if bench == null or not bench.has_method("p21d_mem"):
		return {}
	var m: Dictionary = bench.p21d_mem()
	m["memFromReport"] = true
	return m

static func p23o_wait_token(main: Node, net: Node) -> void :
	var t0: = Time.get_ticks_msec()
	while str(net.get("token")) == "" and Time.get_ticks_msec() - t0 < 600000:
		await (Engine.get_main_loop() as SceneTree).create_timer(2.0).timeout





static func p80_background(lines: Array) -> bool:
	for i in range(lines.size() - 1, -1, -1):
		var ln: String = lines[i]
		var at: = ln.find("CRUMB ")
		if at < 0:
			continue
		var c: = ln.substr(at + 6)
		var cut: = c.find(" frames=")
		c = (c.left(cut) if cut >= 0 else c).strip_edges()
		if c.begins_with("LOW MEMORY") or c.begins_with("OS MEMORY WARNING") or c.begins_with("TRIM"):
			continue
		if c.begins_with("STALL "):
			var marker: = "(last crumb 'CRUMB "
			var mi: = c.find(marker)
			if mi >= 0:
				var ref: = c.substr(mi + marker.length())
				var qi: = ref.find("'")
				if qi >= 0:
					ref = ref.left(qi).strip_edges()
				if ref == "PAUSED":
					continue
				if ref.begins_with("LOW MEMORY") or ref.begins_with("OS MEMORY WARNING") or ref.begins_with("TRIM"):
					continue
				return false
			continue
		return c == "PAUSED"
	return false










const P90_QUEUE: = "user://p20zf_crash_queue.json"
const P90_QUEUE_MAX: = 5

static func p90_load_queue() -> Array:
	var q: Array = []
	if FileAccess.file_exists(P90_QUEUE):
		var d = JSON.parse_string(FileAccess.get_file_as_string(P90_QUEUE))
		if d is Array:
			for e in d:
				if e is Dictionary and e.get("rep") is Dictionary:
					q.append(e)
	var old = _load_pending()
	if old != null:
		q.push_front(old)
		DirAccess.remove_absolute(PENDING)
	return q

static func p90_save_queue(q: Array) -> void :
	if q.is_empty():
		if FileAccess.file_exists(P90_QUEUE):
			DirAccess.remove_absolute(P90_QUEUE)
		return
	var f: = FileAccess.open(P90_QUEUE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(q))
		f.close()

static func p90_where(lines: Array) -> Dictionary:
	for i in range(lines.size() - 1, -1, -1):
		var ln: String = lines[i]
		var mi: = ln.find(" MEMS {")
		if mi < 0:
			continue
		var js: = ln.substr(mi + 6)
		var cut: = js.find("} frames=")
		var mm = JSON.parse_string(js.left(cut + 1) if cut >= 0 else js)
		if mm is Dictionary and mm.has("zone"):
			return mm
	return {}

static func p90_planned_kind(lines: Array) -> String:
	var lr: = _p23o_last_real(lines)
	if lr.begins_with("EXIT update"):
		return "updater"
	return ""

static func p90_watchdog(lines: Array) -> Dictionary:
	if lines.is_empty():
		return {}
	var end_ms = _ms_of(lines[lines.size() - 1])
	if end_ms == null:
		return {}

	var rr: = "user://render_reason.txt"



	if FileAccess.file_exists(rr) and FileAccess.get_file_as_string(rr).strip_edges() != "":
		var mt: = float(FileAccess.get_modified_time(rr)) * 1000.0
		if mt >= float(end_ms) - 5000.0 and mt <= float(end_ms) + 60000.0:
			return {"reason": "renderer_watchdog", "text": FileAccess.get_file_as_string(rr).strip_edges().left(160)}

	var res_ms = null
	for i in range(lines.size() - 1, -1, -1):
		var ln: String = lines[i]
		var at: = ln.find("CRUMB ")
		if at < 0:
			continue
		var c: = ln.substr(at + 6)
		var cut: = c.find(" frames=")
		c = (c.left(cut) if cut >= 0 else c).strip_edges()
		if c == "RESUMED":
			res_ms = _ms_of(ln)
			break
		if c == "PAUSED" or c.begins_with("LOW MEMORY") or c.begins_with("TRIM") or c.begins_with("OS MEMORY"):
			continue
		break
	if res_ms == null:
		return {}
	var gap: = float(end_ms) - float(res_ms)
	var beat: = "user://p67_beat.txt"
	var beat_ms: = float(FileAccess.get_modified_time(beat)) * 1000.0 if FileAccess.file_exists(beat) else 0.0
	if gap >= 0.0 and gap <= 15000.0 and beat_ms < float(res_ms) + 500.0:
		return {"reason": "resume_watchdog", "afterResumeMs": int(gap)}
	return {}

static func p90_safe_reset() -> String:
	var cur: = "user://blackbox.log"
	if not FileAccess.file_exists(cur):
		return ""
	for ln in FileAccess.get_file_as_string(cur).split("\n", false):
		var at: = ln.find("CRUMB SAFE RESET ")
		if at >= 0 and not ln.contains("SAFE RESET start"):
			return ln.substr(at + 6).left(200)
	return ""
