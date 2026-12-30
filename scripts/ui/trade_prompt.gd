extends "res://scripts/ui/guild_prompt.gd"










const OSkin: = preload("res://scripts/ui/orig_skin.gd")

func _init() -> void :
	super._init()
	prompt_order = 2

func wanted() -> bool:
	return gw != null and _in_world() and gw.incoming is Dictionary

func tick_secs() -> float:
	return 0.5

func expired(_now: float) -> bool:
	if rq_on and gw != null and gw.incoming is Dictionary:
		return _rqb().expired()
	return p174_expired()

func signature(_now: float) -> String:
	return "t" + str(gw.incoming.get("fromName", "")) + "|%d" % p174_left() if gw.incoming is Dictionary else ""

func draw_toast(y: float) -> float:
	if rq_on:
		var inc0: Dictionary = gw.incoming
		_rqb().touch(str(inc0.get("fromId", "")) + "|" + str(inc0.get("fromName", "")))


		return rq_draw({"title": "Confirmation window", "lines": ["[%s] sent you an exchange request." % str(inc0.get("fromName", "")), 
			"Applied for the exchange. Will you accept it?"], "yes": "Accept", "no": "Refuse"}, y)
	var inc: Dictionary = gw.incoming
	var w: = minf(P174_W, _css.x - 16.0)
	var bold: = str(inc.get("fromName", ""))
	var lines: = bold_lines(bold, "wants to trade", 12.0, w - 24.0)
	var h2: = 14.0 + 16.0 + lines.size() * 17.0 + 10.0 + 32.0 + 14.0
	var r2: = Rect2(minf(P174_X, maxf(4.0, _css.x - w - 4.0)), y, w, h2)
	OSkin.frame9(_ci, _rc(r2), "frame/msgbox_window_", k, "common/com_bg_tile_b")
	_panels.append(_rc(r2))
	hit_add(r2, "toast")
	txt(Vector2(r2.position.x, y + 14.0 + 11.0 * 0.8), "Exchange Request", 11.0, OSkin.TITLE_TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, r2.size.x)
	draw_bold_lines(lines, bold, r2.get_center().x, y + 14.0 + 16.0 + 12.0, 12.0)
	actions_row(r2, r2.end.y - 14.0 - 32.0, "yes", "Accept", "no", "Decline")
	return r2.end.y


func button(r: Rect2, id: String, label: String, variant: = "", disabled: = false, fs: = 12.0) -> void :
	var down: = _down == id and not disabled
	OSkin.button(_ci, _rc(r), fit(label, fs, 700, r.size.x - 8.0), "disable" if disabled else ("press" if down else ""), fs * k)
	hit_add(r, ("x:" + id) if disabled else id)

func _on_tap(id: String) -> void :
	match id:
		"yes", "rq_yes": gw.respond_incoming(true)
		"no", "rq_no": gw.respond_incoming(false)


const P174_SECS: = 30.0
var _p174_key: = ""
var _p174_t0: = 0.0

func p174_expired() -> bool:
	return gw != null and gw.incoming is Dictionary and p174_left() <= 0

func p174_left() -> int:
	if gw == null or not (gw.incoming is Dictionary):
		_p174_key = ""
		return 0
	var key: = str(gw.incoming.get("fromId", "")) + str(gw.incoming.get("fromName", ""))
	if key != _p174_key:
		_p174_key = key
		_p174_t0 = Time.get_ticks_msec()
	return maxi(0, int(ceil(P174_SECS - (Time.get_ticks_msec() - _p174_t0) / 1000.0)))

func on_expire() -> void :
	if gw != null and gw.incoming is Dictionary:
		gw.incoming = null
		if gw.has_method("_state_changed"):
			gw._state_changed()

func rq_kind() -> String:
	return "exchange"
