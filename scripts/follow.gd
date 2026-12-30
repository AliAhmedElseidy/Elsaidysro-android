extends Node










const FOLLOW_GAP: = 2.0
const NEAR: = 3.0
const REPATH_MOVE: = 1.0
const MAX_DIST: = 60.0
const TICK: = 0.25
const RESEND_MS: = 800

static var instance: Node = null

var target_id: = -1
var _acc: = 0.0
var _last_goal: = Vector2.INF
var _last_tpos: = Vector2.INF
var _last_send: = 0
var _last_hp: = -1.0

func _ready() -> void :
	instance = self
	set_process(false)
	p230_hook()

func _main():
	return get_parent()

func active() -> bool:
	return target_id >= 0

func start(id: int) -> void :
	var m = _main()
	if p222_blocked(m):
		_sys(p222_text())
		return
	if m == null or not m.ents.has(id) or id == m.self_id:
		return
	if p230_ask(m, id):
		return
	target_id = id
	_acc = TICK
	_last_goal = Vector2.INF
	_last_tpos = Vector2.INF
	_last_send = 0
	_last_hp = float(m.hp)
	set_process(true)
	_sys("Tracing %s." % str(m.ents[id].ename))
	p208_label(str(m.ents[id].ename))
	print("JOBSRO follow start ", id, " ", m.ents[id].ename)

func stop(why: = "") -> void :
	if target_id < 0:
		return
	var m = _main()
	var name: = str(m.ents[target_id].ename) if m != null and m.ents.has(target_id) else ""
	target_id = -1
	set_process(false)
	p208_label("")
	if m != null and m.online and p230_contract:
		Net.send("trace.stop", {})
	if m != null and m.online and why != "joystick":
		Net.send("move.stop", m.mv_stamp("move.stop", {}) if m.has_method("mv_stamp") else {})
	if why != "":
		_sys("Trace ended%s." % ((" (" + why + ")") if why != "" else ""))
	print("JOBSRO follow stop ", why, " ", name)

func _process(dt: float) -> void :
	var m = _main()
	if m == null or target_id < 0:
		return
	if p222_blocked(m):
		stop("event")
		return

	if (m.hud != null and (m.hud.joy_vec as Vector2).length() > 0.15) or not (m.get("_joy_script") as Dictionary).is_empty():
		stop("joystick")
		return
	_acc += dt
	if _acc < TICK:
		return
	_acc = 0.0
	if not m.online or m.self_ent == null:
		stop("offline")
		return
	if UiRoot.instance != null and UiRoot.instance.stall_block():
		stop("stall")
		return
	_last_hp = float(m.hp)
	if not m.ents.has(target_id):
		stop("target lost")
		return
	var e = m.ents[target_id]
	if bool(e.dead):
		stop("target lost")
		return
	var me: = Vector2(m.self_ent.bx, m.self_ent.bz)
	var tp: = Vector2(e.bx, e.bz)
	if _last_tpos != Vector2.INF and tp.distance_to(_last_tpos) > P208_JUMP:
		stop("target teleported")
		return
	var d: = me.distance_to(tp)
	if d > MAX_DIST:
		stop("too far")
		return
	if d <= NEAR:
		_last_tpos = tp
		return
	var now: = Time.get_ticks_msec()
	var moved: = _last_tpos == Vector2.INF or tp.distance_to(_last_tpos) >= REPATH_MOVE
	if not moved and now - _last_send < RESEND_MS:
		return
	if m.has_method("_self_locked") and m._self_locked():
		return
	var goal: = tp + (me - tp).normalized() * FOLLOW_GAP
	_last_tpos = tp
	_last_goal = goal
	_last_send = now
	m.self_target = goal
	m.self_moving = true
	m.self_ent.clear_face()
	var p_v3l: = {"x": snappedf(goal.x, 0.01), "z": snappedf(goal.y, 0.01)}
	Net.send("move.click", m.mv_stamp("move.click", p_v3l) if m.has_method("mv_stamp") else p_v3l)
	if debug:
		print("JOBSRO follow click me %.1f,%.1f target %.1f,%.1f goal %.1f,%.1f path %s" % [me.x, me.y, tp.x, tp.y, goal.x, goal.y, str(e.get("path_active"))])

func _sys(text: String) -> void :
	var r = UiRoot.instance
	if r != null and r.get("windows") is Dictionary and r.windows.has("chat"):
		r.windows.chat.on_frame("sys.notice", {"key": "raw", "params": {"text": text}})

var debug: = false




const P208_JUMP: = 15.0
var _p208_layer: CanvasLayer = null
var _p208_lbl: Label = null

func p208_label(name: String) -> void :
	if name == "":
		if _p208_layer != null and is_instance_valid(_p208_layer):
			_p208_layer.queue_free()
		_p208_layer = null
		_p208_lbl = null
		return
	if _p208_layer == null or not is_instance_valid(_p208_layer):
		_p208_layer = CanvasLayer.new()
		_p208_layer.layer = 5
		add_child(_p208_layer)
		_p208_lbl = Label.new()
		_p208_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_p208_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_p208_layer.add_child(_p208_lbl)
	var k: float = UiTheme.k(get_viewport())
	var vs: = get_viewport().get_visible_rect().size
	_p208_lbl.text = "Tracing %s" % name
	_p208_lbl.add_theme_font_size_override("font_size", int(12.0 * k))
	_p208_lbl.add_theme_color_override("font_color", Color.WHITE)
	_p208_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_p208_lbl.add_theme_constant_override("outline_size", int(maxf(2.0, 3.0 * k)))
	_p208_lbl.position = Vector2(0, 150.0 * k)
	_p208_lbl.size = Vector2(vs.x, 18.0 * k)





func _exit_tree() -> void :
	if instance == self:
		instance = null



const P222_NO_TRACE_ZONES: = ["battle_arena_random", "survival_colosseum", "sook_ctf", "ctf_arena", "arena_score_8"]

static func p222_blocked(m) -> bool:
	return m != null and str(m.get("zone_loaded")) in P222_NO_TRACE_ZONES

static func p222_text() -> String:
	var t: String = load("res://scripts/event_ctf.gd").error_text("err.event.locked")
	return t if t != "" else "This cannot be used during the event."





const P230_WAIT_MS: = 1500
var p230_pending: = -1
var p230_ok: = -1
var p230_at: = 0

func p230_hook() -> void :
	var net = get_node_or_null("/root/Net")
	if net and net.has_signal("frame"):
		net.frame.connect(p230_frame)

func p230_ask(m, id: int) -> bool:
	if p230_ok == id:
		p230_ok = -1
		return false
	if not m.online or not p230_contract:
		return false
	p230_pending = id
	p230_at = Time.get_ticks_msec()
	Net.send("trace.start", {"targetId": id})
	var t: = get_tree().create_timer(P230_WAIT_MS / 1000.0)
	t.timeout.connect( func() -> void :
		if p230_pending == id and target_id < 0:
			p230_pending = -1
			p230_ok = id
			start(id))
	return true

func p230_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"zone.init":
			var fe = d.get("features")
			if bool(d.get("traceContract", false)) or (fe is Dictionary and bool(fe.get("traceContract", false))):
				p230_contract = true
		"trace.ok":
			var id: = int(d.get("targetId", -1))
			if p230_pending >= 0 and (id == p230_pending or id < 0):
				var go: = p230_pending
				p230_pending = -1
				p230_ok = go
				start(go)
		"err":
			if str(d.get("key", "")) == "err.event.locked" and p230_pending >= 0:
				p230_pending = -1
		"trace.stop":
			p230_contract = true
			p230_pending = -1
			if target_id >= 0:
				stop("event")




var p230_contract: = false
