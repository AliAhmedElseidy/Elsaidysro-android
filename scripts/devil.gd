extends Node























signal changed

const FX_READY1: = "fx/effects/system/avatar_nasrun01_skill01_ready01.json"
const FX_READY2: = "fx/effects/system/avatar_nasrun01_skill01_ready02.json"
const FX_DUST_IN: = "fx/effects/system/avatar_nasrun01_skill01_dust01.json"
const FX_DUST_OUT: = "fx/effects/system/avatar_nasrun01_skill01_dust02.json"
const FX_AURA: = "fx/effects/system/avatar_nasrun01_skill01_keep03.json"
const FX_AWAKE: = "fx/effects/system/avatar_nasrun01_awake01.json"
const FX_AWAKE2: = "fx/effects/system/abatar_nasrun01_awake02.json"
const FX_EQUIP: = "fx/effects/system/avatar_nasrun01_equip01.json"
const FX_UNEQUIP: = "fx/effects/system/avatar_nasrun01_unequip01.json"
const BODY_HIDES: = ["torso_upper", "torso_lower", "pelvis", "thigh", "calf", "arm_upper", "arm_lower"]
const NEAR_U: = 45.0
const MAX_REMOTE: = 6
const DURATION_MS: = 600000.0
const COOLDOWN_MS: = 900000.0
const DEVIL_TEXT: = {
	"err.devil.not_worn": "Wear a Devil's Spirit first.", 
	"err.devil.not_awakened": "Awaken the Devil's Spirit first.", 
	"err.devil.gender": "This Devil's Spirit is for the other gender.", 
	"err.devil.cooldown": "The Devil's power is recharging.", 
	"err.devil.active": "The Devil's power is already active.", 
	"err.devil.already_awake": "This Devil's Spirit is already awakened.", 
	"err.devil.not_tradable": "A Devil's Spirit cannot be traded.", 
}
const NOTICE_TEXT: = {
	"sys.devil.awakened": "The Devil's Spirit is awakened.", 
	"sys.devil.extended": "The Devil's Spirit is awakened.", 
	"sys.devil.awaken_over": "Awaken period is over.", 
}

static var instance: Node = null

var main: Node = null

var worn: = false
var on: = false
var stage: = 0
var colour: = ""
var until: = 0.0
var cooldown_until: = 0.0
var awakened_until: = 0.0
var sent: Array = []
var sys_lines: Array = []

var want: = {}
var views: = {}
var _want_self: = -1
var _timer: Timer
var _in_intro: = {}
var _gen: = {}

class View:
	var ent: WeakRef
	var key: = ""
	var anim_on: = false
	var aura: Array = []

func _ready() -> void :
	instance = self
	_timer = Timer.new()
	_timer.wait_time = 2.0
	_timer.timeout.connect(reconcile)
	add_child(_timer)

func _exit_tree() -> void :
	if instance == self:
		instance = null


func self_id() -> int:
	if _want_self >= 0:
		return _want_self
	return int(main.self_id) if main != null and main.get("self_id") != null else -1

func now_ms() -> float:
	var net: = _net()
	if net != null and float(net.server_time0) > 0.0:
		return net.server_now()
	return Time.get_unix_time_from_system() * 1000.0

func left_ms() -> float:
	return maxf(0.0, until - now_ms()) if on and until > 0.0 else 0.0

func cooldown_ms() -> float:
	return maxf(0.0, cooldown_until - now_ms()) if cooldown_until > 0.0 else 0.0


func mode() -> String:
	if on:
		return "active"
	if not worn:
		return ""
	return "disabled" if cooldown_ms() > 0.0 else "available"

func _num(v, dflt: = 0.0) -> float:
	return float(v) if v != null and str(v).is_valid_float() else dflt

func set_state(d: Dictionary, animate: = true) -> void :
	var was_on: = on
	if d.has("worn"): worn = bool(d.worn)
	if d.has("on"): on = bool(d.on)
	if d.has("stage") and d.stage != null: stage = int(d.stage)
	if d.has("colour"): colour = str(d.colour) if d.colour != null else ""
	if d.has("until"): until = _num(d.until)
	if d.has("cooldownUntil"): cooldown_until = _num(d.cooldownUntil)
	if d.has("awakenedUntil"): awakened_until = _num(d.awakenedUntil)
	if d.get("permanent") != null:
		load("res://scripts/ui/devil_spirit.gd").p_permanent = bool(d.permanent)
	if on and not worn:
		worn = true
	var sid: = self_id()
	if sid >= 0 and on != was_on and animate and SroAudio.instance != null:
		SroAudio.instance.devil_on(on)
	if sid >= 0 and on != was_on:
		set_visual(sid, on, stage, colour, animate)
	elif sid >= 0 and on:
		set_visual(sid, true, stage, colour, false)
	changed.emit()

func tap() -> void :
	match mode():
		"active":
			_sys(DEVIL_TEXT["err.devil.active"])
		"disabled":
			var s: = int(ceil(cooldown_ms() / 1000.0))
			_sys("The Devil's power is available again in %d:%02d." % [s / 60, s % 60])
		"available":
			if Time.get_ticks_msec() - _p19r_tap_at < 2000:
				return
			_p19r_tap_at = Time.get_ticks_msec()
			_send("devil.activate", {})
		_:
			_sys(DEVIL_TEXT["err.devil.not_worn"])

func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"zone.init":
			for id in views.keys():
				_remove(id, false)
			want.clear()
			var s = d.get("self")
			if s is Dictionary:
				_want_self = int(s.entityId) if s.get("entityId") != null else -1
				var st: = {"worn": bool(s.get("devilWorn", false)), "on": bool(s.get("devilOn", false)), 
					"stage": s.get("devilStage", 0), "colour": s.get("devilColour"), "until": s.get("devilUntil"), 
					"cooldownUntil": s.get("devilCooldownUntil"), "awakenedUntil": s.get("devilAwakenedUntil"), "permanent": s.get("devilPermanent")}
				on = false
				var inv = s.get("inventory")
				var eq = inv.get("equip") if inv is Dictionary else null
				var it = eq.get("avatarDevil") if eq is Dictionary else null
				_last_worn_item = str(it.get("itemId", "")) if it is Dictionary else ""
				set_state(st, false)
				p168_take(s.get("devilIgnore"))
				if on and _want_self >= 0:
					want[_want_self] = {"stage": stage, "colour": colour}
					reconcile.call_deferred()
		"devil.update":
			set_state(d)
			p168_take(d.get("ignore"))
		"combat.death":
			set_visual(int(d.get("id", -1)), false, stage, str(colour) if colour != null else "red", false)
		"entity.devil":
			var p_dv_t0: = Time.get_ticks_usec()
			var id: = int(d.get("id", -1))
			if id == self_id():
				set_state({"on": d.get("on", false), "stage": d.get("stage", stage), "colour": d.get("colour", colour)})
			else:
				set_visual(id, bool(d.get("on", false)), int(d.get("stage", 1) if d.get("stage") != null else 1), 
					str(d.get("colour", "red")) if d.get("colour") != null else "red", true)
			Bench.padd("entity_devil", Time.get_ticks_usec() - p_dv_t0)
		"world.activate":
			if not p_dv_warmed:
				p_dv_warmed = true
				get_tree().create_timer(15.0).timeout.connect(p_dv_warm)
		"inv.update":
			_equip_fx(d)
		"sys.notice":
			var key: = str(d.get("key", ""))
			if NOTICE_TEXT.has(key):
				var txt: String = NOTICE_TEXT[key]
				var p = d.get("params")
				if p is Dictionary:
					for pk in p:
						txt = txt.replace("{%s}" % pk, str(p[pk]))
				_sys(txt)
				if key == "sys.devil.awakened":
					_self_fx(FX_AWAKE, 2500.0)
		"err":
			var key: = str(d.get("key", "")) if d.get("key") != null else ""
			if DEVIL_TEXT.has(key) and Time.get_ticks_msec() > _p19v_quiet_until:
				_sys(DEVIL_TEXT[key])


var _last_worn_item: = ""
func _equip_fx(d: Dictionary) -> void :
	var eq = d.get("equip")
	if not (eq is Dictionary) or not eq.has("avatarDevil"):
		return
	var it = eq.get("avatarDevil")
	var iid: = str(it.get("itemId", "")) if it is Dictionary else ""
	if iid != _last_worn_item:
		if _last_worn_item != "" or iid != "":
			_self_fx(FX_EQUIP if iid != "" else FX_UNEQUIP, 2000.0)
		_last_worn_item = iid
		worn = iid != ""
		changed.emit()

func _self_fx(path: String, ms: float) -> void :
	var e: = _ent(self_id())
	if e != null and e.is_inside_tree():
		FxPlayer.play(path, e, {"loop": false, "duration_ms": ms})

func _sys(text: String) -> void :
	sys_lines.append(text)
	var ur = get_parent()
	if ur != null and ur.has_method("win"):
		var cw = ur.win("chat")
		if cw != null and cw.has_method("on_frame"):
			cw.on_frame("chat.recv", {"ch": "system", "text": text})
	if ur != null and ur.has_method("toast"):
		ur.toast(text)

func _send(t: String, d: Dictionary) -> void :
	sent.append([t, d.duplicate()])
	var net: = _net()
	if net != null:
		net.send(t, d)

func _net() -> Node:
	return get_node_or_null("/root/Net") if is_inside_tree() else null


static func entity_spawned(_ent_node: Node3D, d: Dictionary) -> void :
	if instance == null or str(d.get("kind", "")) != "player" or not bool(d.get("devilOn", false)):
		return
	instance.want[int(d.id)] = {"stage": int(d.get("devilStage", 1) if d.get("devilStage") != null else 1), 
		"colour": str(d.get("devilColour", "red")) if d.get("devilColour") != null else "red"}
	instance.reconcile.call_deferred()

func set_visual(id: int, v: bool, st: int, col: String, animate: bool) -> void :
	if v:
		want[id] = {"stage": maxi(1, st), "colour": col if col != "" else "red"}
		var e: = _ent(id)
		if animate and e != null and e.is_inside_tree() and e.get("chr") != null and (id == self_id() or _near(e)):
			_intro(id, e, want[id])
			return
	else:
		want.erase(id)
		if views.has(id):
			_remove(id, animate)
			return
	reconcile()

func _ent(id: int) -> Node3D:
	if main == null or not (main.get("ents") is Dictionary) or not main.ents.has(id):
		return null
	var e = main.ents[id]
	return e if is_instance_valid(e) and not e.is_queued_for_deletion() else null

func _near(e: Node3D) -> bool:
	var me: = _ent(self_id())
	return me != null and Vector2(float(e.bx) - float(me.bx), float(e.bz) - float(me.bz)).length() <= NEAR_U




static func look_stage(col: String, st: int) -> int:
	return 3 if col == "red" or col == "" else clampi(st, 1, 3)

static func look_parts(female: bool, col: String, st: int) -> Array:
	var g: = "w" if female else "m"
	var sfx: = "" if col == "red" or col == "" else "_" + col
	var sh: = "_3" if look_stage(col, st) >= 2 or female else "_2"
	var dir: = "items/avatars/devil_spirit/"
	return [["devil_body", dir + "avatar_%s_nasrun%s.glb" % [g, sfx], BODY_HIDES], 
		["devil_shoulder", dir + "avatar_%s_nasrun%s%s.glb" % [g, sfx, sh], []], 
		["devil_hat", dir + "avatar_%s_nasrun_hat.glb" % g, ["hair"]]]

static func anim_res(female: bool) -> String:
	return "res://assets/anims/avatar_nasrun_%s.glb" % ("w" if female else "m")

func _wait(ms: float) -> void :
	await get_tree().create_timer(ms / 1000.0).timeout




func _intro(id: int, e: Node3D, w: Dictionary) -> void :
	var gen: = int(_gen.get(id, 0)) + 1
	_gen[id] = gen
	_in_intro[id] = gen
	if e.anim != null:
		e.anim.devil_lib(anim_res(e.chr.female))
		e.anim.devil_pose("ready")
	FxPlayer.play(FX_READY1, e, {"loop": false, "duration_ms": 2000.0})
	FxPlayer.play(FX_READY2, e, {"loop": false, "duration_ms": 2000.0})
	await _wait(166.0)
	if int(_gen.get(id, 0)) != gen or not is_instance_valid(e) or _ent(id) != e or not want.has(id):
		return
	_apply(id, w, false, false)
	if e.anim != null:
		e.anim.devil_pose("shot")
	FxPlayer.play(FX_AWAKE, e, {"loop": false, "duration_ms": 2500.0})
	FxPlayer.play(FX_AWAKE2, e, {"loop": false, "duration_ms": 2500.0})
	FxPlayer.play(FX_DUST_IN, e, {"loop": false, "duration_ms": 2000.0})
	await _wait(800.0)
	if int(_gen.get(id, 0)) != gen or not is_instance_valid(e) or _ent(id) != e or not want.has(id):
		return
	_in_intro.erase(id)
	_apply(id, w, true, true)
	reconcile()



func _outro(id: int, e: Node3D) -> void :
	var gen: = int(_gen.get(id, 0)) + 1
	_gen[id] = gen
	FxPlayer.play(FX_AWAKE2, e, {"loop": false, "duration_ms": 2000.0})
	FxPlayer.play(FX_DUST_OUT, e, {"loop": false, "duration_ms": 2000.0})
	if e.anim != null:
		e.anim.set_devil("")
		e.anim.devil_pose("ready", true)
	await _wait(400.0)
	if int(_gen.get(id, 0)) != gen or not is_instance_valid(e) or want.has(id):
		return
	if e.chr != null:
		e.chr.set_devil_look([])
	if e.anim != null:
		e.anim.devil_release()

func _apply(id: int, w: Dictionary, anim_on: = true, aura: = true) -> bool:
	var e: = _ent(id)
	if e == null or str(e.kind) != "player" or e.chr == null or e.chr.skel == null or not e.is_inside_tree():
		return false
	var key: = "%s|%s" % [e.chr.female, w.colour]
	var v: View = views.get(id)
	if v != null and v.ent.get_ref() == e and v.key == key and (v.anim_on or not anim_on) and ( not v.aura.is_empty() or not aura):
		return true
	if v == null or v.ent.get_ref() != e or v.key != key:
		if v != null:
			_remove(id, false)
		v = View.new()
		v.ent = weakref(e)
		v.key = key
		views[id] = v
		e.chr.set_devil_look(look_parts(e.chr.female, str(w.colour), int(w.stage)))
	if anim_on and not v.anim_on and e.anim != null:
		e.anim.set_devil(anim_res(e.chr.female))
		v.anim_on = true

	if aura and v.aura.is_empty() and look_stage(str(w.colour), int(w.stage)) >= 2 and (id == self_id() or (_near(e) and _remote_count(id) < MAX_REMOTE)):
		var h: = FxPlayer.play(FX_AURA, e, {"loop": true, "duration_ms": DURATION_MS})
		if h != null:
			v.aura.append(h)
	return true

func _remote_count(except_id: int) -> int:
	var n: = 0
	for vid in views:
		if vid != except_id and vid != self_id() and not (views[vid] as View).aura.is_empty():
			n += 1
	return n

func _remove(id: int, outro: bool) -> void :
	var v: View = views.get(id)
	if v == null:
		return
	views.erase(id)
	for h in v.aura:
		h.stop()
	var e: Node3D = v.ent.get_ref()
	if e == null or not is_instance_valid(e) or e.is_queued_for_deletion():
		return
	if outro and e.is_inside_tree() and (id == self_id() or _near(e)):
		_outro(id, e)
		return
	_gen[id] = int(_gen.get(id, 0)) + 1
	if e.chr != null:
		e.chr.set_devil_look([])
	if e.anim != null:
		e.anim.set_devil("")

func reconcile() -> void :
	for id in want.keys():
		var e: = _ent(id)
		if e == null:
			if main != null and main.get("ents") is Dictionary and main.ents.has(id):
				continue
			if id == _want_self and on:
				continue
			want.erase(id)
			_remove(id, false)
			continue
		if _in_intro.get(id, -1) == _gen.get(id, -2):
			continue
		_apply(id, want[id])
	for id in views.keys():
		if not want.has(id):
			_remove(id, false)
	if want.is_empty():
		_timer.stop()
	elif _timer.is_stopped() and _timer.is_inside_tree():
		_timer.start()

func report() -> Dictionary:
	return {"worn": worn, "on": on, "stage": stage, "colour": colour, "left_s": int(left_ms() / 1000.0), 
		"cd_s": int(cooldown_ms() / 1000.0), "mode": mode(), "views": views.keys(), "want": want.keys()}

var _p19r_tap_at: = -100000
var _p19v_quiet_until: = -1





var ignore: = {}
var _p168_tap_at: = 0

func p168_take(v) -> void :
	if v is Dictionary:
		ignore = v.duplicate()
		changed.emit()

func ignore_shown() -> bool:
	return worn and bool(ignore.get("available", false))

func ignore_left_ms() -> float:
	return maxf(0.0, _num(ignore.get("until")) - now_ms()) if bool(ignore.get("on", false)) else 0.0

func ignore_cd_ms() -> float:
	return maxf(0.0, _num(ignore.get("cooldownUntil")) - now_ms())

func ignore_tap() -> void :
	if ignore_left_ms() > 0.0:
		_sys("Ignore Monster's defense is already active.")
		return
	if ignore_cd_ms() > 0.0:
		var s: = int(ceil(ignore_cd_ms() / 1000.0))
		_sys("Ignore Monster's defense is available again in %d:%02d." % [s / 60, s % 60])
		return
	if Time.get_ticks_msec() - _p168_tap_at < 2000:
		return
	_p168_tap_at = Time.get_ticks_msec()
	_send("devil.ignore", {})




static var p_dv_warmed: = false

func p_dv_warm() -> void :
	if load("res://scripts/settings_store.gd").p_low_ram():
		return
	var paths: Array = []
	for fem in [false, true]:
		for part in look_parts(fem, "red", 3):
			paths.append("res://assets/" + str(part[1]))
		paths.append(anim_res(fem))
	for p in paths:
		if ResourceLoader.exists(p) and not ResourceLoader.has_cached(p):
			ResourceLoader.load_threaded_request(p, "", false)
	for fx in [FX_READY1, FX_READY2, FX_AWAKE, FX_AWAKE2, FX_DUST_IN, FX_DUST_OUT, FX_AURA]:
		FxPlayer.request_graph(FxPlayer.res_path(fx), 2000.0)
	print("JOBSRO devil warm: %d files requested in the background" % paths.size())
