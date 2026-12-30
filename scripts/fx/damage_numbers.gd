extends Node3D






const RISE: = 1.5
const DUR: = 0.8
const POOL_MAX: = 160

var pool: Array = []
var live: Array = []

func _ready() -> void :
	name = "DamageNumbers"


func take() -> Label3D:
	var l: Label3D
	if pool.is_empty():
		l = _make(21)
		for i in 2:
			var w: = _make(17)
			w.visible = false
			l.add_child(w)
		add_child(l)
	else:
		l = pool.pop_back()
	l.visible = true
	l.modulate = Color(1, 1, 1, 1)
	l.font_size = 21
	l.outline_size = 6
	return l


func word(l: Label3D, i: int) -> Label3D:
	var w: Label3D = l.get_child(i)
	w.visible = true
	w.pixel_size = l.pixel_size
	w.font_size = 17
	w.outline_size = 6
	return w


func give_back(l: Label3D) -> void :
	l.visible = false
	for w in l.get_children():
		(w as Label3D).visible = false
	if pool.size() < POOL_MAX:
		pool.append(l)
	else:
		l.queue_free()

func start(l: Label3D, target: Node3D, base_y: float) -> void :
	var p: = target.global_position
	l.global_position = p + Vector3(0, base_y, 0)
	if p_twin_on:
		p_split(l)
		for w in l.get_children():
			if (w as Label3D).visible and not w.has_meta(&"p_tw_of"):
				p_split(w)
	else:
		p_unsplit(l)
	live.append([l, weakref(target), base_y, p, 0.0])

func _process(dt: float) -> void :
	for i in range(live.size() - 1, -1, -1):
		var e: Array = live[i]
		var l: Label3D = e[0]
		e[4] = float(e[4]) + dt
		var k: = minf(float(e[4]) / DUR, 1.0)
		var t = (e[1] as WeakRef).get_ref()
		if t != null and is_instance_valid(t):
			e[3] = (t as Node3D).global_position
		l.global_position = (e[3] as Vector3) + Vector3(0, float(e[2]) + RISE * k, 0)
		var a: = 1.0 - k
		for w in [l] + l.get_children():
			if (w as Label3D).visible and not w.has_meta(&"p_tw_of"):
				if p_twin_on:
					(w as Label3D).transparency = 1.0 - a
				else:
					(w as Label3D).modulate.a = a
		if k >= 1.0:
			live.remove_at(i)
			give_back(l)

func _make(fs: int) -> Label3D:
	var l: = Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.pixel_size = 0.0014
	l.font_size = fs
	l.outline_size = 6
	l.no_depth_test = true
	l.render_priority = 127
	l.outline_render_priority = 126
	return l









func p_twin(src: Label3D) -> Label3D:
	if src.has_meta(&"p_tw"):
		var t = src.get_meta(&"p_tw")
		if t != null and is_instance_valid(t):
			return t
	var tw: = Label3D.new()
	tw.set_meta(&"p_tw_of", true)
	tw.visible = false
	src.add_child(tw)
	src.set_meta(&"p_tw", tw)
	return tw

func p_split(src: Label3D) -> void :
	src.transparency = 0.0
	var tw: = p_twin(src)
	if src.outline_size <= 0 or src.outline_modulate.a <= 0.0:
		tw.visible = false
		return
	tw.text = src.text
	tw.font = src.font
	tw.font_size = src.font_size
	tw.outline_size = src.outline_size
	tw.outline_modulate = src.outline_modulate
	tw.modulate = Color(src.modulate.r, src.modulate.g, src.modulate.b, 0.0)
	tw.pixel_size = src.pixel_size
	tw.billboard = src.billboard
	tw.fixed_size = src.fixed_size
	tw.no_depth_test = src.no_depth_test
	tw.render_priority = src.render_priority
	tw.outline_render_priority = src.outline_render_priority
	tw.offset = src.offset
	tw.horizontal_alignment = src.horizontal_alignment
	tw.vertical_alignment = src.vertical_alignment
	tw.transparency = 0.0
	tw.visible = true
	src.outline_size = 0


static var p_twin_on: = true

func p_unsplit(l: Label3D) -> void :
	for w in [l] + l.get_children():
		if w.has_meta(&"p_tw_of"):
			continue
		(w as Label3D).transparency = 0.0
		if w.has_meta(&"p_tw"):
			var t = w.get_meta(&"p_tw")
			if t != null and is_instance_valid(t):
				(t as Label3D).visible = false
