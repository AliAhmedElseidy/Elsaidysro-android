extends RefCounted





const FILES: = ["res://assets/map/parchment_t0.png", "res://assets/map/parchment_t1.png", "res://assets/map/parchment_t2.png"]
const INNER: = [[0.0, 1408.0], [1408.0, 2816.0], [2816.0, 4224.0]]
const ORIGIN: = [0.0, 1400.0, 2808.0]
const FULL: = Vector2(4224.0, 1408.0)

static var _tex: Array = []
static var holders: = {}

static func hold(who: String, on: bool) -> void :
	if on:
		holders[who] = true
		if _tex.is_empty():
			for f in FILES:
				_tex.append(load(f) if ResourceLoader.exists(f) else null)
			load("res://scripts/ui/map_atlas.gd").load_tex()
	else:
		holders.erase(who)
		if holders.is_empty():
			_tex = []
			load("res://scripts/ui/map_atlas.gd").drop()

static func ok() -> bool:
	if _tex.size() != FILES.size():
		return false
	for t in _tex:
		if t == null:
			return false
	return true


static func draw(ci: CanvasItem, dst: Rect2, mr: Rect2) -> void :
	if not ok() or dst.size.x <= 0.0 or dst.size.y <= 0.0:
		return
	var vis: = dst.intersection(mr)
	if vis.size.x <= 0.0 or vis.size.y <= 0.0:
		return
	var s: = FULL / dst.size
	for i in FILES.size():
		var cx0: float = dst.position.x + float(INNER[i][0]) / s.x
		var cx1: float = dst.position.x + float(INNER[i][1]) / s.x
		var part: = Rect2(Vector2(cx0, dst.position.y), Vector2(cx1 - cx0, dst.size.y)).intersection(vis)
		if part.size.x <= 0.0 or part.size.y <= 0.0:
			continue
		var src: = Rect2((part.position - dst.position) * s - Vector2(float(ORIGIN[i]), 0.0), part.size * s)
		ci.draw_texture_rect_region(_tex[i], part, src)
