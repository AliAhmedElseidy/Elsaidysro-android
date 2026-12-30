extends Node










const Db: = preload("res://scripts/ui/item_db.gd")
const AMMO_FOR: = {"bow": "arrow_01", "eu_crossbow": "bolt_01"}
const LOW: = 25

static var instance: Node = null
var root: Node = null
var weapon_type: = ""
var ammo_id: = ""
var qty: = 0
var threshold: = LOW

func _ready() -> void :
	instance = self
	var net = get_node_or_null("/root/Net")
	if net and net.has_signal("frame"):
		net.frame.connect(_on_frame)

func _exit_tree() -> void :
	if instance == self:
		instance = null

func need_id() -> String:
	return str(AMMO_FOR.get(weapon_type, ""))

func _on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"zone.init":
			var s = d.get("self")
			if s is Dictionary and s.get("inventory") is Dictionary:
				_set_equip(s.inventory.get("equip"))
		"inv.update":
			if d.has("equip"):
				_set_equip(d.get("equip"))
		"ammo.low":
			threshold = int(d.get("threshold", LOW))
			var q: = int(d.get("qty", 0))
			var nm: = "bolts" if str(d.get("itemId", "")).begins_with("bolt") else "arrows"
			if q <= 0:
				_p19e_reload()
			else:
				_toast("%s running low: %d left" % [nm.capitalize(), q], 3.0)
		"err":
			if str(d.get("key", "")) == "err.ammo.empty":
				_p19e_reload()

func _set_equip(eq) -> void :
	if not (eq is Dictionary):
		return
	var w = eq.get("weapon")
	weapon_type = str(Db.def(str(w.get("itemId", ""))).get("weaponType", "")) if w is Dictionary else ""
	var sh = eq.get("shield")
	ammo_id = ""
	qty = 0
	if sh is Dictionary and str(Db.def(str(sh.get("itemId", ""))).get("type", "")) == "ammo":
		ammo_id = str(sh.itemId)
		qty = int(sh.get("qty", 1))
	_push()
	_p19e_check()

func _push() -> void :
	var main = root.get("main") if root != null else null
	var hud = main.get("hud") if main != null else null
	if hud == null:
		return
	var need: = need_id()
	if need == "":
		hud.ammo = {}
	else:
		var have: = qty if ammo_id == need else 0
		hud.ammo = {"icon": Db.icon_tex(need), "qty": have, "low": have <= threshold, "kind": "bolt" if need == "bolt_01" else "arrow"}
	hud.queue_redraw()

func _toast(msg: String, secs: float) -> void :
	if root != null and root.has_method("toast"):
		root.toast(msg, secs)
	print("JOBSRO ammo ", msg)





var _p19e_had: = false
var _p19e_sent: = 0.0
var _p19e_told: = false

func _p19e_have() -> bool:
	var need: = need_id()
	return need != "" and ammo_id != "" and _p19e_kind(ammo_id) == _p19e_kind(need) and qty > 0

static func _p19e_kind(item_id: String) -> String:
	return "bolt" if item_id.begins_with("bolt") else ("arrow" if item_id.begins_with("arrow") else "")

func _p19e_check() -> void :
	var have: = _p19e_have()
	if have:
		_p19e_told = false
	elif _p19e_had and need_id() != "":
		_p19e_reload()
	_p19e_had = have

func _p19e_bag_slot() -> int:
	var need: = need_id()
	var main = root.get("main") if root != null else null
	var bag = main.get("bag") if main != null else null
	if need == "" or not (bag is Array):
		return -1
	var best: = -1
	var best_q: = -1
	for i in (bag as Array).size():
		var st = bag[i]
		if st is Dictionary and _p19e_kind(str(st.get("itemId", ""))) == _p19e_kind(need)\
		and str(Db.def(str(st.itemId)).get("type", "")) == "ammo" and int(st.get("qty", 1)) > best_q:
			best = i
			best_q = int(st.get("qty", 1))
	return best

func _p19e_reload() -> void :
	var need: = need_id()
	if need == "" or _p19e_have():
		return
	var now: = float(Time.get_ticks_msec())
	if now - _p19e_sent < 1500.0:
		return
	var i: = _p19e_bag_slot()
	if i < 0:
		if not _p19e_told:
			_p19e_told = true
			_toast("No %s left" % ("bolts" if _p19e_kind(need) == "bolt" else "arrows"), 4.0)
		return
	_p19e_sent = now
	print("JOBSRO p59 ammo: bag slot ", i, " left to the server (it loads arrows / bolts itself; the client never moves ammo)")
