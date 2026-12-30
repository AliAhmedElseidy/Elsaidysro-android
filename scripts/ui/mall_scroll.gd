extends RefCounted





const MOVE_PX: = 7.0
const FRICTION: = 3.2
const MIN_VEL: = 25.0

var offset: = 0.0
var content: = 0.0
var view: = 0.0
var vel: = 0.0
var dragging: = false
var _p0: = 0.0
var _off0: = 0.0
var _last: = 0.0
var _lt: = 0

func max_offset() -> float:
	return maxf(0.0, content - view)

func set_extent(content_len: float, view_len: float) -> void :
	content = content_len
	view = view_len
	offset = clampf(offset, 0.0, max_offset())

func can_scroll() -> bool:
	return content > view + 0.5

func reset() -> void :
	offset = 0.0
	vel = 0.0
	dragging = false


func press(p: float) -> void :
	vel = 0.0
	_p0 = p
	_off0 = offset
	_last = p
	_lt = Time.get_ticks_msec()
	dragging = false


func drag(p: float) -> bool:
	if not dragging:
		if absf(p - _p0) < MOVE_PX or not can_scroll():
			return false
		dragging = true
		_p0 = p
		_off0 = offset
	var now: = Time.get_ticks_msec()
	var dt: = maxf(1.0, float(now - _lt))
	vel = lerpf(vel, - (p - _last) / (dt / 1000.0), 0.5)
	_last = p
	_lt = now
	offset = clampf(_off0 - (p - _p0), 0.0, max_offset())
	return true

func release() -> void :
	if not dragging or absf(vel) < 60.0 or Time.get_ticks_msec() - _lt > 80:
		vel = 0.0
	dragging = false


func step(dt: float) -> bool:
	if dragging or vel == 0.0:
		return false
	vel *= exp( - dt * FRICTION)
	if absf(vel) < MIN_VEL:
		vel = 0.0
	var before: = offset
	offset = clampf(offset + vel * dt, 0.0, max_offset())
	if is_equal_approx(before, offset):
		vel = 0.0
	return not is_equal_approx(before, offset)

func wheel(delta: float) -> bool:
	var before: = offset
	vel = 0.0
	offset = clampf(offset + delta, 0.0, max_offset())
	return not is_equal_approx(before, offset)

func active() -> bool:
	return dragging or vel != 0.0
