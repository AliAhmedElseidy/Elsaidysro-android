extends RefCounted










const SIGN: = "res://assets/map/ui/mm_sign_unique.png"
const SIGN_K: = 2.0
const NAME_CSS: = 6.5
const NAME_MIN_CSS: = 6.0
const PINK: = Color8(255, 150, 220)
const GREY: = Color8(175, 175, 180)

static var status: = {}
static var offset: = 0.0
static var marks: Array = []
static var holders: = {}
static var _sign: Texture2D = null

static func take(t: String, d) -> void :
	if t == "zone.init" and not holders.is_empty():
		Net.send("unique.status.open", {})
		return
	if t != "unique.status" or not (d is Dictionary):
		return
	status = d
	if d.get("serverNow") != null:
		offset = float(d.serverNow) - Time.get_unix_time_from_system() * 1000.0
	_rebuild()

static func hold(who: String, on: bool) -> void :
	var was: = not holders.is_empty()
	if on:
		holders[who] = true
	else:
		holders.erase(who)
	var now: = not holders.is_empty()
	if now != was:
		Net.send("unique.status.open" if now else "unique.status.close", {})

static func _rebuild() -> void :
	var by: = {}
	for u in (status.get("uniques", []) if status.get("uniques") is Array else []):
		if not (u is Dictionary):
			continue
		var base: = str(u.get("baseId")) if u.get("baseId") != null else str(u.get("monsterId", u.get("name", "")))
		var m: Dictionary = by.get(base, {})
		if m.is_empty():
			m = {"name": "", "alive": false, "next_at": 0.0, "camps": []}
			by[base] = m
		if u.get("baseId") == null or str(m.name) == "":
			m.name = str(u.get("name", ""))
		var alive: = bool(u.get("alive", false))
		m.alive = bool(m.alive) or alive
		if not alive and u.get("nextSpawnAt") != null:
			var at: = float(u.nextSpawnAt)
			m.next_at = at if float(m.next_at) <= 0.0 else minf(float(m.next_at), at)
		for c in (u.get("camps", []) if u.get("camps") is Array else []):
			if c is Dictionary and c.get("x") != null and c.get("z") != null:
				var cz: = [str(c.get("zoneId", u.get("zoneId", ""))), float(c.x), float(c.z)]
				if not (m.camps as Array).has(cz):
					(m.camps as Array).append(cz)
	marks = by.values().filter( func(m): return not (m.camps as Array).is_empty())



static func draw(ci: CanvasItem, mr: Rect2, to_px: Callable, zc: float, k: float) -> void :
	if marks.is_empty():
		return
	if _sign == null:
		_sign = _load_sign()
	var now: = Time.get_unix_time_from_system() * 1000.0 + offset
	var s: = 12.0 * zc * SIGN_K * k
	var fs_css: = NAME_CSS * zc
	var show_names: = fs_css >= NAME_MIN_CSS
	for m in marks:
		var alive: = bool(m.alive)
		for c in m.camps:
			var p = to_px.call(str(c[0]), float(c[1]), float(c[2]))
			if p == null or not mr.has_point(p):
				continue
			var r: = Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s))
			if _sign != null:
				ci.draw_texture_rect(_sign, r, false, Color.WHITE if alive else Color(0.35, 0.35, 0.38, 0.75))
			else:
				ci.draw_circle(p, s * 0.4, PINK if alive else GREY)
			if not show_names:
				continue
			var t: = str(m.name)
			if not alive and float(m.next_at) > now:
				var left: = int((float(m.next_at) - now) / 1000.0)
				t += "  %d:%02d" % [left / 60, left % 60] if left < 3600 else "  %d:%02d:%02d" % [left / 3600, (left % 3600) / 60, left % 60]
			var fs: = fs_css * k
			var tw: = _tw(t, fs)
			var at: = Vector2(p.x - tw * 0.5, r.end.y + fs * 0.95)
			UiTheme.text(ci, at + Vector2(k * 0.6, k * 0.6), t, fs, Color(0, 0, 0, 0.8), 700)
			UiTheme.text(ci, at, t, fs, PINK if alive else GREY, 700)


static func _load_sign() -> Texture2D:
	var bytes: = FileAccess.get_file_as_bytes(SIGN)
	if bytes.size() == 0:
		return null
	var img: = Image.new()
	if img.load_png_from_buffer(bytes) != OK:
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static var _tw_cache: = {}
static func _tw(t: String, fs: float) -> float:
	var key: = "%s|%d" % [t, int(round(fs))]
	if not _tw_cache.has(key):
		if _tw_cache.size() > 512:
			_tw_cache.clear()
		_tw_cache[key] = UiTheme.text_w(t, fs, 700)
	return float(_tw_cache[key])
