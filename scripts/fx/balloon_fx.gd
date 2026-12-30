extends Node












const DIR: = "res://assets/models/balloons/"
const OFFSET: = Vector3(0, 3, 0)
const STAT_OFFSET: = Vector3(0, 1.5, -2.5)
const RX: = "balloon_([ab])_([a-z]+)_(dmg_up|dmg_abs|str|int)"

static var instance: Node = null
var main: Node
var on: = {}
var _scenes: = {}
var _rx: = RegEx.new()
var _timer: Timer

func _ready() -> void :
	instance = self
	if main == null:
		main = get_parent()
	_rx.compile(RX)
	_timer = Timer.new()
	_timer.wait_time = 2.0
	_timer.timeout.connect(reconcile)
	add_child(_timer)
	var net = get_node_or_null("/root/Net")
	if net and net.has_signal("frame"):
		net.frame.connect(_on_frame)

func _exit_tree() -> void :
	clear()
	if instance == self:
		instance = null

func _on_frame(t: String, d) -> void :
	match t:
		"zone.init", "zone.transfer":
			clear()
			var sf = d.get("self") if d is Dictionary else null
			if sf is Dictionary and sf.get("buffs") is Array:
				_apply_self.call_deferred(sf.buffs)
		"buffs.update":
			if d is Dictionary and d.get("buffs") is Array:
				set_buffs(int(d.get("id", -1)), d.buffs)
		"buff.ended":
			if d is Dictionary:
				_end_group(int(d.get("id", -1)), str(d.get("groupId", "")))
		"combat.death":
			if d is Dictionary:
				_drop(int(d.get("id", -1)))

func _apply_self(list: Array) -> void :
	var sid: = int(main.get("self_id")) if main != null and main.get("self_id") != null else -1
	if sid >= 0:
		set_buffs(sid, list)


func balloon_of(b: Dictionary) -> Array:
	var txt: = ("%s %s %s" % [b.get("groupId", ""), b.get("skill", ""), b.get("itemId", "")]).to_lower()
	if not txt.contains("balloon"):
		return []
	var m: = _rx.search(txt)
	if m == null:
		return []
	var side: = "r" if m.get_string(3) == "dmg_up" or m.get_string(3) == "str" else "l"
	return [m.get_string(3), "balloon_%s_%s" % [side, m.get_string(2)]]

func set_buffs(id: int, list: Array) -> void :
	var want: = {}
	for b in list:
		if b is Dictionary:
			var bl: = balloon_of(b)
			if not bl.is_empty():
				want[bl[0]] = {"key": bl[1], "gid": str(b.get("groupId", ""))}
	var have: Dictionary = on.get(id, {})
	for side in have.keys():
		if not want.has(side) or str(want[side].key) != str(have[side].key):
			_free(have[side])
			have.erase(side)
	for side in want:
		if not have.has(side):
			have[side] = {"key": want[side].key, "gid": want[side].gid, "node": _attach(id, str(want[side].key), side)}
	if have.is_empty():
		on.erase(id)
	else:
		on[id] = have
		if _timer.is_stopped():
			_timer.start()

func _end_group(id: int, gid: String) -> void :
	var have: Dictionary = on.get(id, {})
	for side in have.keys():
		if str(have[side].gid) == gid and gid != "":
			_free(have[side])
			have.erase(side)
	if have.is_empty():
		on.erase(id)

func _ent(id: int):
	if main == null or not (main.get("ents") is Dictionary):
		return null
	var e = main.ents.get(id)
	return e if e != null and is_instance_valid(e) and e.is_inside_tree() and not e.is_queued_for_deletion() else null

func _scene(key: String) -> PackedScene:
	if not _scenes.has(key):
		_scenes[key] = load(DIR + key + ".glb") if ResourceLoader.exists(DIR + key + ".glb") else null
	return _scenes[key]

func _attach(id: int, key: String, typ: String) -> Node3D:
	var side: = "r" if key.begins_with("balloon_r") else "l"
	var e = _ent(id)
	var ps: = _scene(key)
	if e == null or ps == null:
		return null
	var sk: Skeleton3D = load("res://scripts/fx/skill_fx.gd")._skeleton(e)
	if sk == null:
		return null
	var n: = ps.instantiate() as Node3D
	var bi: = sk.find_bone("Bip01")
	n.position = (sk.get_bone_global_rest(bi).origin if bi >= 0 else Vector3.ZERO) + OFFSET + (STAT_OFFSET if typ == "str" or typ == "int" else Vector3.ZERO)
	n.name = "P208Balloon_" + typ
	sk.add_child(n)
	var ap: = n.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null:
		var clip: = "mall_balloon_" + side
		if not ap.has_animation(clip) and ap.get_animation_list().size() > 0:
			clip = ap.get_animation_list()[0]
		if ap.has_animation(clip):
			ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			ap.play(clip)
	return n

func _free(rec) -> void :
	if rec is Dictionary and rec.get("node") != null and is_instance_valid(rec.node):
		(rec.node as Node).queue_free()

func _drop(id: int) -> void :
	for side in on.get(id, {}):
		_free(on[id][side])
	on.erase(id)

func clear() -> void :
	for id in on.keys():
		_drop(id)
	on.clear()
	if _timer:
		_timer.stop()

func reconcile() -> void :
	for id in on.keys():
		if _ent(id) == null:
			_drop(id)
			continue
		for side in on[id]:
			var rec: Dictionary = on[id][side]
			if rec.get("node") == null or not is_instance_valid(rec.node) or not (rec.node as Node).is_inside_tree():
				rec.node = _attach(id, str(rec.key), side)
	if on.is_empty():
		_timer.stop()
