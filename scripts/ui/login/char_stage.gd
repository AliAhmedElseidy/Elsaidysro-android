extends Node

















signal moved

const CharacterScript: = preload("res://scripts/character.gd")
const EntAnimScript: = preload("res://scripts/anim.gd")
const PresetBody: = preload("res://scripts/ui/login/preset_body.gd")
const ZONE: = "jangan_province"

const ROW_Z: = 1652.0
const CENTER: = Vector2(9649.0, 1645.5)
const BACK_Z: = 1655.0
const SPACING: = 3.3
const CAM_POS: = Vector3(9649.0, 0.9, 1635.2)
const CAM_LOOK: = Vector3(9649.0, -3.3, 1650.0)
const CAM_FOV: = 47.0
const STAGE_FAR: = 110.0
const WALK_UPS: = 4.2
const FACE_CAM: = PI

var main: Node = null
var active: = false
var ready_: = false
var chars: Array = []
var sel: = -1
var _saved: = {}
var _pending: Array = []
var _layers_hidden: Array = []

func start(m: Node) -> void :
	main = m
	if main == null or active:
		return
	active = true
	ready_ = false
	var vp: = get_viewport()
	_saved = {"scale": vp.scaling_3d_scale, "msaa": vp.msaa_3d, "ssaa": vp.screen_space_aa, "fov": main.cam.fov, "target": main.cam.target, 
		"self_vis": main.self_ent.visible if main.get("self_ent") != null else true}
	vp.scaling_3d_scale = 1.0
	vp.msaa_3d = Viewport.MSAA_2X if load("res://scripts/settings_store.gd").p_low_ram() else Viewport.MSAA_4X
	if load("res://scripts/ui/login/char_preview.gd").p_adreno():
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	if main.get("env_ctl") != null:
		main.env_ctl.far_override = STAGE_FAR
		main.env_ctl.force_next()
	_layers_hidden.clear()
	for ch in main.get_children():
		if ch is CanvasLayer and ch.visible and ch != main.get("load_layer"):
			ch.visible = false
			_layers_hidden.append(ch)
	if main.get("self_ent") != null:
		main.self_ent.visible = false
	if str(main.get("zone_loaded")) != ZONE and main.has_method("_zone_begin"):
		main._zone_begin(ZONE, Callable(), true)
	set_process(true)

func stop() -> void :
	if not active:
		return
	active = false
	ready_ = false
	set_process(false)
	p217_abort()
	for e in chars:
		if is_instance_valid(e.node):
			e.node.queue_free()
	chars.clear()
	sel = -1
	if main == null:
		return
	get_viewport().scaling_3d_scale = float(_saved.get("scale", 1.0))
	get_viewport().msaa_3d = int(_saved.get("msaa", Viewport.MSAA_DISABLED))
	if load("res://scripts/ui/login/char_preview.gd").p_adreno():
		var ss = load("res://scripts/settings_store.gd").instance
		var aa: = int(_saved.get("ssaa", Viewport.SCREEN_SPACE_AA_DISABLED))
		if ss != null and is_instance_valid(ss):
			aa = Viewport.SCREEN_SPACE_AA_FXAA if bool(ss.get_value("img_enhance")) else Viewport.SCREEN_SPACE_AA_DISABLED
		get_viewport().screen_space_aa = aa
	if main.get("env_ctl") != null:
		main.env_ctl.far_override = -1.0
		main.env_ctl.force_next()
	main.cam.fov = float(_saved.get("fov", main.cam.fov))
	main.cam.target = _saved.get("target", main.get("self_ent"))
	for l in _layers_hidden:
		if is_instance_valid(l):
			l.visible = true
	_layers_hidden.clear()
	if main.get("self_ent") != null:
		main.self_ent.visible = bool(_saved.get("self_vis", true))


func set_chars(list_c: Array, equips: Array, pluses: Array, devils: Array, select_i: = -1) -> void :
	_pending = [list_c, equips, pluses, devils, select_i]
	if p217_building:
		p217_again = true
	if active and _zone_ok():
		_build()

func _zone_ok() -> bool:
	return main != null and str(main.get("zone_loaded")) == ZONE and main.get("terrain") != null\
	and main.get("_zsw") is Dictionary and (main._zsw as Dictionary).is_empty()

func _ground(x: float, z: float) -> float:
	var nav = main.get("nav")
	if nav != null:
		return nav.sample_y(x, z, NAN)
	return main.terrain.height_at(x, z)

func _build() -> void :
	if p217_building:
		return
	p217_building = true
	p217_again = false
	p217_tok += 1
	var tok: = p217_tok
	for e in chars:
		if is_instance_valid(e.node):
			e.node.queue_free()
	chars.clear()
	var pend: Array = _pending
	var list_c: Array = pend[0]
	var n: = list_c.size()
	p217_built.clear()
	p217_step("charsel build start, %d characters" % n)



	for i in n:
		var c: Dictionary = list_c[i]
		var node: Node3D = CharacterScript.new()
		node.wfx_always = true
		main.add_child(node)
		p217_built.append(node)
		PresetBody.setup(node, str(c.get("style", "chinaman_bogy")), pend[1][i], pend[2][i])
		node.scale = PresetBody.scale_of(c)
		p217_step("preview %d/%d: body + armour + weapon fx" % [i + 1, n])
		await get_tree().process_frame
		if not p217_alive(tok):
			return
		if not (pend[3][i] as Array).is_empty():
			node.set_devil_look(pend[3][i])
			p217_step("preview %d/%d: devil" % [i + 1, n])
			await get_tree().process_frame
			if not p217_alive(tok):
				return
	for i in n:
		var c: Dictionary = list_c[i]
		var node: Node3D = p217_built[i]
		var sc: Vector3 = node.scale
		var home: = Vector2(CENTER.x + (i - (n - 1) * 0.5) * SPACING, ROW_Z)
		var clips: = _clips(node, str((pend[1][i] as Dictionary).get("weapon", "")))
		var e: = {"c": c, "node": node, "anim": node.anim, "home": home, "pos": home, "to": home, "idle": clips[0], "walk": clips[1], 
			"h": 2.6 * (0.94 if node.female else 1.0) * sc.y, "heading": FACE_CAM}
		chars.append(e)
		_place(e)
		_play(e, e.idle)
	p217_built.clear()
	p217_building = false
	p217_step("charsel previews done")
	ready_ = true
	_frame_cam()
	sel = -1
	var si: int = _pending[4]
	if si >= 0 and si < n:
		select(si, true)
	moved.emit()


func _clips(node: Node3D, weapon_id: String) -> Array:
	return load("res://scripts/ui/login/char_preview.gd").p282_clips(node, weapon_id)

func _play(e: Dictionary, clip: String) -> void :
	var ap: AnimationPlayer = e.anim
	if ap == null or not ap.has_animation(clip):
		return
	if ap.current_animation != clip:
		ap.play(clip, 0.2)
	var a: = ap.get_animation(clip)
	if a != null:
		a.loop_mode = Animation.LOOP_LINEAR

func _place(e: Dictionary) -> void :
	var p: Vector2 = e.pos
	(e.node as Node3D).position = Vector3(p.x, _ground(p.x, p.y), - p.y)
	(e.node as Node3D).rotation.y = PI - float(e.heading)

func _frame_cam() -> void :
	var cam: Camera3D = main.cam
	cam.target = null
	cam.fov = CAM_FOV
	cam.global_position = Vector3(CAM_POS.x, CAM_POS.y, - CAM_POS.z)
	cam.look_at(Vector3(CAM_LOOK.x, CAM_LOOK.y, - CAM_LOOK.z), Vector3.UP)


func select(i: int, instant: = false) -> void :
	sel = i
	for j in chars.size():
		var e: Dictionary = chars[j]
		var to: Vector2 = e.home
		if i >= 0:
			to = CENTER if j == i else Vector2(float(e.home.x), BACK_Z)
		e.to = to
		if instant:
			e.pos = to
			e.heading = FACE_CAM
			_place(e)
			_play(e, e.idle)
	set_process(true)
	moved.emit()

func _process(dt: float) -> void :
	if not active:
		return
	var t0: = Time.get_ticks_usec()
	_process_real(dt)
	Bench.padd("stage", Time.get_ticks_usec() - t0)

func _process_real(dt: float) -> void :
	if not ready_:
		if not _pending.is_empty() and _zone_ok():
			_build()
		return
	_frame_cam()
	var any: = false
	for e in chars:
		var d: Vector2 = e.to - e.pos
		if d.length() < 0.02:
			if float(e.heading) != FACE_CAM or str(e.anim.current_animation if e.anim else "") != e.idle:
				e.heading = FACE_CAM
				_place(e)
				_play(e, e.idle)
			continue
		any = true
		var step: = minf(d.length(), WALK_UPS * dt)
		e.pos = e.pos + d.normalized() * step
		e.heading = atan2(d.x, d.y)
		_place(e)
		_play(e, e.walk)
	if any:
		moved.emit()


func screen_info(i: int) -> Dictionary:
	if i < 0 or i >= chars.size() or not ready_:
		return {}
	var e: Dictionary = chars[i]
	var cam: Camera3D = main.cam
	var p: Vector3 = (e.node as Node3D).global_position
	if cam.is_position_behind(p):
		return {}
	var feet: = cam.unproject_position(p)
	var head: = cam.unproject_position(p + Vector3(0, float(e.h), 0))
	var hw: = absf(feet.y - head.y) * 0.22
	return {"feet": feet, "head": head, "rect": Rect2(Vector2(feet.x - hw, head.y), Vector2(hw * 2.0, feet.y - head.y))}

func hit(pos: Vector2) -> int:
	var best: = -1
	var bd: = INF
	for i in chars.size():
		var si: = screen_info(i)
		if si.is_empty():
			continue
		var r: Rect2 = si.rect
		if r.grow(8.0).has_point(pos):
			var d: = absf(pos.x - r.get_center().x)
			if d < bd:
				bd = d
				best = i
	return best


var p217_building: = false
var p217_again: = false
var p217_tok: = 0
var p217_built: Array = []

func p217_step(tag: String) -> void :
	if main != null and main.has_method("p217_mem_step"):
		main.p217_mem_step(tag)


func p217_alive(tok: int) -> bool:
	if tok == p217_tok and active:
		return true
	if tok == p217_tok:
		p217_abort()
	return false

func p217_abort() -> void :
	if not p217_building:
		return
	p217_tok += 1
	for nd in p217_built:
		if is_instance_valid(nd):
			nd.queue_free()
	p217_built.clear()
	p217_building = false
	p217_again = false


func p217_rebuild_if_needed() -> void :
	if p217_again and active and not p217_building:
		p217_again = false
		_build()
