extends RefCounted





static var _measure_on: = false

static func line(tree: SceneTree) -> String:
	var root: = tree.root
	var vr: = root.get_viewport_rid()
	if not _measure_on:
		RenderingServer.viewport_set_measure_render_time(vr, true)
		_measure_on = true
	var b = root.get_node_or_null("Bench")
	var bl: Dictionary = b.get("_last") if b != null and b.get("_last") is Dictionary else {}
	var o: = {
		"p50": bl.get("p50", -1), "p95": bl.get("p95", -1), "max": bl.get("max", -1), 
		"procMs": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.1), 
		"physMs": snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.1), 
		"rcpu": snappedf(RenderingServer.viewport_get_measured_render_time_cpu(vr), 0.1), 
		"rgpu": snappedf(RenderingServer.viewport_get_measured_render_time_gpu(vr), 0.1), 
		"draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), 
		"inFrame": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)), 
		"res": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)), 
		"staticMb": snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1), 
		"tweens": tree.get_processed_tweens().size(), 
		"animLibs": EntAnim._lib_cache.size(), 
	}
	var m = root.get_node_or_null("Main")
	if m != null and m.get("ents") is Dictionary:
		var kinds: = {}
		var lite: = 0
		var anim_n: = 0
		var off_n: = 0
		for id in m.ents:
			var e = m.ents[id]
			if not is_instance_valid(e):
				continue
			kinds[str(e.kind)] = int(kinds.get(str(e.kind), 0)) + 1
			if bool(e.get("p398_lite")):
				lite += 1
			if e.get("p_vis_on") == false:
				off_n += 1
			if e.get("mob_anim") != null and is_instance_valid(e.mob_anim) and e.mob_anim.active and (e.mob_anim as AnimationPlayer).is_playing():
				anim_n += 1
			elif e.get("anim") != null and e.anim != null and e.anim.get("ap") != null and is_instance_valid(e.anim.ap) and e.anim.ap.active and e.anim.ap.is_playing():
				anim_n += 1
			elif e.get("p_drop_ap") != null and is_instance_valid(e.p_drop_ap) and e.p_drop_ap.is_playing():
				anim_n += 1
		o["ents"] = kinds
		o["tags"] = lite
		o["animating"] = anim_n
		o["offScreen"] = off_n
	var EF = load("res://scripts/fx2/fx2_effect.gd")
	var bt = EF.get("_batcher")
	if bt != null and is_instance_valid(bt) and bt.get("mesh") is Mesh:
		o["fx2Surf"] = (bt.mesh as Mesh).get_surface_count()
	if ClassDB.class_exists("EfpNative") and ClassDB.class_has_method("EfpNative", "stats"):
		var st = ClassDB.class_call_static("EfpNative", "stats", true)
		if st is Array and st.size() >= 5:
			o["fx2Rebuilds"] = st[0]
			o["fx2Updates"] = st[1]
			if st.size() >= 13:
				o["fx2Retired"] = st[12]
	o["worst1sFps"] = _w1s if _w1s < 100000 else -1
	o["worstFrameMs"] = _wf
	_w1s = 100000
	_wf = 0
	if b != null:
		o["syncLoads"] = int(b.get("p_sl_n"))
		if int(b.get("p_sl_n")) > 0:
			o["syncMaxMs"] = int(b.get("p_sl_max_us")) / 1000
			o["syncMax"] = str(b.get("p_sl_path"))
		b.set("p_sl_n", 0)
		b.set("p_sl_max_us", 0)
		b.set("p_sl_path", "")
	var pk: = {}
	for nm in ["CANVAS", "MESH", "SURFACE", "DRAW", "SPECIALIZATION"]:
		var cn: String = "PIPELINE_COMPILATIONS_" + nm
		if ClassDB.class_has_integer_constant("Performance", cn):
			var v: = int(Performance.get_monitor(ClassDB.class_get_integer_constant("Performance", cn)))
			var d: int = v - int(_pl_prev.get(nm, v))
			_pl_prev[nm] = v
			if d > 0:
				pk[nm.to_lower()] = d
	o["pipelines"] = pk
	return "BEAT2 " + JSON.stringify(o)


static var _sec_frames: = 0
static var _sec_t: = 0.0
static var _w1s: = 100000
static var _wf: = 0
static var _pl_prev: = {}

static func tick(delta: float) -> void :
	_sec_frames += 1
	_sec_t += delta
	_wf = maxi(_wf, int(delta * 1000.0))
	if _sec_t >= 1.0:
		_w1s = mini(_w1s, int(round(_sec_frames / _sec_t)))
		_sec_frames = 0
		_sec_t = 0.0
