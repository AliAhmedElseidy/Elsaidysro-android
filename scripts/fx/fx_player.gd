class_name FxPlayer
extends Node






























enum Frame{AUTO, ENTITY, BONE, WORLD}

const ROOT_SCALE: = 0.15

class Handle:
	var inst: FxInstance
	var serial: = -1
	var pend: Pending = null
	func is_alive() -> bool:
		if pend != null:
			return not pend.cancelled
		return inst != null and inst.alive and inst.serial == serial
	func stop() -> void :
		if pend != null:
			pend.cancelled = true
			return
		if is_alive():
			FxPlayer._finish(inst, false)
	func root() -> Node3D:
		return inst.root if (pend == null and is_alive()) else null
	func counts() -> Dictionary:
		return inst.counts() if (pend == null and is_alive()) else {}

	func p93_kill_fade(ms: float) -> void :
		if ms <= 0.0 or pend != null:
			stop()
			return
		if is_alive() and inst.p93_kill_at < 0.0:
			inst.p93_kill_at = inst.elapsed_ms
			inst.p93_kill_ms = ms

class Pending:
	var path: = ""
	var parent_id: = 0
	var opts: Dictionary
	var h: Handle
	var cancelled: = false


class Job:
	var path: = ""
	var emit: = 4096
	var births: = 4096
	var lives: = PackedInt32Array()
	var g: FxGraph
	var tex: = {}
	var meshes: = {}
	var task: = -1
	var us: = 0
	var load_res: = true
	var mesh_todo: = {}
	func run() -> void :
		var t0: = Time.get_ticks_usec()
		g = FxGraph.load_graph(path, emit, births)
		if g.ok:
			_walk(g.root)
		us = Time.get_ticks_usec() - t0
	func _walk(t: FxGraph.NodeT) -> void :
		if t.leaf != null:
			var L: = t.leaf
			if t.life_valid:
				g.leaf_tables(L, maxi(1, t.int0), t.ctrls)
			else:
				for lf in lives:
					g.leaf_tables(L, lf, t.ctrls)
			if load_res and L.texture != "" and not tex.has(L.texture):
				tex[L.texture] = FxMat.load_texture(L.texture)
			if load_res and L.is_mesh and L.mesh_name != "" and not meshes.has(L.mesh_name) and not mesh_todo.has(L.mesh_name):
				mesh_todo[L.mesh_name] = true
		elif load_res and t.link != null and t.link.texture != "" and not tex.has(t.link.texture):
			tex[t.link.texture] = FxMat.load_texture(t.link.texture)
		for c in t.children:
			_walk(c)

static var runner: FxPlayer
static var manual: = false
static var test_camera: Camera3D
static var graphs: = {}
static var pools: = {}
static var active: Array = []
static var cap_emit: = 4096
static var cap_births: = 4096
static var pool_cap: = 32
static var max_active: = 400
static var _serial: = 0
static var _var_life: = {}
static var last_step_us: = 0
static var cull_offscreen: = true
static var cull_radius: = 10.0
static var skipped_last: = 0
static var gpu_particles: = true
static var clock_ms: = 0.0


static var st_play_n: = 0
static var st_play_us: = 0
static var st_play_max_us: = 0
static var st_built: = 0
static var async_compile: = true
static var _jobs: = {}
static var _pending: Array = []
static var st_async: = 0
static var st_job_us: = 0

static func set_low_fidelity(low: bool) -> void :
	cap_emit = 256 if low else 4096
	cap_births = 192 if low else 4096
	graphs.clear()
	clear_pools()

static func res_path(p: String) -> String:
	if p.begins_with("res://"):
		return p
	if p.begins_with("fx/"):
		return "res://assets/" + p
	return "res://assets/fx/effects/" + p

static func graph(path: String) -> FxGraph:
	var p: = res_path(path)
	if graphs.has(p):
		return graphs[p]
	if _jobs.has(p):
		var job: Job = _jobs[p]
		if WorkerThreadPool.is_task_completed(job.task):
			WorkerThreadPool.wait_for_task_completion(job.task)
			_jobs.erase(p)
			_adopt(job)
			return graphs[p]




	var g: = FxGraph.load_graph(p, cap_emit, cap_births)
	if not g.ok:
		push_warning("[fx] " + g.error)
	graphs[p] = g
	_var_life[p] = g.ok and _has_var_life(g.root)
	return g

static func _has_var_life(t) -> bool:
	if not t.life_valid:
		return true
	for c in t.children:
		if _has_var_life(c):
			return true
	return false

static func play(path: String, parent: Node3D, opts: Dictionary = {}) -> Handle:
	var t0: = Time.get_ticks_usec()
	var h: = _play(path, parent, opts)
	if p_fx_on and h.inst != null:
		_p_fx_note(path, h.inst.root, parent)
	var us: = Time.get_ticks_usec() - t0
	if p20i_diag and recording == null:
		_p20i_count(parent, h)
	st_play_n += 1
	st_play_us += us
	st_play_max_us = maxi(st_play_max_us, us)
	return h

static func _play(path: String, parent: Node3D, opts: Dictionary) -> Handle:
	var h: = Handle.new()
	if P_FX2E.p_spawnlog and recording == null:
		print("JOBSRO fxspawn play %s t=%d loop=%s" % [path.get_file(), Time.get_ticks_msec(), str(opts.get("loop", false))])
	if recording != null:
		recording.append({"path": res_path(path), "duration_ms": maxf(100.0, float(opts.get("duration_ms", 1000.0))), 
			"wsl": bool(opts.get("world_space_links", false)), "lpo": bool(opts.get("link_pos_only", false)), 
			"lk": p118_wants(parent, opts), "loop": bool(opts.get("loop", false))})
		return h
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return h
	if active.size() >= max_active:
		return h
	var p398_o = _p20i_owner(parent)
	if p398_o != null and (bool(p398_o.get("p398_lite")) or bool(p398_o.get("p398_hidden"))):
		return h
	_ensure_runner(parent)
	var rp: = res_path(path)
	if p99_on and p99_others_n >= P99_OTHERS_MAX and not p98_mine(parent):
		p99_refused += 1
		return h
	if fx2_route and not FX2R.FX2S.dev_off and not manual and opts.get("color_mul") == null and not bool(opts.get("flip_x", false)) and p_fx2_ok(parent, opts):
		var fe: = FX2R.efp_for(rp)
		if fe != "":
			var h2: = _fx2_play(fe, parent, opts, p398_o)
			if fx2_log:
				print("JOBSRO fx2r ", fe, " routed=", h2 != null, " loop=", opts.get("loop", false), " frame=", opts.get("frame", 0), " parent=", parent.name, " scale_u=", opts.get("scale_u", 1.0), " pscale=", parent.global_transform.basis.y.length(), " owner=", str(_p20i_owner(parent).get("kind")) if _p20i_owner(parent) != null else "-", " at=", parent.global_position)
			if h2 != null:
				return h2
		elif fx2_log:
			print("JOBSRO fx2r OLD ", rp)
	if not graphs.has(rp) and async_compile and not manual:

		request_graph(rp, float(opts.get("duration_ms", 1000.0)))
		var pd: = Pending.new()
		pd.path = rp
		pd.parent_id = parent.get_instance_id()
		pd.opts = opts
		pd.h = h
		h.pend = pd
		_pending.append(pd)
		st_async += 1
		return h
	var g: = graph(path)
	if p265_on and bool(opts.get("loop", false)) and g.ok:
		g = p265_graph(path)
	if not g.ok:
		return h
	if p99_on and p99_others_n >= P99_OTHERS_MAX and not p98_mine(parent):
		p99_refused += 1
		return h
	var p: = g.path
	var dur: = maxf(100.0, float(opts.get("duration_ms", 1000.0)))
	var lk: = p118_wants(parent, opts)
	var key: = "%s|%s|%s|%s|%s" % [p, str(dur) if _var_life[p] else "", opts.get("world_space_links", false), opts.get("link_pos_only", false), lk]
	var inst: FxInstance = null
	var pool: Array = pools.get(key, [])
	while not pool.is_empty() and inst == null:
		var c: FxInstance = pool.pop_back()
		_pooled_n = maxi(0, _pooled_n - 1)
		if is_instance_valid(c.root):
			inst = c
	if inst != null:
		inst.reset(parent, opts)
	else:
		if not p98_can_build(parent):
			return h
		inst = FxInstance.new()
		inst.key = key
		inst.color_mul = opts.get("color_mul")
		inst.build(g, parent, opts.merged({"p118_links": lk}, true))
		FxMat.flush_tables()
		st_built += 1
		if p271_log != null:
			p271_log.append(key)
		p98_est += p98_leaves(inst)
	inst.loop = bool(opts.get("loop", false))
	inst.color_mul = opts.get("color_mul")
	inst.fade_in_ms = maxf(0.0, float(opts.get("fade_in_ms", 0.0)))
	inst.fade_out_ms = maxf(0.0, float(opts.get("fade_out_ms", 0.0)))
	inst.flip_x = bool(opts.get("flip_x", false))
	inst.on_ended = opts.get("on_ended", Callable())
	inst.hold_ms = float(opts.get("hold_ms", 0.0)) if (FxMat.hold and FxMat.freeze) else 0.0
	inst.p99_mine = not p99_on or p98_mine(parent)
	inst.p93_kill_at = -1.0
	inst.p398_owner = p398_o
	_place(inst, parent, opts)
	inst.cull_radius = cull_radius * maxf(1.0, float(opts.get("scale_u", 1.0)) * inst.graph.graph_scale)
	inst.start_ticks = clock_ms / FxInstance.V1
	inst.gpu_start()
	_serial += 1
	inst.serial = _serial
	inst.alive = true
	inst.elapsed_ms = 0.0
	inst.fresh = true
	inst.update(_camera())
	active.append(inst)
	h.inst = inst
	h.serial = inst.serial
	return h




static func _place(inst: FxInstance, parent: Node3D, opts: Dictionary) -> void :
	var C: = _frame_basis(parent, int(opts.get("frame", Frame.AUTO)))
	var pg: = parent.global_transform
	var a: = pg.basis.y.length()
	if a < 1e-06:
		a = 1.0
	var off: Vector3 = opts.get("offset", Vector3.ZERO)
	var pos: = off / a
	var ry: = 0.0
	var rx: = 0.0
	var rz: = 0.0
	var fd = opts.get("face_dir")
	if fd is Vector3 and (fd as Vector3).length_squared() > 1e-06:
		var l: Vector3 = (pg.basis * C).inverse() * (fd as Vector3)
		var b: = Vector3(l.x, 0.0, - l.z)
		if b.length_squared() < 1e-06:
			b = Vector3(0, 0, 1)
		b = b.normalized()
		ry = atan2(b.x, b.z)
	var pr = opts.get("post_rot")
	if pr is Vector3:
		rx += pr.x
		ry += pr.y
		rz += pr.z
	var sc: = ROOT_SCALE * float(opts.get("scale_u", 1.0)) / a * inst.graph.graph_scale
	var rb: = Basis(Vector3.UP, - ry) * Basis(Vector3.RIGHT, - rx) * Basis(Vector3.BACK, rz)
	inst.root.transform = Transform3D(C, Vector3.ZERO) * Transform3D(rb.scaled(Vector3(sc, sc, sc)), Vector3(pos.x, pos.y, - pos.z))
	if inst.p270_node != null:



		var p270_faced: bool = C != Basis.IDENTITY or (fd is Vector3 and (fd as Vector3).length_squared() > 1e-06)
		var p270_hint: = str(opts.get("p270", ""))
		inst.p270_lock = p270_hint == "world"
		if p270_hint == "arrow":

			inst.p270_node.basis = Basis.from_scale(Vector3(1, -1, 1))
		elif p270_hint == "world":
			inst.p270_lock_now()
		else:
			inst.p270_node.basis = Basis.from_scale(Vector3(-1, 1, 1) if p270_faced else Vector3(1, 1, -1))





static func _frame_basis(parent: Node3D, f: int) -> Basis:
	if f == Frame.AUTO:
		f = Frame.ENTITY if ("rot_y" in parent) else Frame.WORLD
	match f:
		Frame.ENTITY:
			return Basis(Vector3.UP, PI)
		Frame.BONE:
			return Basis.from_scale(Vector3(1, 1, -1))
	return Basis.IDENTITY

static func _camera() -> Camera3D:
	if test_camera and is_instance_valid(test_camera):
		return test_camera
	if runner and runner.is_inside_tree():
		return runner.get_viewport().get_camera_3d()
	return null

static func _ensure_runner(any: Node) -> void :
	if manual or (runner and is_instance_valid(runner)):
		return
	runner = FxPlayer.new()
	runner.name = "FxPlayer"
	runner.process_priority = 100
	any.get_tree().root.add_child.call_deferred(runner)

func _process(delta: float) -> void :
	var _t0: = Time.get_ticks_usec()
	_process_real(delta)
	Bench.padd("fx", Time.get_ticks_usec() - _t0)

func _process_real(delta: float) -> void :
	if not _warm_q.is_empty() or not _warm_hold.is_empty():
		_warm_step()
	if not manual:
		step(delta * 1000.0)
	if p20i_diag and Time.get_ticks_msec() >= p20i_next:
		p20i_next = Time.get_ticks_msec() + 5000
		_p20i_report()

func _exit_tree() -> void :
	if runner == self:
		stop_all()
		clear_pools()
		_warm_q.clear()
		_warm_hold.clear()
		_warm_holder = null
		runner = null

static func step(dt_ms: float) -> void :
	var t0: = Time.get_ticks_usec()
	clock_ms += dt_ms
	if clock_ms > 3600000.0:
		_rebase(3000000.0)
	FxMat.set_clock(clock_ms / FxInstance.V1)
	var p_t: = Time.get_ticks_usec()
	if not _jobs.is_empty():
		_poll_jobs()
	p_t = _p_sect("fx_jobs", p_t)
	if not _pending.is_empty():
		_start_pending()
	p_t = _p_sect("fx_start", p_t)
	if not FxMover.live.is_empty():
		FxMover.step_all(dt_ms)
	FxMat.flush_tables()
	p_t = _p_sect("fx_move", p_t)
	var cam: = _camera()
	var planes: Array = cam.get_frustum() if (cull_offscreen and cam) else []
	skipped_last = 0
	p99_frame += 1
	var others: = 0
	var i: = active.size() - 1
	while i >= 0:
		var inst: FxInstance = active[i]
		if not inst.alive:
			active.remove_at(i)
		elif not is_instance_valid(inst.root) or not inst.root.is_inside_tree():
			inst.alive = false
			active.remove_at(i)
			if "fx2r" in inst:
				inst.call("p_anchor_gone")
		elif inst.fresh and not manual:
			inst.fresh = false



		else:
			inst.elapsed_ms += dt_ms
			if ( not inst.loop and inst.elapsed_ms >= inst.end_eff()) or (inst.p93_kill_at >= 0.0 and inst.elapsed_ms >= inst.p93_kill_at + inst.p93_kill_ms):
				_finish(inst, true)
			elif inst.p398_owner != null and _p398_off(inst):
				if inst.loop:
					skipped_last += 1
				else:
					_finish(inst, true)
			elif p94_sleep:
				skipped_last += 1
			elif not planes.is_empty() and _outside(planes, inst.root.global_position, inst.cull_radius):
				skipped_last += 1
			elif not inst.p99_mine and (inst.serial + p99_frame) % 2 == 1:
				others += 1
				skipped_last += 1
			else:
				if not inst.p99_mine:
					others += 1
				inst.update(cam)
		i -= 1
	_p_sect("fx_upd", p_t)
	p99_others_n = others
	last_step_us = Time.get_ticks_usec() - t0

static func _rebase(shift_ms: float) -> void :
	clock_ms -= shift_ms
	for inst in active:
		inst.start_ticks -= shift_ms / FxInstance.V1
		inst.gpu_start()

static func _outside(planes: Array, p: Vector3, r: float) -> bool:
	for pl in planes:
		if (pl as Plane).distance_to(p) > r:
			return true
	return false

static func _finish(inst: FxInstance, ended: bool) -> void :
	if not inst.alive:
		return
	inst.alive = false
	active.erase(inst)
	if fx2_log:
		print("JOBSRO fxend ", ("fx2r " + str(inst.efp)) if "fx2r" in inst else ("old " + inst.graph.path), " ms=", int(inst.elapsed_ms), " ended=", ended, " loop=", inst.loop)
	var cb: = inst.on_ended
	inst.on_ended = Callable()
	if is_instance_valid(inst.root):
		inst.hide_all()
		var par: = inst.root.get_parent()
		if par:
			par.remove_child(inst.root)
		_pool_or_free(inst)
	if ended and cb.is_valid():
		cb.call()

static func stop_all() -> void :
	FxMover.stop_all()
	for pd in _pending:
		pd.cancelled = true
	_pending.clear()
	for inst in active.duplicate():
		_finish(inst, false)
	active.clear()

static func clear_pools() -> void :



	var old: = pools
	pools = {}
	_pooled_n = 0
	var done: = {}
	for k in old:
		for inst in old[k]:
			if inst == null or not is_instance_valid(inst.root):
				continue
			var id: int = inst.root.get_instance_id()
			if done.has(id):
				continue
			done[id] = true
			if inst.root.get_parent() == null and not inst.root.is_queued_for_deletion():
				inst.root.free()
			inst.alive = false

static func stats() -> Dictionary:
	var s: = {"effects": active.size(), "nodes": 0, "leaves": 0, "links": 0, "slots": 0, "live": 0, "draws": 0, 
		"materials": FxMat.material_count(), "graphs": graphs.size(), "step_us": last_step_us, "skipped": skipped_last, 
		"movers": FxMover.live.size(), "pending": _pending.size(), "jobs": _jobs.size(), "pooled": _pooled_n, 
		"pool_freed": st_pool_freed}
	for inst in active:
		var c: Dictionary = inst.counts()
		for k in c:
			s[k] += c[k]
	return s





static func request_graph(path: String, duration_ms: = -1.0) -> bool:
	var p: = res_path(path)
	if graphs.has(p):
		return true
	if _jobs.has(p):
		return false
	var job: = Job.new()
	job.path = p
	job.emit = cap_emit
	job.births = cap_births


	job.load_res = DisplayServer.get_name() != "headless"
	if duration_ms > 0.0:
		job.lives.append(maxi(1, int(round(maxf(100.0, duration_ms) / FxInstance.V1))))
	job.task = WorkerThreadPool.add_task(job.run, false, "fx graph")
	_jobs[p] = job
	return false

static func _poll_jobs() -> void :
	var ready: Array = []
	for p in _jobs:
		var job: Job = _jobs[p]
		if WorkerThreadPool.is_task_completed(job.task):
			ready.append(job)
	for job in ready:
		WorkerThreadPool.wait_for_task_completion(job.task)
		_jobs.erase(job.path)
		_adopt(job)

static func _adopt(job: Job) -> void :
	st_job_us += job.us
	for n in job.tex:
		FxMat.adopt_texture(n, job.tex[n])
	for n in job.meshes:
		FxMat.adopt_mesh(n, job.meshes[n])
	for n in job.mesh_todo:
		if not FxMat.has_mesh(n):
			FxMat.adopt_mesh(n, FxMat.build_mesh(n))
	var g: = job.g
	if not g.ok:
		push_warning("[fx] " + g.error)
	graphs[job.path] = g
	_var_life[job.path] = g.ok and _has_var_life(g.root)

static func _start_pending() -> void :
	var i: = 0
	while i < _pending.size():
		var pd: Pending = _pending[i]
		if pd.cancelled:
			_pending.remove_at(i)
			continue
		if not graphs.has(pd.path):
			i += 1
			continue
		_pending.remove_at(i)
		var parent: Node3D = null
		if pd.parent_id != 0:
			var o = instance_from_id(pd.parent_id)
			if o != null and is_instance_valid(o):
				parent = o as Node3D
		pd.h.pend = null
		if parent == null or not parent.is_inside_tree():
			continue
		var h2: = play(pd.path, parent, pd.opts)
		pd.h.inst = h2.inst
		pd.h.serial = h2.serial














static var warm_budget_ms: = 6.0
static var _warm_q: Array = []
static var _warm_hold: Array = []
static var _warm_holder: Node3D
static var _warm_seen: = {}
static var _variants_done: = {}
static var warm_log: = {"steps": 0, "frames": 0, "worst_ms": 0.0, "total_ms": 0.0, "variants": 0, "trees": 0, "models": 0}
static var recording = null

static func warmup(entries: Array, any: Node) -> int:
	if any == null or not any.is_inside_tree():
		return 0
	_ensure_runner(any)
	var n: = 0
	for e in entries:
		var kind: = str(e.get("kind", "fx"))
		var k: = "%s|%s|%s|%s|%s|%s|%s" % [kind, e.get("path", ""), e.get("duration_ms", ""), e.get("wsl", false), e.get("lpo", false), e.get("lk", false), e.get("loop", false)]
		if _warm_seen.has(k):
			continue
		_warm_seen[k] = true
		if kind == "fx":
			request_graph(str(e.path), float(e.get("duration_ms", -1.0)))
		_warm_q.append(e)
		n += 1
	return n


static func warm_pending() -> int:
	return _warm_q.size() + _warm_hold.size()

static func _warm_step() -> void :
	var pbg = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("/root/Bench")
	if pbg != null and pbg.has_method("p_bg_allow") and not pbg.p_bg_allow():
		return
	var t0: = Time.get_ticks_usec()
	if _warm_holder == null or not is_instance_valid(_warm_holder):
		_warm_holder = Node3D.new()
		_warm_holder.name = "fx_warm"
		runner.add_child(_warm_holder)
	var cam: = _camera()
	if cam:
		_warm_holder.global_position = cam.global_position - cam.global_basis.z * 3.0
	var i: = _warm_hold.size() - 1
	while i >= 0:
		var hd: Array = _warm_hold[i]
		hd[1] -= 1
		if hd[1] <= 0:
			_warm_release(hd)
			_warm_hold.remove_at(i)
		i -= 1
	if not _jobs.is_empty():
		_poll_jobs()
	var budget: = int((P_WARM_COVER_MS if pbg != null and bool(pbg.get("p_bg_cover")) else warm_budget_ms) * 1000.0)
	var qi: = 0
	while qi < _warm_q.size() and Time.get_ticks_usec() - t0 < budget:
		var e: Dictionary = _warm_q[qi]
		var u0: = Time.get_ticks_usec()
		match str(e.get("kind", "fx")):
			"variants":
				_warm_q.remove_at(qi)
				var vs: = _variant_list()
				for j in vs.size():
					_warm_q.insert(qi + j, {"kind": "variant", "v": vs[j]})
			"variant":
				_warm_q.remove_at(qi)
				_warm_variant(e.v)
			"model":
				_warm_q.remove_at(qi)
				var c: = FxModel.spawn(str(e.path), _warm_holder)
				if c:
					c.scale = Vector3.ONE * 1e-06
					_warm_hold.append([c, 2, "model", null])
					warm_log.models += 1
			_:
				var p: = res_path(str(e.path))
				if not graphs.has(p):
					if not _jobs.has(p):
						request_graph(p, float(e.get("duration_ms", -1.0)))
					qi += 1
					continue
				_warm_q.remove_at(qi)
				_warm_tree(e)
		warm_log.steps += 1
		var us: = Time.get_ticks_usec() - u0
		if us > int(warm_log.get("worst_step_us", 0)):
			warm_log.worst_step_us = us
			warm_log.worst_step = "%s %s" % [e.get("kind", "fx"), str(e.get("path", e.get("v", {}).get("key", e.get("v", {}).get("kind", ""))))]
	var ms: = (Time.get_ticks_usec() - t0) / 1000.0
	warm_log.frames += 1
	warm_log.total_ms += ms
	warm_log.worst_ms = maxf(warm_log.worst_ms, ms)

static func _variant_list() -> Array:
	var out: Array = []
	var p: = "res://data/fx_variants.json"
	if FileAccess.file_exists(p):
		var j = JSON.parse_string(FileAccess.get_file_as_string(p))
		if j is Dictionary:
			out.append_array(j.get("variants", []))
	if p270_on:
		for v0 in out.duplicate():
			if str(v0.get("kind", "leaf")) == "leaf" and bool(v0.get("gpu", true)) and int(v0.get("view", 0)) == 0 and int(v0.get("backface", 1)) != 1:
				var vf: Dictionary = v0.duplicate()
				vf["p270_flip"] = true
				out.append(vf)

	out.append({"kind": "trail", "op": "ONE"})
	out.append({"kind": "trail", "op": "INVSRCALPHA"})
	return out


static func _warm_variant(v: Dictionary) -> void :
	var kind: = str(v.get("kind", "leaf"))
	var res: = {"src_blend": str(v.get("src_blend", "")), "dst_blend": str(v.get("dst_blend", "")), "backface": int(v.get("backface", 1))}
	if kind == "trail":
		var tm: = FxTrail.warm_material(str(v.op))
		var k0: = "trail|%s" % tm.get_rid()
		if _variants_done.has(k0):
			return
		_variants_done[k0] = true
		var im: = ImmediateMesh.new()
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for q in 4:
			im.surface_set_color(Color(1, 1, 1, 0))
			im.surface_set_uv(Vector2(q * 0.5, q % 2))
			im.surface_add_vertex(Vector3.ZERO)
		im.surface_end()
		_warm_mesh_node(im, tm)
		return
	if kind == "ribbon":
		var rm: = FxMat.material(res, "", FxMat.View.RIBBON, false)
		var k1: = "ribbon|%s" % rm.get_rid()
		if _variants_done.has(k1):
			return
		_variants_done[k1] = true
		var am: = ArrayMesh.new()
		var arr: = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
		arr[Mesh.ARRAY_COLOR] = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 0)])
		arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1)])
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arr)
		_warm_mesh_node(am, rm)
		return
	var gpu: = bool(v.get("gpu", true))
	var view: = int(v.get("view", 0))
	var clamp_uv: = bool(v.get("clamp", false))
	var colors: = bool(v.get("colors", false))
	FxMat.p270_cull_flip = bool(v.get("p270_flip", false))
	var mat: = FxMat.material_gpu(res, "", view, clamp_uv) if gpu else FxMat.material(res, "", view, clamp_uv)
	FxMat.p270_cull_flip = false
	var k: = "leaf|%s|%s" % [mat.get_rid(), colors]
	if _variants_done.has(k):
		return
	_variants_done[k] = true
	var mm: = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.use_custom_data = colors
	mm.mesh = FxMat.plate()
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	mm.custom_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	var mmi: = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat.duplicate() if (FxMat.no_inst and gpu) else mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if gpu:

		FxMat.iparam(mmi, &"fx_a", Vector4(1000000000.0, 1, 0, 0))
		FxMat.iparam(mmi, &"fx_b", Vector4(0, 1, 1, 1))
	_warm_holder.add_child(mmi)
	_warm_hold.append([mmi, 2, "free", null])
	warm_log.variants += 1

static func _warm_mesh_node(m: Mesh, mat: Material) -> void :
	var mi: = MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	_warm_holder.add_child(mi)
	_warm_hold.append([mi, 2, "free", null])
	warm_log.variants += 1


static func _warm_tree(e: Dictionary) -> void :
	var g: = graph(str(e.path))
	if not g.ok:
		return
	var lp: = bool(e.get("loop", false)) and p265_on
	if lp:
		g = p265_graph(str(e.path))
	var p: = g.path
	var dur: = maxf(100.0, float(e.get("duration_ms", 1000.0)))
	var wsl: = bool(e.get("wsl", false))
	var lpo: = bool(e.get("lpo", false))
	var lk: = bool(e.get("lk", false))
	var key: = "%s|%s|%s|%s|%s" % [p, str(dur) if _var_life[p] else "", wsl, lpo, lk]
	var have: = (pools.get(key, []) as Array).size()
	for c in maxi(0, int(e.get("copies", 1)) - have):
		if p98_estimate() > p98_cap() * 0.5:
			warm_log["p276_skipped"] = int(warm_log.get("p276_skipped", 0)) + 1
			return
		var inst: = FxInstance.new()
		inst.key = key
		inst.build(g, _warm_holder, {"duration_ms": dur, "world_space_links": wsl, "link_pos_only": lpo, "p118_links": lk, "loop": lp})
		FxMat.flush_tables()
		_warm_hold.append([inst.root, 2, "tree", inst])
		warm_log.trees += 1

static func _warm_release(hd: Array) -> void :
	var n = hd[0]
	match str(hd[2]):
		"model":
			FxModel.release(n)
		"tree":
			var inst: FxInstance = hd[3]
			if is_instance_valid(inst.root):
				inst.hide_all()
				var par: = inst.root.get_parent()
				if par:
					par.remove_child(inst.root)
				_pool_or_free(inst)
		_:
			if is_instance_valid(n):
				(n as Node).queue_free()








static var pool_total_cap: = 1200
static var _pooled_n: = 0
static var st_pool_freed: = 0

static func _pool_or_free(inst: FxInstance) -> void :
	if "fx2r" in inst:
		inst.root.free()
		return
	var pool: Array = pools.get(inst.key, [])
	if pool.size() < pool_cap and _pooled_n < pool_total_cap:
		pool.append(inst)
		pools[inst.key] = pool
		_pooled_n += 1
	else:
		inst.root.free()
		st_pool_freed += 1

static func pooled_count() -> int:
	return _pooled_n


static var p20i_diag: = OS.has_feature("staging")
static var p20i_next: = 0
static var p20i_counts: = {}

static func _p20i_owner(n: Node):
	while n != null:
		if n.has_method("set_hp") and n.get("kind") != null and n.get("id") != null:
			return n
		n = n.get_parent()
	return null

static func _p20i_count(parent: Node3D, h: Handle) -> void :
	var st: = "started" if h.inst != null else ("pending" if h.pend != null else "dropped")
	var cls: = "noparent"
	if parent != null and is_instance_valid(parent) and parent.is_inside_tree():
		var main: = parent.get_tree().root.get_node_or_null("Main")
		var e = _p20i_owner(parent)
		var pid: = []
		var ur = UiRoot.instance
		if ur != null:
			for m in ur.party_members:
				if m is Dictionary and m.get("entityId") != null:
					pid.append(int(m.entityId))
		if e != null and main != null and int(e.id) == int(main.self_id):
			cls = "own"
		elif e != null and main != null and int(e.id) == int(main.target_id):
			cls = "target"
		elif e != null and pid.has(int(e.id)):
			cls = "party"
		else:
			var cam: = _camera()
			if cam == null:
				cls = "nocam"
			else:
				var p: = parent.global_position
				var r: = cull_radius
				if cam.global_position.distance_to(p) - r > cam.far:
					cls = "beyond"
				elif _outside(cam.get_frustum(), p, r):
					cls = "behind" if ( - cam.global_transform.basis.z).dot(p - cam.global_position) < 0.0 else "offscreen"
				else:
					cls = "visible"
			if e == null:
				cls = "world_" + cls
			elif str(e.kind) == "player":
				cls = "player_" + cls
			else:
				cls = str(e.kind) + "_" + cls
	var k: = "%s|%s" % [cls, st]
	p20i_counts[k] = int(p20i_counts.get(k, 0)) + 1

static func _p20i_report() -> void :
	var leaves: = 0
	var parts: = 0
	var vis_mmi: = 0
	for inst in active:
		for R in inst.leaves:
			if R.n > 0:
				leaves += 1
				parts += R.alive
				if R.mmi != null and R.mmi.is_visible_in_tree():
					vis_mmi += 1
	var pl: = 0
	for k in pools:
		for pinst in pools[k]:
			if pinst != null and is_instance_valid(pinst.root):
				for R in pinst.leaves:
					if R.n > 0:
						pl += 1
	var ents: = 0
	if runner != null and runner.is_inside_tree():
		var mn = runner.get_tree().root.get_node_or_null("Main")
		if mn != null and mn.get("ents") is Dictionary:
			ents = (mn.ents as Dictionary).size()
	var cap: = int(ProjectSettings.get_setting("rendering/limits/global_shader_variables/buffer_size", 65536))
	print("JOBSRO fxcount active=%d leaves=%d parts=%d visible_mm=%d pooled=%d pooled_leaves=%d ents=%d iu_inst=%d iu_cap=%d built=%d skipped=%d step_us=%d plays5s=%s" % [
		active.size(), leaves, parts, vis_mmi, _pooled_n, pl, ents, leaves + pl + ents, cap / 16, st_built - p20l_built0, 
		skipped_last, last_step_us, JSON.stringify(p20i_counts)])
	p20l_built0 = st_built
	p20i_counts = {}


static var p20l_built0: = 0




static func p23n_trim_pools(keep: int) -> int:
	var n: = 0
	for k in pools.keys():
		var arr: Array = pools[k]
		while arr.size() > keep:
			var inst = arr.pop_back()
			_pooled_n = maxi(0, _pooled_n - 1)
			if inst != null and is_instance_valid(inst.root) and inst.root.get_parent() == null and not inst.root.is_queued_for_deletion():
				inst.root.free()
				n += 1
		if arr.is_empty():
			pools.erase(k)
	return n


static var p94_sleep: = false








static var p98_est: = 0
static var _p98_next: = 0
static var p98_refused: = 0
static var p98_trimmed: = 0

static func p98_cap() -> int:
	return int(ProjectSettings.get_setting("rendering/limits/global_shader_variables/buffer_size", 65536)) / 16

static func p98_leaves(inst: FxInstance) -> int:
	var n: = 0
	for R in inst.leaves:
		if R.n > 0:
			n += 1
	return n

static func p98_estimate(force: = false) -> int:
	var now: = Time.get_ticks_msec()
	if not force and now < _p98_next:
		return p98_est
	_p98_next = now + 500
	var n: = 0
	for inst in active:
		n += p98_leaves(inst)
	for k in pools:
		for pinst in pools[k]:
			if pinst != null and is_instance_valid(pinst.root):
				n += p98_leaves(pinst)
	if runner != null and runner.is_inside_tree():
		var mn = runner.get_tree().root.get_node_or_null("Main")
		if mn != null and mn.get("ents") is Dictionary:
			n += (mn.ents as Dictionary).size()
	p98_est = n
	return n

static func p98_can_build(parent: Node3D) -> bool:
	var cap: = p98_cap()
	var est: = p98_estimate()
	if est > cap * 0.7:
		var fr: = p23n_trim_pools(2)
		if fr > 0:
			p98_trimmed += fr
			est = p98_estimate(true)
	if est < cap * 0.8:
		return true
	if _pooled_n > 0:
		var fr2: = p23n_trim_pools(0)
		if fr2 > 0:
			p98_trimmed += fr2
			est = p98_estimate(true)
			if est < cap * 0.8:
				return true
	if est < cap * 0.92 and p98_mine(parent):
		return true
	p98_refused += 1
	if p98_refused % 50 == 1:
		print("JOBSRO p98 fx budget: %d / %d slots - new effect refused (%d so far, %d pooled trees freed)" % [est, cap, p98_refused, p98_trimmed])
	return false



static func p98_mine(parent: Node3D) -> bool:
	var e = _p20i_owner(parent)
	if e == null or not parent.is_inside_tree():
		return false
	var main: = parent.get_tree().root.get_node_or_null("Main")
	if main == null:
		return false
	var id: = int(e.id)
	if id == int(main.self_id) or id == int(main.target_id):
		return true
	if float(p99_attackers.get(id, 0.0)) > Time.get_ticks_msec():
		return true
	return false






const P99_OTHERS_MAX: = 80
static var p99_on: = true
static var p99_frame: = 0
static var p99_others_n: = 0
static var p99_refused: = 0
static var p99_attackers: = {}




static func p89_world_offset(p: Vector3) -> Vector3:
	return Vector3(p.x, p.y, - p.z)



static var p118_test_off: = false

static func p118_wants(parent: Node3D, opts: Dictionary) -> bool:
	if p118_test_off or bool(opts.get("world_space_links", false)) or parent == null:
		return false
	var f: = int(opts.get("frame", Frame.AUTO))
	if f == Frame.AUTO:
		f = Frame.ENTITY if ("rot_y" in parent) else Frame.WORLD
	return f != Frame.WORLD




static var p265_on: = true
static var p265_graphs: = {}

static func p265_graph(path: String) -> FxGraph:
	var p: = res_path(path)
	if p265_graphs.has(p):
		return p265_graphs[p]
	var g: = FxGraph.load_graph(p, cap_emit, cap_births, true)
	if g.ok:
		g.path = p + "#loop"
		_var_life[g.path] = _has_var_life(g.root)
	p265_graphs[p] = g
	return g




static var p270_on: = true


static var p271_log = null


static func _p398_off(inst) -> bool:
	var o = inst.p398_owner
	if not is_instance_valid(o):
		inst.p398_owner = null
		return false
	if bool(o.get("p398_lite")) or bool(o.get("p398_hidden")):
		return true
	return o is Node3D and not (o as Node3D).is_visible_in_tree()




const FX2R: = preload("res://scripts/fx2/fx2_route.gd")
static var fx2_route: = true
static var fx2_log: = OS.get_environment("FX2ROUTE_LOG") == "1"

static func _fx2_play(efp: String, parent: Node3D, opts: Dictionary, p398_o) -> Handle:
	var inst = FX2R.new()
	inst.start(efp, parent, opts)
	_place(inst, parent, opts)
	if not inst.attach(opts, p398_o if p398_o != null else _p20i_owner(parent)):
		if is_instance_valid(inst.root):
			inst.root.free()
		return null
	inst.on_ended = opts.get("on_ended", Callable())
	inst.p93_kill_at = -1.0
	inst.p398_owner = p398_o
	inst.cull_radius = cull_radius * maxf(1.0, float(opts.get("scale_u", 1.0)))
	inst.start_ticks = clock_ms / FxInstance.V1
	_serial += 1
	inst.serial = _serial
	inst.alive = true
	inst.elapsed_ms = 0.0
	inst.fresh = true


	inst.p99_mine = not p99_on or p98_mine(parent)
	var fn = inst.get("n")
	if not inst.p99_mine and fn != null and is_instance_valid(fn):
		fn.set("p_half", true)
		fn.set("p_half_ofs", inst.serial & 1)
	active.append(inst)
	var h: = Handle.new()
	h.inst = inst
	h.serial = inst.serial
	return h





const P_FX2E: = preload("res://scripts/fx2/fx2_effect.gd")

static func p_fx2_ok(parent: Node3D, opts: Dictionary) -> bool:
	if not P_FX2E._nat_tried:
		P_FX2E._native_boot()
	if P_FX2E.use_native or not OS.has_feature("template"):
		return true
	if str(opts.get("fx2_group", "")) != "_berserk":
		return false
	var o = _p20i_owner(parent)
	var m = parent.get_tree().root.get_node_or_null("Main") if parent != null and parent.is_inside_tree() else null
	return o != null and m != null and int(o.get("id")) == int(m.get("self_id"))




const P_WARM_COVER_MS: = 24.0


static func _p_sect(key: String, t0: int) -> int:
	var t: = Time.get_ticks_usec()
	if t - t0 > 0:
		Bench.padd(key, t - t0)
	return t




static var p_fx_on: = false
static var _p_fx_mm = null

static func _p_fx_note(path: String, root: Node3D, parent: Node) -> void :
	if root == null or not is_instance_valid(root) or parent == null or not is_instance_valid(parent):
		return
	if _p_fx_mm == null:
		_p_fx_mm = load("res://scripts/movement/move_metrics.gd")
	var o = _p20i_owner(parent)
	_p_fx_mm.fx_spawn(path, root, o if o != null and is_instance_valid(o) else null, root.get_tree().root.get_node("Net"))
