class_name FxMover
extends Node3D
























enum Mode{HOMING, PIERCE, ATTACH}
enum Tgt{NONE, ENTITY, POINT, NODE}

const DISPOSE_AFTER_ARRIVE_MS: = 700.0
const PIERCE_OVERSHOOT: = 8.0

static var _pool: Array = []
static var live: Array = []
static var _serial: = 0

var mode: = Mode.HOMING
var speed: = 60.0
var speed_end: = 0.0

var arc: = false
var arc_k: = 0.18
var keep_basis: = false
var overshoot: = 0.0
var from: = Vector3.ZERO
var heading: = Vector3.ZERO
var tgt_kind: = Tgt.NONE
var tgt_id: = 0
var tgt_owner_id: = 0
var tgt_off: = Vector3.ZERO
var tgt_point: = Vector3.ZERO
var last_goal: = Vector3.ZERO
var fallback: = false
var on_arrive: = Callable()
var handles: Array = []
var model: Node3D = null
var l: = 0.5
var m: = 0.0
var hit: = false
var t_ms: = 0.0
var limit_ms: = 3000.0
var arrived_at: = -1.0
var prev: = Vector3.ZERO
var done: = false
var serial: = 0
var arrived_pos: = Vector3.ZERO

var att_offset: = Vector3.ZERO
var aim: = Vector3.ZERO
var life_ms: = INF
var att_frame: = Basis.IDENTITY

class Handle:
	var mv: FxMover
	var serial: = -1
	func is_alive() -> bool:
		return mv != null and is_instance_valid(mv) and not mv.done and mv.serial == serial
	func stop() -> void :
		if is_alive():
			mv.finish()
	func root() -> Node3D:
		return mv if is_alive() else null

static func _take() -> FxMover:
	var mv: FxMover = null
	while not _pool.is_empty() and mv == null:
		var x = _pool.pop_back()
		if is_instance_valid(x):
			mv = x
	if mv == null:
		mv = FxMover.new()
		mv.name = "fx_proj"
	mv.mode = Mode.HOMING
	mv.speed = 60.0
	mv.speed_end = 0.0
	mv.arc = false
	mv.arc_k = 0.18
	mv.keep_basis = false
	mv.overshoot = 0.0
	mv.heading = Vector3.ZERO
	mv.tgt_kind = Tgt.NONE
	mv.tgt_id = 0
	mv.tgt_owner_id = 0
	mv.tgt_off = Vector3.ZERO
	mv.fallback = false
	mv.on_arrive = Callable()
	mv.handles = []
	mv.model = null
	mv.m = 0.0
	mv.hit = false
	mv.t_ms = 0.0
	mv.arrived_at = -1.0
	mv.done = false
	mv.aim = Vector3.ZERO
	mv.life_ms = INF
	mv.att_frame = Basis.IDENTITY
	mv.p93_on = false
	mv.p93_arc = 0.0
	mv.p93_up = Vector3.UP
	mv.p93_turn = true
	mv.p93_s = 0.0
	mv.p93_end_b = 0.0
	mv.p93_end_a = 0.0
	if mv.has_meta("p93_tid"):
		mv.remove_meta("p93_tid")
	_serial += 1
	mv.serial = _serial
	return mv



static func launch(world: Node, p_from: Vector3, p_speed: float, p_mode: int, p_arc: bool, p_heading: Vector3, 
		setup: Callable) -> FxMover:
	var mv: = _take()
	mv.p263_active = false
	mv.p263_track = false
	mv.mode = p_mode
	mv.speed = p_speed
	mv.arc = p_arc
	mv.overshoot = PIERCE_OVERSHOOT if p_mode == Mode.PIERCE else 0.0
	if setup.is_valid():
		setup.call(mv)
	world.add_child(mv)
	mv.top_level = true
	mv.from = p_from
	var g = mv._goal()
	var c: Vector3 = (g - p_from) if g != null else Vector3(1, 0, 0)
	if g != null:
		mv.last_goal = g
	mv.l = maxf(0.5, c.length())
	var d: = p_heading.normalized() if p_heading.length_squared() > 1e-12 else (c.normalized() if c.length_squared() > 1e-12 else Vector3(1, 0, 0))
	mv.heading = d
	mv.global_transform = Transform3D(FxMover.look_basis(d), p_from)
	mv.prev = p_from
	mv.limit_ms = roundf(mv.l / maxf(1.0, mv.speed) * 1000.0) + 3000.0
	live.append(mv)
	return mv



static func attach(parent: Node3D, frame_basis: Basis, offset_babylon: Vector3, aim_dir: Vector3, p_life_ms: float) -> FxMover:
	var mv: = _take()
	mv.mode = Mode.ATTACH
	mv.att_frame = frame_basis
	mv.att_offset = frame_basis * Vector3(offset_babylon.x, offset_babylon.y, - offset_babylon.z)
	mv.aim = aim_dir
	mv.life_ms = p_life_ms
	parent.add_child(mv)
	mv.top_level = false
	mv.transform = Transform3D(frame_basis, mv.att_offset)
	if aim_dir.length_squared() > 1e-12:
		mv._aim_now()
	live.append(mv)
	return mv

func target_entity(ent: Node3D, off_world: Vector3) -> void :
	tgt_kind = Tgt.ENTITY
	tgt_id = ent.get_instance_id()
	tgt_off = off_world

func target_point(p: Vector3) -> void :
	tgt_kind = Tgt.POINT
	tgt_point = p

func target_node(n: Node3D, owner_ent: Node3D) -> void :
	tgt_kind = Tgt.NODE
	tgt_id = n.get_instance_id()
	tgt_owner_id = owner_ent.get_instance_id() if owner_ent else 0

func handle() -> Handle:
	var h: = Handle.new()
	h.mv = self
	h.serial = serial
	return h

static func _node(id: int) -> Node3D:
	if id == 0:
		return null
	var o = instance_from_id(id)
	if o == null or not is_instance_valid(o) or not (o as Node).is_inside_tree():
		return null
	return o as Node3D


func _goal():
	match tgt_kind:
		Tgt.ENTITY:
			var e: = FxMover._node(tgt_id)
			if e:
				return e.global_position + tgt_off
			return last_goal if fallback else null
		Tgt.POINT:
			return tgt_point
		Tgt.NODE:
			if tgt_owner_id != 0 and FxMover._node(tgt_owner_id) == null:
				return null
			var n: = FxMover._node(tgt_id)
			return n.global_position if n else null
	return null



static func look_basis(d: Vector3) -> Basis:
	var bx: = d.x
	var by: = d.y
	var bz: = - d.z
	var yaw: = - atan2(bz, bx) + PI / 2.0
	var pitch: = - atan2(by, sqrt(bx * bx + bz * bz))
	return Basis(Vector3.UP, - yaw) * Basis(Vector3.RIGHT, - pitch)


func step(dt_ms: float) -> bool:
	if done:
		return false
	if not is_inside_tree():
		finish()
		return false
	t_ms += dt_ms
	if mode == Mode.ATTACH:
		if t_ms >= life_ms:
			finish()
			return false
		if aim.length_squared() > 1e-12:
			_aim_now()
		return true
	if arrived_at >= 0.0:
		if t_ms - arrived_at >= p93_dispose_ms():
			finish()
			return false
		return true
	if t_ms >= limit_ms:
		finish()
		return false
	var dt: = dt_ms / 1000.0
	var sp: = speed
	if speed_end > 0.0:
		var flown: = (m if mode == Mode.PIERCE else from.distance_to(global_position))
		sp = lerpf(speed, speed_end, clampf(flown / l, 0.0, 1.0))
	if mode == Mode.PIERCE:
		m += sp * dt
		global_position = from + heading * m
		if not hit and m >= l:
			hit = true
			if on_arrive.is_valid():
				on_arrive.call()
		if m >= l + overshoot:
			finish()
			return false
		return true
	if p263_active:
		return p263_step(dt)
	if p93_on:
		return p93_step(sp * dt)
	var g = _goal()
	if g == null:
		finish()
		return false
	var pos: = global_position
	var a: Vector3 = g - pos
	var c: = a.length()
	var v: = sp * dt
	if v >= c:
		arrived_at = t_ms
		arrived_pos = pos
		var cb: = on_arrive
		on_arrive = Callable()
		if cb.is_valid():
			cb.call()
		return true
	pos += a * (v / c)
	if arc:
		var e: = from.distance_to(pos)
		var t: = minf(1.0, e / l)
		pos.y = from.y + (g.y - from.y) * t + l * arc_k * 4.0 * t * (1.0 - t)
		var p: = pos - prev
		if p.length_squared() > 1e-08 and not keep_basis:
			global_basis = FxMover.look_basis(p.normalized())
	global_position = pos
	prev = pos
	return true



func _aim_now() -> void :
	var par: = get_parent_node_3d()
	if par == null:
		return
	var nl: Vector3 = att_frame.inverse() * (par.global_transform.basis.inverse() * aim)
	if nl.length_squared() < 1e-12:
		return
	transform = Transform3D(att_frame * FxMover.look_basis(nl), att_offset)
	var fw: = global_transform.basis * Vector3(0, 0, -1)
	if fw.dot(aim) < 0.0:
		transform = Transform3D(att_frame * FxMover.look_basis( - nl), att_offset)




func finish() -> void :
	if done:
		return
	done = true
	on_arrive = Callable()
	for h in handles:
		if h != null:
			h.stop()
	handles = []
	if model:
		FxModel.release(model)
		model = null
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	var par: = get_parent()
	if par:
		par.remove_child(self)
	top_level = false

static func step_all(dt_ms: float) -> void :
	var i: = live.size() - 1
	while i >= 0:
		if i < live.size():
			var mv = live[i]
			if not is_instance_valid(mv):
				live.remove_at(i)
			elif not (mv as FxMover).step(dt_ms):
				live.remove_at(i)
				_recycle(mv)
		i -= 1

static func _recycle(mv: FxMover) -> void :
	if _pool.size() < 64:
		_pool.append(mv)
	else:
		mv.queue_free()

static func stop_all() -> void :
	for mv in live:
		if is_instance_valid(mv):
			(mv as FxMover).finish()
			_recycle(mv)
	live.clear()







var p93_on: = false
var p93_arc: = 0.0
var p93_up: = Vector3.UP
var p93_turn: = true
var p93_s: = 0.0


func p93_setup(arc_a: float, roll_rad: float) -> void :
	p93_on = true
	speed_end = 0.0
	p93_s = 0.0
	p93_arc = arc_a
	var c: = tgt_point - from
	var dh: = Vector3(c.x, 0.0, c.z)
	p93_up = Vector3.UP
	if roll_rad != 0.0 and dh.length_squared() > 1e-10:
		p93_up = Vector3.UP.rotated(dh.normalized(), roll_rad)
	p93_turn = roll_rad == 0.0
	if c.length_squared() > 1e-10:
		global_basis = FxMover.look_basis(c.normalized())

func p93_step(v: float) -> bool:
	p93_s += v
	var t: = minf(1.0, p93_s / l)
	var pos: = from + (tgt_point - from) * t
	if p93_arc != 0.0:
		pos += p93_up * (p93_arc * l * sin(PI * t))
	if p93_turn and p93_arc != 0.0:
		var p: = pos - prev
		if p.length_squared() > 1e-08 and not keep_basis:
			global_basis = FxMover.look_basis(p.normalized())
	global_position = pos
	prev = pos
	if t >= 1.0:
		arrived_at = t_ms
		arrived_pos = pos
		p93_arrive_fade()
		if has_meta("p93_tid"):
			if p93_arrivals.size() > 64:
				p93_arrivals.clear()
			p93_arrivals[int(get_meta("p93_tid"))] = [pos, Time.get_ticks_msec()]
			remove_meta("p93_tid")
		var cb: = on_arrive
		on_arrive = Callable()
		if cb.is_valid():
			cb.call()
	return true

static var p93_arrivals: = {}




var p93_end_b: = 0.0
var p93_end_a: = 0.0

func p93_set_fade(f) -> void :
	p93_end_a = float(f[0]) if f is Array and f.size() > 0 else 0.0
	p93_end_b = float(f[1]) if f is Array and f.size() > 1 else 0.0

func p93_dispose_ms() -> float:
	if p93_end_b < 0.0:
		return 0.0
	if p93_end_b > 0.0:
		return maxf(0.0, p93_end_a)
	return DISPOSE_AFTER_ARRIVE_MS

func p93_arrive_fade() -> void :
	if p93_end_b > 0.0 and p93_end_a > 0.0:
		for h in handles:
			if h != null and h.has_method("p93_kill_fade"):
				h.p93_kill_fade(p93_end_a)






var p263_active: = false
var p263_wait: = 0.0
var p263_k: = 1.0
var p263_side: = 0.0
var p263_s0: = 60.0
var p263_up: = 0.35
var p263_scale: = 0.15
var p263_v: = Vector3.ZERO
var p263_end = null
var p263_homing: = false
var p263_speed: = 0.0

func p263_init(scale: float) -> void :
	p263_active = true
	p263_scale = scale
	p263_wait = float(randi() % 800)
	p263_side = deg_to_rad(float(randi() % 120 - 60))
	p263_s0 = float(randi() % 25 + 50)
	p263_k = randf_range(0.9, 1.3)
	p263_up = randf_range(0.2, 0.5)
	p263_end = null
	p263_homing = false
	p263_v = Vector3.ZERO
	limit_ms = maxf(limit_ms, p263_wait + 3700.0)

func p263_step(dt: float) -> bool:
	if arrived_at >= 0.0:
		return true
	if t_ms < p263_wait:
		return true
	var pos: = global_position
	if p263_end == null:
		var g = _goal()
		if g == null:
			finish()
			return false
		p263_end = g
		var back: Vector3 = pos - (p263_end as Vector3)
		back.y = 0.0
		if back.length_squared() < 1e-08:
			back = Vector3(0, 0, 1)
		back = back.normalized().rotated(Vector3.UP, p263_side)
		p263_v = (back + Vector3.UP * p263_up).normalized() * p263_s0 * p263_scale
	if p263_track:
		var g2 = _goal()
		if g2 != null:
			p263_end = g2
	var E: Vector3 = p263_end
	var to: = E - pos
	var dist: = to.length()
	var dir: = to / dist if dist > 1e-06 else Vector3.ZERO
	var tt: = t_ms - p263_wait
	if not p263_homing:
		p263_v += dir * (78.4 * p263_k * p263_scale) * dt
		if p263_v.length_squared() > 1e-10 and (p263_v.normalized().dot(dir) >= 0.93 or tt >= 2200.0):
			p263_homing = true
			p263_speed = p263_v.length()
			p263_v = dir * p263_speed
	else:
		p263_speed += 392.0 * p263_k * p263_scale * dt
		p263_v = dir * p263_speed
	if tt >= 3500.0 or p263_v.length() * dt >= dist:
		global_position = E
		arrived_at = t_ms
		arrived_pos = E
		var cb: = on_arrive
		on_arrive = Callable()
		if cb.is_valid():
			cb.call()
		return true
	pos += p263_v * dt
	if p263_v.length_squared() > 1e-08 and not keep_basis:
		global_basis = FxMover.look_basis(p263_v.normalized())
	global_position = pos
	prev = pos
	return true


var p263_track: = false
