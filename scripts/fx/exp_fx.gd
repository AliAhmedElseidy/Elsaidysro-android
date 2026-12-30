extends Node


















const G: = "fx/effects/battle/hwan_g.json"
const Y: = "fx/effects/battle/hwan_y.json"
const V: = "fx/effects/battle/hwan_v.json"
const SPEED: = 30.0
const STAGGER_MS: = 0.0
const CHEST: = 1.1
const EXP_REF_SHARE: = 0.01
const MAX_N: = 10
const SRC_KEYS: = ["src", "srcId", "sourceId", "monsterId", "mobId", "killedId", "victimId"]

var main: Node
var _deaths: Array = []
var _xp_next: = 0.0
var _hwan: = -1
var _pets: Dictionary = {}
var logged: = 0

func setup(m: Node) -> void :
	main = m
	name = "ExpFx"
	Net.frame.connect(_on_frame)

func enabled() -> bool:
	var st = load("res://scripts/settings_store.gd").instance
	if st == null:
		return true
	return bool(st.get_value("progress_fx"))

func _now() -> float:
	return float(Time.get_ticks_msec())

func _on_frame(t: String, d) -> void :
	if not (d is Dictionary) or main == null:
		return
	match t:
		"zone.init":
			_deaths.clear()
			_pets.clear()
			var zs = d.get("self")
			if zs is Dictionary:
				if zs.get("xpToNext") != null:
					_xp_next = float(zs.xpToNext)
				if zs.get("pets") is Array:
					for p in zs.pets:
						if p is Dictionary and p.get("id") != null:
							_pets[int(p.id)] = true
		"progress.update", "xp.update", "stats.update":
			if d.get("xpToNext") != null:
				_xp_next = float(d.xpToNext)
		"combat.death":
			var id: = int(d.get("id", -1))
			var e = main.ents.get(id)
			if e != null and str(e.kind) == "monster":
				_deaths.append([_now(), id])
				if _deaths.size() > 16:
					_deaths.pop_front()
				_p21y_flush()
		"chat.recv", "sys.notice":
			var key: = str(d.get("key", ""))
			if key == "sys.progress.xp" or key == "sys.gpet.xp":
				if logged < 3:
					logged += 1
					print("JOBSRO p21y gain frame %s %s" % [t, JSON.stringify(d).left(300)])
				_gain(key, d)
		"hwan.update":
			var c = d.get("count", d.get("remainHwanCount", d.get("hwanCount")))
			if c != null and str(c).is_valid_float():
				var n: = int(float(c))
				if _hwan >= 0 and n > _hwan and not bool(d.get("on", d.get("hwanOn", false))):
					var src = _source(d)
					if src != null and enabled():
						_streams(V, mini(n - _hwan, MAX_N), src, main.get("self_ent"))
				_hwan = n

func _gain(key: String, d: Dictionary) -> void :
	if not enabled():
		return
	var p: Dictionary = d.get("params") if d.get("params") is Dictionary else {}
	var src = _source(d)
	if src == null:
		src = _source(p)
	if src == null:
		_p21y_wait.append([_now(), key, d])
		if _p21y_wait.size() > 8:
			_p21y_wait.pop_front()
		return
	if key == "sys.gpet.xp":
		var pet = _own_pet()
		if pet != null:
			_streams(G, count(_xp_ratio(float(_num(p.get("xp"))))), src, pet)
		return
	var me = main.get("self_ent")
	var xp: = _num(p.get("xp"))
	var sp: = _num(p.get("sp"))
	if xp > 0.0:
		_streams(G, count(_xp_ratio(xp)), src, me)
	if sp > 0.0:
		_streams(Y, count(sp / 100.0), src, me)

static func _num(v) -> float:
	if v is float or v is int:
		return float(v)
	if v is String and (v as String).is_valid_float():
		return (v as String).to_float()
	return 0.0

func _xp_ratio(xp: float) -> float:
	var ref: = _xp_next * EXP_REF_SHARE
	return xp / ref if ref > 0.0 else 0.5


static func count(r: float) -> int:
	if r < 1.0:
		return maxi(1, 3 - int((1.0 - r) * 5.0))
	return mini(MAX_N, 4 + int(floor(log(r) / log(2.0))))


func _source(d: Dictionary):
	for k in SRC_KEYS:
		if d.get(k) != null and main.ents.has(int(d[k])):
			return _bip(main.ents[int(d[k])])
	var me = main.get("self_ent")
	if me == null:
		return null
	var now: = _now()
	for i in range(_deaths.size() - 1, -1, -1):
		var x: Array = _deaths[i]
		if now - float(x[0]) > 3000.0:
			break
		var e = main.ents.get(int(x[1]))
		if e != null and is_instance_valid(e) and (e as Node3D).global_position.distance_to((me as Node3D).global_position) < 40.0:
			_deaths.remove_at(i)
			return _bip(e)
	return null

func _bip(e: Node3D) -> Vector3:

	var sk: = SkillFx._skeleton(e)
	if sk != null:
		var bi: = sk.find_bone("Bip01")
		if bi >= 0:
			return sk.global_transform * sk.get_bone_global_pose(bi).origin
	return e.global_position + Vector3(0, 1.5, 0)

func _own_pet():
	for id in _pets:
		var e = main.ents.get(id)
		if e != null and is_instance_valid(e):
			return e
	return null

func _streams(path: String, n: int, from: Vector3, to) -> void :
	if to == null or not is_instance_valid(to):
		return
	var tid: int = (to as Node).get_instance_id()
	if bool(Bench.get("p_verbose")):
		print("JOBSRO p21y streams %s x%d" % [path.get_file().get_basename(), n])
	for i in n:
		if i == 0:
			_one(path, from, tid)
		else:
			get_tree().create_timer(STAGGER_MS * i / 1000.0).timeout.connect(_one.bind(path, from, tid))

func _one(path: String, from: Vector3, tid: int) -> void :
	var to = instance_from_id(tid)
	if to == null or not is_instance_valid(to) or not (to as Node3D).is_inside_tree():
		return
	var w: = SkillFx.world3d(to)



	var mv: = FxMover.launch(w, from, 60.0 * SkillFx.S6, FxMover.Mode.HOMING, true, Vector3.ZERO, func(x: FxMover) -> void :
		var at = SkillFx.attach(to, "Bip01 Spine1")
		if at is Array and at[0] != null and at[0] != to:
			x.target_node(at[0], to)
		else:
			x.target_entity(to, Vector3(0, 10.0 * SkillFx.S6, 0)))
	mv.p263_init(SkillFx.S6)
	mv.p263_up = randf_range(0.1, 0.5)
	mv.p263_track = true

	var arr: String = {G: "fx/effects/battle/hwn_blue_indraft.json", Y: "fx/effects/battle/hwn_red_indraft.json", V: "fx/effects/battle/hwn_violet_indraft.json"}.get(path, "")
	var ent: Node3D = to
	mv.on_arrive = func() -> void :
		if ent == null or not is_instance_valid(ent) or not ent.is_inside_tree():
			return
		if arr != "" and ResourceLoader.exists("res://assets/" + arr):
			SkillFx.hit(ent, "res://assets/" + arr, 1000.0, Vector3.ZERO)
		if main != null and main.get("audio") != null:
			main.audio.play("ui/hyanget.ogg")
	var h: = FxPlayer.play(path, mv, {"loop": false, "duration_ms": 1400.0, "frame": FxPlayer.Frame.WORLD, "world_space_links": true})
	mv.handles.append(h)


const WAIT_MS: = 1200.0
var _p21y_wait: Array = []

func _p21y_flush() -> void :
	var now: = _now()
	var w: = _p21y_wait
	_p21y_wait = []
	for x in w:
		if now - float(x[0]) <= WAIT_MS:
			_gain(str(x[1]), x[2])

const FLIGHT_S: = 0.6
