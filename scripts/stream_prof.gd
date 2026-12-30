extends RefCounted









static var frame: = {}
static var last_frame: = {}
static var _sum: = {}
static var _max: = {}
static var _cnt: = {}
static var _tot_max: = 0
static var _over: = [0, 0, 0]
static var _frames: = 0
static var _t0: = 0
static var _last_frame_id: = -1
static var _pc0: = -1
static var pipeline_draw_compiles: = 0
static var enabled: = true

static func add(key: String, us: int) -> void :
	if not enabled:
		return
	frame_begin()
	frame[key] = int(frame.get(key, 0)) + us
	Bench.padd("st." + key, us)



static func frame_begin() -> void :
	var fid: = Engine.get_process_frames()
	if fid == _last_frame_id:
		return
	_last_frame_id = fid
	var tot: = 0
	for k in frame:
		var v: int = frame[k]
		tot += v
		_sum[k] = int(_sum.get(k, 0)) + v
		_max[k] = maxi(int(_max.get(k, 0)), v)
		_cnt[k] = int(_cnt.get(k, 0)) + 1
	_tot_max = maxi(_tot_max, tot)
	if tot > 2000: _over[0] += 1
	if tot > 4000: _over[1] += 1
	if tot > 8000: _over[2] += 1
	last_frame = frame
	frame = {}
	_frames += 1
	var pc: = int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW))
	if _pc0 >= 0 and pc > _pc0:
		pipeline_draw_compiles += pc - _pc0
	_pc0 = pc
	var now: = Time.get_ticks_msec()
	if _t0 == 0:
		_t0 = now
	if now - _t0 >= 5000:
		_flush()
		_t0 = now

static func _flush() -> void :
	if _frames <= 0:
		return
	var out: = {"frames": _frames, "totMaxMs": snappedf(_tot_max / 1000.0, 0.01), 
		"over2ms": _over[0], "over4ms": _over[1], "over8ms": _over[2], 
		"pipeDrawCompiles": pipeline_draw_compiles}
	for k in _sum:
		out[k] = [snappedf(float(_sum[k]) / 1000.0 / _frames, 0.001), snappedf(_max[k] / 1000.0, 0.01), _cnt[k]]
	var pb = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("/root/Bench")
	if pb == null or bool(pb.get("p_verbose")):
		print("JOBSRO_STREAM ", JSON.stringify(out))
	_sum.clear()
	_max.clear()
	_cnt.clear()
	_tot_max = 0
	_over = [0, 0, 0]
	_frames = 0
	pipeline_draw_compiles = 0
