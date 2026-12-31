extends "res://scripts/ui/beta_dialog.gd"

var nonce: = ""
var kind: = "return"
var preset_id: = ""
var effects: Array = []
var _tick_timer: Timer = null
var _opened_ms: = 0

func _ready() -> void :
	super._ready()
	_tick_timer = Timer.new()
	_tick_timer.wait_time = 1.0
	_tick_timer.timeout.connect(_on_tick)
	add_child(_tick_timer)

func setup(arg) -> void :
	var d: Dictionary = arg if arg is Dictionary else {}
	nonce = str(d.get("nonce", ""))
	kind = str(d.get("kind", "return"))
	preset_id = str(d.get("presetId", ""))
	effects = d.get("effects", []) if d.get("effects") is Array else []
	_opened_ms = Time.get_ticks_msec()
	title = "Confirm Return" if kind == "return" else "Confirm Teleport"
	win_w = 400.0
	list_h = 0.0
	buttons = [["confirm", "Confirm Return" if kind == "return" else "Confirm Teleport", nonce != ""], ["cancel", "Cancel", true]]
	_refresh_body()
	if _tick_timer != null:
		_tick_timer.start()

func _on_tick() -> void :
	if not visible:
		if _tick_timer != null:
			_tick_timer.stop()
		return
	_refresh_body()
	queue_redraw()

static func _fmt_ms(ms: float) -> String:
	if ms <= 0.0:
		return "Active"
	var s: = int(ceil(ms / 1000.0))
	if s < 60:
		return "%ds" % s
	return "%dm %02ds" % [s / 60, s % 60]

func _refresh_body() -> void :
	var elapsed: = float(Time.get_ticks_msec() - _opened_ms)
	var lines: Array = []
	for e in effects:
		if not (e is Dictionary):
			continue
		var nm: = str(e.get("name", e.get("id", "Effect")))
		var raw_rem: = float(e.get("remainingMs", 0.0))
		var left: = maxf(0.0, raw_rem - elapsed) if raw_rem > 0.0 else 0.0
		var rem_s: = "Expired" if (raw_rem > 0.0 and left <= 0.0) else _fmt_ms(left)
		lines.append("• %s (%s) — will be cancelled" % [nm, rem_s])
	if lines.is_empty():
		body = "Proceed with return?"
	else:
		body = "The following active effects will be cancelled:\n" + "\n".join(lines)

func close() -> void :
	if _tick_timer != null:
		_tick_timer.stop()
	super.close()

func on_button(id: String) -> void :
	if id == "confirm" and nonce != "":
		if kind == "teleport" and preset_id != "":
			send("taction.teleport", {"presetId": preset_id, "confirmNonce": nonce})
		else:
			send("return.start", {"confirmNonce": nonce})
	else:
		send("return.cancel", {})
	nonce = ""
	close()
