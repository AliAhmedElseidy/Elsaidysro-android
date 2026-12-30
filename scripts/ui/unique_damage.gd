extends Control








const W_CSS: = 128.0
const ROW: = 11.0
const PAD: = 4.0
const GAP: = 6.0
const FINAL_MS: = 3500.0
const STALE_MS: = 15000.0

var k: = 2.0
var top: Control = null
var _d: = {}
var _id: = -1
var _hide_at: = 0.0
var _last_at: = 0.0
var self_name: = ""

func _ready() -> void :
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process(false)

func on_frame(d: Dictionary) -> void :
	var now: = float(Time.get_ticks_msec())
	var id: = int(d.get("id", -1))
	if bool(d.get("reset", false)):
		if id == _id or _id < 0:
			_close()
		return
	if id != _id:
		_id = id
	_d = d
	_last_at = now
	_hide_at = now + FINAL_MS if bool(d.get("final", false)) else 0.0
	visible = true
	set_process(true)
	_place()
	queue_redraw()

func _close() -> void :
	_d = {}
	_id = -1
	visible = false
	set_process(false)

func _process(_dt: float) -> void :
	var now: = float(Time.get_ticks_msec())
	if (_hide_at > 0.0 and now >= _hide_at) or now - _last_at >= STALE_MS:
		_close()

func _place() -> void :
	if top == null or not top.has_method("minimap_rect"):
		return
	k = float(top.get("k")) if top.get("k") != null else k
	var mr: Rect2 = top.minimap_rect()
	var h: = (PAD * 2.0 + ROW * 5.0) * k
	size = Vector2(W_CSS * k, h)
	position = Vector2(mr.position.x - GAP * k - size.x, mr.position.y + 2.0 * k)

static func fmt(n: int) -> String:
	if n >= 1000000:
		return ("%.1fM" % (n / 1000000.0)).replace(".0M", "M")
	if n >= 10000:
		return "%dK" % int(round(n / 1000.0))
	if n >= 1000:
		return ("%.1fK" % (n / 1000.0)).replace(".0K", "K")
	return str(n)

func _draw() -> void :
	if _d.is_empty() or P201_MERGED:
		return
	_place()
	UiTheme.rrect(self, Rect2(Vector2.ZERO, size), 5.0 * k, Color(0.03, 0.035, 0.045, 0.45))
	var x: = PAD * k
	var w: = size.x - PAD * 2.0 * k
	var fs: = 8.5 * k
	var y: = PAD * k
	UiTheme.text(self, Vector2(x, UiTheme.baseline(y, ROW * k, fs)), "DAMAGE", fs, Color(1, 1, 1, 0.85), 700, HORIZONTAL_ALIGNMENT_LEFT, w)
	var rows: Array = []
	var top3: Array = _d.get("top", []) if _d.get("top") is Array else []
	for i in 3:
		rows.append(top3[i] if i < top3.size() and top3[i] is Dictionary else null)
	for i in 3:
		y += ROW * k
		var r = rows[i]
		if r == null:
			continue
		_row(y, w, x, int(r.get("rank", i + 1)), str(r.get("name", "")), int(r.get("dmg", 0)), false)
	y += ROW * k
	var me = _d.get("me")
	if me is Dictionary and p27_in_top(top3, me):
		return
	if me is Dictionary:
		_row(y, w, x, int(me.get("rank", 0)), self_name if self_name != "" else "You", int(me.get("dmg", 0)), true)

func _row(y: float, w: float, x: float, rank: int, nm: String, dmg: int, mine: bool) -> void :
	var fs: = 8.5 * k
	var col: = Color(1, 1, 1, 1.0 if mine else 0.92)
	var by: = UiTheme.baseline(y, ROW * k, fs)
	var rank_w: = 14.0 * k
	var dmg_w: = 34.0 * k
	UiTheme.text(self, Vector2(x, by), str(rank) if rank > 0 else "-", fs, col, 700 if mine else 400, HORIZONTAL_ALIGNMENT_LEFT, rank_w)
	var name_w: = w - rank_w - dmg_w - 2.0 * k
	UiTheme.text(self, Vector2(x + rank_w, by), _cut(nm, fs, name_w), fs, col, 700 if mine else 400, HORIZONTAL_ALIGNMENT_LEFT, name_w)
	UiTheme.text(self, Vector2(x + w - dmg_w, by), fmt(dmg), fs, col, 700 if mine else 400, HORIZONTAL_ALIGNMENT_RIGHT, dmg_w)

static func _cut(s: String, fs: float, w: float) -> String:
	if UiTheme.text_w(s, fs) <= w:
		return s
	var t: = s
	while t.length() > 1 and UiTheme.text_w(t + "…", fs) > w:
		t = t.left(t.length() - 1)
	return t + "…"


func p27_in_top(top3: Array, me: Dictionary) -> bool:
	var rk: = int(me.get("rank", 0))
	for i in mini(3, top3.size()):
		var r = top3[i]
		if not (r is Dictionary):
			continue
		if (rk > 0 and int(r.get("rank", i + 1)) == rk) or (self_name != "" and str(r.get("name", "")) == self_name):
			return true
	return false



const P201_MERGED: = true

func p201_data() -> Dictionary:
	return _d if visible else {}
