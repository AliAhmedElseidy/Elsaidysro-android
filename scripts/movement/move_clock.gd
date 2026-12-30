extends RefCounted












const RING: = 8
const SLEW: = 0.125
const STEP_MS: = 1000.0
const RATE_UP: = 1.04
const RATE_DOWN: = 0.88
const DEAD_MS: = 8.0

static var _ring: Array = []
static var _raw: = NAN
static var _off: = NAN
static var _r: = NAN
static var _r_frame: = -1
static var _r_us: = 0

static func _sample(net: Node) -> void :
	var raw: = float(net.server_time0) - float(net.local_time0)
	if float(net.server_time0) <= 0.0:
		return
	if not is_nan(_raw) and absf(raw - _raw) < 0.01:
		return
	_raw = raw
	_ring.append([raw, float(net.rtt_ms)])
	while _ring.size() > RING:
		_ring.pop_front()
	var s: Array = _ring.duplicate()
	s.sort_custom( func(a, b): return float(a[1]) < float(b[1]))
	var low: Array = []
	for i in maxi(1, (s.size() + 1) / 2):
		low.append(float(s[i][0]))
	low.sort()
	var tgt: float = low[low.size() / 2]
	if is_nan(_off) or absf(tgt - _off) > STEP_MS:
		_off = tgt
		_ring = [[raw, float(net.rtt_ms)]]
	else:
		_off += (tgt - _off) * SLEW


static func now(net: Node) -> float:
	_sample(net)
	if is_nan(_off):
		return float(Time.get_ticks_msec())
	return float(Time.get_ticks_msec()) + _off


static func render(net: Node, delay: float) -> float:
	var f: = Engine.get_process_frames()
	var us: = Time.get_ticks_usec()
	if f == _r_frame:
		return _r
	var tgt: = now(net) - delay
	if is_nan(_r) or tgt - _r > STEP_MS:
		_r = tgt
	else:
		var dt: = maxf(0.0, float(us - _r_us) / 1000.0)
		var err: = tgt - (_r + dt)
		var rate: = 1.0
		if err > DEAD_MS:
			rate = minf(RATE_UP, 1.0 + err / 1000.0)
		elif err < - DEAD_MS:
			rate = maxf(RATE_DOWN, 1.0 + err / 1000.0)
		_r += dt * rate
	_r_frame = f
	_r_us = us
	return _r

static func reset() -> void :
	_ring.clear()
	_raw = NAN
	_off = NAN
	_r = NAN
	_r_frame = -1
