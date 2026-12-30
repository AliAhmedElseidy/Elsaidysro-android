extends Node2D














const COLORS: = {"unique": Color("#e85a5a"), "giant": Color("#e8973a"), "champion": Color("#ececef"), 
	"npc": Color("#ffffff"), "pet": Color("#8ec7e8"), "monster": Color("#c9cacf"), "player": Color("#ffffff")}
const PC_NAME_PX: = 13.0
const LOGO: = "res://assets/ui/hud/name_mark.png"


const BOARD_BG: = Color("#2a2018e0")
const BOARD_BORDER: = Color("#8a6d3b")
const BOARD_TEXT: = Color("#ffd766")
const TIER: = {"bronze": Color("#d9a066"), "silver": Color("#dfe7ef"), "gold": Color("#ffd766")}


static var TEAM: = {}
const TEAM_COLORS: = {"red": Color("#ff6a5c"), "blue": Color("#6aa8ff")}

var main: Node
var font: SystemFont
var _fv: FontVariation
var _fv_sp: = -1
var _wcache: = {}
var _k: = 1.0
var _logo: Texture2D = null
var _bold: SystemFont = null

func _ready() -> void :
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Arial", "Roboto", "sans-serif"])
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_bold = SystemFont.new()
	_bold.font_names = PackedStringArray(["Arial", "Roboto", "sans-serif"])
	_bold.font_weight = 700
	_bold.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	if ResourceLoader.exists(LOGO):
		_logo = load(LOGO)
	_p26_setup()

func _css_scale() -> float:

	var dpr: = maxf(1.0, DisplayServer.screen_get_dpi() / 160.0)
	var win: = DisplayServer.window_get_size()
	var vp: = get_viewport_rect().size
	if not (OS.get_name() in ["Android", "iOS"]):
		dpr = PC_NAME_PX / 8.0
	return dpr * (vp.y / maxf(1.0, float(win.y)))

func _process(_dt: float) -> void :
	if p100_on:
		var t0: = Time.get_ticks_usec()
		p100_frame()
		Bench.padd("nameplates", Time.get_ticks_usec() - t0)
		return
	queue_redraw()

func _color(e: Node3D) -> Color:
	if e.kind == "player":
		if not TEAM.is_empty() and TEAM.has(e.id):
			return TEAM_COLORS.get(TEAM[e.id], COLORS.player)
		return COLORS.player
	if e.rarity in ["unique", "giant", "champion"]:
		return COLORS[e.rarity]
	if e.kind == "npc":
		return COLORS.npc
	if e.kind == "pet" or e.kind == "growth_pet":
		return COLORS.pet
	return COLORS.monster

func _draw() -> void :
	if p100_on:
		return
	var _t0: = Time.get_ticks_usec()
	_draw_names()
	Bench.padd("nameplates", Time.get_ticks_usec() - _t0)

func _draw_names() -> void :
	if main == null or main.self_ent == null:
		return
	var cam: Camera3D = main.cam
	_k = _css_scale()
	var fs: = maxi(6, int(round(8.0 * _k)))
	var stroke: = maxi(2, int(round(fs * 0.19)))
	var off: = 18.0 * _k
	var me: Node3D = main.self_ent
	p_np_rects.clear()
	for id in p_np_order():
		var e: Node3D = main.ents[id]
		if e.kind == "ground_item" or e.ename == "":
			continue
		if bool(e.get("p398_hidden")):
			continue
		if e.kind in P26_COS and p_ridden(e):
			continue
		if e != me:
			var dx: float = e.bx - me.bx
			var dz: float = e.bz - me.bz
			if dx * dx + dz * dz >= 2025.0:
				continue
		var wp: Vector3 = e.global_position + Vector3(0, e.label_y(), 0)
		if cam.is_position_behind(wp):
			continue
		var p: = cam.unproject_position(wp)
		var p28_head: = p.y
		p.y -= off
		var p28_bd: Dictionary = _board_of(int(id), e == me) if e.kind == "player" else {}
		if not p28_bd.is_empty():
			p.y = minf(p.y, p28_head - float(fs) * 1.35 - 12.0 * _k)
		var w: = _width(e.ename, fs)
		var lw: = 0.0
		var lh: = 0.0
		if e.kind == "player" and _logo != null:
			lh = fs * 1.35
			lw = lh * float(_logo.get_width()) / maxf(1.0, float(_logo.get_height()))
		var x0: = roundf(p.x - (w + (lw + fs * 0.3 if lw > 0.0 else 0.0)) * 0.5)
		if lw > 0.0:
			draw_texture_rect(_logo, Rect2(x0, round(p.y - lh * 0.5), lw, lh), false)
			x0 += lw + fs * 0.3
		var near_owner: bool = e.kind in P26_COS and p_near_owner(e)
		if e.kind in P26_COS:
			x0 = p_free_x(x0, p.y, w, float(fs))
		var pos: = Vector2(x0, round(p.y + fs * 0.35))
		p28_name(pos, e.ename, fs, stroke, _p26_col(e), int(id) == int(main.target_id))
		p_np_rects.append(Rect2(x0 - lw - fs * 0.3 if lw > 0.0 else x0, p.y - fs * (2.2 if e.kind == "player" else 0.9), w + (lw + fs * 0.3 if lw > 0.0 else 0.0), fs * (3.2 if e.kind == "player" else (1.6 if near_owner else 2.6))))
		if e.kind in P26_COS and not near_owner:
			_p26_owner(e, p.x, pos.y, fs)
		if e.kind == "player":
			_p26_guild(e, p.x, pos.y, fs)
			p97_protect_line(e, p.x, pos.y)
			if not p28_bd.is_empty():
				p28_title(p.x, p28_head, fs, stroke, str(p28_bd.get("title", "")))


func _board_of(id: int, is_self: bool) -> Dictionary:
	var ur = UiRoot.instance
	if ur == null:
		return {}
	var sw = ur.windows.get("stall") if ur.get("windows") is Dictionary else null
	if sw == null:
		return {}
	var b = sw.boards.get(id)
	if b is Dictionary:
		return b
	if is_self and sw.own is Dictionary and str(sw.own.get("mode", "")) == "selling":
		return {"title": str(sw.own.get("title", "")), "color": int(sw.own.get("color", 0))}
	return {}

func _board(c: Vector2, s: String) -> void :
	var fs: = maxi(8, int(round(13.0 * _k)))
	var h: = 22.0 * _k
	var tw: = _bold.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var r: = Rect2(round(c.x - tw * 0.5 - 4.0 * _k), round(c.y - h * 0.5), round(tw + 8.0 * _k), round(h))
	var sb: = StyleBoxFlat.new()
	sb.bg_color = BOARD_BG
	sb.border_color = BOARD_BORDER
	sb.set_border_width_all(maxi(1, int(round(_k))))
	sb.set_corner_radius_all(int(round(4.0 * _k)))
	draw_style_box(sb, r)
	var pos: = Vector2(r.position.x + 4.0 * _k, round(c.y + fs * 0.35))
	draw_string_outline(_bold, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(round(2.0 * _k))), Color.BLACK)
	draw_string(_bold, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, BOARD_TEXT)

func _spaced_font() -> Font:
	var sp: = int(round(_k))
	if _fv == null or sp != _fv_sp:
		_fv = FontVariation.new()
		_fv.base_font = font
		_fv.set_spacing(TextServer.SPACING_GLYPH, sp)
		_fv_sp = sp
		_wcache.clear()
	return _fv

func _width(s: String, fs: int) -> float:
	var key: = "%s|%d" % [s, fs]
	if not _wcache.has(key):

		_wcache[key] = _spaced_font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x - float(_fv_sp)
	return _wcache[key]

func _text(pos: Vector2, s: String, fs: int, stroke: int, col: Color) -> void :


	var f: = _spaced_font()
	if p82_on:
		p82_draw(f, pos, s, fs, stroke, col)
		return
	draw_string_outline(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, stroke, Color.BLACK)
	draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)



func _p18k_guild(e: Node3D, cx: float, name_base: float, name_fs: int) -> void :
	var g = e.get("guild_name")
	if not (g is String) or g == "":
		return
	var gfs: = maxi(5, int(round(7.0 * _k)))
	var w: = _width(g, gfs)
	var x: = roundf(cx - w * 0.5)
	var y: = roundf(name_base - float(name_fs) * 1.15)
	_text(Vector2(x, y), g, gfs, maxi(2, int(round(float(gfs) * 0.19))), Color("#8ab4d8"))






const P26_COS: = ["pet", "growth_pet", "cos", "horse", "transport", "mount"]
var _p26_nc = null
var _p26_cache: = {}
var _p26_owner_cache: = {}
var _p26_ctf_hooked: = false

func _p26_setup() -> void :
	_p26_nc = load("res://scripts/name_colours.gd").new()
	Net.frame.connect(_p26_frame)

func _p26_frame(t: String, d) -> void :
	if _p26_nc == null:
		return
	var dirty: bool = _p26_nc.on_frame(t, d)
	if t == "state.delta" and d is Dictionary:
		for a in d.get("add", []):
			if a is Dictionary and str(a.get("kind", "")) in ["player"] + P26_COS:
				dirty = true
				break
	if dirty:
		p26_dirty(t.begins_with("guild") or t.begins_with("party") or t == "zone.init")




func p26_dirty(full: = true) -> void :
	_p26_cache.clear()
	_p26_owner_cache.clear()
	for id in _p100:
		if full:
			_p100[id].key = ""
		else:
			_p100[id].kat = -100000

func _p26_col(e: Node3D) -> Color:
	if not _p26_ctf_hooked:
		var evc = load("res://scripts/event_ctf.gd").instance
		if evc != null and evc.has_signal("changed"):
			evc.changed.connect( func(_w): p26_dirty(false))
			_p26_ctf_hooked = true
	var id: = int(e.id)
	if not _p26_cache.has(id):
		_p26_nc.main = main
		_p26_cache[id] = _p26_nc.name_colour(e)
	return _p26_cache[id]

func _p26_owner(e: Node3D, cx: float, name_base: float, name_fs: int) -> void :
	var id: = int(e.id)
	if not _p26_owner_cache.has(id):
		_p26_nc.main = main
		_p26_owner_cache[id] = _p26_nc.owner_line(e)
	var ol: Dictionary = _p26_owner_cache[id]
	if ol.is_empty() or str(ol.text) == "":
		return
	var otext: = str(ol.text)
	var ojb: = p107_owner_job(e)
	if not ojb.is_empty() and str(ojb.get("name", "")) != "":
		otext = str(ojb.name)
	var gfs: = maxi(5, int(round(7.0 * _k)))
	var w: = _width(otext, gfs)
	_text(Vector2(roundf(cx - w * 0.5), roundf(name_base + float(gfs) * 1.25)), otext, gfs, 
		maxi(2, int(round(float(gfs) * 0.19))), ol.colour)

func _p26_guild(e: Node3D, cx: float, name_base: float, name_fs: int) -> void :
	var g = e.get("guild_name")
	if not (g is String) or g == "":
		return
	var gfs: = maxi(5, int(round(7.0 * _k)))
	var w: = _width(g, gfs)
	var key: = -1 - int(e.id)
	if not _p26_cache.has(key):
		_p26_nc.main = main
		_p26_cache[key] = _p26_nc.guild_colour(g)
	_text(Vector2(roundf(cx - w * 0.5), roundf(name_base - float(name_fs) * 1.15)), g, gfs, 
		maxi(2, int(round(float(gfs) * 0.19))), _p26_cache[key])




const P27_TITLE: = Color("#FEB5FF")

func p27_title(e: Node3D, cx: float, name_base: float, fs: int, stroke: int, title: String) -> void :
	title = title.strip_edges()
	if title == "":
		return
	var top: = name_base - float(fs)
	var g = e.get("guild_name")
	if g is String and g != "":
		top -= float(fs) * 1.15
	var w: = _width(title, fs)
	_text(Vector2(roundf(cx - w * 0.5), roundf(top - (float(fs) * 0.5 + 10.0 * _k))), title, fs, stroke, P27_TITLE)




var _p28_bfv: FontVariation = null
var _p28_bsp: = -1

func p28_title(cx: float, head_y: float, fs: int, stroke: int, title: String) -> void :
	title = title.strip_edges()
	if title == "":
		return
	var w: = _width(title, fs)
	var cy: = head_y - (float(fs) * 0.5 + 10.0 * _k)
	_text(Vector2(roundf(cx - w * 0.5), roundf(cy + float(fs) * 0.35)), title, fs, stroke, P27_TITLE)

func _p28_bold() -> Font:
	var sp: = int(round(_k))
	if _p28_bfv == null or sp != _p28_bsp:
		_p28_bfv = FontVariation.new()
		_p28_bfv.base_font = _bold
		_p28_bfv.set_spacing(TextServer.SPACING_GLYPH, sp)
		_p28_bsp = sp
	return _p28_bfv

func p28_name(pos: Vector2, s: String, fs: int, stroke: int, col: Color, bold: bool) -> void :
	if not bold:
		_text(pos, s, fs, stroke, col)
		return
	var f: = _p28_bold()
	var dx: = (f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x - float(_p28_bsp) - _width(s, fs)) * 0.5
	var p: = Vector2(roundf(pos.x - dx), pos.y)
	if p82_on:
		p82_draw(f, p, s, fs, stroke, col)
		return
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, stroke, Color.BLACK)
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)









var p82_on: = true
var _p82_lines: = {}

func p82_line(f: Font, s: String, fs: int) -> TextLine:
	var key: = "%d|%d|%s" % [f.get_instance_id(), fs, s]
	var tl: TextLine = _p82_lines.get(key)
	if tl == null:
		if _p82_lines.size() >= 1024:
			_p82_lines.clear()
		tl = TextLine.new()
		tl.add_string(s, f, fs)
		tl.width = -1
		tl.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_p82_lines[key] = tl
	return tl

func p82_draw(f: Font, pos: Vector2, s: String, fs: int, stroke: int, col: Color) -> void :
	var tl: = p82_line(f, s, fs)
	var ofs: = Vector2(pos.x, pos.y - tl.get_line_ascent())
	var ci: = _p100_ci if _p100_ci.is_valid() else get_canvas_item()
	tl.draw_outline(ci, ofs, stroke, Color.BLACK)
	tl.draw(ci, ofs, col)




const P97_BUFF: = "revive_protection"

func p97_protect_line(e: Node3D, cx: float, name_base: float) -> void :
	var bf = load("res://scripts/fx/buff_fx.gd").instance
	if bf == null or not (bf.get("buffs") is Dictionary):
		return
	var have = bf.buffs.get(int(e.id))
	if not (have is Dictionary) or not (have as Dictionary).has(P97_BUFF):
		return
	var gfs: = maxi(5, int(round(7.5 * _k)))
	var t: = "Protected"
	var w: = _width(t, gfs)
	var a: = 0.7 + 0.3 * sin(Time.get_ticks_msec() / 1000.0 * TAU / 1.2)
	_text(Vector2(roundf(cx - w * 0.5), roundf(name_base + float(gfs) * 1.3)), t, gfs, maxi(2, int(round(float(gfs) * 0.19))), 
		Color(1, 1, 1, a))








var p100_on: = true
var _p100_ci: = RID()
var _p100: = {}
var _p100_n: = 0

func p100_frame() -> void :
	if main == null or main.self_ent == null or main.cam == null:
		return
	var cam: Camera3D = main.cam
	_k = _css_scale()
	var fs: = maxi(6, int(round(8.0 * _k)))
	var stroke: = maxi(2, int(round(fs * 0.19)))
	var off: = 18.0 * _k
	var me: Node3D = main.self_ent
	var seen: = {}
	var pulse: = 0.7 + 0.3 * sin(Time.get_ticks_msec() / 1000.0 * TAU / 1.2)
	var bf = load("res://scripts/fx/buff_fx.gd").instance
	for id in main.ents:
		var e: Node3D = main.ents[id]
		if e.kind == "ground_item" or (e.ename == "" and not p_hidden_enemy(e)):
			continue
		if bool(e.get("p398_hidden")):
			continue
		if e != me:
			var dx: float = e.bx - me.bx
			var dz: float = e.bz - me.bz
			if dx * dx + dz * dz >= 2025.0:
				continue
		var wp: Vector3 = e.global_position + Vector3(0, e.label_y(), 0)
		if cam.is_position_behind(wp):
			continue
		var hp: = cam.unproject_position(wp)
		var pl: Dictionary = _p100.get(id, {})
		if pl.is_empty():
			pl = {"ci": RenderingServer.canvas_item_create(), "pci": RenderingServer.canvas_item_create(), "key": "", "prot": false}
			RenderingServer.canvas_item_set_parent(pl.ci, get_canvas_item())
			RenderingServer.canvas_item_set_parent(pl.pci, get_canvas_item())
			_p100[id] = pl
		var sel: = int(id) == int(main.target_id)
		var prot: bool = e.kind == "player" and bf != null and (bf.get("buffs") is Dictionary) and (bf.buffs.get(int(id), {}) as Dictionary).has(P97_BUFF)


		var now_ms: = Time.get_ticks_msec()
		var fresh: = sel != bool(pl.get("sel", false)) or fs != int(pl.get("fs", 0)) or prot != bool(pl.prot) or now_ms - int(pl.get("kat", -100000)) >= 250
		var key: = str(pl.key)
		var bd: Dictionary = {}
		var col: = Color.WHITE
		if fresh:
			pl.kat = now_ms
			pl.sel = sel
			pl.fs = fs
			bd = _board_of(int(id), e == me) if e.kind == "player" else {}
			col = p107_col(e, _p26_col(e))
			var g = e.get("guild_name")
			key = "%s|%s|%d|%d|%s|%s|%s|%s|%d|%s" % [e.ename, col.to_html(), int(sel), fs, str(g) if g is String else "", 
				str(bd.get("title", "")), str(e.get("p26_owner_name")) if e.kind in P26_COS else "", e.kind, stroke, 
				p107_tag(e) + ("|" + str(p107_owner_job(e).get("name", "")) if e.kind in P26_COS else "") + ("|P" if bool(e.get("p126_party")) else "")
				+ "|T" + str(e.get("p208_title")) + str(e.get("p208_title_col")) + "|R" + str(e.get("rich_tier")) + "|E" + str(p_team_icon.get(int(e.id), "")) + "|S" + str(p_safe_on(e))]
		if fresh and (key != str(pl.key) or prot != bool(pl.prot)):
			pl.key = key
			pl.prot = prot
			_p100_record(e, pl, fs, stroke, off, col, sel, bd)
		var p_at: = Vector2(roundf(hp.x), roundf(hp.y))
		var t: = Transform2D(0.0, p_at)
		if pl.get("at") != p_at:
			pl.at = p_at
			RenderingServer.canvas_item_set_transform(pl.ci, t)
			if prot:
				RenderingServer.canvas_item_set_transform(pl.pci, t)
		if not bool(pl.get("vis", false)):
			pl.vis = true
			RenderingServer.canvas_item_set_visible(pl.ci, true)
		if prot:
			if bool(pl.get("pvis", false)) == false:
				RenderingServer.canvas_item_set_transform(pl.pci, t)
			RenderingServer.canvas_item_set_modulate(pl.pci, Color(1, 1, 1, pulse))
		if bool(pl.get("pvis", false)) != prot:
			pl.pvis = prot
			RenderingServer.canvas_item_set_visible(pl.pci, prot)
		seen[id] = true
	_p100_n += 1
	for id in _p100.keys():
		if seen.has(id):
			continue
		var pl: Dictionary = _p100[id]
		if not main.ents.has(id) or _p100_n % 60 == 0 and not main.ents.has(id):
			RenderingServer.free_rid(pl.ci)
			RenderingServer.free_rid(pl.pci)
			_p100.erase(id)
		elif bool(pl.get("vis", false)) or bool(pl.get("pvis", false)):
			pl.vis = false
			pl.pvis = false
			RenderingServer.canvas_item_set_visible(pl.ci, false)
			RenderingServer.canvas_item_set_visible(pl.pci, false)


func _p100_record(e: Node3D, pl: Dictionary, fs: int, stroke: int, off: float, col: Color, sel: bool, bd: Dictionary) -> void :
	RenderingServer.canvas_item_clear(pl.ci)
	RenderingServer.canvas_item_clear(pl.pci)
	_p100_ci = pl.ci
	if p_hidden_enemy(e):
		p_enemy_plate(pl, fs, stroke, off, sel)
		return
	var p: = Vector2(0.0, - off)
	if not bd.is_empty():
		p.y = minf(p.y, - float(fs) * 1.35 - 12.0 * _k)
	var jb: = p107_job(e)
	var shown: = str(jb.get("name", "")) if not jb.is_empty() and str(jb.get("name", "")) != "" else str(e.ename)
	var mark: Texture2D = load("res://scripts/ui/orig_skin.gd").tex("tw/tw_job_%s" % ("merchant" if str(jb.kind) == "trader" else str(jb.kind))) if not jb.is_empty() else p_team_mark(e)
	var w: = _width(shown, fs)
	var p208_t: = str(e.get("p208_title")) if e.kind == "player" and e.get("p208_title") != null and jb.is_empty() else ""
	var p208_w: = (float(fs) * 0.8 + _width(p208_t, fs)) if p208_t != "" else 0.0
	var rich_tex: Texture2D = rich_icon(str(e.get("rich_tier"))) if e.kind == "player" and jb.is_empty() and e.get("rich_tier") != null else null
	var rich_s: = roundf(float(fs) * 1.35)
	var rich_gap: = roundf(float(fs) * 0.6) + float(stroke)
	var rich_w: = (rich_gap + rich_s) if rich_tex != null else 0.0
	p208_w += rich_w
	var lw: = 0.0
	var lh: = 0.0
	if e.kind == "player" and mark != null:
		lh = fs * 1.35
		lw = lh * float(mark.get_width()) / maxf(1.0, float(mark.get_height()))
	var x0: = roundf(p.x - (w + p208_w + (lw + fs * 0.3 if lw > 0.0 else 0.0)) * 0.5)
	if lw > 0.0:
		mark.draw_rect(pl.ci, Rect2(x0, round(p.y - lh * 0.5), lw, lh), false)
		x0 += lw + fs * 0.3
	var pos: = Vector2(x0, round(p.y + fs * 0.35))
	if e.kind == "monster" and bool(e.get("p126_party")):
		p126_mark(pl.ci, x0, p.y, fs)
	p28_name(pos, shown, fs, stroke, col, sel)
	if p208_t != "":
		_text(Vector2(pos.x + w + roundf(float(fs) * 0.8), pos.y), p208_t, fs, stroke, e.p208_title_color())
	if rich_tex != null:
		var rx: = pos.x + w + (p208_w - rich_w) + rich_gap
		rich_tex.draw_rect(pl.ci, Rect2(roundf(rx), round(p.y - rich_s * 0.5), rich_s, rich_s), false)
	if e.kind in P26_COS:
		_p26_owner(e, p.x, pos.y, fs)
	if e.kind == "player":
		_p26_guild(e, p.x, pos.y, fs)
		if not bd.is_empty():
			p28_title(p.x, 0.0, fs, stroke, str(bd.get("title", "")))
		if bool(pl.prot):
			_p100_ci = pl.pci
			var gfs: = maxi(5, int(round(7.5 * _k)))
			var tw: = _width("Protected", gfs)
			_text(Vector2(roundf(p.x - tw * 0.5), roundf(pos.y + float(gfs) * 1.3)), "Protected", gfs, 
				maxi(2, int(round(float(gfs) * 0.19))), Color.WHITE)
		if p_safe_on(e):
			_p100_ci = pl.ci
			p_safe_line(p.x, pos.y + (float(maxi(5, int(round(7.5 * _k)))) * 1.25 if bool(pl.prot) else 0.0))
	_p100_ci = RID()

func _exit_tree() -> void :
	for id in _p100:
		RenderingServer.free_rid(_p100[id].ci)
		RenderingServer.free_rid(_p100[id].pci)
	_p100.clear()

func p100_set(on: bool) -> void :
	p100_on = on
	if not on:
		for id in _p100:
			RenderingServer.canvas_item_set_visible(_p100[id].ci, false)
			RenderingServer.canvas_item_set_visible(_p100[id].pci, false)


func p107_job(e: Node3D) -> Dictionary:
	var jc = load("res://scripts/jobs/job_client.gd").instance
	if jc == null or e.kind != "player":
		return {}
	return jc.job_of(int(e.id), int(main.self_id))

func p107_tag(e: Node3D) -> String:
	var jb: = p107_job(e)
	return "" if jb.is_empty() else "%s:%s" % [str(jb.kind), str(jb.get("name", ""))]



const P107_ENEMY: = Color("#FF6262")
func p107_col(e: Node3D, col: Color) -> Color:
	var jb: = p107_job(e)
	if jb.is_empty() or e == main.self_ent:
		return col
	var jc = load("res://scripts/jobs/job_client.gd").instance
	var me: Dictionary = jc.job_of(int(main.self_id), int(main.self_id)) if jc != null else {}
	if me.is_empty() or col.is_equal_approx(Color("#62F5B1")):
		return col
	var them: = str(jb.kind)
	var mine: = str(me.kind)
	if (them == "thief") != (mine == "thief"):
		return P107_ENEMY
	return Color.WHITE

func p107_owner_job(e: Node3D) -> Dictionary:
	var oid = e.get("p26_owner")
	if oid == null or int(oid) < 0:
		return {}
	var jc = load("res://scripts/jobs/job_client.gd").instance
	return jc.job_of(int(oid), int(main.self_id)) if jc != null else {}




var _p126_tex: Texture2D = null

func p126_mark(ci: RID, name_x: float, cy: float, fs: int) -> void :
	if _p126_tex == null and ResourceLoader.exists("res://assets/ui/hud/europe_partymob.png"):
		_p126_tex = load("res://assets/ui/hud/europe_partymob.png")
	if _p126_tex == null:
		return
	var sz: = float(fs) * 1.35
	_p126_tex.draw_rect(ci, Rect2(name_x - 4.0 * _k - sz, round(cy - sz * 0.5), sz, sz), false)


static var _rich_tex: = {}
static func rich_icon(tier: String) -> Texture2D:
	if tier == "" or tier == "<null>":
		return null
	if not _rich_tex.has(tier):
		var p: = "res://assets/ui/vip/vip_%s_32.png" % tier
		_rich_tex[tier] = load(p) if ResourceLoader.exists(p) else null
	return _rich_tex[tier]





const P_ENEMY_TEXT: = "Enemy"

func p_hidden_enemy(e: Node3D) -> bool:
	return e != null and str(e.kind) == "player" and str(e.ename) == "" and main != null and int(e.id) != int(main.self_id)

func p_enemy_plate(pl: Dictionary, fs: int, stroke: int, off: float, sel: bool) -> void :
	var p: = Vector2(0.0, - off)
	var w: = _width(P_ENEMY_TEXT, fs)
	var lh: = 0.0
	var lw: = 0.0
	if _logo != null:
		lh = fs * 1.35
		lw = lh * float(_logo.get_width()) / maxf(1.0, float(_logo.get_height()))
	var x0: = roundf(p.x - (w + (lw + fs * 0.3 if lw > 0.0 else 0.0)) * 0.5)
	if lw > 0.0:
		_logo.draw_rect(pl.ci, Rect2(x0, round(p.y - lh * 0.5), lw, lh), false)
		x0 += lw + fs * 0.3
	p28_name(Vector2(x0, round(p.y + fs * 0.35)), P_ENEMY_TEXT, fs, stroke, Color("#FF6262"), sel)






const P_NP_NEAR: = 4.0
var p_np_rects: Array = []
var _p_np_order: Array = []

func p_np_order() -> Array:
	_p_np_order.clear()
	var rest: Array = []
	for id in main.ents:
		if str(main.ents[id].kind) == "player":
			_p_np_order.append(id)
		else:
			rest.append(id)
	_p_np_order.append_array(rest)
	return _p_np_order

func p_owner_of(e: Node3D):
	var ow = e.get("p26_owner")
	if ow == null:
		return null
	var o = main.ents.get(int(ow))
	if (o == null or not is_instance_valid(o)) and int(ow) == int(main.self_id):
		o = main.self_ent
	return o if o != null and is_instance_valid(o) else null

func p_near_owner(e: Node3D) -> bool:
	var o = p_owner_of(e)
	if o == null:
		return false
	var dx: float = float(o.bx) - float(e.bx)
	var dz: float = float(o.bz) - float(e.bz)
	return dx * dx + dz * dz <= P_NP_NEAR * P_NP_NEAR

func p_ridden(e: Node3D) -> bool:
	if bool(e.get_meta(&"trade_ridden", false)):
		return true
	if not (str(e.kind) in ["horse", "cos", "transport", "mount"]):
		return false
	var o = p_owner_of(e)
	return o != null and str(o.get("mount_key")) != "" and p_near_owner(e)

func p_free_x(x0: float, y: float, w: float, fs: float) -> float:
	var r: = Rect2(x0, y - fs * 0.9, w, fs * 1.6)
	for i in 4:
		var hit: = false
		for q in p_np_rects:
			if (q as Rect2).intersects(r):
				r.position.x = (q as Rect2).end.x + 4.0 * _k
				hit = true
				break
		if not hit:
			break
	return r.position.x



static var p_team_icon: = {}
static var _p_emblem: = {}

static func p_emblem(team: String, px: int) -> Texture2D:
	var key: = "%s_%d" % [team, px]
	if not _p_emblem.has(key):
		var p: = "res://assets/ui/arena_score/emblem_%s.png" % key
		_p_emblem[key] = load(p) if ResourceLoader.exists(p) else null
	return _p_emblem[key]

func p_team_mark(e) -> Texture2D:
	if p_team_icon.is_empty() or not p_team_icon.has(int(e.id)):
		return _logo
	var t: Texture2D = p_emblem(str(p_team_icon[int(e.id)]), 20)
	return t if t != null else _logo




const P_SAFE_COL: = Color("#5CFF5C")

func p_safe_on(e: Node3D) -> bool:
	if e.kind != "player":
		return false
	var jc = load("res://scripts/jobs/job_client.gd").instance
	return jc != null and jc.has_method("trade_safe_of") and bool(jc.trade_safe_of(int(e.id)))

func p_safe_line(cx: float, name_base: float) -> void :
	var gfs: = maxi(5, int(round(7.5 * _k)))
	var tw: = _width("Protected", gfs)
	_text(Vector2(roundf(cx - tw * 0.5), roundf(name_base + float(gfs) * 1.3)), "Protected", gfs, 
		maxi(2, int(round(float(gfs) * 0.19))), P_SAFE_COL)
