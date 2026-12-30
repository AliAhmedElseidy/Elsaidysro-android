extends "res://scripts/ui/party_kit.gd"





































const Db: = preload("res://scripts/ui/item_db.gd")
const DetailScript: = preload("res://scripts/ui/item_detail.gd")
const Fmt: = preload("res://scripts/ui/chat_format.gd")
const OSk: = preload("res://scripts/ui/orig_skin.gd")

const SILK_ICON: = "res://assets/icons/silk_gold.png"
const ROW_H: = 30.0
const ROW_GAP: = 3.0
const BTN_H: = 22.0
const DD_ROW: = 28.0
const CELL: = 34.0
const CELL_GAP: = 4.0
const MAX_DIGITS: = 12
const TAB_Y: = 32.0
const FIL_Y: = 60.0
const LIST_Y: = 88.0
const CATS: = [["weapon", "Weapon", "blade08"], ["set", "Set", "heavy08_chest"], ["accessory", "Accessory", "ring08"], 
	["stone", "Stone", "magicstone_str_8"], ["elixir", "Elixir", "elixir_weapon"], ["other", "Other", "hp_potion_05"]]
const RACES: = [["", "Any race"], ["ch", "Chinese"], ["eu", "European"]]
const TYPES_CH: = [["", "Any type"], ["sword", "Sword"], ["blade", "Blade"], ["spear", "Spear"], ["glavie", "Glaive"], ["bow", "Bow"], ["shield", "Shield"]]
const TYPES_EU: = [["", "Any type"], ["eu_sword", "1H sword"], ["eu_tsword", "2H sword"], ["eu_axe", "Axe"], ["eu_crossbow", "Crossbow"], 
	["eu_dagger", "Dagger"], ["eu_tstaff", "Staff"], ["eu_staff", "Wand"], ["eu_harp", "Harp"], ["eu_shield", "Shield"]]
const PARTS: = [["", "Any part"], ["head", "Head"], ["chest", "Chest"], ["shoulder", "Shoulders"], ["gloves", "Hands"], ["pants", "Legs"], ["boots", "Feet"]]
const ACC: = [["", "Any type"], ["ring", "Ring"], ["earring", "Earring"], ["necklace", "Necklace"]]
const STONE_KINDS: = [["", "Any stone"], ["attr", "Attribute"], ["magic", "Magic"]]
const ELIXIRS: = [["", "Any elixir"], ["elixir_weapon", "Weapon elixir"], ["elixir_armor", "Protector elixir"], ["elixir_shield", "Shield elixir"], 
	["elixir_accessory", "Accessory elixir"], ["powder", "Lucky powder"], ["adv", "Advanced elixir"]]
const SORTS: = [["cheap", "Cheapest"], ["new", "Newest"], ["plus", "Highest +"]]
const T: = {
	"title": "Market", "gold_market": "Gold", "silk_market": "Silk", "browse": "Browse", "mine": "My items", "box": "Market box", 
	"sell": "Sell item", "search": "Search", "d8": "D8", "name_ph": "Item name", "empty": "No items for sale here.", 
	"loading": "Loading…", "by": "by %s", "left": "%s left", "buy": "Buy", "buy_q": "Buy %s for %s?", 
	"buy_note": "It goes to your Market box.", "cancel": "Cancel", "cancel_q": "Cancel?", "returning": "Returning in %s", 
	"sold": "Sold - the money is in your Market box", "expired": "Expired - returning to your Market box", 
	"your_listing": "Your listing", "no_gold": "Not enough gold.", "no_silk": "Not enough Silk.", "claim": "Claim", 
	"claim_all": "Claim all", "ready_in": "Ready in %s", "box_empty": "Your Market box is empty.", 
	"mine_empty": "You have nothing for sale.", "pick": "Tap an item from your bag", "price": "Price", 
	"receive": "You receive %s after %d%% tax", "lasts": "Lasts %d h · %d / %d listings", "list": "List item", 
	"back": "Back", "full": "You already have %d items for sale.", "no_items": "Nothing in your bag can be sold here.", 
	"r_bought": "Bought", "r_returned": "Returned", "r_sold": "Sold", "r_expired": "Expired", "from_sale": "%s from a sale", 
}


var market: = "gold"
var cat: = "weapon"
var f: = {"race": "", "type": "", "part": "", "kind": "", "stat": "", "d8": false, "sort": "cheap"}
var rows: Array = []
var page: = 0
var pages: = 1
var loaded: = false
var mine: Array = []
var box_rows: Array = []
var server_delta: = 0.0
var tax_pct: = 10
var list_hours: = 48
var return_min: = 60
var max_listings: = 10
var gold: = 0
var silk: = -1.0
var bag: Array = []
var me: = {"gender": "male", "level": 0, "race": ""}
var toasts: Array = []

var view: = "browse"
var dd: = ""
var dd_anchor: = Rect2()
var dd_scroll: = 0.0
var dd_down: = Vector2(-1, -1)
var dd_drag: = false
var dd_scroll0: = 0.0
var ask: = {}
var sell_slot: = -1
var sell_cur: = "gold"
var sell_price: = ""
var name_edit: LineEdit
var price_edit: LineEdit
var detail: Control
var ovl: Control

func _ready() -> void :
	super._ready()
	modal = false
	make_list()
	name_edit = make_edit(24, T.name_ph)
	name_edit.text_submitted.connect( func(_t): search())
	price_edit = make_edit(MAX_DIGITS, "0", true)
	price_edit.text_changed.connect(_price_typed)
	detail = DetailScript.new()
	detail.context = {"mode": "market"}
	add_child(detail)
	ovl = Control.new()
	ovl.set_anchors_preset(Control.PRESET_FULL_RECT)
	ovl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ovl.draw.connect(_ovl_draw)
	add_child(ovl)


func open(arg = null) -> void :
	_seed()
	if not visible:
		visible = true
		disarm_all()
		view = "browse"
		dd = ""
		ask = {}
		scroll = 0.0
		_want_tick(true, 1.0)
		query()
		_send("market.balance", {})
		_send("market.mine", {})
	var want = arg.get("create") if arg is Dictionary else null
	if want != null:
		var ws = bag[int(want)] if int(want) >= 0 and int(want) < bag.size() else null
		var is_auctioneer: bool = ws is Dictionary and str(Db.def(str(ws.get("itemId", ""))).get("type", "")) == "auctioneer"
		open_sell(-1 if is_auctioneer else int(want))
	_relayout()

func close() -> void :
	if not visible:
		return
	visible = false
	_down = ""
	dd = ""
	ask = {}
	release_edits()
	for e in [name_edit, price_edit]:
		e.visible = false
	if detail.visible:
		detail.close()
	_want_tick(false)
	closed.emit()

func covers(pos: Vector2) -> bool:
	return visible and (_win.has_point(pos) or detail.visible or dd != "" or not ask.is_empty())

func hides_hud() -> Array:
	return ["chat"]

func _seed() -> void :
	var ri = root.get("inventory") if root != null else null
	if ri != null and ri.get("bag") is Array:
		bag = ri.bag
		gold = int(ri.gold)
		if ri.get("me") is Dictionary:
			for kk in ["gender", "level", "race"]:
				if ri.me.has(kk):
					me[kk] = ri.me[kk]
	detail.me = me

func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	p_mk_answer(t, d)
	match t:
		"market.meta":
			meta = d
			tax_pct = int(d.get("taxPct", tax_pct))
			list_hours = int(d.get("listHours", list_hours))
			return_min = int(d.get("cancelHoldMinutes", return_min))
			max_listings = int(d.get("maxListings", max_listings))
			mk_closed = d.get("open") != null and not bool(d.open)
		"market.balance":
			if d.get("gold") != null:
				gold = int(d.gold)
			if d.get("silk") != null:
				silk = float(d.silk)
		"market.list":
			rows = d.get("rows", []) if d.get("rows") is Array else []
			p_mk_rows_in()
			page = int(d.get("page", 0))
			pages = maxi(1, int(d.get("pages", 1)))
			mk_closed = bool(d.get("closed", false))
			loaded = true
			_sync_clock(d)
		"market.mine":
			mine = d.get("rows", []) if d.get("rows") is Array else []
			if d.get("max") != null:
				max_listings = int(d.max)
			_sync_clock(d)
		"market.box":
			box_rows = d.get("rows", []) if d.get("rows") is Array else []
			_sync_clock(d)
		"market.result":
			if not bool(d.get("ok", false)) and str(d.get("op", "")) == "buy":
				query()
			if bool(d.get("ok", false)):
				match str(d.get("op", "")):
					"sell", "cancel":
						_send("market.mine", {})
					"buy":
						query()
						_send("market.box", {})
						_send("market.balance", {})
					"claim":
						_send("market.box", {})
						_send("market.balance", {})
		"inv.update":
			if d.get("bag") is Array:
				bag = d.bag
			if d.get("gold") != null:
				gold = int(d.gold)
		"zone.init":
			var s = d.get("self")
			if s is Dictionary:
				if s.get("gender") != null:
					me["gender"] = str(s.gender)
				if s.get("inventory") is Dictionary:
					var inv: Dictionary = s.inventory
					if inv.get("bag") is Array:
						bag = inv.bag
					if inv.get("gold") != null:
						gold = int(inv.gold)
		"sys.notice":
			if visible and str(d.get("key", "")).begins_with("sys.market."):
				_toast(Fmt.sys_text(d))
			return
		"err":
			if visible:
				var key: = str(d.get("key", "")) if d.get("key") != null else ""
				if key.begins_with("err.market."):
					var p = d.get("params")
					var txt_s: = str(p.get("text", "")) if p is Dictionary and p.get("text") != null else ""
					_toast(txt_s if txt_s != "" else Fmt.tr_key(key, Fmt.resolve(p)))
			return
		_:
			return
	if visible:
		_relayout()

func _sync_clock(d: Dictionary) -> void :
	if d.get("serverTime") != null:
		server_delta = float(d.serverTime) - Time.get_unix_time_from_system() * 1000.0

func now_srv() -> float:
	return Time.get_unix_time_from_system() * 1000.0 + server_delta

func _toast(msg: String) -> void :
	if msg == "":
		return
	toasts.append(msg)
	super._toast(msg)


static func notice_text(d: Dictionary) -> String:
	var item: = str(Db.def(str(d.get("itemDefId", ""))).get("name", d.get("itemDefId", "")))
	var g: = Db.num(float(d.get("amount", 0)))
	match str(d.get("kind", "")):
		"sold": return "Your %s sold for %s - the money is in your Market box." % [item, g]
		"bought": return "You bought %s. Claim it in your Market box." % item
		"expired": return "Your %s listing expired - it returns to your Market box." % item
	return ""



static func km(n: float) -> String:
	var a: = absf(n)
	for u in [[1000000000.0, "B"], [1000000.0, "M"], [1000.0, "K"]]:
		if a >= float(u[0]):
			var x: = a / float(u[0])
			var s: = ""
			if x < 10.0:
				s = "%.2f" % (floorf(x * 100.0) / 100.0)
			elif x < 100.0:
				s = "%.1f" % (floorf(x * 10.0) / 10.0)
			else:
				s = "%d" % int(floorf(x))
			if s.contains("."):
				s = s.rstrip("0").rstrip(".")
			return ("-" if n < 0.0 else "") + s + str(u[1])
	return str(int(n))

static func left_text(ms: float) -> String:
	if ms <= 0.0:
		return "0:00"
	var s: = int(floor(ms / 1000.0))
	var h: = s / 3600
	var m: = (s % 3600) / 60
	if h > 0:
		return "%dh %dm" % [h, m]
	return "%d:%02d" % [m, s % 60]

func cur_word(c: String) -> String:
	return "Silk" if c == "silk" else "gold"

func price_text(n: float, c: String) -> String:
	return "%s %s" % [km(n), cur_word(c)]

func coin(pos: Vector2, s: float, c: String) -> void :
	var t: Texture2D = Db.art(SILK_ICON) if c == "silk" else OSk.tex("common/msgbox_gold_icon")
	if t != null:
		_ci.draw_texture_rect(t, _rc(Rect2(pos, Vector2(s, s))), false)
	else:
		box(Rect2(pos, Vector2(s, s)), s * 0.5, Color("#e8c25a") if c != "silk" else Color("#d9b44a"))

func after_tax(n: float) -> float:
	return floorf(n * (100.0 - tax_pct) / 100.0)


func type_items() -> Array:
	match f["race"]:
		"ch": return TYPES_CH
		"eu": return TYPES_EU
	var out: Array = [["", "Any type"]]
	for r in TYPES_CH.slice(1) + TYPES_EU.slice(1):
		out.append(r)
	return out

static var _stats: = {}


static func stat_items(kind: String) -> Array:
	if _stats.has(kind):
		return _stats[kind]
	Db._load()
	var seen: = {}
	var out: Array = [["", "Any stat"]]
	var rx: = RegEx.create_from_string("^(magicstone|attrstone)_([a-z]+)_\\d+$")
	for id in Db._items:
		var m: = rx.search(str(id))
		if m == null:
			continue
		var k2: = "magic" if m.get_string(1) == "magicstone" else "attr"
		if kind != "" and k2 != kind:
			continue
		var fam: = m.get_string(2)
		if seen.has(fam):
			continue
		seen[fam] = true
		var nm: = str(Db._items[id].get("name", fam))
		nm = nm.replace("Magic Stone of ", "").replace("Attribute Stone of ", "")
		nm = RegEx.create_from_string("\\s*\\((Lvl\\.|D)\\d+\\)\\s*$").sub(nm, "").strip_edges()
		out.append([fam, nm])
	_stats[kind] = out
	return out


func filter_dds() -> Array:
	match cat:
		"weapon": return [["race", RACES], ["type", meta_list("weapon", "types", type_items(), str(f["race"]), "Any type")]]
		"set": return [["race", RACES], ["type", meta_list("set", "types", SET_TYPES, str(f["race"]), "Any type")], ["part", meta_list("set", "parts", PARTS, "", "Any part")]]
		"accessory": return [["race", RACES], ["type", meta_list("accessory", "types", ACC, "", "Any type")]]
		"stone": return [["kind", meta_list("stone", "types", STONE_KINDS2, "", "Any stone")], ["stat", meta_list("stone", "stats", stat_items({"attribute": "attr"}.get(str(f["kind"]), str(f["kind"]))), str(f["kind"]), "Any stat")]]
		"elixir": return [["type", meta_list("elixir", "types", ELIXIRS2, "", "Any elixir")]]
	return []

func dd_items(key: String) -> Array:
	if key == "sort":
		return SORTS
	for e in filter_dds():
		if e[0] == key:
			return e[1]
	return []

func dd_label(key: String) -> String:
	for it in dd_items(key):
		if str(it[0]) == str(f.get(key, "")):
			return str(it[1])
	return str(dd_items(key)[0][1]) if not dd_items(key).is_empty() else ""

func query_body() -> Dictionary:
	var q: = {"currency": market, "cat": cat, "page": page, "sort": str(f["sort"])}
	if meta.is_empty():
		q["meta"] = true
	for e in filter_dds():
		var key: String = e[0]
		if str(f.get(key, "")) != "":
			q[key] = str(f[key])
	if bool(f["d8"]) and cat in ["weapon", "set", "accessory", "stone"]:
		q["d8"] = true
	var n: = name_edit.text.strip_edges() if name_edit != null else ""
	if n != "":
		q["name"] = n
	return q

func query() -> void :
	loaded = false
	_send("market.list", query_body())

func search() -> void :
	page = 0
	scroll = 0.0
	name_edit.release_focus()
	query()
	_relayout()

func set_market(m: String) -> void :
	if m == market:
		return
	market = m
	page = 0
	scroll = 0.0
	rows = []
	if view == "browse":
		query()
	sell_cur = m
	_relayout()

func set_cat(c: String) -> void :
	if c == cat:
		return
	cat = c
	page = 0
	scroll = 0.0
	rows = []
	dd = ""
	f["type"] = ""
	f["part"] = ""
	f["kind"] = ""
	f["stat"] = ""
	query()
	_relayout()

func set_view(v: String) -> void :
	if v == view:
		return
	view = v
	scroll = 0.0
	dd = ""
	disarm_all()
	release_edits()
	match v:
		"browse": query()
		"mine": _send("market.mine", {})
		"box": _send("market.box", {})
		"sell":
			sell_cur = market
			_send("market.mine", {})
	_relayout()


static func _row(id: String, arr: Array) -> Dictionary:
	for r in arr:
		if r is Dictionary and str(r.get("id", "")) == id:
			return r
	return {}

func item_name(item: Dictionary) -> String:
	var d: = Db.def(str(item.get("itemId", "")))
	var plus: = int(item.get("plus", 0)) + Db.p_adv_active(item)
	return str(d.get("name", item.get("itemId", ""))) + ((" (+%d)" % plus) if plus > 0 else "")

func active_listings() -> int:
	var n: = 0
	for r in mine:
		if r is Dictionary and str(r.get("status", "active")) in ["active", "hold"]:
			n += 1
	return n

func balance(c: String) -> float:
	return silk if c == "silk" else float(gold)

func buy_reason(r: Dictionary) -> String:
	if is_mine(r):
		return T.your_listing
	var c: = str(r.get("currency", market))
	if balance(c) >= 0.0 and balance(c) < float(r.get("price", 0)):
		return T.no_silk if c == "silk" else T.no_gold
	return ""


static func sellable(stack) -> bool:
	if not (stack is Dictionary) or str(stack.get("itemId", "")) == "":
		return false
	if Db.p288_gift(stack):
		return false
	var r = stack.get("rolls")
	if r is Dictionary and r.get("petExpiresAt") != null:
		return false
	if bool(stack.get("bound", false)) or stack.get("tradable") == false:
		return false
	var id: = str(stack.itemId)
	var d: = Db.def(id)
	if d.is_empty():
		return false


	var t: = str(d.get("type", ""))
	if Db.is_gear(d):
		return int(d.get("degree", 0)) == 8
	if t == "magicstone" or t == "attrstone":
		return RegEx.create_from_string("^(magicstone|attrstone)_[a-z]+_8$").search(id) != null
	return t == "advElixir" or t == "elixir" or Db.p_bag_only(stack)

func sell_list() -> Array:
	var out: Array = []
	for i in bag.size():
		if sellable(bag[i]):
			out.append(i)
	return out

func open_sell(slot: int) -> void :
	view = "sell"
	sell_slot = slot if slot >= 0 and slot < bag.size() and sellable(bag[slot]) else -1
	sell_price = ""
	price_edit.text = ""
	sell_cur = market
	scroll = 0.0
	dd = ""
	_send("market.mine", {})
	_relayout()

func sell_ok() -> bool:
	return sell_slot >= 0 and sell_slot < bag.size() and sellable(bag[sell_slot]) and sell_price != "" and int(sell_price) > 0 and active_listings() < max_listings

func submit_sell() -> void :
	if not sell_ok():
		return
	_send("market.sell", {"bagSlot": sell_slot, "price": int(sell_price), "currency": sell_cur})
	sell_slot = -1
	sell_price = ""
	price_edit.text = ""
	price_edit.release_focus()
	set_view("mine")

func _price_typed(t: String) -> void :
	var digits: = ""
	for ch in t:
		if ch >= "0" and ch <= "9":
			digits += ch
	digits = digits.substr(0, MAX_DIGITS).lstrip("0")
	if price_edit.text != digits:
		price_edit.text = digits
		price_edit.caret_column = digits.length()
	sell_price = digits
	redraw()


func open_card(r: Dictionary, buy: bool) -> void :
	if not (r.get("item") is Dictionary):
		return
	var c: = str(r.get("currency", market))
	var lines: Array = ["Price: %s %s (%s)" % [Db.num(float(r.get("price", 0))), cur_word(c), km(float(r.get("price", 0)))]]
	if r.get("expiresAt") != null:
		lines.append(T.left % left_text(float(r.expiresAt) - now_srv()))
	var acts: Array = []
	if buy:
		var why: = buy_reason(r)
		if why == "":
			acts.append(["mbuy", "%s  %s" % [T.buy, km(float(r.get("price", 0)))], "sell"])
		else:
			lines.append(why)
	acts.append(["close", "Close", "close"])
	var rid: = str(r.get("id", ""))
	detail.me = me
	detail.context = {"mode": "market", "lines": lines, "acts": acts, "act": func(act: String, _v, _q):
		if act == "mbuy":
			ask_buy(rid)}
	detail.open({"c": "auction", "i": 0}, r.item)


func open_sell_card() -> void :
	if sell_slot < 0 or sell_slot >= bag.size() or not (bag[sell_slot] is Dictionary):
		return
	var r: = {"id": "", "item": bag[sell_slot], "price": int(sell_price) if sell_price != "" else 0, "currency": sell_cur}
	open_card(r, false)

func ask_buy(id: String) -> void :
	var r: = _row(id, rows)
	if r.is_empty() or buy_reason(r) != "":
		return
	ask = {"id": id, "name": item_name(r.item) if r.get("item") is Dictionary else "", "price": float(r.get("price", 0)), 
		"currency": str(r.get("currency", market))}
	redraw()

func confirm_buy() -> void :
	if ask.is_empty():
		return
	_send("market.buy", {"id": str(ask.id), "price": int(ask.price), "currency": str(ask.currency)})
	ask = {}
	redraw()


func _size() -> Vector2:
	return Vector2(minf(620.0, _css.x - 8.0), clampf(_css.y - 16.0, 240.0, 330.0))

func _foot_y() -> float:
	return H - 8.0 - BTN_H


func filter_rects() -> Array:
	var out: Array = []
	var x: = 12.0
	var y: = FIL_Y
	var right: = W - 12.0
	var sbw: = 56.0
	var sortw: = 78.0
	var dds: = filter_dds()
	for e in dds:
		var w: = 92.0 if e[0] in ["type", "stat", "elixir", "part", "acc"] else 80.0
		if e[0] == "elixir":
			w = 112.0
		out.append(["dd:" + str(e[0]), Rect2(x, y, w, BTN_H)])
		x += w + 6.0
	if cat in ["weapon", "set", "accessory", "stone"]:
		out.append(["d8", Rect2(x, y, 34.0, BTN_H)])
		x += 34.0 + 6.0
	var sx: = right - sbw
	out.append(["search", Rect2(sx, y, sbw, BTN_H)])
	var ox: = sx - 6.0 - sortw
	out.append(["dd:sort", Rect2(ox, y, sortw, BTN_H)])
	out.append(["name", Rect2(x, y, maxf(60.0, ox - 6.0 - x), BTN_H)])
	return out

func _layout() -> void :
	name_edit.visible = visible and view == "browse"
	price_edit.visible = visible and view == "sell"
	var fy: = _foot_y()
	match view:
		"browse":
			p_mk_layout()
		"mine", "box":
			var top: = TAB_Y + 22.0
			list_rect = Rect2(12, top, W - 24, maxf(ROW_H, fy - 8.0 - top))
			var n: = (mine if view == "mine" else box_rows).size()
			content_h = n * ROW_H + maxi(0, n - 1) * ROW_GAP
		"sell":
			var lw: = floorf((W - 36.0) * 0.42)
			list_rect = Rect2(12, TAB_Y + 14.0, lw, fy - 8.0 - TAB_Y - 14.0)
			var n2: = sell_list().size()
			var cols: = _pick_cols()
			var rr: = int(ceil(n2 / float(cols))) if n2 > 0 else 0
			content_h = maxf(40.0, rr * CELL + maxi(0, rr - 1) * CELL_GAP + 4.0)
			place_edit(price_edit, Rect2(_form_x(), _form_y() + 72.0, 120.0, BTN_H), 13.0)
			if price_edit.text != sell_price and not price_edit.has_focus():
				price_edit.text = sell_price
	if list != null:
		list.visible = visible
	if ovl != null:
		ovl.queue_redraw()

func _pick_cols() -> int:
	return maxi(1, int(floor((list_rect.size.x - 8.0 + CELL_GAP) / (CELL + CELL_GAP))))

func _form_x() -> float:
	return 12.0 + floorf((W - 36.0) * 0.42) + 12.0

func _form_y() -> float:
	return TAB_Y + 4.0

func redraw() -> void :
	super.redraw()
	if ovl != null:
		ovl.queue_redraw()


func _draw_window() -> void :
	chrome(T.title)
	_draw_market_toggle()
	match view:
		"browse":
			p_mk_draw_top()
		"mine":
			var head: = "Listings %d / %d · each lasts %d h · %d%% tax on a sale" % [active_listings(), max_listings, list_hours, tax_pct]
			txt(Vector2(14, TAB_Y + 12.0), fit(head, 12.0, 400, W - 28.0), 12.0, UiTheme.TEXT_DIM)
		"box":
			var ready: = _box_ready().size()
			txt(Vector2(14, TAB_Y + 12.0), fit("Items you bought, items coming back and the money from your sales.", 12.0, 400, W - 28.0 - 110.0), 12.0, UiTheme.TEXT_DIM)
			button(Rect2(W - 12.0 - 76.0, TAB_Y - 1.0, 76.0, 18.0), "claim_all", T.claim_all, "primary", ready == 0, 11.0)
		"sell":
			_draw_sell()
	if view in ["mine", "box"]:
		box(list_rect, 5.0, Color(0, 0, 0, 0.22), Color(1, 1, 1, 0.1))
	hline(12, _foot_y() - 5.0, W - 24)
	_draw_footer()
	p_mk_badge()

func _draw_market_toggle() -> void :
	var w: = 52.0
	var x: = W - 40.0 - 8.0 - w * 2.0 - 4.0
	for i in 2:
		var m: String = ["gold", "silk"][i]
		var r: = Rect2(x + i * (w + 4.0), 6.0, w, 18.0)
		var on: = market == m
		box(r, 4.0, Color(1, 1, 1, 0.18) if on else Color(0, 0, 0, 0.35), Color(1, 1, 1, 0.85) if on else Color(1, 1, 1, 0.25), 0.8 if on else 0.5)
		coin(Vector2(r.position.x + 5.0, r.position.y + 3.0), 12.0, m)
		txt(Vector2(r.position.x + 20.0, UiTheme.baseline(r.position.y, r.size.y, 11.5)), T.gold_market if m == "gold" else T.silk_market, 11.5, UiTheme.TEXT if on else UiTheme.TEXT_DIM, 700 if on else 400)
		hit_add(r, "mk:" + m)

func _draw_cats() -> void :
	var n: = CATS.size()
	var gap: = 4.0
	var w: = (W - 24.0 - gap * (n - 1)) / float(n)
	for i in n:
		var c: Array = CATS[i]
		var r: = Rect2(12.0 + i * (w + gap), TAB_Y, w, 24.0)
		var on: = cat == str(c[0])
		var down: = _down == "cat:" + str(c[0])
		if not p153_tab(r, on, down):
			box(r, 5.0, Color(1, 1, 1, 0.16) if on else Color(1, 1, 1, 0.03), Color(1, 1, 1, 0.75) if on else Color(1, 1, 1, 0.2))
		var label: = str(c[1])
		var lw: = tw(label, 11.0, 700 if on else 400)
		var iw: = 16.0
		var x0: = r.position.x + maxf(4.0, (r.size.x - iw - 4.0 - lw) * 0.5)
		var tex: = Db.icon_tex(str(c[2]), str(me.gender))
		if tex != null and r.size.x >= iw + lw + 12.0:
			_ci.draw_texture_rect(plain_tex(tex), _rc(Rect2(x0, r.position.y + 4.0, iw, iw)), false)
			x0 += iw + 4.0
		else:
			x0 = r.position.x + (r.size.x - lw) * 0.5
		txt(Vector2(x0, UiTheme.baseline(r.position.y, r.size.y, 11.0)), fit(label, 11.0, 700 if on else 400, r.end.x - x0 - 2.0), 11.0, UiTheme.TEXT if on else UiTheme.TEXT_DIM, 700 if on else 400)
		hit_add(r, "cat:" + str(c[0]))

func _dd_button(r: Rect2, id: String, label: String, open_now: bool) -> void :
	var down: = _down == id
	box(r, 4.0, Color(1, 1, 1, 0.12) if (down or open_now) else Color(0, 0, 0, 0.35), Color(1, 1, 1, 0.75) if open_now else UiTheme.LINE_SOFT, 0.8)
	txt(Vector2(r.position.x + 8.0, UiTheme.baseline(r.position.y, r.size.y, 11.5)), fit(label, 11.5, 400, r.size.x - 26.0), 11.5, UiTheme.TEXT)
	var cx: = r.end.x - 12.0
	var cy: = r.position.y + r.size.y * 0.5
	var pts: = PackedVector2Array([_p(Vector2(cx - 4.0, cy - 2.0)), _p(Vector2(cx + 4.0, cy - 2.0)), _p(Vector2(cx, cy + 3.0))])
	_ci.draw_colored_polygon(pts, UiTheme.TEXT_DIM)
	hit_add(r, id)

func _draw_filters() -> void :
	for fr in filter_rects():
		var id: String = fr[0]
		var r: Rect2 = fr[1]
		if id.begins_with("dd:"):
			_dd_button(r, id, dd_label(id.substr(3)), dd == id.substr(3))
		elif id == "d8":
			var on: = bool(f["d8"])
			box(r, 4.0, Color(1, 1, 1, 0.85) if on else Color(0, 0, 0, 0.35), Color(1, 1, 1, 0.9) if on else UiTheme.LINE_SOFT, 0.8)
			txt(Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, 12.0)), T.d8, 12.0, Color(0.06, 0.065, 0.075) if on else UiTheme.TEXT_DIM, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			hit_add(r, "d8")
		elif id == "search":
			button(r, "search", T.search, "primary", false, 12.0)

func _draw_footer() -> void :
	var fy: = _foot_y()
	var items: = [["browse", T.browse], ["mine", "%s %d/%d" % [T.mine, active_listings(), max_listings]], ["box", T.box], ["sell", T.sell]]
	var ready: = _box_ready().size()
	if ready > 0:
		items[2][1] = "%s (%d)" % [T.box, ready]
	var bal_w: = 170.0
	var tw_all: = W - 24.0 - bal_w - 8.0
	var gap: = 4.0
	var w: = (tw_all - gap * 3.0) / 4.0
	for i in items.size():
		var it: Array = items[i]
		var r: = Rect2(12.0 + i * (w + gap), fy, w, BTN_H)
		var on: = view == str(it[0])
		if it[0] == "sell":
			button(r, "v:sell", str(it[1]), "primary" if not on else "", false, 11.0)
			continue
		if not p153_tab(r, on, _down == "v:" + str(it[0]) and not p_touch_dev()):
			box(r, 5.0, Color(1, 1, 1, 0.16) if on else Color(1, 1, 1, 0.03), Color(1, 1, 1, 0.75) if on else Color(1, 1, 1, 0.2))
		txt(Vector2(r.position.x + 2.0, UiTheme.baseline(fy, BTN_H, 11.0)), fit(str(it[1]), 11.0, 700 if on else 400, r.size.x - 4.0), 11.0, UiTheme.TEXT if on else UiTheme.TEXT_DIM, 700 if on else 400, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 4.0)
		hit_add(r, "v:" + str(it[0]))

	var x: = W - 12.0
	var sv: = km(silk) if silk >= 0.0 else "…"
	var sw: = tw(sv, 12.0, 700)
	x -= sw
	txt(Vector2(x, UiTheme.baseline(fy, BTN_H, 12.0)), sv, 12.0, UiTheme.TEXT, 700)
	x -= 18.0
	coin(Vector2(x, fy + 5.0), 12.0, "silk")
	x -= 12.0
	var gv: = km(gold)
	var gw2: = tw(gv, 12.0, 700)
	x -= gw2
	txt(Vector2(x, UiTheme.baseline(fy, BTN_H, 12.0)), gv, 12.0, UiTheme.TEXT, 700)
	x -= 18.0
	coin(Vector2(x, fy + 5.0), 12.0, "gold")

func _draw_sell() -> void :
	txt(Vector2(12, TAB_Y + 8.0), "YOUR BAG", 10.0, UiTheme.TEXT_DIM, 700)
	box(list_rect, 5.0, Color(0, 0, 0, 0.22), Color(1, 1, 1, 0.1))
	var fx: = _form_x()
	var fw: = W - 12.0 - fx
	var y: = _form_y()
	var zr: = Rect2(fx, y, fw, 40.0)
	box(zr, 4.0, Color(0, 0, 0, 0.3), Color(1, 1, 1, 0.35))
	var it = bag[sell_slot] if sell_slot >= 0 and sell_slot < bag.size() else null
	if it is Dictionary and sellable(it):
		_item_slot(Vector2(fx + 5.0, y + 5.0), 30.0, it, "sell_card")
		var nm: = item_name(it)
		var q: = int(it.get("qty", 1))
		if q > 1:
			nm += "  x%s" % Db.num(q)
		txt(Vector2(fx + 42.0, y + 17.0), fit(nm, 12.5, 700, fw - 42.0 - 8.0), 12.5, _name_col(it), 700)
		txt(Vector2(fx + 42.0, y + 30.0), fit("Tap the icon to see what the buyer sees", 10.5, 400, fw - 50.0), 10.5, UiTheme.TEXT_OFF)
	else:
		txt(Vector2(fx, y + 24.0), T.pick, 12.0, UiTheme.TEXT_OFF, 400, HORIZONTAL_ALIGNMENT_CENTER, fw)

	var cy: = y + 46.0
	txt(Vector2(fx, UiTheme.baseline(cy, 20.0, 12.0)), "Sell for", 12.0, UiTheme.TEXT_DIM)
	for i in 2:
		var m: String = ["gold", "silk"][i]
		var r: = Rect2(fx + 56.0 + i * 66.0, cy, 62.0, 20.0)
		var on: = sell_cur == m
		box(r, 4.0, Color(1, 1, 1, 0.18) if on else Color(0, 0, 0, 0.35), Color(1, 1, 1, 0.85) if on else Color(1, 1, 1, 0.25), 0.8 if on else 0.5)
		coin(Vector2(r.position.x + 5.0, r.position.y + 4.0), 12.0, m)
		txt(Vector2(r.position.x + 21.0, UiTheme.baseline(r.position.y, r.size.y, 11.5)), "Gold" if m == "gold" else "Silk", 11.5, UiTheme.TEXT if on else UiTheme.TEXT_DIM, 700 if on else 400)
		hit_add(r, "sc:" + m)

	var py: = y + 72.0
	txt(Vector2(fx + 128.0, UiTheme.baseline(py, BTN_H, 12.0)), "= " + (price_text(float(sell_price), sell_cur) if sell_price != "" else "?"), 12.0, UiTheme.TEXT, 700)
	var p: = float(sell_price) if sell_price != "" else 0.0
	var ly: = py + BTN_H + 13.0
	txt(Vector2(fx, ly), fit(T.receive % [price_text(after_tax(p), sell_cur), tax_pct], 12.0, 700, fw), 12.0, UiTheme.TEXT, 700)
	ly += 13.0
	var n: = active_listings()
	txt(Vector2(fx, ly), fit(T.lasts % [list_hours, n, max_listings], 11.0, 400, fw), 11.0, UiTheme.TEXT_DIM if n < max_listings else DANGER)
	ly += 12.0
	txt(Vector2(fx, ly), fit("Cancel any time - the item comes back %d min later." % return_min, 11.0, 400, fw), 11.0, UiTheme.TEXT_OFF)
	var by: = _foot_y() - 8.0 - BTN_H
	var bw: = (fw - 8.0) * 0.5
	button(Rect2(fx, by, bw, BTN_H), "sell_back", T.back, "", false, 12.0)
	confirm_button(Rect2(fx + bw + 8.0, by, bw, BTN_H), "sell_go", T.list, "List for %s?" % km(p), "primary", not sell_ok(), 12.0)

func _name_col(item: Dictionary) -> Color:
	return p_mk_name_col(item)

func _item_slot(pos: Vector2, s: float, stack: Dictionary, hit_id: = "") -> void :
	var item_id: = str(stack.get("itemId", ""))
	var sl: = Db.seal(item_id)
	var border: Color = Db.SEAL_COLOR.get(str(sl[0]), Color(1, 1, 1, 0.3)) if not sl.is_empty() else Color(1, 1, 1, 0.3)
	var r: = Rect2(pos, Vector2(s, s))
	box(r, 4.0, Color(0.055, 0.057, 0.063), border, 1.0 if sl.is_empty() else 1.6)
	var tex: = Db.icon_tex(item_id, str(me.gender))
	if tex:
		_ci.draw_texture_rect(plain_tex(tex), _rc(Rect2(pos + Vector2(s, s) * 0.1, Vector2(s, s) * 0.8)), false)
	p397_seal(_rc(Rect2(pos + Vector2(s, s) * 0.1, Vector2(s, s) * 0.8)), item_id)
	var plus: = int(stack.get("plus", 0)) + Db.p_adv_active(stack)
	if plus > 0:
		var ps: = "+%d" % plus
		txt(Vector2(r.end.x - 2.0 - tw(ps, 10.0, 800), r.position.y + 10.0), ps, 10.0, Color.WHITE, 800)
	var q: = int(stack.get("qty", 1))
	if q > 1:
		var qs: = Db.num(q)
		txt(Vector2(r.end.x - 3.0 - tw(qs, 9.0, 700), r.end.y - 2.0), qs, 9.0, Color.WHITE, 700)
	if hit_id != "":
		hit_add(r, hit_id)


func _vis(i: int) -> bool:
	var y: = list_rect.position.y + i * (ROW_H + ROW_GAP)
	var top: = list_rect.position.y + scroll
	return not (y + ROW_H < top or y > top + list_rect.size.y)

func _draw_list() -> void :
	match view:
		"browse": _draw_browse()
		"mine": _draw_mine()
		"box": _draw_box()
		"sell": _draw_picker()

func _empty(msg: String) -> void :
	txt(Vector2(list_rect.position.x, list_rect.position.y + 28.0), msg, 12.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, list_rect.size.x)

func _row_box(i: int) -> Rect2:
	var y: = list_rect.position.y + i * (ROW_H + ROW_GAP)
	var rr: = Rect2(list_rect.position.x + 2.0, y + 2.0, list_rect.size.x - 12.0, ROW_H - 2.0)
	box(rr, 4.0, Color(1, 1, 1, 0.035), Color(1, 1, 1, 0.12))
	return rr


func _price(x_right: float, y_base: float, n: float, c: String, fs: = 13.0) -> float:
	var s: = km(n)
	var w: = tw(s, fs, 700)
	txt(Vector2(x_right - w, y_base), s, fs, UiTheme.TEXT, 700)
	coin(Vector2(x_right - w - 15.0, y_base - fs * MK_FS - 1.0), 12.0, c)
	return w + 15.0

func _draw_browse() -> void :
	p_mk_browse()

func _draw_mine() -> void :
	if mine.is_empty():
		_empty(T.mine_empty)
		return
	var now: = now_srv()
	for i in mine.size():
		if not _vis(i) or not (mine[i] is Dictionary):
			continue
		var r: Dictionary = mine[i]
		var id: = str(r.get("id", ""))
		var item: Dictionary = r.get("item", {}) if r.get("item") is Dictionary else {}
		var rr: = _row_box(i)
		_item_slot(Vector2(rr.position.x + 3.0, rr.position.y + 1.0), 26.0, item, "mrow:" + id)
		var st: = str(r.get("status", "active"))
		var bx: = rr.end.x - 6.0
		if st == "active":
			bx -= 60.0
			hit_add(Rect2(bx - 4.0, rr.position.y, 68.0, rr.size.y), "cancel:" + id)
			confirm_button(Rect2(bx, rr.position.y + (rr.size.y - 18.0) * 0.5, 60.0, 18.0), "cancel:" + id, T.cancel, T.cancel_q, "", false, 10.5)
			bx -= 10.0
		var pw: = _price(bx, UiTheme.baseline(rr.position.y, rr.size.y, 13.0), float(r.get("price", 0)), str(r.get("currency", "gold")))
		var ix: = rr.position.x + 36.0
		var iw: = bx - pw - 10.0 - ix
		txt(Vector2(ix, rr.position.y + 13.0), fit(item_name(item), 12.5, 700, iw), 12.5, _name_col(item), 700)
		var sub: = ""
		var col: = UiTheme.TEXT_OFF
		match st:
			"active":
				sub = T.left % left_text(float(r.get("expiresAt", 0)) - now)
			"hold", "returning":
				sub = T.returning % left_text(float(r.get("releaseAt", r.get("returnAt", 0))) - now)
				col = UiTheme.TEXT
			"sold":
				sub = T.sold
				col = UiTheme.TEXT
			_:
				sub = T.expired
		var p_pend: = p_mk_pending_text(r, now)
		if p_pend != "":
			sub = p_pend
			col = UiTheme.TEXT
		txt(Vector2(ix, rr.position.y + 24.5), fit(sub, 10.5, 400 if col != UiTheme.TEXT else 700, iw), 10.5, col, 400 if col != UiTheme.TEXT else 700)

func _box_ready() -> Array:
	var out: Array = []
	var now: = now_srv()
	for r in box_rows:
		if r is Dictionary and (r.get("readyAt") == null or float(r.readyAt) <= now):
			out.append(r)
	return out

func box_id(r: Dictionary) -> String:
	return str(r.get("boxId", r.get("id", "")))

func _draw_box() -> void :
	if box_rows.is_empty():
		_empty(T.box_empty)
		return
	var now: = now_srv()
	for i in box_rows.size():
		if not _vis(i) or not (box_rows[i] is Dictionary):
			continue
		var r: Dictionary = box_rows[i]
		var id: = box_id(r)
		var rr: = _row_box(i)
		var kind: = str(r.get("kind", "item"))
		var ix: = rr.position.x + 36.0
		var bx: = rr.end.x - 6.0 - 60.0
		var ready: = r.get("readyAt") == null or float(r.readyAt) <= now
		if ready:
			hit_add(Rect2(bx - 4.0, rr.position.y, 68.0, rr.size.y), "claim:" + id)
			button(Rect2(bx, rr.position.y + (rr.size.y - 18.0) * 0.5, 60.0, 18.0), "claim:" + id, T.claim, "primary", false, 10.5)
		else:
			txt(Vector2(bx - 20.0, UiTheme.baseline(rr.position.y, rr.size.y, 11.0)), T.ready_in % left_text(float(r.readyAt) - now), 11.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_RIGHT, 80.0)
		var nm: = ""
		if kind == "item" and r.get("item") is Dictionary:
			_item_slot(Vector2(rr.position.x + 3.0, rr.position.y + 1.0), 26.0, r.item, "brow:" + id)
			nm = item_name(r.item)
		else:
			coin(Vector2(rr.position.x + 8.0, rr.position.y + 7.0), 16.0, kind)
			nm = T.from_sale % price_text(float(r.get("amount", 0)), kind)
		var iw: = bx - 10.0 - ix
		txt(Vector2(ix, rr.position.y + 13.0), fit(nm, 12.5, 700, iw), 12.5, _name_col(r.item) if r.get("item") is Dictionary else UiTheme.TEXT, 700)
		var why: = {"bought": T.r_bought, "returned": T.r_returned, "sold": T.r_sold, "expired": T.r_expired}.get(str(r.get("reason", "")), "") as String
		txt(Vector2(ix, rr.position.y + 24.5), fit(why, 10.5, 400, iw), 10.5, UiTheme.TEXT_OFF)

func _draw_picker() -> void :
	var gl: = sell_list()
	if gl.is_empty():
		_empty(T.no_items)
		return
	var cols: = _pick_cols()
	for n in gl.size():
		var rr: = n / cols
		var c: = n % cols
		var y: = list_rect.position.y + 2.0 + rr * (CELL + CELL_GAP)
		var top: = list_rect.position.y + scroll
		if y + CELL < top or y > top + list_rect.size.y:
			continue
		var i: int = gl[n]
		var pos: = Vector2(list_rect.position.x + 4.0 + c * (CELL + CELL_GAP), y)
		_item_slot(pos, CELL, bag[i], "pick:%d" % i)
		if sell_slot == i:
			box(Rect2(pos, Vector2(CELL, CELL)), 4.0, Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.95), 1.6)


func dd_rect() -> Rect2:
	var items: = dd_items(dd)
	var w: = maxf(dd_anchor.size.x, 160.0)
	var x: = clampf(dd_anchor.position.x, 4.0 - _win.position.x / k, _css.x - _win.position.x / k - w - 4.0)
	var below: = (_css.y - _win.position.y / k) - dd_anchor.end.y - 8.0
	var above: = dd_anchor.position.y + _win.position.y / k - 8.0
	var want: = items.size() * DD_ROW
	if below >= minf(want, DD_ROW * 4.0) or below >= above:
		return Rect2(x, dd_anchor.end.y + 2.0, w, minf(want, below))
	var h: = minf(want, above)
	return Rect2(x, dd_anchor.position.y - 2.0 - h, w, h)

func _ovl_draw() -> void :
	_ovl_hits.clear()
	if not visible or (dd == "" and ask.is_empty()):
		return
	var keep_ci: = _ci
	var keep_o: = _o
	_ci = ovl
	_o = _win.position
	if dd != "":
		var r: = dd_rect()
		box(Rect2(r.position - Vector2(1, 1), r.size + Vector2(2, 2)), 5.0, Color(0.03, 0.032, 0.036, 0.98), Color(1, 1, 1, 0.55), 0.8)
		var items: = dd_items(dd)
		var want: = items.size() * DD_ROW
		dd_scroll = clampf(dd_scroll, 0.0, maxf(0.0, want - r.size.y))
		for i in items.size():
			var y: = r.position.y + i * DD_ROW - dd_scroll
			if y + DD_ROW < r.position.y or y > r.end.y:
				continue
			var row: = Rect2(r.position.x, maxf(y, r.position.y), r.size.x, minf(y + DD_ROW, r.end.y) - maxf(y, r.position.y))
			var sel: = str(items[i][0]) == str(f.get(dd, "")) or (dd == "sort" and str(items[i][0]) == str(f["sort"]))
			if sel:
				box(row, 0.0, Color(1, 1, 1, 0.14))
			if y >= r.position.y - 1.0 and y + DD_ROW <= r.end.y + 1.0:
				txt(Vector2(r.position.x + 12.0, UiTheme.baseline(y, DD_ROW, 13.0)), fit(str(items[i][1]), 13.0, 700 if sel else 400, r.size.x - 24.0), 13.0, UiTheme.TEXT if sel else UiTheme.TEXT_DIM, 700 if sel else 400)
			if i < items.size() - 1 and y + DD_ROW < r.end.y:
				hline(r.position.x + 8.0, y + DD_ROW, r.size.x - 16.0, Color(1, 1, 1, 0.08))
		if want > r.size.y + 1.0:
			var th: = maxf(24.0, r.size.y * r.size.y / want)
			var ty: = r.position.y + (r.size.y - th) * (dd_scroll / maxf(1.0, want - r.size.y))
			box(Rect2(r.end.x - 7.0, r.position.y + 2.0, 5.0, r.size.y - 4.0), 2.5, Color(1, 1, 1, 0.08))
			box(Rect2(r.end.x - 7.0, ty, 5.0, th), 2.5, Color(1, 1, 1, 0.6))
	if not ask.is_empty():
		ovl.draw_rect(Rect2(Vector2.ZERO, ovl.size), SHIELD)
		var w: = minf(300.0, W - 40.0)
		var h: = 104.0
		var r2: = Rect2((W - w) * 0.5, (H - h) * 0.5, w, h)
		box(r2, 8.0, UiTheme.BG, PANEL_BORDER)
		var q: = T.buy_q % [str(ask.name), "%s %s" % [Db.num(float(ask.price)), cur_word(str(ask.currency))]]
		var y2: = r2.position.y + 20.0
		for ln in wrap_text(q, 13.0, 700, w - 28.0, 3):
			txt(Vector2(r2.position.x + 14.0, y2), ln, 13.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, w - 28.0)
			y2 += 14.0
		txt(Vector2(r2.position.x + 14.0, y2), T.buy_note, 11.5, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, w - 28.0)
		var bw: = (w - 28.0 - 10.0) * 0.5
		var by: = r2.end.y - 12.0 - BTN_H
		_ovl_btn(Rect2(r2.position.x + 14.0, by, bw, BTN_H), "ask_no", T.cancel, "")
		_ovl_btn(Rect2(r2.position.x + 14.0 + bw + 10.0, by, bw, BTN_H), "ask_yes", T.buy, "primary")
	_ci = keep_ci
	_o = keep_o

var _ovl_hits: Array = []

func _ovl_btn(r: Rect2, id: String, label: String, variant: String) -> void :
	var n: = _hits.size()
	button(r, id, label, variant, false, 12.0)
	while _hits.size() > n:
		_ovl_hits.append(_hits.pop_back())

func _ovl_hit(pos: Vector2) -> String:
	for h in _ovl_hits:
		if (h[0] as Rect2).has_point(pos):
			return str(h[1])
	return ""


func _gui_input(ev: InputEvent) -> void :
	if visible and not ask.is_empty():
		_ask_input(ev)
		return
	if visible and dd != "":
		_dd_input(ev)
		return
	if visible and p_mk_scroll_input(ev):
		return
	super._gui_input(ev)

func _ask_input(ev: InputEvent) -> void :
	accept_event()
	if ev is InputEventScreenTouch and not ev.pressed:
		var h: = _ovl_hit(ev.position)
		_ovl_hits.clear()
		if h == "ask_yes":
			confirm_buy()
		elif h == "ask_no" or h == "":
			ask = {}
		redraw()

func _dd_input(ev: InputEvent) -> void :
	accept_event()
	var r: = _rc(dd_rect())
	if ev is InputEventMouseButton and ev.pressed and r.has_point(ev.position):
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			dd_scroll -= DD_ROW
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dd_scroll += DD_ROW
		ovl.queue_redraw()
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			dd_down = ev.position
			dd_drag = false
			dd_scroll0 = dd_scroll
			return
		var was: = dd_down
		dd_down = Vector2(-1, -1)
		if dd_drag or was.x < 0.0:
			dd_drag = false
			return
		if not r.has_point(ev.position):
			dd = ""
			redraw()
			return
		var i: = int(floor(((ev.position.y - r.position.y) / k + dd_scroll) / DD_ROW))
		var items: = dd_items(dd)
		if i >= 0 and i < items.size():
			pick(dd, str(items[i][0]))
		return
	if ev is InputEventScreenDrag and dd_down.x >= 0.0:
		if not dd_drag and absf(ev.position.y - dd_down.y) > TAP_SLOP * k:
			dd_drag = true
		if dd_drag:
			dd_scroll = dd_scroll0 - (ev.position.y - dd_down.y) / k
			ovl.queue_redraw()

func pick(key: String, val: String) -> void :
	dd = ""
	if key == "sort":
		f["sort"] = val
	else:
		f[key] = val
		if key == "race":
			f["type"] = ""
		if key == "kind":
			f["stat"] = ""
	page = 0
	scroll = 0.0
	query()
	_relayout()

func _on_tap(id: String) -> void :
	if id == "close":
		close()
		return
	if p_mk_tap(id):
		return
	if id.begins_with("mk:"):
		set_market(id.substr(3))
	elif id.begins_with("cat:"):
		set_cat(id.substr(4))
	elif id.begins_with("v:"):
		var v: = id.substr(2)
		if v == "sell":
			open_sell(-1)
		else:
			set_view(v)
	elif id.begins_with("dd:"):
		var key: = id.substr(3)
		if dd == key:
			dd = ""
		else:
			dd = key
			dd_scroll = 0.0
			for fr in filter_rects():
				if fr[0] == id:
					dd_anchor = fr[1]
			release_edits()
		redraw()
	elif id == "d8":
		f["d8"] = not bool(f["d8"])
		page = 0
		query()
		redraw()
	elif id == "search" or id == "x:search":
		search()
	elif id == "prev" or id == "next":
		page = clampi(page + (-1 if id == "prev" else 1), 0, pages - 1)
		scroll = 0.0
		query()
	elif id.begins_with("row:"):
		var r: = _row(id.substr(4), rows)
		if not r.is_empty():
			open_card(r, true)
	elif id.begins_with("mrow:"):
		var r2: = _row(id.substr(5), mine)
		if not r2.is_empty():
			open_card(r2, false)
	elif id.begins_with("brow:"):
		for r3 in box_rows:
			if r3 is Dictionary and box_id(r3) == id.substr(5):
				open_card(r3, false)
	elif id.begins_with("cancel:"):
		if confirm_tap(id):
			_send("market.cancel", {"id": id.substr(7)})
	elif id.begins_with("claim:"):
		_send("market.claim", {"boxId": id.substr(6)})
	elif id == "claim_all":
		_send("market.claim", {"all": true})
	elif id == "x:claim_all":
		_toast("Nothing is ready to claim yet.")
	elif id.begins_with("pick:"):
		sell_slot = int(id.substr(5))
		redraw()
	elif id == "sell_card":
		open_sell_card()
	elif id.begins_with("sc:"):
		sell_cur = id.substr(3)
		redraw()
	elif id == "sell_back":
		set_view("browse")
	elif id == "sell_go":
		if confirm_tap(id):
			submit_sell()
	elif id == "x:sell_go":
		if sell_slot < 0:
			_toast(T.pick)
		elif active_listings() >= max_listings:
			_toast(T.full % max_listings)
		else:
			_toast("Type a price.")

func _on_tick() -> void :
	p_mk_retry_tick()
	if visible and view == "browse" and p_mk_sel != "":
		queue_redraw()
	if visible and list != null:
		list.queue_redraw()
		if view == "box":
			queue_redraw()


const MK_FS: = 0.74

func txt(pos: Vector2, s: String, size: float, col: Color, weight: = 400, align: = HORIZONTAL_ALIGNMENT_LEFT, width: = -1.0) -> void :
	super.txt(Vector2(pos.x, pos.y - size * (1.0 - MK_FS) * 0.36), s, size * MK_FS, col, weight, align, width)

func tw(s: String, size: float, weight: = 400) -> float:
	return super.tw(s, size * MK_FS, weight)

func place_edit(e: LineEdit, r: Rect2, fs: = 13.0) -> void :
	super.place_edit(e, r, fs * MK_FS)


const SET_TYPES: = [["", "Any type"], ["heavy", "Heavy"], ["light", "Light"], ["clothes", "Clothes"]]
const STONE_KINDS2: = [["", "Any stone"], ["attribute", "Attribute"], ["magic", "Magic"]]
const ELIXIRS2: = [["", "Any elixir"], ["adv_weapon", "Adv. elixir (Weapon)"], ["adv_set", "Adv. elixir (Set)"], ["adv_accessory", "Adv. elixir (Accessory)"], ["adv_shield", "Adv. elixir (Shield)"], ["elixir", "Elixir"]]
var meta: = {}
var mk_closed: = false



func meta_list(c: String, key: String, fallback: Array, sub: String, any: String) -> Array:
	var cats = meta.get("categories")
	var node = cats.get(c) if cats is Dictionary else null
	var v = node.get(key) if node is Dictionary else null
	if v == null and node is Array and key == "types":
		v = node
	if v is Dictionary:
		if sub != "" and v.has(sub):
			v = v[sub]
		elif sub == "" and (v.has("ch") or v.has("eu") or v.has("attribute") or v.has("magic")):
			var all: Array = []
			for kk in v:
				if v[kk] is Array:
					all.append_array(v[kk])
			v = all
	if not (v is Array) and not (v is Dictionary):
		return fallback
	var out: Array = [["", any]]
	var seen: = {}
	if v is Dictionary:
		for kk in v:
			out.append([str(kk), str(v[kk])])
		return out
	for e in v:
		var id: = ""
		var nm: = ""
		if e is Dictionary:
			id = str(e.get("id", ""))
			nm = str(e.get("name", id))
		elif e is Array and e.size() >= 2:
			id = str(e[0])
			nm = str(e[1])
		else:
			id = str(e)
			nm = id.capitalize()
			for fb in fallback:
				if fb is Array and fb.size() >= 2 and str(fb[0]) == id:
					nm = str(fb[1])
		if id != "" and not seen.has(id):
			seen[id] = true
			out.append([id, nm])
	return out if out.size() > 1 else fallback

func my_name() -> String:
	var m = main_node()
	if m != null and m.get("self_info") is Dictionary:
		return str(m.self_info.get("name", ""))
	return ""



func is_mine(r: Dictionary) -> bool:
	if bool(r.get("mine", false)):
		return true
	var id: = str(r.get("id", ""))
	if id == "":
		return false
	for m in mine:
		if m is Dictionary and str(m.get("id", "")) == id:
			return true
	return false











const P_MK_CAT_Y: = 32.0
const P_MK_CAT_H: = 34.0
const P_MK_SLOT_Y: = 72.0
const P_MK_SLOT: = 24.0
const P_MK_FROW_Y: = 106.0
const P_MK_BODY_Y: = 130.0
const P_MK_CYAN: = Color(0.19, 0.66, 0.84)
const P_MK_SLOT_FILL: = Color(0.055, 0.057, 0.063)
const P_MK_SLOT_LINE: = Color(1, 1, 1, 0.3)
const P_MK_YELLOW: = Color(1.0, 0.85, 0.33)
const P_MK_BLUE: = Color(0.44, 0.66, 1.0)
const P_MK_L1: = {"weapon": "blade08", "set": "heavy08_chest", "accessory": "necklace08", "stone": "magicstone_str_8", "elixir": "elixir_weapon", "other": "hp_potion_05"}
const P_MK_STONE_ICON: = {"attribute": "@alch_archemy_attrstone_hr", "magic": "magicstone_str_8"}
const P_MK_ELIXIR_ICON: = {"adv_weapon": "adv_elixir_weapon", "adv_set": "adv_elixir_armor", "adv_accessory": "adv_elixir_accessory", "adv_shield": "adv_elixir_shield", "elixir": "elixir_weapon"}
const P_MK_MAT_LABEL: = {"clothes": "Garment", "light": "Protector", "heavy": "Armor"}
var p_mk_deg: = 0
var p_mk_sel: = ""
var p_mk_dscroll: = 0.0
var p_mk_dmax: = 0.0
var p_mk_darea: = Rect2()
var p_mk_drag: = {}

func p_mk_left_w() -> float:
	return floorf((W - 24.0 - 8.0) * 0.58)

func p_mk_icon(id: String, r: Rect2, mod: = Color.WHITE) -> void :
	var t: Texture2D = null
	if id.begins_with("@"):
		t = Db.art("res://assets/icons/%s.png" % id.substr(1))
	else:
		t = Db.icon_tex(id, str(me.gender))
	if t != null:
		_ci.draw_texture_rect(plain_tex(t), _rc(r), false, mod)


func p_mk_rows() -> Array:
	if p_mk_deg <= 0 or p_mk_deg == 8:
		return rows
	return rows.filter( func(r): return r is Dictionary and int(r.get("degree", Db.def(str((r.get("item", {}) as Dictionary).get("itemId", ""))).get("degree", 0))) == p_mk_deg)

func p_mk_rows_in() -> void :
	if p_mk_sel != "" and _row(p_mk_sel, rows).is_empty():
		p_mk_sel = ""
	p_mk_dscroll = 0.0

func p_mk_frow() -> Dictionary:
	var y: = P_MK_FROW_Y
	var h: = BTN_H
	var x: = 12.0
	var out: = {}
	out["deg"] = Rect2(x, y, 92.0, h)
	x += 92.0 + 6.0
	if cat == "stone":
		out["dd:stat"] = Rect2(x, y, 96.0, h)
		x += 96.0 + 6.0
	var sb: = 56.0
	out["search"] = Rect2(W - 12.0 - sb, y, sb, h)
	out["dd:sort"] = Rect2(out["search"].position.x - 6.0 - 84.0, y, 84.0, h)
	out["name"] = Rect2(x, y, out["dd:sort"].position.x - 6.0 - x, h)
	return out

func p_mk_layout() -> void :
	place_edit(name_edit, p_mk_frow()["name"], 11.5)
	list_rect = Rect2(12, P_MK_BODY_Y, p_mk_left_w(), maxf(ROW_H, _foot_y() - 8.0 - P_MK_BODY_Y))
	var n: = p_mk_rows().size()
	content_h = n * (ROW_H + ROW_GAP) + (28.0 if pages > 1 else 0.0)


func p_mk_draw_top() -> void :
	p_mk_cats()
	p_mk_slots()
	p_mk_filters()
	p_mk_detail()

func p_mk_cats() -> void :
	var n: = CATS.size()
	var gap: = 4.0
	var w: = (W - 24.0 - gap * (n - 1)) / float(n)
	for i in n:
		var key: = str(CATS[i][0])
		var r: = Rect2(12.0 + i * (w + gap), P_MK_CAT_Y, w, P_MK_CAT_H)
		var on: = cat == key
		if not p153_tab(r, on, _down == "cat:" + key and not p_touch_dev()):
			box(r, 5.0, Color(1, 1, 1, 0.16) if on else Color(1, 1, 1, 0.03), Color(1, 1, 1, 0.75) if on else Color(1, 1, 1, 0.2))
		var d: = P_MK_CAT_H - 4.0
		var mr: = Rect2(r.position.x + 5.0, r.position.y + 2.0, d, d)
		var hd: = "res://assets/ui/market/cat_%s.png" % key
		if ResourceLoader.exists(hd):
			_ci.draw_texture_rect(plain_tex(load(hd)), _rc(mr), false)
		else:
			p_mk_icon(str(P_MK_L1[key]), mr.grow(-5.0))
		var tx: = mr.end.x + 4.0
		txt(Vector2(tx, UiTheme.baseline(r.position.y, r.size.y, 11.5)), fit(str(CATS[i][1]), 11.5, 700 if on else 400, r.end.x - tx - 4.0), 11.5, 
			UiTheme.TEXT if on else UiTheme.TEXT_DIM, 700 if on else 400)
		hit_add(r, "cat:" + key)

func p_mk_slot(r: Rect2, id: String, icon_id: String, label: String, on: bool, small: = false) -> void :
	box(r, 3.0, P_MK_SLOT_FILL, P_MK_CYAN if on else P_MK_SLOT_LINE, 1.6 if on else 0.8)
	if on:
		box(r.grow(1.6), 4.0, Color(0, 0, 0, 0), Color(P_MK_CYAN.r, P_MK_CYAN.g, P_MK_CYAN.b, 0.45), 1.2)
	if icon_id != "":
		p_mk_icon(icon_id, r.grow(-2.0), Color.WHITE if on else Color(0.8, 0.8, 0.8))
	else:
		txt(Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, 9.5)), "ALL", 9.5, UiTheme.TEXT if on else UiTheme.TEXT_DIM, 800, 
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if label != "":
		var fs: = 6.5 if small else 7.0
		var lw: = r.size.x + 6.0
		txt(Vector2(r.position.x - 3.0, r.end.y + 7.5), fit(p_mk_short(label), fs, 700 if on else 400, lw), fs, UiTheme.TEXT if on else UiTheme.TEXT_OFF, 
			700 if on else 400, HORIZONTAL_ALIGNMENT_CENTER, lw)
	hit_add(r, id)


static func p_mk_short(s: String) -> String:
	return s.replace("One-handed Sword", "1H Sword").replace("Two-handed Sword", "2H Sword").replace("One-handed", "1H").replace("Two-handed", "2H").replace("Two-hand Staff", "2H Staff").replace("Light Staff", "L. Staff").replace("Dark Staff", "D. Staff")


func p_mk_types() -> Array:
	var race: = str(f["race"])
	var eu: = race == "eu"
	var out: Array = []
	match cat:
		"weapon":
			for t in meta_list("weapon", "types", type_items(), race, "Any type").slice(1):
				out.append(["type", str(t[0]), str(t[1]), str(t[0]) + "08"])
		"set":
			var mat: = str(f["type"]) if str(f["type"]) != "" else "heavy"
			for t in meta_list("set", "parts", PARTS, "", "Any part").slice(1):
				out.append(["part", str(t[0]), str(t[1]), ("eu_" if eu else "") + mat + "08_" + str(t[0])])
		"accessory":
			for t in meta_list("accessory", "types", ACC, "", "Any type").slice(1):
				out.append(["type", str(t[0]), str(t[1]), ("eu_" if eu else "") + str(t[0]) + "08"])
		"stone":
			for t in meta_list("stone", "types", STONE_KINDS2, "", "Any stone").slice(1):
				out.append(["kind", str(t[0]), str(t[1]), str(P_MK_STONE_ICON.get(str(t[0]), "magicstone_str_8"))])
		"elixir":
			for t in meta_list("elixir", "types", ELIXIRS2, "", "Any elixir").slice(1):
				out.append(["type", str(t[0]), str(t[1]).replace("Adv. elixir ", "Adv "), str(P_MK_ELIXIR_ICON.get(str(t[0]), "elixir_weapon"))])
	return out

func p_mk_key() -> String:
	return {"set": "part", "stone": "kind"}.get(cat, "type")

func p_mk_slots() -> void :
	var x: = 12.0
	var gap: = 7.0
	var key: = p_mk_key()
	p_mk_slot(Rect2(x, P_MK_SLOT_Y, P_MK_SLOT, P_MK_SLOT), "ty:", "", "All", str(f.get(key, "")) == "")
	x += P_MK_SLOT + gap
	var rx: = W - 12.0
	if cat in ["weapon", "set", "accessory"]:
		for i in [1, 0]:
			var rc: String = ["ch", "eu"][i]
			rx -= P_MK_SLOT
			p_mk_race(Rect2(rx, P_MK_SLOT_Y, P_MK_SLOT, P_MK_SLOT), rc)
			rx -= 5.0
	if cat == "set":
		rx -= 6.0
		var mats: Array = meta_list("set", "types", SET_TYPES, str(f["race"]), "Any type").slice(1)
		for j in range(mats.size()):
			var mid: = str(mats[j][0])
			var s: = 22.0
			rx -= s
			p_mk_slot(Rect2(rx, P_MK_SLOT_Y + 2.0, s, s), "mat:" + mid, ("eu_" if str(f["race"]) == "eu" else "") + mid + "08_chest", 
				str(P_MK_MAT_LABEL.get(mid, mats[j][1])), str(f["type"]) == mid, true)
			rx -= 6.0
	for t in p_mk_types():
		if x + P_MK_SLOT > rx - 4.0:
			break
		p_mk_slot(Rect2(x, P_MK_SLOT_Y, P_MK_SLOT, P_MK_SLOT), "ty:" + str(t[1]), str(t[3]), str(t[2]), str(f.get(str(t[0]), "")) == str(t[1]))
		x += P_MK_SLOT + gap

func p_mk_race(r: Rect2, rc: String) -> void :
	var on: = str(f["race"]) == "" or str(f["race"]) == rc
	box(r, r.size.x * 0.5, P_MK_SLOT_FILL, P_MK_CYAN if on else P_MK_SLOT_LINE, 1.6 if on else 0.8)
	var hd: = "res://assets/ui/market/race_%s.png" % rc
	if ResourceLoader.exists(hd):
		_ci.draw_texture_rect(plain_tex(load(hd)), _rc(r.grow(-2.0)), false, Color.WHITE if on else Color(0.45, 0.45, 0.45))
	else:
		p_mk_icon("heavy08_head" if rc == "ch" else "eu_heavy08_head", r.grow(-4.0), Color.WHITE if on else Color(0.45, 0.45, 0.45))
	txt(Vector2(r.position.x - 6.0, r.end.y + 7.5), "China" if rc == "ch" else "Europe", 7.0, UiTheme.TEXT if on else UiTheme.TEXT_OFF, 700 if on else 400, 
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 12.0)
	hit_add(r, "race:" + rc)

func p_mk_filters() -> void :
	var fr: = p_mk_frow()
	var d: Rect2 = fr["deg"]
	box(d, 4.0, Color(0, 0, 0, 0.35), UiTheme.LINE_SOFT, 0.8)
	var mr: = Rect2(d.position.x + 3.0, d.position.y + 3.0, 16.0, 16.0)
	var pr: = Rect2(d.end.x - 19.0, d.position.y + 3.0, 16.0, 16.0)
	for b in [[mr, "–", "deg-"], [pr, "+", "deg+"]]:
		box(b[0], 3.0, Color(1, 1, 1, 0.06), UiTheme.LINE_SOFT, 0.6)
		txt(Vector2((b[0] as Rect2).position.x, UiTheme.baseline((b[0] as Rect2).position.y, 16.0, 11.0)), str(b[1]), 11.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, 16.0)
		hit_add(b[0], str(b[2]))
	txt(Vector2(mr.end.x, UiTheme.baseline(d.position.y, d.size.y, 12.0)), ("D%d" % p_mk_deg) if p_mk_deg > 0 else "Any D", 12.0, UiTheme.TEXT, 700, 
		HORIZONTAL_ALIGNMENT_CENTER, pr.position.x - mr.end.x)
	if fr.has("dd:stat"):
		_dd_button(fr["dd:stat"], "dd:stat", dd_label("stat"), dd == "stat")
	_dd_button(fr["dd:sort"], "dd:sort", dd_label("sort"), dd == "sort")
	button(fr["search"], "search", T.search, "primary", false, 12.0)

func p_mk_name_col(item: Dictionary) -> Color:
	if not Db.seal(str(item.get("itemId", ""))).is_empty():
		return P_MK_YELLOW
	if item.get("blues") is Array and not (item.blues as Array).is_empty():
		return P_MK_BLUE
	return UiTheme.TEXT

func p_mk_chips(item: Dictionary) -> Array:
	var out: Array = []
	var d: = Db.def(str(item.get("itemId", "")))
	if int(d.get("degree", 0)) > 0:
		out.append(["D%d" % int(d.degree), UiTheme.TEXT])
	var nb: = (item.blues as Array).size() if item.get("blues") is Array else 0
	if nb > 0:
		out.append(["%d blue" % nb, P_MK_BLUE])
	var adv: = Db.p_adv_active(item)
	if adv > 0:
		out.append(["Adv +%d" % adv, P_MK_YELLOW])
	return out

func p_mk_chip(pos: Vector2, s: String, col: Color) -> float:
	var w: = tw(s, 8.0, 700) + 8.0
	box(Rect2(pos, Vector2(w, 11.5)), 3.0, Color(0, 0, 0, 0.45), Color(1, 1, 1, 0.22), 0.6)
	txt(Vector2(pos.x + 4.0, pos.y + 9.0), s, 8.0, col, 700)
	return w

func p_mk_detail() -> void :
	var x0: = 12.0 + p_mk_left_w() + 8.0
	var pr: = Rect2(x0, P_MK_BODY_Y, W - 12.0 - x0, _foot_y() - 8.0 - P_MK_BODY_Y)
	box(pr, 5.0, Color(0, 0, 0, 0.22), Color(1, 1, 1, 0.1))
	p_mk_darea = Rect2()
	var r: = _row(p_mk_sel, rows) if p_mk_sel != "" else {}
	if r.is_empty() or not (r.get("item") is Dictionary):
		txt(Vector2(pr.position.x, pr.position.y + pr.size.y * 0.5), "Tap an item to see it here", 11.0, UiTheme.TEXT_OFF, 400, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x)
		return
	var item: Dictionary = r.item
	var ic: = Rect2(pr.position.x + 6.0, pr.position.y + 6.0, 30.0, 30.0)
	_item_slot(ic.position, ic.size.x, item)
	detail.me = me
	detail.context = {"mode": "market"}
	detail.v = detail._view({"c": "auction", "i": 0}, item)
	var lines: Array = detail.p404_lines()
	var tx: = ic.end.x + 8.0
	var tw_: = pr.end.x - 8.0 - tx
	var nm: = str(lines[0][0]) if not lines.is_empty() else item_name(item)
	txt(Vector2(tx, pr.position.y + 16.0), fit(nm, 11.0, 700, tw_), 11.0, p_mk_name_col(item), 700)
	var chip_x: = tx
	for ch in p_mk_chips(item):
		chip_x += p_mk_chip(Vector2(chip_x, pr.position.y + 22.0), str(ch[0]), ch[1]) + 4.0

	var by: = pr.end.y - 6.0 - 24.0
	var area: = Rect2(pr.position.x + 6.0, ic.end.y + 5.0, pr.size.x - 12.0, by - 5.0 - (ic.end.y + 5.0))
	p_mk_darea = area
	box(area, 3.0, Color(0, 0, 0, 0.35), Color(1, 1, 1, 0.08), 0.5)
	var lh: = 10.5
	var total: = 4.0
	for i in range(1, lines.size()):
		total += 4.0 if str(lines[i][0]) == "" else lh
	p_mk_dmax = maxf(0.0, total - area.size.y + 4.0)
	p_mk_dscroll = clampf(p_mk_dscroll, 0.0, p_mk_dmax)
	var y: = area.position.y + 11.0 - p_mk_dscroll
	for i in range(1, lines.size()):
		var ln: Array = lines[i]
		var s: = str(ln[0])
		if s == "":
			y += 4.0
			continue
		if y > area.position.y + 4.0 and y < area.end.y - 1.0:
			txt(Vector2(area.position.x + 5.0, y), fit(s, 9.0, 700 if bool(ln[2]) else 400, area.size.x - 22.0), 9.0, ln[1], 700 if bool(ln[2]) else 400)
		y += lh
	p_mk_scrollbar(Rect2(area.end.x - 9.0, area.position.y + 2.0, 7.0, area.size.y - 4.0), area.size.y)
	var brr: = Rect2(pr.position.x + 6.0, by, pr.size.x - 12.0, 24.0)
	var why: = buy_reason(r)
	if why != "":
		button(brr, "x:buy", fit(why, 11.0, 700, brr.size.x - 12.0), "", true, 11.0)
		return
	button(brr, "buy:" + p_mk_sel, "", "primary", false, 13.0)
	var ps: = km(float(r.get("price", 0)))
	var bw: = tw(T.buy, 13.0, 700) + 12.0 + 16.0 + tw(ps, 13.0, 700)
	var bx: = brr.position.x + (brr.size.x - bw) * 0.5
	var bl: = UiTheme.baseline(by, 24.0, 13.0)
	txt(Vector2(bx, bl), T.buy, 13.0, OSk.BTN_TEXT, 700)
	bx += tw(T.buy, 13.0, 700) + 12.0
	coin(Vector2(bx, by + 5.5), 13.0, str(r.get("currency", market)))
	txt(Vector2(bx + 16.0, bl), ps, 13.0, OSk.BTN_TEXT, 700)


func p_mk_scrollbar(r: Rect2, view_h: float) -> void :
	if p_mk_dmax <= 0.5:
		return
	var tr: Texture2D = OSk.tex("common/com_scroll_bar")
	var th: Texture2D = OSk.tex("common/com_scroll_button")
	if tr != null:
		_ci.draw_texture_rect(tr, _rc(r), false)
	else:
		box(r, 2.0, Color(0.1, 0.09, 0.05))
	var h: = maxf(14.0, r.size.y * view_h / (view_h + p_mk_dmax))
	var ty: = r.position.y + (r.size.y - h) * (p_mk_dscroll / p_mk_dmax)
	var tbr: = Rect2(r.position.x - 0.5, ty, r.size.x + 1.0, h)
	if th == null or not OSk.nine(_ci, _rc(tbr), th, Rect2(5, 5, 5, 5), k * 0.5):
		box(tbr, 2.0, Color(0.6, 0.55, 0.4))


func p_mk_scroll_input(ev: InputEvent) -> bool:
	if view != "browse" or p_mk_darea.size.y <= 0.0 or p_mk_dmax <= 0.0:
		p_mk_drag = {}
		return false
	var ar: = _rc(p_mk_darea)
	if ev is InputEventMouseButton and ev.pressed and ar.has_point(ev.position) and \
	(ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		p_mk_dscroll = clampf(p_mk_dscroll + (-21.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 21.0), 0.0, p_mk_dmax)
		accept_event()
		queue_redraw()
		return true
	if ev is InputEventScreenTouch:
		if ev.pressed and ar.has_point(ev.position):
			p_mk_drag = {"at": ev.position, "s0": p_mk_dscroll, "moved": false}
			accept_event()
			return true
		if not ev.pressed and not p_mk_drag.is_empty():
			p_mk_drag = {}
			accept_event()
			return true
	if ev is InputEventScreenDrag and not p_mk_drag.is_empty():
		var dy: float = (ev.position.y - (p_mk_drag.at as Vector2).y) / k
		if absf(dy) > 3.0:
			p_mk_drag.moved = true
		p_mk_dscroll = clampf(float(p_mk_drag.s0) - dy, 0.0, p_mk_dmax)
		accept_event()
		queue_redraw()
		return true
	return false


func p_mk_browse() -> void :
	if mk_closed:
		_empty("The market is closed right now.")
		return
	var shown: = p_mk_rows()
	if shown.is_empty():
		if not loaded:
			_empty(T.loading)
			return
		var c: = list_rect.position + list_rect.size * 0.5
		p_mk_icon(str(P_MK_L1.get(cat, "blade08")), Rect2(c.x - 18.0, c.y - 34.0, 36.0, 36.0), Color(1, 1, 1, 0.16))
		txt(Vector2(list_rect.position.x, c.y + 16.0), "No items found", 12.0, UiTheme.TEXT_DIM, 700, HORIZONTAL_ALIGNMENT_CENTER, list_rect.size.x)
		txt(Vector2(list_rect.position.x, c.y + 29.0), "Try another type or a lower degree", 10.0, UiTheme.TEXT_OFF, 400, HORIZONTAL_ALIGNMENT_CENTER, list_rect.size.x)
		return
	var now: = now_srv()
	for i in shown.size():
		if not _vis(i) or not (shown[i] is Dictionary):
			continue
		var r: Dictionary = shown[i]
		var id: = str(r.get("id", ""))
		var item: Dictionary = r.get("item", {}) if r.get("item") is Dictionary else {}
		var y: = list_rect.position.y + i * (ROW_H + ROW_GAP)
		var rr: = Rect2(list_rect.position.x + 2.0, y + 2.0, list_rect.size.x - 12.0, ROW_H - 2.0)
		if id == p_mk_sel:
			box(rr, 4.0, Color(P_MK_CYAN.r, P_MK_CYAN.g, P_MK_CYAN.b, 0.28), P_MK_CYAN, 1.0)
		else:
			box(rr, 4.0, Color(1, 1, 1, 0.045) if i % 2 == 0 else Color(1, 1, 1, 0.025), Color(1, 1, 1, 0.12))
		hit_add(rr, "row:" + id)
		_item_slot(Vector2(rr.position.x + 3.0, rr.position.y + 1.0), 26.0, item)
		var px: = rr.end.x - 8.0
		_price(px, rr.position.y + 12.5, float(r.get("price", 0)), str(r.get("currency", market)), 12.0)
		var lt: = left_text(float(r.get("expiresAt", 0)) - now) if r.get("expiresAt") != null else ""
		txt(Vector2(px - 80.0, rr.position.y + 24.0), lt, 9.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_RIGHT, 80.0)
		var ix: = rr.position.x + 36.0
		var iw: = px - 90.0 - ix
		var plus: = int(item.get("plus", 0)) + Db.p_adv_active(item)
		var nm: String = item_name(item)
		if plus > 0 and not nm.contains("(+"):
			nm += " (+%d)" % plus
		txt(Vector2(ix, rr.position.y + 12.0), fit(nm, 11.5, 700, iw), 11.5, p_mk_name_col(item), 700)
		var cx: = ix
		var chips: = p_mk_chips(item)
		if is_mine(r):
			chips.append([T.your_listing, UiTheme.TEXT_DIM])
		for ch in chips:
			cx += p_mk_chip(Vector2(cx, rr.position.y + 15.0), str(ch[0]), ch[1]) + 4.0
	if pages > 1:
		var py: = list_rect.position.y + shown.size() * (ROW_H + ROW_GAP) + 4.0
		var pcx: = list_rect.position.x + list_rect.size.x * 0.5
		button(Rect2(pcx - 90.0, py, 52, 20), "prev", "‹ Prev", "", page <= 0, 10.5)
		txt(Vector2(pcx - 30.0, UiTheme.baseline(py, 20, 11.0)), "%d / %d" % [page + 1, pages], 11.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, 60.0)
		button(Rect2(pcx + 38.0, py, 52, 20), "next", "Next ›", "", page >= pages - 1, 10.5)


func p_mk_badge() -> void :
	var n: = _box_ready().size()
	if n <= 0:
		return
	var bal_w: = 170.0
	var w: = (W - 24.0 - bal_w - 8.0 - 4.0 * 3.0) / 4.0
	var bx: = 12.0 + 2.0 * (w + 4.0) + w - 4.0
	var by: = _foot_y() + 1.0
	box(Rect2(bx - 7.0, by - 7.0, 14.0, 14.0), 7.0, Color(0.78, 0.12, 0.1), Color(1, 1, 1, 0.7), 0.8)
	txt(Vector2(bx - 7.0, by + 3.5), str(n), 9.0, Color.WHITE, 800, HORIZONTAL_ALIGNMENT_CENTER, 14.0)


func p_mk_tap(id: String) -> bool:
	if view != "browse" and not id.begins_with("v:"):
		return false
	if id.begins_with("ty:"):
		var key: = p_mk_key()
		var val: = id.substr(3)
		f[key] = "" if str(f.get(key, "")) == val else val
		if cat == "stone":
			f["stat"] = ""
		p_mk_requery()
		return true
	if id.begins_with("race:"):
		var rc: = id.substr(5)
		f["race"] = "" if str(f["race"]) == rc else rc
		if cat == "weapon":
			f["type"] = ""
		p_mk_requery()
		return true
	if id.begins_with("mat:"):
		var m: = id.substr(4)
		f["type"] = "" if str(f["type"]) == m else m
		p_mk_requery()
		return true
	if id == "deg-" or id == "deg+":
		p_mk_deg = clampi(p_mk_deg + (-1 if id == "deg-" else 1), 0, 8)
		var want8: = p_mk_deg == 8
		if bool(f["d8"]) != want8:
			f["d8"] = want8
			p_mk_requery()
		else:
			_relayout()
			redraw()
		return true
	if id.begins_with("row:"):
		p_mk_sel = id.substr(4)
		p_mk_dscroll = 0.0
		redraw()
		return true
	if id.begins_with("buy:"):
		ask_buy(id.substr(4))
		return true
	if id == "x:buy":
		var r: = _row(p_mk_sel, rows)
		if not r.is_empty() and buy_reason(r) != "":
			_toast(buy_reason(r))
		return true
	if id.begins_with("cat:"):
		set_cat(id.substr(4))
		p_mk_sel = ""
		return true
	if id.begins_with("dd:"):
		var key2: = id.substr(3)
		if dd == key2:
			dd = ""
		else:
			dd = key2
			dd_scroll = 0.0
			dd_anchor = p_mk_frow().get(id, Rect2())
			release_edits()
		redraw()
		return true
	return false

func p_mk_requery() -> void :
	page = 0
	scroll = 0.0
	p_mk_sel = ""
	query()
	_relayout()
	redraw()






const P_MK_ACTIONS: = ["market.buy", "market.cancel", "market.claim", "market.sell"]
var p_mk_pending: = {}

func _send(t: String, d: Dictionary) -> void :
	if t in P_MK_ACTIONS:
		p_mk_pending = {"t": t, "d": d.duplicate(true), "at": Time.get_ticks_msec(), "resent": false}
	super._send(t, d)

func p_mk_answer(t: String, d: Dictionary) -> void :
	if p_mk_pending.is_empty():
		return
	if t == "market.result" and ("market." + str(d.get("op", ""))) == str(p_mk_pending.t):
		p_mk_pending = {}
	elif t == "err" and str(d.get("key", "")).begins_with("err.market."):
		p_mk_pending = {}

func p_mk_retry_tick() -> void :
	if p_mk_pending.is_empty() or Time.get_ticks_msec() - int(p_mk_pending.at) < 5000:
		return
	var net = get_node_or_null("/root/Net")
	if net == null or not bool(net.get("connected")):
		return
	if bool(p_mk_pending.resent):
		p_mk_pending = {}
		_toast("No answer from the market - please try again.")
		return
	var t: = str(p_mk_pending.t)
	var dd: Dictionary = p_mk_pending.d
	p_mk_pending.resent = true
	p_mk_pending.at = Time.get_ticks_msec()
	super._send(t, dd)
	print("JOBSRO market resend %s %s" % [t, JSON.stringify(dd)])


func p_mk_pending_text(r: Dictionary, now: float) -> String:
	if not bool(r.get("pending", false)):
		return ""
	var mins: = -1
	if r.get("visibleAt") != null and float(r.visibleAt) > 0.0:
		mins = int(ceil(maxf(0.0, float(r.visibleAt) - now) / 60000.0))
	elif r.get("visibleInMin") != null:
		mins = int(r.visibleInMin)
	if mins > 0:
		return "Pending, visible in %d min" % mins
	return str(r.get("note", "Pending")) if r.get("note") != null else "Pending"
