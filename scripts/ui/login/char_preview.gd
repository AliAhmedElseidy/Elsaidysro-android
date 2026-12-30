extends Node















signal rendered

const CharacterScript: = preload("res://scripts/character.gd")
const EntAnimScript: = preload("res://scripts/anim.gd")
const PresetBody: = preload("res://scripts/ui/login/preset_body.gd")

var vp: SubViewport
var cam: Camera3D
var holder: Node3D
var chr: Node3D = null
var busy: = false
var has_image: = false
var render_count: = 0
var yaw_deg: = 18.0
var _key: = ""
var _seq: = 0
var _size: = Vector2i(300, 380)
var warm_frames: = 0
var live: = false

var fixed_height: = 0.0


var body_scale: = Vector3.ONE
var zoom: = false

func _ready() -> void :
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_DISABLED if p_adreno() or p_mali() else Viewport.MSAA_4X
	if p_adreno() or p_mali():
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	vp.size = _size
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	add_child(vp)
	var we: = WorldEnvironment.new()
	var env: = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.62, 0.66)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = env
	vp.add_child(we)
	var key: = DirectionalLight3D.new()
	key.light_energy = 1.05
	key.light_specular = 0.15
	key.rotation_degrees = Vector3(-35.0, 30.0, 0.0)
	vp.add_child(key)

	holder = Node3D.new()
	vp.add_child(holder)
	cam = Camera3D.new()
	cam.fov = 28.0
	cam.near = 0.05
	cam.far = 100.0
	vp.add_child(cam)
	cam.current = true

func texture() -> Texture2D:
	return vp.get_texture() if vp != null else null

func set_render_size(px: Vector2i) -> void :
	px = Vector2i(maxi(16, px.x), maxi(16, px.y))
	if px == _size:
		return
	_size = px
	if vp != null:
		vp.size = px
		if chr != null and not busy:
			_frame(chr)
			_render()


func set_look(style: String, equip: Dictionary, plus = null, devil: Array = [], hwan: = false) -> void :
	var key: = style + "|" + JSON.stringify(equip, "", true) + "|" + JSON.stringify(plus, "", true) + "|" + JSON.stringify(devil) + "|" + str(hwan) + "|" + str(body_scale) + "|" + JSON.stringify(p_suit)
	if key == _key and chr != null:
		return
	_key = key
	_seq += 1
	var seq: = _seq
	busy = true

	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var p_paths: = p_pf_paths(style, equip, devil, hwan)
	_p_pf_set(p_paths)
	p_pf_start(p_paths)
	while not p_pf_ready(p_paths):
		await get_tree().process_frame
		if seq != _seq or not is_inside_tree():
			return



	holder.process_mode = Node.PROCESS_MODE_INHERIT
	var p_t0: = Time.get_ticks_usec()
	var p_steps: = p_build_steps(style, equip, plus, devil, hwan)
	var c: Node3D = CharacterScript.new()
	c.wfx_always = true
	c.visible = false
	holder.add_child(c)
	var p_long: = 0
	for p_st in p_steps:
		var p_t1: = Time.get_ticks_usec()
		p_build_step(c, p_st)
		p_long = maxi(p_long, int((Time.get_ticks_usec() - p_t1) / 1000))
		await get_tree().process_frame
		if seq != _seq or not is_inside_tree():
			if is_instance_valid(c):
				c.queue_free()
			return
	if chr != null:
		chr.queue_free()
	c.visible = true
	chr = c
	if not p_suit.is_empty() and c.has_method("set_job_suit"):
		c.set_job_suit(str(p_suit[0]), p_suit[1], p_suit[2])
	c.scale = body_scale
	_pose(c, str(equip.get("weapon", "")))
	_frame(c)
	print("JOBSRO figure built in %d steps, longest %d ms, %d ms in all (%d models, threaded)" % [p_steps.size(), p_long, (Time.get_ticks_usec() - p_t0) / 1000, p_paths.size()])
	await get_tree().process_frame
	for i in warm_frames:
		await get_tree().process_frame
		if seq != _seq or not is_inside_tree():
			return
		if c.anim != null:
			c.anim.seek(0.0, true)
	if seq != _seq or not is_inside_tree():
		return
	_render()
	await get_tree().process_frame
	if seq != _seq or not is_inside_tree():
		return
	busy = false
	has_image = true
	if live:
		if c.anim != null and c.anim.current_animation != "":
			var an: Animation = c.anim.get_animation(c.anim.current_animation)
			if an != null:
				an.loop_mode = Animation.LOOP_LINEAR
			c.anim.play(c.anim.current_animation)
		if live_fps > 0.0:
			p282_tick_start()
		else:
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
		p_pf_release(p_paths)
	else:
		p_pf_release(p_paths)
		if c.anim != null:
			c.anim.pause()
		holder.process_mode = Node.PROCESS_MODE_DISABLED
	rendered.emit()



func _process(_dt: float) -> void :
	if live and vp != null and vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
		var r: = render_ms()
		Bench.padd("preview", int((float(r[0]) + float(r[1])) * 1000.0))


func render_ms() -> Array:
	var rid: = vp.get_viewport_rid()
	return [RenderingServer.viewport_get_measured_render_time_gpu(rid), RenderingServer.viewport_get_measured_render_time_cpu(rid)]


func set_yaw(deg: float) -> void :
	yaw_deg = deg
	if chr != null and not busy:
		chr.rotation.y = deg_to_rad(yaw_deg)
		if not live or live_fps > 0.0:
			_render()


func set_body_scale(v: Vector3) -> void :
	if v.is_equal_approx(body_scale):
		return
	body_scale = v
	var i: = _key.rfind("|")
	if i >= 0:
		_key = _key.substr(0, i + 1) + str(body_scale)
	if chr != null and not busy:
		chr.scale = v
		if not live:
			_render()


func set_zoom(on: bool) -> void :
	if on == zoom:
		return
	zoom = on
	if chr != null and not busy:
		_frame(chr)
		if not live:
			_render()

func _render() -> void :
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	render_count += 1

func _pose(c: Node3D, weapon_id: String) -> void :
	var ap: AnimationPlayer = c.anim
	if ap == null:
		return
	var wt: = ""
	if weapon_id != "":
		wt = str(CharacterScript.item_defs().get(weapon_id, {}).get("wt", ""))
	var clip: String = p282_clips(c, weapon_id)[0]
	if ap.has_animation(clip):
		ap.play(clip)
		ap.seek(0.0, true)
	c.rotation.y = deg_to_rad(yaw_deg)



func _frame(c: Node3D) -> void :
	var sc: = c.scale
	c.scale = Vector3.ONE
	_frame_unscaled(c)
	c.scale = sc

func _frame_unscaled(c: Node3D) -> void :
	var lo: = Vector3(INF, INF, INF)
	var hi: = Vector3( - INF, - INF, - INF)
	var sk: Skeleton3D = c.skel
	if sk != null and sk.get_bone_count() > 0:
		for i in sk.get_bone_count():
			var p: = (sk.global_transform * sk.get_bone_global_pose(i)).origin
			lo = lo.min(p)
			hi = hi.max(p)
	var h: = hi.y - lo.y
	var p282_wx: Array = p282_wing_bounds(c) if frame_wings else []
	if not p282_wx.is_empty() and h > 0.2 and h < 50.0:
		lo = lo.min(p282_wx[0])
		hi = hi.max(p282_wx[1])
		h = hi.y - lo.y
	if fixed_height > 0.0 and h > 0.2 and h < 50.0:
		hi.y = lo.y + fixed_height
		h = fixed_height
		var cy2: = lo.y + h * 0.5
		var aspect2: = float(_size.x) / float(maxi(1, _size.y))
		var half_v2: = deg_to_rad(cam.fov * 0.5)
		var d2: = (h * 0.55) / tan(half_v2)
		d2 = maxf(d2, 0.9 / tan(atan(tan(half_v2) * aspect2)))
		cam.position = Vector3(0.0, cy2 + h * 0.03, d2)
		cam.look_at(Vector3(0.0, cy2, 0.0), Vector3.UP)
		return
	if not (h > 0.2 and h < 50.0):
		var aabb: = AABB()
		var first: = true
		for mi in (c.body if c.body != null else c).find_children("*", "MeshInstance3D", true, false):
			var m: = mi as MeshInstance3D
			if m.mesh == null:
				continue
			var bb: = m.global_transform * m.get_aabb()
			aabb = bb if first else aabb.merge(bb)
			first = false
		lo = aabb.position if not first else Vector3(-0.3, 0.0, -0.3)
		hi = aabb.end if not first else Vector3(0.3, 1.9, 0.3)
		h = hi.y - lo.y
	else:
		hi.y += h * 0.13
		if p306_hat_top:
			hi.y = maxf(hi.y, p306_mesh_top(c, lo.y, h))
		h = hi.y - lo.y
	var cy: = lo.y + h * 0.5
	var aspect: = float(_size.x) / float(maxi(1, _size.y))
	var half_v: = deg_to_rad(cam.fov * 0.5)
	if zoom:
		var zc: = lo.y + h * 0.84
		var zd: = (h * 0.2) / tan(half_v)
		zd = maxf(zd, (h * 0.16) / tan(atan(tan(half_v) * aspect)))
		cam.position = Vector3(0.0, zc, zd)
		cam.look_at(Vector3(0.0, zc - h * 0.01, 0.0), Vector3.UP)
		return
	var d: = (h * (fill_v if fill_v > 0.0 else 0.6)) / tan(half_v)
	var half_w: = atan(tan(half_v) * aspect)
	d = maxf(d, ((hi.x - lo.x) * 0.62) / tan(half_w))
	var cx: = (lo.x + hi.x) * 0.5 if not p282_wx.is_empty() else 0.0
	cam.position = Vector3(cx, cy + h * 0.04, d)
	cam.look_at(Vector3(cx, cy, 0.0), Vector3.UP)

func clear() -> void :
	_seq += 1
	_key = ""
	busy = false
	has_image = false
	if chr != null:
		chr.queue_free()
		chr = null





var live_fps: = 0.0
var _p282_tick: Timer = null

func p282_tick_start() -> void :
	if _p282_tick == null:
		_p282_tick = Timer.new()
		_p282_tick.wait_time = 1.0 / live_fps
		_p282_tick.timeout.connect(_render)
		add_child(_p282_tick)
	_p282_tick.start()




static func p282_clips(c: Node3D, weapon_id: String) -> Array:
	var ap: AnimationPlayer = c.get("anim")
	if ap == null:
		return ["idle", "walk"]
	var ea = EntAnimScript.new(ap, true)
	ea.female = bool(c.get("female"))
	ea.set_body(str(c.get("style")))
	var wt: = ""
	if weapon_id != "":
		wt = str(CharacterScript.item_defs().get(weapon_id, {}).get("wt", ""))
	ea.set_stance_from_weapon(wt)
	c.set_meta("p282_anim", ea)
	var idle: Array = ea._f("idle")
	var walk: Array = ea._f("walk")
	var out: = [str(idle[0]) if not idle.is_empty() else "idle", str(walk[0]) if not walk.is_empty() else "walk"]
	print("JOBSRO p282 clips style %s weapon %s wt %s loco %s -> %s" % [str(c.get("style")), weapon_id, wt, str( not ea._loco.is_empty()), str(out)])
	return out


static func p282_wing_bounds(c: Node3D) -> Array:
	var comp = c.get("_companions")
	var parts = c.get("_parts")
	if not (comp is Dictionary) or comp.is_empty() or not (parts is Dictionary):
		return []
	var lo: = Vector3(INF, INF, INF)
	var hi: = Vector3( - INF, - INF, - INF)
	for slot in comp:
		for n in parts.get(slot, []):
			if not (n is Node) or not is_instance_valid(n):
				continue
			var sks: Array = (n as Node).find_children("*", "Skeleton3D", true, false)
			if n is Skeleton3D:
				sks.append(n)
			var by_bones: = false
			for sk in sks:
				var k3: = sk as Skeleton3D
				for bi in k3.get_bone_count():
					var bp: = (k3.global_transform * k3.get_bone_global_pose(bi)).origin
					lo = lo.min(bp)
					hi = hi.max(bp)
					by_bones = true
			if by_bones:
				continue
			var ms: Array = (n as Node).find_children("*", "MeshInstance3D", true, false)
			if n is MeshInstance3D:
				ms.append(n)
			for mi in ms:
				var m: = mi as MeshInstance3D
				if m.mesh == null:
					continue
				var bb: = m.global_transform * m.get_aabb()
				lo = lo.min(bb.position)
				hi = hi.max(bb.end)
	return [lo, hi] if lo.x < INF else []



var fill_v: = 0.0
var frame_wings: = false






var _p285_env: Environment = null
var _p285_key: DirectionalLight3D = null

func p285_match_world(m: Node) -> void :
	if m == null or vp == null:
		return
	if _p285_env == null or _p285_key == null:
		for ch in vp.get_children():
			if ch is WorldEnvironment:
				_p285_env = (ch as WorldEnvironment).environment
			elif ch is DirectionalLight3D:
				_p285_key = ch
	var we = m.get("world_env")
	var sun = m.get("sun")
	if _p285_env != null and we is Environment:
		_p285_env.ambient_light_color = we.ambient_light_color
		_p285_env.ambient_light_energy = we.ambient_light_energy
		_p285_env.tonemap_mode = we.tonemap_mode
		_p285_env.tonemap_exposure = we.tonemap_exposure
		_p285_env.tonemap_white = we.tonemap_white
		_p285_env.adjustment_enabled = we.adjustment_enabled
		_p285_env.adjustment_brightness = we.adjustment_brightness
		_p285_env.adjustment_contrast = we.adjustment_contrast
		_p285_env.adjustment_saturation = we.adjustment_saturation
	if _p285_key != null and sun is DirectionalLight3D:
		_p285_key.light_color = sun.light_color
		_p285_key.light_energy = sun.light_energy
		_p285_key.light_specular = sun.light_specular


var p306_hat_top: = false

static func p306_mesh_top(c: Node, base_y: float, h: float) -> float:
	var top: = - INF
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		var m: = mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree() or String(m.name).to_lower().contains("wing"):
			continue
		var bb: = m.global_transform * m.get_aabb()
		top = maxf(top, bb.end.y)
	return top + h * 0.02 if top > base_y and top < base_y + h * 1.6 else - INF







const P_ADR_MATCH: = ["Adreno"]
static var p_adr_force: = false
static var _p_adr: = -1

static func p_adreno() -> bool:
	if p_adr_force:
		return true
	if _p_adr < 0:
		var an: = RenderingServer.get_video_adapter_name()
		_p_adr = 0
		for part in P_ADR_MATCH:
			if an.contains(str(part)):
				_p_adr = 1
		print("JOBSRO p_adr adapter '%s' -> %s" % [an, "no MSAA, FXAA (bag figure / character select)" if _p_adr == 1 else "4x MSAA (unchanged)"])
	return _p_adr == 1












static var _pf: Dictionary = {}
static var _pf_hold: Dictionary = {}
static var _pf_err: Dictionary = {}
static var _pf_live: = 0
static var _pf_hooked: = false
static var _p_mali: = -1
var _p_pf_mine: Array = []

static func p_mali() -> bool:
	if _p_mali < 0:
		_p_mali = 1 if RenderingServer.get_video_adapter_name().contains("Mali") else 0
	return _p_mali == 1


static func p_pf_paths(style: String, equip: Dictionary, devil: Array = [], hwan: = false) -> Array:
	var out: Array = []
	var add: = func(p: String):
		if p != "" and not out.has(p) and ResourceLoader.exists(p):
			out.append(p)
	var base: = "res://assets/characters/%s/base.glb" % style
	if ResourceLoader.exists(base):
		add.call(base)
	elif PresetBody.needs_swap(style):
		add.call("res://assets/characters/%s/base.glb" % PresetBody.base_style(style))
		add.call(PresetBody.preset_glb(style))
	else:
		add.call("res://assets/characters/chinaman_warrior/base.glb")
	var female: = style.contains("woman")
	var defs: Dictionary = CharacterScript.item_defs()
	var idb = load("res://scripts/ui/item_db.gd")
	for slot in equip:
		var iid: = str(equip[slot]) if equip[slot] != null else ""
		if iid == "" or iid == "null":
			continue
		var def: Dictionary = defs.get(iid, {})
		if def.is_empty() and idb.abyss_alias(iid) != "":
			def = defs.get(idb.abyss_alias(iid), {})
		if def.is_empty() or not (def.get("v") is Dictionary):
			continue
		var vis = def.v.get("female" if female else "male", {})
		if vis is Dictionary and str(vis.get("model", "")) != "":
			add.call("res://assets/" + str(vis.model))
		var off = def.get("offhand")
		if def.get("type", "") == "weapon" and off is Dictionary and str(off.get("model", "")) != "":
			add.call("res://assets/" + str(off.model))
		var comp = def.get("companion")
		if def.get("type", "") == "avatar" and comp is Dictionary and str(comp.get("model", "")) != "":
			add.call("res://assets/" + str(comp.model))
	for d in devil:
		if d is Array and d.size() > 1:
			add.call("res://assets/" + str(d[1]))
	if hwan:
		var hd: = "res://assets/characters/hwan_hair_%s/" % ("woman" if female else "man")
		add.call(hd + "hair.glb")
		add.call(hd + "anims.glb")
	return out

static func p_pf_start(paths: Array) -> void :
	for p in paths:
		if _pf_hold.has(p) or _pf.has(p) or _pf_err.has(p):
			continue
		if ResourceLoader.has_cached(p):
			_pf_hold[p] = ResourceLoader.load(p)
			continue
		if ResourceLoader.load_threaded_request(p, "", false, ResourceLoader.CACHE_MODE_REUSE) == OK:
			_pf[p] = 1
		else:
			_pf_err[p] = true
	if not _pf.is_empty() and not _pf_hooked:
		var tree: = Engine.get_main_loop() as SceneTree
		if tree != null:
			tree.process_frame.connect(p_pf_poll)
			_pf_hooked = true


static func p_pf_poll() -> void :
	for p in _pf.keys():
		match ResourceLoader.load_threaded_get_status(p):
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				pass
			ResourceLoader.THREAD_LOAD_LOADED:
				var r = ResourceLoader.load_threaded_get(p)
				_pf.erase(p)
				if r == null:
					_pf_err[p] = true
				elif int(_pf_want.get(p, 0)) > 0:
					_pf_hold[p] = r
			_:
				var tries: = int(_pf[p])
				_pf.erase(p)
				if tries < 2 and ResourceLoader.load_threaded_request(p, "", false, ResourceLoader.CACHE_MODE_REUSE) == OK:
					_pf[p] = tries + 1
				else:
					_pf_err[p] = true
					print("JOBSRO figure: threaded load refused %s - loaded the old way" % p)
	if _pf.is_empty() and _pf_hooked:
		(Engine.get_main_loop() as SceneTree).process_frame.disconnect(p_pf_poll)
		_pf_hooked = false

static func p_pf_ready(paths: Array) -> bool:
	for p in paths:
		if _pf.has(p):
			return false
	return true


static func p_pf_release(paths: Array) -> void :
	for p in paths:
		_pf_hold.erase(p)
		_pf_err.erase(p)

func _enter_tree() -> void :
	_pf_live += 1

func _exit_tree() -> void :
	_p_pf_set([])
	_pf_live = maxi(0, _pf_live - 1)

static var _pf_want: Dictionary = {}

func _p_pf_set(paths: Array) -> void :
	for p in _p_pf_mine:
		var n: = int(_pf_want.get(p, 0)) - 1
		if n <= 0:
			_pf_want.erase(p)
			_pf_hold.erase(p)
		else:
			_pf_want[p] = n
	for p in paths:
		_pf_want[p] = int(_pf_want.get(p, 0)) + 1
	_p_pf_mine = paths






func p_build_steps(style: String, equip: Dictionary, plus, devil: Array, hwan: bool) -> Array:
	var st: Array = [["body", style]]
	for slot in equip:
		var iid: String = str(equip[slot]) if equip[slot] != null else ""
		if iid != "" and iid != "null":
			st.append(["item", str(slot), iid, CharacterScript._plus_of(plus, str(slot))])
	st.append(["equip", equip, plus])
	for d in devil:
		if d is Array and d.size() > 2:
			st.append(["devil", d])
	if not devil.is_empty():
		st.append(["devil_end"])
	if hwan:
		st.append(["hwan"])
	return st

func p_build_step(c: Node3D, st: Array) -> void :
	match str(st[0]):
		"body":
			PresetBody.setup(c, str(st[1]), {}, null)
		"item":
			c.equip_item(str(st[1]), str(st[2]), int(st[3]))
		"equip":
			c.apply_equip(st[1], st[2])
		"devil":
			var d: Array = st[1]
			c.devil_on = true
			var id: = "__devil__" + str(d[1])
			if not CharacterScript.ITEMS.has(id):
				var vv: = {"model": str(d[1]), "hides": d[2]}
				CharacterScript.ITEMS[id] = {"kind": "skinned", "type": "devil", "v": {"male": vv, "female": vv}}
			c.equip_item(str(d[0]), id)
		"devil_end":
			c._refresh_hides()
		"hwan":
			if c.has_method("set_hwan_hair"):
				c.set_hwan_hair(true)




var p_suit: Array = []
