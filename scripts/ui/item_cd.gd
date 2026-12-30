extends RefCounted












static var ready: = {}
static var dur: = {}
static var srv_at: = {}

static func _snow() -> float:
	var net = Engine.get_main_loop().root.get_node_or_null("/root/Net") if Engine.get_main_loop() != null else null
	return float(net.server_now()) if net != null else float(Time.get_ticks_msec())

static func group_of(item_id) -> String:
	if item_id == null or str(item_id) == "":
		return ""
	if str(item_id) in P_KITS:
		return P_KIT_GROUP
	var d: Dictionary = load("res://scripts/ui/item_db.gd").def(str(item_id))
	if str(d.get("type", "")) != "consumable":
		return ""
	return str(d.get("cooldownGroup", ""))

static func left(group: String) -> float:
	if group == "":
		return 0.0
	return maxf(0.0, float(ready.get(group, 0.0)) - _snow())


static func state_of(item_id) -> Array:
	var g: = group_of(item_id)
	var l: = left(g)
	if l <= 0.0:
		return [0.0, 0.0]
	var full: = maxf(float(dur.get(g, 0.0)), l)
	return [l, clampf(l / full, 0.0, 1.0)]

static func any_active() -> bool:
	var t: = _snow()
	for g in ready:
		if float(ready[g]) > t:
			return true
	return false


static func set_server(group: String, ready_at: float, duration: float) -> void :
	if group == "":
		return
	ready[group] = ready_at
	if duration > 0.0:
		dur[group] = duration
	srv_at[group] = float(Time.get_ticks_msec())
	wake()


static func wake() -> void :
	var ui = UiRoot.instance
	if ui != null and ui.get("inventory") != null and is_instance_valid(ui.inventory) and ui.inventory.visible:
		ui.inventory.set_process(true)

static func server_fresh(group: String) -> bool:
	return float(Time.get_ticks_msec()) - float(srv_at.get(group, -1000000000000.0)) < 1500.0


static func sig() -> String:
	if not any_active():
		return ""
	return str(int(_snow() / 33.0))


static func draw(ci: CanvasItem, rect: Rect2, st: Array, font: Font, font_px: float, round: = false) -> void :
	if st.is_empty() or float(st[0]) <= 0.0:
		return
	var c: = rect.get_center()
	var f: = float(st[1])
	var R: = rect.size.length()
	var dim: = Color(0, 0, 0, 0.28)
	if round:
		ci.draw_circle(c, rect.size.x * 0.5, dim)
	else:
		ci.draw_rect(rect, dim)

	var a0: = - PI * 0.5 + (1.0 - f) * TAU
	var a1: = - PI * 0.5 + TAU
	var n: = maxi(3, int(ceil(48.0 * f)))
	var pts: = PackedVector2Array([c])
	for i in n + 1:
		var a: = lerpf(a0, a1, float(i) / float(n))
		pts.append(c + Vector2(cos(a), sin(a)) * R)
	var clip: PackedVector2Array
	if round:
		clip = PackedVector2Array()
		for i in 40:
			clip.append(c + Vector2(cos(TAU * i / 40.0), sin(TAU * i / 40.0)) * rect.size.x * 0.5)
	else:
		clip = PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	for poly in Geometry2D.intersect_polygons(pts, clip):
		if poly.size() >= 3:
			ci.draw_colored_polygon(poly, Color(0, 0, 0, 0.55))
	if font != null:
		var s: = str(maxi(0, int(ceil(float(st[0]) / 1000.0)) - 1))
		var fs: = maxi(8, int(font_px))
		var w: = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p: = c + Vector2( - w * 0.5, fs * 0.36)
		ci.draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(fs * 0.22)), Color(0, 0, 0, 0.9))
		ci.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


const P_KITS: = ["cos_hp_potion_01", "cos_hp_potion_02", "cos_hp_potion_03"]
const P_KIT_GROUP: = "trade_kit"
