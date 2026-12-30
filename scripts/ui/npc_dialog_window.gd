extends Control






signal closed

const Talk: = preload("res://scripts/ui/npc_talk.gd")
const W: = 330.0

var root = null
var k: = 2.0
var npc_id: = ""
var kind: = ""
var _choices: Array = []
var _hits: Array = []
var _down: = ""
var _rect: = Rect2()

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

func open(arg = null) -> void :
	var a: Dictionary = arg if arg is Dictionary else {}
	npc_id = str(a.get("npcId", ""))
	kind = str(a.get("kind", ""))
	_choices = [["Buy and Sell", "shop"]]
	if kind == "smith":
		_choices.append(["Blue Avatar", "bless"])
	if kind == "jobshop":
		_choices = [["Buy", "shop"]]
		p191_name = str(a.get("name", ""))
	_choices.append(["Close", "close"])
	_down = ""
	visible = true
	queue_redraw()

func close() -> void :
	if not visible:
		return
	visible = false
	closed.emit()

func covers(_pos: Vector2) -> bool:
	return visible

func hides_hud() -> Array:
	return ["chat"]

func _npc() -> Dictionary:
	return load("res://scripts/ui/shop_npc.gd").npc(npc_id)

func _greeting() -> String:
	var n: = _npc()
	if str(n.get("greeting", "")).strip_edges() != "":
		return str(n.greeting).strip_edges()
	if kind == "smith":
		return "Welcome. I sell weapons and armour and repair your gear. I can also add magic options to your avatar."
	if kind == "jobshop":
		if npc_id.begins_with("npc_beta_"):
			return "Welcome. Everything here is for the beta test."
		return "Welcome. I sell alchemy goods and scrolls."
	return "Welcome. How can I help you?"

func _draw() -> void :
	if not visible:
		return
	k = UiTheme.k(get_viewport())
	var vs: = get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.25))
	var h: = Talk.height_css(_greeting(), _choices.size(), W)
	_rect = Rect2((vs.x - W * k) * 0.5, (vs.y - h * k) * 0.5, W * k, h * k)
	_hits = Talk.draw(self, _rect, k, str(_npc().get("name", p191_name)) if str(_npc().get("name", "")) != "" else p191_name, _greeting(), _choices, _down)

func _hit(p: Vector2) -> String:
	for h in _hits:
		if (h[0] as Rect2).has_point(p):
			return str(h[1])
	return "" if _rect.has_point(p) else "outside"

func _has_point(_pt: Vector2) -> bool:
	return visible

func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventMouse:
		accept_event()
		return
	if not (ev is InputEventScreenTouch):
		return
	accept_event()
	if ev.pressed:
		_down = _hit(ev.position)
		queue_redraw()
		return
	var h: = _hit(ev.position)
	var was: = _down
	_down = ""
	queue_redraw()
	if h == was:
		_choose(h)

func _choose(id: String) -> void :
	match id:
		"outside", "close":
			close()
		"shop":
			close()
			if root != null:
				root.open_window("shop", {"npcId": npc_id})
		"bless":
			close()
			if root != null:
				root.open_window("avatar_bless", {"npcId": npc_id})

func _unhandled_key_input(ev: InputEvent) -> void :
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()

var p191_name: = ""
