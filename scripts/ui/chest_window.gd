extends "res://scripts/ui/beta_dialog.gd"












const Db: = preload("res://scripts/ui/item_db.gd")
const T_RECEIVED: = "You have received item [%s] into your chest."

static var has_new: = false
static var last_items: Array = []

var _loading: = false
var _queue: Array = []

func _ready() -> void :
	super._ready()
	var net: = get_node_or_null("/root/Net")
	if net != null and net.has_signal("frame"):
		net.frame.connect(_on_frame)

func setup(_arg) -> void :
	title = "Chest"
	body = ""
	win_w = 520.0
	cols = [["Name", 0.44], ["Quantity", 0.14], ["Type", 0.2], ["Date Registered", 0.22]]
	list_h = ROW_H * 6.0
	has_new = false
	_loading = true
	selected = ""
	_queue = []
	_build()
	send("chest.list", {})

func _on_frame(t: String, d) -> void :
	match t:
		"chest.list":
			if d is Dictionary and d.get("items") is Array:
				last_items = d.items
				_loading = false
				if visible:
					_build()
		"chest.claimed":
			if d is Dictionary:
				var cid: = str(d.get("id", ""))
				last_items = last_items.filter( func(e): return not (e is Dictionary and str(e.get("id", "")) == cid))
				_queue.erase(cid)
				if not _queue.is_empty():
					send("chest.claim", {"id": p213_id(str(_queue[0]))})
				if visible:
					_build()
		"err":
			if d is Dictionary and str(d.get("key", "")).begins_with("err.chest") or (d is Dictionary and str(d.get("key", "")) == "err.inventory_full"):
				_queue = []
				if visible and str(d.get("key", "")) == "err.inventory_full":
					toast("Inventory is full, cannot claim anymore items.")
				elif visible:
					toast("The item could not be claimed (%s)." % str(d.get("key", "")))
			elif d is Dictionary and visible and Time.get_ticks_msec() - p214_claim_at < 3000:
				_queue = []
				var rk: = str(d.get("key", "")) if str(d.get("key", "")) != "" else str(d.get("code", ""))
				toast("The item could not be claimed (%s)." % rk)
		"chest.claimedAll":
			send("chest.list", {})
			if d is Dictionary and int(d.get("left", 0)) > 0:
				toast("Inventory is full, cannot claim anymore items.")
		"inv.update", "inv.full":
			if visible:
				_build()

static func received(d: Dictionary) -> String:
	has_new = true
	var nm: = str(d.get("name", ""))
	if nm == "":
		nm = str(Db.def(str(d.get("itemId", ""))).get("name", d.get("itemId", "")))
	var q: = int(d.get("qty", 1))
	return T_RECEIVED % (nm + (" x%d" % q if q > 1 else ""))

func _free_slots() -> int:
	var inv = root.get("inventory") if root != null else null
	if inv == null or not (inv.get("bag") is Array):
		return -1
	var n: = 0
	for s in inv.bag:
		if not (s is Dictionary):
			n += 1
	return n

static func _date(ms) -> String:
	var v: = float(ms) if (ms is int or ms is float) else 0.0
	if v <= 0.0:
		return "-"
	if v < 100000000000.0:
		v *= 1000.0
	var dt: = Time.get_datetime_dict_from_unix_time(int(v / 1000.0 + Time.get_time_zone_from_system().get("bias", 0) * 60))
	return "%04d-%02d-%02d %02d:%02d" % [dt.year, dt.month, dt.day, dt.hour, dt.minute]

func _build() -> void :
	rows = []
	for e in last_items:
		if not (e is Dictionary):
			continue
		var iid: = str(e.get("itemId", ""))
		var d: = Db.def(iid)
		var nm: = str(d.get("name", iid)) if not d.is_empty() else iid
		var tex = Db.icon_tex(iid) if not d.is_empty() else null
		var pl: = int(e.get("plus", 0)) if e.get("plus") != null else 0
		if pl > 0:
			nm += " (+%d)" % pl
		var note: = str(e.get("source", "")) if e.get("source") != null and str(e.get("source")) != "" else (str(e.get("note", "")) if e.get("note") != null else "")
		rows.append([str(e.get("id", "")), [nm, Db.num(float(e.get("qty", 1))), note if note != "" else (Db.kind(d, iid) if not d.is_empty() else "-"), 
			_date(e.get("sentAt", e.get("at")))], true, "", tex])
	if rows.is_empty():
		body = "Loading…" if _loading else "Your chest is empty."
	else:
		body = ""
	if selected != "" and not rows.any( func(r): return str(r[0]) == selected):
		selected = ""
	var fs: = _free_slots()
	footer = "Remaining Inventory Slots: %d" % fs if fs >= 0 else ""
	buttons = [["claim", "Claim", selected != ""], ["claim_all", "Claim All", not rows.is_empty()], ["close", "Close", true]]
	queue_redraw()

func on_row(id: String) -> void :
	selected = "" if selected == id else id
	_build()

func on_button(id: String) -> void :
	match id:
		"close":
			close()
		"claim":
			if selected != "":
				if _free_slots() == 0:
					toast("Inventory is full, cannot claim anymore items.")
					return
				_queue = []
				send("chest.claim", {"id": p213_id(selected)})
				p214_claim_at = Time.get_ticks_msec()
		"claim_all":
			if _free_slots() == 0:
				toast("Inventory is full, cannot claim anymore items.")
				return
			_queue = []
			if not last_items.is_empty():
				send("chest.claim", {"all": true})
				p214_claim_at = Time.get_ticks_msec()


static func p213_id(v):


	if v is int or v is float:
		return int(v)
	var s: = str(v)
	if s.is_valid_int():
		return int(s)
	if s.is_valid_float():
		return int(float(s))
	return s


var p214_claim_at: = -100000
