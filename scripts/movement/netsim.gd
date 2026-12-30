








extends RefCounted

static var on: = false
static var delay_ms: = 0.0
static var jitter_ms: = 0.0
static var loss_pct: = 0.0
static var stall_ms: = 0.0
static var stall_every_s: = 0.0
static var stall_dir: = "both"
const RTO_MS: = 300.0
static var q_in: Array = []
static var q_out: Array = []
static var last_in: = 0.0
static var last_out: = 0.0
static var stall_in_until: = 0.0
static var stall_out_until: = 0.0
static var next_stall: = INF
static var n_in: = 0
static var n_out: = 0
static var n_lost: = 0
static var n_stalls: = 0

static func configure(a: Array) -> String:
	if a.size() < 2:
		return stat()
	if str(a[1]) == "off":
		on = false
		return "netsim off (%d in / %d out still queued)" % [q_in.size(), q_out.size()]
	if str(a[1]) == "stall":
		var ms: = maxf(0.0, float(a[2])) if a.size() > 2 else 2500.0
		var dir: = _dir(a[3]) if a.size() > 3 else "both"
		if not on:
			delay_ms = 0.0
			jitter_ms = 0.0
			loss_pct = 0.0
			stall_every_s = 0.0
			next_stall = INF
			on = true
		_stall_now(ms, dir)
		return "netsim stall %d ms %s now" % [ms, dir]
	delay_ms = maxf(0.0, float(a[1]))
	jitter_ms = maxf(0.0, float(a[2])) if a.size() > 2 else 0.0
	loss_pct = clampf(float(a[3]), 0.0, 50.0) if a.size() > 3 else 0.0
	stall_ms = maxf(0.0, float(a[4])) if a.size() > 4 else 0.0
	stall_every_s = maxf(0.0, float(a[5])) if a.size() > 5 else 0.0
	stall_dir = _dir(a[6]) if a.size() > 6 else "both"
	next_stall = _now() + stall_every_s * 1000.0 * randf_range(0.5, 1.5) if stall_every_s > 0.0 and stall_ms > 0.0 else INF
	n_in = 0
	n_out = 0
	n_lost = 0
	n_stalls = 0
	on = true
	return "netsim on: rtt +%d ms, jitter %d ms, loss %.1f %%, stall %d ms %s every ~%.0f s" % [delay_ms, jitter_ms, loss_pct, stall_ms, stall_dir, stall_every_s]

static func _dir(v) -> String:
	var s: = str(v)
	return s if s in ["both", "up", "down"] else "both"

static func _stall_now(ms: float, dir: String) -> void :
	var until: = _now() + ms
	if dir != "down":
		stall_out_until = maxf(stall_out_until, until)
	if dir != "up":
		stall_in_until = maxf(stall_in_until, until)
	n_stalls += 1

static func stat() -> String:
	return "netsim %s: in %d out %d lost %d stalls %d queued %d/%d" % ["on" if on else "off", n_in, n_out, n_lost, n_stalls, q_in.size(), q_out.size()]

static func _now() -> float:
	return float(Time.get_ticks_msec())

static func _release(last: float, outgoing: bool) -> float:
	var now: = _now()
	if now >= next_stall:
		_stall_now(stall_ms, stall_dir)
		next_stall = now + stall_ms + stall_every_s * 1000.0 * randf_range(0.5, 1.5)
	var r: = now + (delay_ms + randf() * jitter_ms) * 0.5
	if loss_pct > 0.0 and randf() * 100.0 < loss_pct:
		r += RTO_MS + delay_ms
		n_lost += 1
	return maxf(maxf(r, stall_out_until if outgoing else stall_in_until), last)


static func hold_in(pkt: PackedByteArray) -> bool:
	if not on and q_in.is_empty():
		return false
	last_in = _release(last_in, false) if on else maxf(_now(), last_in)
	q_in.append([last_in, pkt])
	n_in += 1
	return true

static func hold_out(txt: String) -> bool:
	if not on and q_out.is_empty():
		return false
	last_out = _release(last_out, true) if on else maxf(_now(), last_out)
	q_out.append([last_out, txt])
	n_out += 1
	return true

static func busy() -> bool:
	return on or not q_in.is_empty() or not q_out.is_empty()

static func due_in() -> Array:
	var out: Array = []
	var now: = _now()
	while not q_in.is_empty() and (float(q_in[0][0]) <= now or not on):
		out.append(q_in.pop_front()[1])
	return out

static func due_out() -> Array:
	var out: Array = []
	var now: = _now()
	while not q_out.is_empty() and (float(q_out[0][0]) <= now or not on):
		out.append(q_out.pop_front()[1])
	return out

static func clear() -> void :
	q_in.clear()
	q_out.clear()
	last_in = 0.0
	last_out = 0.0
	stall_in_until = 0.0
	stall_out_until = 0.0
