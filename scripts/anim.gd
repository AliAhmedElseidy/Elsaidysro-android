class_name EntAnim
extends RefCounted










const BLEND: = 13.0 / 60.0
const VOT: = {"sword": "sword", "blade": "sword", "eu_sword": "sword", "profession_axe": "sword", 
	"profession_pickaxe": "sword", "spear": "spear", "glavie": "spear", "bow": "bow", "eu_crossbow": "bow", 
	"eu_tsword": "tsword", "eu_axe": "dual", "eu_dagger": "dagger", "eu_darkstaff": "darkstaff", 
	"eu_tstaff": "tstaff", "eu_staff": "staff", "eu_harp": "harp"}
const STANCES: = ["spear", "bow", "tsword", "dual", "dagger", "tstaff", "harp", "staff", "darkstaff", "unarmed"]

static var snap_until_ms: = 0.0
static var RUNSPEED: = {}

var ap: AnimationPlayer
var is_player: = true
var _first: = true
var cur: = ""
var _cur_loop: = true
var _end_cb: = Callable()
var _gen: = 0
var busy: = false
var dead: = false
var ge: = 0.0
var stance: = "sword"

var base: = {"idle": [], "walk": [], "run": [], "attack": [], "hit": []}
var sb: = {}
var named: = {}

var m_idle: = ""
var m_walk: = ""
var m_run: = ""
var m_attack: Array = []
var m_hit: Array = []
var m_pick: Array = []
var m_die: = ""
var m_die_loop: = ""
var m_down: Array = []
var m_down_wait: = ""
var m_down_damage: = ""
var m_down_die: = ""
var m_wakeup: = ""
var run_speed_u: = 4.0
var down: = false
var _ae: = 0.0
var _ko_until: = 0.0
var _ko_timer_active: = false

var _ov: = {}

var riding: = false
var stalling: = false
var mnt: AnimationPlayer
var mc: = {"idle": [], "walk": [], "run": [], "damage": "", "die": "", "die_loop": ""}
var _mcur: = ""
var _mfirst: = true
var _mrole: = "idle"
var _mdmg: = {}
var _ride: = {}

const PET_RUNSPEED: = {"pet_rabbit": 18.0, "pet_monkey": 18.0, "pet_cat": 18.0, "pet_goldpig": 18.0, 
	"p_wolf_01": 11.25, "p_wolf_02": 18.0, "p_wolf_white_01": 11.25, "p_wolf_white_02": 18.0}

static func now() -> float:
	if now_override >= 0.0:
		return now_override
	return Time.get_ticks_msec()

func _init(p_ap: AnimationPlayer, player: bool, model_key: = "", npc: = false) -> void :
	ap = p_ap
	is_player = player
	if ap == null:
		return
	ap.deterministic = false
	ap.animation_finished.connect(_on_finished)
	if player:
		for s in STANCES:
			sb[s] = {"idle": [], "walk": [], "run": [], "attack": []}
		var re: = p_re("^(idle|walk|run|attack0\\d)_(spear|bow|tsword|dual|dagger|tstaff|harp|staff|darkstaff|unarmed)$")
		var ra: = p_re("^attack0\\d$")
		for n in ap.get_animation_list():
			var e: = String(n)
			var m: = re.search(e)
			if m:
				var st: String = "attack" if m.get_string(1).begins_with("attack") else m.get_string(1)
				sb[m.get_string(2)][st].append(e)
			elif e == "idle" or e == "walk" or e == "run":
				base[e].append(e)
			elif ra.search(e):
				base.attack.append(e)
			elif e == "hit" or e == "hit_hard":
				base.hit.append(e)
			else:
				named[e] = true
		base.attack.sort()
		for s in STANCES:
			sb[s].attack.sort()
	else:
		_add_extra_clips(model_key)
		_classify_mob()
		p419_auto = p419_auto_pool(model_key)
		if npc:
			p116_npc_setup(model_key)
			run_speed_u = 0.0
		else:
			if RUNSPEED.is_empty():
				RUNSPEED = JSON.parse_string(FileAccess.get_file_as_string("res://data/mob_runspeed.json"))
			run_speed_u = float(RUNSPEED.get(model_key, PET_RUNSPEED.get(model_key, 4.0)))





static var EXTRA: = {}
static var MODELMAP: = {}
var m_hit_hard: = ""
func _add_extra_clips(model_key: String) -> void :
	if EXTRA.is_empty():
		EXTRA = JSON.parse_string(FileAccess.get_file_as_string("res://data/mob_clips_extra.json"))
		MODELMAP = JSON.parse_string(FileAccess.get_file_as_string("res://data/modelmap.json")).get("models", {})
	var mm = MODELMAP.get(model_key)
	var file: = str(mm.get("file", model_key)) if mm is Dictionary else model_key
	var e = EXTRA.get(file, EXTRA.get(file.trim_suffix("_champ")))
	if not (e is Dictionary) or not ap.has_animation_library(""):
		return
	var base: AnimationLibrary = ap.get_animation_library("")
	for c in e.clips:
		if bool(c.get("hard", false)):
			m_hit_hard = str(c.name)
	if base.has_meta("vsro_extra"):
		return
	var lib: = _retarget_lib("vsro_extra", str(e.file))
	if lib == "":
		return
	for c in e.clips:
		var src: = lib + "/" + str(c.clip)
		if ap.has_animation(src):
			if base.has_animation(str(c.name)):
				base.remove_animation(str(c.name))
			base.add_animation(str(c.name), ap.get_animation(src))
	base.set_meta("vsro_extra", true)
	ap.remove_animation_library(lib)


func _classify_mob() -> void :
	var idle: Array = []
	var walk: Array = []
	var run: Array = []
	var unused: Array = []
	var r_down: = p_re("(^|_)down")
	var r_dwait: = p_re("down[_]?wait")
	var r_ddmg: = p_re("down[_]?damage")
	var r_ddie: = p_re("down[_]?die")
	var r_dup: = p_re("down[_]?up")
	var r_rm: = p_re("rm($|_)")
	var r_walk: = p_re("(^|_)walk")
	var r_run: = p_re("(^|_)run")
	var r_die: = p_re("(^|_|\\s)die(_teen)?$")
	var all: Array = []
	for n in ap.get_animation_list():
		var name: = String(n)
		var t: = name.to_lower()
		all.append(name)
		if r_down.search(t) or t.contains("wakeup"):
			if r_dwait.search(t): m_down_wait = name
			elif r_ddmg.search(t): m_down_damage = name
			elif r_ddie.search(t): m_down_die = name
			elif t.contains("wakeup") or r_dup.search(t): m_wakeup = name
			elif r_rm.search(t): unused.append(name)
			else: m_down.append(name)
			continue
		if (t.contains("attack") and (t.ends_with("_wait") or t.ends_with("_ready") or t.ends_with("_shot"))) or (t.ends_with("_wait") and ap.has_animation(name.substr(0, name.length() - 5) + "_ready")):
			unused.append(name)
			continue
		if t.contains("stand") or t.ends_with("basic") or t.ends_with("wait") or t.contains("_idle"): idle.append(name)
		elif r_walk.search(t): walk.append(name)
		elif r_run.search(t): run.append(name)
		elif t.contains("attack"): m_attack.append(name)
		elif t.contains("damage"): m_hit.append(name)
		elif t.ends_with("pick") or t.contains("_pick_"): m_pick.append(name)
		elif t.contains("_joy"): unused.append(name)
		elif t.contains("die_loop"): m_die_loop = name
		elif not t.contains("_rm") and r_die.search(t): m_die = name
		else: unused.append(name)
	for n in all:
		if P215_IDLE.has(String(n).to_lower()) and not (n in idle):
			idle.append(n)
	idle.sort()
	if idle.is_empty():
		for n in all:
			if not (n in walk or n in run or n in m_attack or n in m_hit or n in m_pick or n in m_down or n in unused
					or n == m_die or n == m_die_loop or n == m_down_wait or n == m_down_damage or n == m_down_die or n == m_wakeup):
				idle.append(n)

	m_idle = idle[0] if idle.size() > 0 else ""
	m_run = run[0] if run.size() > 0 else ""
	m_walk = walk[0] if walk.size() > 0 else m_run
	for c in [m_idle, m_walk, m_run, m_die_loop, m_down_wait]:
		if c != "":
			p_set_loop(ap.get_animation(c), Animation.LOOP_LINEAR)


func _play(clip: String, loop: bool, on_end: = Callable(), speed: = 1.0) -> void :
	if ap == null or clip == "" or not ap.has_animation(clip):
		return
	if stalling and not (clip.begins_with("sit") or clip.contains("die")):
		return
	_ov = {}
	_gen += 1
	var a: = ap.get_animation(clip)
	p_set_loop(a, Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE)
	var blend: = BLEND
	if _p18u_blend >= 0.0:
		blend = _p18u_blend
	elif _first or now() < snap_until_ms:
		blend = 0.0
	_first = false
	cur = clip
	_cur_loop = loop
	_end_cb = on_end if not loop else Callable()
	AnimNativeS.note_play(self, blend)
	ap.play(clip, blend, speed)
	ap.seek(0.0, blend == 0.0)

func _on_finished(name: StringName) -> void :
	if String(name) == str(_ov.get("clip", "")):
		_end_overlay()
		return
	if String(name) != cur or _cur_loop:
		return
	var cb: = _end_cb
	_end_cb = Callable()
	if cb.is_valid():
		cb.call()

func _rand(a: Array) -> String:
	return a[randi() % a.size()] if a.size() > 0 else ""


func set_stance_from_weapon(weapon_type: String) -> void :

	stance = VOT.get(weapon_type, "sword") if weapon_type != "" else "unarmed"
	loco_wt = weapon_type if _loco.has(weapon_type) else ""







static var LOCO: = {}
var body: = ""
var _loco: = {}
var loco_wt: = ""
var turning: = false

func set_body(style: String) -> void :
	body = style
	if ap == null:
		return
	if LOCO.is_empty():
		LOCO = JSON.parse_string(FileAccess.get_file_as_string("res://data/loco_map.json")).get("bodies", {})
	var p287_ls: = p287_loco_body(style)
	_loco = LOCO.get(p287_ls, {})
	if not _loco.is_empty():
		_retarget_lib("loco", "res://assets/anims/loco/loco_%s.glb" % p287_ls)
	if style.begins_with("china"):
		var lib: = _retarget_lib("atk", "res://assets/anims/loco/attacks_%s.glb" % ("w" if female else "m"))
		if lib != "":
			if female:
				base.attack = _have(["atk/ch_sword_attack01", "atk/ch_sword_attack02", "atk/ch_sword_attack03", "atk/ch_sword_attack04"], base.attack)
				sb.bow.attack = _have(["atk/ch_bow_attack01"], sb.bow.attack)
				sb.unarmed.attack = _have(["atk/default_attack01", "atk/default_attack02", "atk/default_attack03", "atk/default_attack04"], sb.unarmed.attack)
			elif base.attack.size() >= 4 and ap.has_animation("atk/ch_sword_attack04"):
				base.attack[3] = "atk/ch_sword_attack04"
	AnimNativeS.register(self)

func _have(list: Array, fallback: Array) -> Array:
	var out: Array = []
	for c in list:
		if ap.has_animation(c):
			out.append(c)
	return out if out.size() == list.size() else fallback

func _loco_clip(state: String) -> String:
	var c = _loco.get(loco_wt, {}).get(state)
	return str(c) if c != null and ap.has_animation(str(c)) else ""



var _devil: = {}
var _devil_lib: = ""

func devil_lib(res: String) -> String:
	if res == "" or ap == null:
		return ""
	_devil_lib = _retarget_lib("devil_" + res.get_file().get_basename(), res)
	return _devil_lib


func set_devil(res: String) -> void :
	_devil = {}
	if res != "" and devil_lib(res) != "":
		for pair in [["idle", "stand"], ["run", "run"]]:
			if ap.has_animation(_devil_lib + "/" + pair[1]):
				_devil[pair[0]] = [_devil_lib + "/" + pair[1]]
	if res != "":
		devil_release()



func devil_pose(clip: String, loop: = false) -> void :
	if ap == null or _devil_lib == "" or dead or riding or not ap.has_animation(_devil_lib + "/" + clip):
		return
	busy = true
	_play(_devil_lib + "/" + clip, loop)

func devil_release() -> void :
	busy = false
	if not dead and not riding:
		_rest()

func _f(state: String) -> Array:
	if not _devil.is_empty() and _devil.has(state):
		return _devil[state]
	if state == "run" and p208_wing != "":
		return [p208_wing]
	if state != "attack":
		var lc: = _loco_clip(state)
		if lc != "":
			return [lc]
	if stance != "sword" and sb.has(stance):
		var t: Array = sb[stance].get(state, [])
		if t.size() > 0:
			return t
	return base.get(state, [])

func _ready_clip() -> String:
	var lc: = _loco_clip("ready")
	if lc != "":
		return lc
	if stance != "sword" and named.has("ready_" + stance):
		return "ready_" + stance
	return "ready" if named.has("ready") else ""

func _loop_state(state: String) -> void :
	var l: = _f(state)
	if l.size() > 0 and cur != l[0]:
		_play(l[0], true)

func _arm_ready() -> void :
	ge = now() + 5000.0

func _rest() -> void :
	if turning and ap.has_animation("loco/default_24"):
		if cur != "loco/default_24":
			_play("loco/default_24", true)
		return
	var r: = _ready_clip()
	if r != "" and now() < ge:
		if cur != r:
			_play(r, true)
		return
	_loop_state("idle")

func _one_shot(clip: String, speed: = 1.0) -> void :
	if clip == "":
		return
	_overlay_stop()
	busy = true
	var g: = _gen + 1
	_play(clip, false, func():
		if _gen != g:
			return
		busy = false
		if not dead:
			if now() < ge:
				_arm_ready()
			_rest(), speed)



func update(moving: bool, speed: float, mult: = 1.0) -> void :
	if ap == null:
		return
	if is_player:
		if dead:
			return
		if stalling:
			return

		if riding:
			_mount_loop("run" if moving else "idle")
			ap.speed_scale = 1.0
			_ride_clip(moving)
			return
		if busy and moving and not _sk.is_empty() and bool(_sk.get("vsro", false)) and now() >= float(_sk.get("cut_at", INF)):
			_sk = {}
			busy = false
		if busy:
			return
		if moving:
			ge = 0.0
			_loop_state("run")
			if cur in _f("run"):
				ap.speed_scale = maxf(0.3, mult)
		else:
			ap.speed_scale = 1.0
			_rest()
		return

	if not _ov.is_empty() and now() >= float(_ov.until):
		_end_overlay()
	if dead:
		return
	if busy:
		if moving and not down and (now() - _ae > 4000.0 or (p_mob_act and now() - _ae >= P_MOB_CUT_MS)):
			busy = false
			p_mob_act = false
		else:
			return
	if moving:
		var st: = "run" if (speed / maxf(0.1, mult)) >= run_speed_u * 0.9 else "walk"
		if mnt:

			_mount_loop(st)
			if _mcur in mc[st]:
				mnt.speed_scale = maxf(0.3, mult)
			if m_idle != "" and cur != m_idle:
				_play(m_idle, true)
			return
		var c: = m_run if st == "run" else m_walk
		if c != "":
			if cur != c:
				_play(c, true)
			ap.speed_scale = maxf(0.3, mult)
			if st == "run" and run_speed_u > 0.5:


				ap.speed_scale = clampf(maxf(0.3, mult) * speed / run_speed_u, 0.5, 2.0)
	else:
		ap.speed_scale = 1.0
		if mnt:
			mnt.speed_scale = 1.0
			_mount_loop("idle")
		if p116_npc and p116_tick():
			return
		if m_idle != "" and cur != m_idle:
			_play(m_idle, true)




var picked_attack: = ""
func pick_attack() -> String:
	picked_attack = _rand(_f("attack")) if is_player and ap != null else ""
	return picked_attack

func play_attack(slot: = "", speed: = 1.0) -> void :
	if ap == null or dead or riding:
		return
	if is_player:
		_arm_ready()
		var c: = picked_attack if picked_attack != "" and ap.has_animation(picked_attack) else _rand(_f("attack"))
		picked_attack = ""
		_one_shot(c, speed)
		return
	var c: = ""
	if slot != "":
		for a in m_attack:
			if a.to_lower().contains(slot.to_lower()):
				c = a
				break
	if c == "" and slot != "":
		for a in ap.get_animation_list():
			if String(a).to_lower().ends_with("_" + slot.to_lower()) or String(a).to_lower() == slot.to_lower():
				c = String(a)
				break
	if c == "":
		c = _rand(p419_auto if not p419_auto.is_empty() else m_attack)
	if c == "":
		return
	busy = true
	_ae = now()
	p_mob_act = true
	var g: = _gen + 1
	_play(c, false, func():
		if _gen != g:
			return
		busy = false
		p_mob_act = false
		if not dead and m_idle != "":
			_play(m_idle, true), speed)


func play_hit(hard: = false) -> void :
	if ap == null or dead:
		return
	if riding:
		_mount_hit()
		return
	if is_player:
		_arm_ready()
		if down:
			_down_damage()
			return
		if busy:
			return
		if hard and base.hit.has("hit_hard"):
			_one_shot("hit_hard")
		else:
			_overlay("hit")
		return
	if down:
		if m_down_damage != "":
			_play(m_down_damage, false, func():
				if not dead and down and m_down_wait != "":
					_play(m_down_wait, true))
		return
	if busy:
		return
	var h: = m_hit_hard if hard and m_hit_hard != "" else _rand(m_hit)
	if h == "":
		return

	var resume: = cur
	var pos: = ap.current_animation_position if ap.is_playing() else 0.0
	var t0: = now()
	p_set_loop(ap.get_animation(h), Animation.LOOP_NONE)
	AnimNativeS.note_play(self, BLEND)
	ap.play(h, BLEND)
	ap.seek(0.0, false)
	_ov = {"clip": h, "resume": resume, "pos": pos, "t0": t0, 
		"until": t0 + ap.get_animation(h).length * 1000.0}

func _end_overlay() -> void :
	if _ov.is_empty():
		return
	var o: = _ov
	_ov = {}
	if dead or o.resume == "" or not ap.has_animation(o.resume):
		return
	var ln: = ap.get_animation(o.resume).length
	var p: float = float(o.pos) + (now() - float(o.t0)) / 1000.0
	AnimNativeS.note_play(self, 0.0)
	ap.play(o.resume, 0.0)
	ap.seek(fmod(p, maxf(ln, 0.001)) if _cur_loop else minf(p, ln), true)

func play_block() -> void :
	if is_player and not dead and not riding and not down:
		_arm_ready()
		if not busy and named.has("block"):
			_overlay("block")








var _hov: AnimationPlayer = null
var _hov_clips: = {}
static var _moving_cache: = {}




static func _moving_only(src: Animation, root: Node) -> Animation:
	if _moving_cache.has(src):
		return _moving_cache[src]
	var a: Animation = src.duplicate()
	var own: = {}
	for t in a.get_track_count():
		var n: = a.track_get_key_count(t)
		if n == 0:
			continue
		var tp: = a.track_get_path(t)
		var sk: = root.get_node_or_null(NodePath(tp.get_concatenated_names())) as Skeleton3D
		var bi: = sk.find_bone(tp.get_concatenated_subnames()) if sk != null else -1
		var rest: = sk.get_bone_rest(bi) if bi >= 0 else Transform3D()
		var tt: = a.track_get_type(t)
		for k in n:
			var vk = a.track_get_key_value(t, k)
			var differs: = false
			if tt == Animation.TYPE_ROTATION_3D:
				differs = absf((vk as Quaternion).dot(rest.basis.get_rotation_quaternion())) < 0.99999
			elif tt == Animation.TYPE_POSITION_3D:
				differs = (vk as Vector3).distance_to(rest.origin) > 0.001
			if differs:
				own[String(tp)] = true
				break
	for t in range(a.get_track_count() - 1, -1, -1):
		if not own.has(String(a.track_get_path(t))):
			a.remove_track(t)
	a.loop_mode = Animation.LOOP_NONE
	_moving_cache[src] = a
	return a

func _partial(clip: String):
	if not _hov_clips.has(clip):
		var c: = _hitr(clip)
		var full: = 0
		for n in _f("idle"):
			full = maxi(full, ap.get_animation(n).get_track_count())
		var m: Animation = _moving_only(ap.get_animation(c), ap.get_node(ap.root_node)) if c != "" else null
		var tc: = m.get_track_count() if m != null else 0
		_hov_clips[clip] = m if tc > 0 and full > 0 and tc * 2 < full else null
		print("JOBSRO hit overlay %s: %d moving tracks of %d -> %s" % [clip, tc, full, "overlay" if _hov_clips[clip] != null else "full body"])
	return _hov_clips[clip]

func _overlay(clip: String) -> void :
	if _partial(clip) == null:
		_one_shot(clip)
		return
	if _hov == null:
		_hov = AnimationPlayer.new()
		_hov.name = "HitOverlay"
		var lib: = AnimationLibrary.new()
		for k in ["hit", "block"]:
			var pa = _partial(k)
			if pa != null:
				lib.add_animation(k, pa)
		_hov.add_animation_library("", lib)
		_hov.deterministic = false
		_hov.callback_mode_process = ap.callback_mode_process
		_hov.process_priority = ap.process_priority + 1
		ap.get_parent().add_child(_hov)
		_hov.root_node = _hov.get_path_to(ap.get_node(ap.root_node))
		AnimNativeS.hov_created(self)
	if not _hov.has_animation(clip):
		return
	_hov.stop()
	_hov.play(clip, 0.0)

func _overlay_stop() -> void :
	if _hov != null and _hov.is_playing():
		_hov.stop(true)



func _hitr(clip: String) -> String:
	var lib: = _retarget_lib("hitr", "res://assets/anims/hit_reactions_%s.glb" % ("w" if female else "m"))
	return lib + "/" + clip if lib != "" and ap.has_animation(lib + "/" + clip) else ""

func _down_damage() -> void :
	var dd: = _hitr("down_damage")
	var dw: = _hitr("down_wait")
	if dd != "":
		_play(dd, false, func():
			if not dead and down and dw != "":
				_play(dw, true))


var stunned: = false
func set_stunned(on: bool) -> void :
	if on == stunned or ap == null or not is_player:
		return
	stunned = on
	if dead or riding:
		return
	if on:
		var c: = _hitr("stun")
		if c != "":
			_overlay_stop()
			busy = true
			_play(c, true)
	elif not down:
		busy = false
		_rest()

func play_skill_generic() -> void :
	if is_player and not dead and not riding and named.has("skill_smash"):
		_arm_ready()
		_one_shot("skill_smash")




func play_pickup() -> void :
	if ap == null or dead or riding:
		return
	if is_player:
		if not busy and named.has("pickup"):
			_one_shot("pickup")
		return
	var c: = _rand(m_pick)
	if c == "":
		return
	busy = true
	_ae = now()
	p_mob_act = true
	var g: = _gen + 1
	_play(c, false, func():
		if _gen != g:
			return
		busy = false
		p_mob_act = false
		if not dead and m_idle != "":
			_play(m_idle, true))


static var SKILLS: = {}
static var _lib_cache: = {}
var female: = false
var _sk: = {}

static func skill_def(group: String) -> Dictionary:
	if SKILLS.is_empty():
		SKILLS = JSON.parse_string(FileAccess.get_file_as_string("res://data/skill_fx.json")).get("groups", {})
	return SKILLS.get(group, {})


func _skill_lib(group: String, def: Dictionary) -> String:
	var clip = def.get("clip")
	if not clip is Dictionary:
		return ""
	var glb: String = str(clip.get("woman" if female else "man", ""))
	if glb == "" or not ResourceLoader.exists("res://assets/" + glb):
		return ""
	return _retarget_lib(group.replace("/", "_"), "res://assets/" + glb)


func _retarget_lib(libname: String, res: String) -> String:
	if not ResourceLoader.exists(res):
		return ""
	if ap.has_animation_library(libname):
		return libname
	var prefix: = ""
	for n in ap.get_animation_list():
		var a: = ap.get_animation(n)
		if a.get_track_count() > 0:
			prefix = String(a.track_get_path(0)).split(":")[0]
			break
	var key: = prefix + "|" + res
	if not _lib_cache.has(key):
		var inst: Node = load(res).instantiate()
		var sap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
		var lib: = AnimationLibrary.new()
		if sap:
			for n in sap.get_animation_list():
				var a: Animation = sap.get_animation(n).duplicate()
				for t in range(a.get_track_count() - 1, -1, -1):



					var tp: = String(a.track_get_path(t))
					var bone: = tp.split(":")[1] if tp.contains(":") else tp.get_slice("/", tp.get_slice_count("/") - 1)
					if bone == "" or bone == "skill_anim":
						a.remove_track(t)
						continue
					a.track_set_path(t, NodePath(prefix + ":" + bone))
				lib.add_animation(n, a)
		inst.free()
		p_lru_put(key, lib)
	p_lru_touch(key)
	for ln in ap.get_animation_library_list():
		if ap.get_animation_library(ln) == _lib_cache[key]:
			return String(ln)
	ap.add_animation_library(libname, _lib_cache[key])
	p_nat_libs[libname] = res
	AnimNativeS.lib_added(self, libname, res)
	return libname

static func _snap_ratio(f: float) -> float:
	if absf(f - 1.0) < 0.08:
		f = 1.0
	return clampf(f, 0.25, 2.0)

func skill_windup(token: int, group: String, started_at_ms: float) -> void :
	_overlay_stop()
	if ap == null or dead or not is_player or riding:
		return
	_arm_ready()
	var def: = skill_def(group)
	if def.is_empty():
		_one_shot("skill_smash" if named.has("skill_smash") else "")
		return
	var lib: = _skill_lib(group, def)
	if lib == "" or not ap.has_animation_library(lib):
		return
	var p_lc: Array = p_lib_clips(lib)
	var shots: Array = (p_lc[0] as Array).duplicate()
	var rdy: String = p_lc[1]
	var wait: String = p_lc[2]
	var ready_ms: = float(def.get("readyMs", 0))
	var cast_ms: = float(def.get("castMs", 0))
	var action_ms: = float(def.get("actionMs", 0))
	var elapsed: = now() - started_at_ms
	if p_logs():
		print("JOBSRO skill windup t=%d %s ready=%d cast=%d action=%d elapsed=%d" % [now(), group, ready_ms, cast_ms, action_ms, elapsed])


	var instant: = cast_ms + action_ms <= 0.0
	if not instant and elapsed >= cast_ms + action_ms:
		return
	var fired: bool = _sk.get("token", -1) == token and _sk.get("fired", false)
	var vsro: bool = def.has("shotEvents")
	_sk = {"token": token, "group": group, "shots": shots, "wait": wait, "action": action_ms, 
		"fired": fired, "timer_at": 0.0, "in_wait": false, "vsro": vsro, "cut_at": started_at_ms + cast_ms + action_ms}
	if shots.is_empty():
		var rw: = rdy if rdy != "" else wait
		if rw != "":
			_one_shot(rw)
		return
	var shot: String = _rand(shots)

	var f: = 1.0 if (instant or vsro) else _snap_ratio(ap.get_animation(shot).length * 1000.0 / maxf(1.0, cast_ms + action_ms - ready_ms))
	if instant and vsro:


		_sk.cut_at = started_at_ms + ap.get_animation(shot).length * 1000.0 / maxf(0.05, f)
	if fired and wait != "":
		_skill_shot()
		return
	if ready_ms > 0.0 and rdy != "":
		busy = true
		var n: = wait != "" and cast_ms > ready_ms + 120.0 and not p420_b_timing(group)
		_play(rdy, not n)
		_sk.timer_at = now() + maxf(0.0, ready_ms - elapsed)
		_sk.after_ready = "wait" if n else "shot"
		_sk.shot = shot
		_sk.f = f
	else:
		_shot_start(shot, f)


func _shot_start(shot: String, f: float) -> void :
	_sk.shot_at = now()
	_sk.shot_f = f
	_one_shot(shot, f)

func skill_finisher(token: int, group: String) -> void :
	if ap == null or dead or not is_player or riding:
		return
	_arm_ready()
	if p_logs():
		print("JOBSRO skill finisher t=%d token=%d sk_token=%s in_wait=%s" % [now(), token, str(_sk.get("token", -1)), _sk.get("in_wait", false)])
	if _sk.get("token", -1) == token:
		if _sk.get("in_wait", false):
			_skill_shot()
		else:
			_sk.fired = true
		return
	skill_windup(token, group, now())

func _skill_shot() -> void :
	var shots: Array = _sk.get("shots", [])
	if shots.is_empty():
		return
	var shot: String = _rand(shots)
	var am: = float(_sk.get("action", 1000))
	var f: = 1.0 if (am <= 0.0 or bool(_sk.get("vsro", false))) else _snap_ratio(ap.get_animation(shot).length * 1000.0 / am)
	_sk.in_wait = false
	_sk.cut_at = now() + am
	_shot_start(shot, f)

func skill_cancel() -> void :
	if _sk.is_empty():
		return
	_sk = {}
	busy = false
	if not dead:
		_rest()

func _skill_tick() -> void :
	if _sk.is_empty() or dead or float(_sk.get("timer_at", 0.0)) <= 0.0 or now() < float(_sk.timer_at):
		return
	_sk.timer_at = 0.0
	if p_logs():
		print("JOBSRO skill tick t=%d after=%s fired=%s" % [now(), _sk.get("after_ready", ""), _sk.get("fired", false)])
	if _sk.get("after_ready", "") == "wait":
		if _sk.get("fired", false):
			_skill_shot()
		else:
			_play(str(_sk.wait), true)
			_sk.in_wait = true
	else:
		_shot_start(str(_sk.get("shot", "")), float(_sk.get("f", 1.0)))

func knockdown(ms: float) -> void :
	if ap == null or dead:
		return
	if is_player:
		_sk = {}
		_overlay_stop()
		busy = true
		down = true
		var d: = "down" if named.has("down") else ("knockdown" if named.has("knockdown") else "")
		var w: = _hitr("down_wait")
		if w == "":
			w = "downwait" if named.has("downwait") else ("down_loop" if named.has("down_loop") else "")
		if d != "":
			_play(d, false, func():
				if not dead and w != "":
					_play(w, true))
		elif w != "":
			_play(w, true)
		else:
			_play(_rand(base.hit), false)
		_ko_until = now() + ms
		_ko_timer_active = true
		return
	down = true
	busy = true
	_ae = now()
	p_mob_act = false
	var t: = _rand(m_down)
	if t != "":
		_play(t, false, func():
			if dead or not down:
				return
			if m_down_wait != "":
				_play(m_down_wait, true))
	elif m_down_wait != "":
		_play(m_down_wait, true)
	else:
		var h: = _rand(m_hit)
		if h != "":
			_play(h, false)
	_ko_until = now() + ms
	_ko_timer_active = true

func tick_timers() -> void :
	_skill_tick()
	if not _ko_timer_active or now() < _ko_until:
		return
	_ko_timer_active = false
	if is_player:
		var was_down: = down
		down = false
		if dead:
			busy = false
			return
		if was_down and named.has("wakeup"):
			_one_shot("wakeup")
		elif stunned and _hitr("stun") != "":
			_play(_hitr("stun"), true)
		else:
			busy = false
			_rest()
		return
	down = false
	if dead:
		return
	if m_wakeup != "":
		_play(m_wakeup, false, func():
			busy = false
			if not dead and m_idle != "":
				_play(m_idle, true))
	else:
		busy = false
		if m_idle != "":
			_play(m_idle, true)

func die(from_spawn: = false) -> void :
	if ap == null:
		return
	if from_spawn:
		_first = true
	_ko_timer_active = false
	_sk = {}
	busy = false
	if is_player:
		dead = true
		_overlay_stop()
		var lying: = down
		down = false
		stunned = false
		var dd: = _hitr("down_die") if lying else ""
		if dd != "":
			_play(dd, false)
			return
		if not named.has("die"):
			ap.pause()
			return
		_play("die", false, func():
			if named.has("die_loop"):
				_play("die_loop", true))
		return
	if mnt:
		_mount_die()
	var c: = m_down_die if down and m_down_die != "" else m_die
	down = false
	dead = true
	if c == "":
		ap.pause()
		return
	_play(c, false, func():
		if m_die_loop != "":
			_play(m_die_loop, true))

func revive() -> void :
	if not dead:
		return
	dead = false
	busy = false
	down = false
	stunned = false
	_ko_timer_active = false
	if is_player:
		_rest()
	elif m_idle != "":
		_play(m_idle, true)






func attach_mount(p_mnt: AnimationPlayer) -> void :
	detach_mount()
	mnt = p_mnt
	if mnt == null:
		return
	mnt.deterministic = false
	mnt.animation_finished.connect(_on_mnt_finished)
	var r_die: = p_re("(^|_|\\s)die$")
	for n in mnt.get_animation_list():
		var name: = String(n)
		var t: = name.to_lower()
		if t.contains("stand"): mc.idle.append(name)
		elif t.contains("walk"): mc.walk.append(name)
		elif t.contains("run"): mc.run.append(name)
		elif is_player:
			if t.contains("damage"): mc.damage = name
		elif t.contains("die_loop"): mc.die_loop = name
		elif not t.contains("_rm") and r_die.search(t): mc.die = name
	if not is_player:
		mc.idle.sort()
	if mc.walk.is_empty():
		mc.walk = mc.run
	for role in ["idle", "walk", "run"]:
		for c in mc[role]:
			p_set_loop(mnt.get_animation(c), Animation.LOOP_LINEAR)
	_mfirst = true
	_mount_loop("idle")

func detach_mount() -> void :
	if mnt and is_instance_valid(mnt) and mnt.animation_finished.is_connected(_on_mnt_finished):
		mnt.animation_finished.disconnect(_on_mnt_finished)
	mnt = null
	mc = {"idle": [], "walk": [], "run": [], "damage": "", "die": "", "die_loop": ""}
	_mcur = ""
	_mdmg = {}
	_mrole = "idle"

func _mplay(clip: String, loop: bool) -> void :
	if mnt == null or clip == "" or not mnt.has_animation(clip):
		return
	p_set_loop(mnt.get_animation(clip), Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE)
	var blend: = BLEND
	if _mfirst or now() < snap_until_ms:
		blend = 0.0
	_mfirst = false
	_mcur = clip
	mnt.play(clip, blend)
	mnt.seek(0.0, blend == 0.0)

func _mount_loop(role: String) -> void :
	_mrole = role
	if mnt == null:
		return
	if not _mdmg.is_empty():
		if now() < float(_mdmg.until):
			return
		_end_mount_dmg()
	var l: Array = mc.get(role, [])
	if l.size() > 0 and _mcur != l[0]:
		_mplay(l[0], true)


func _mount_hit() -> void :
	var dmg: String = mc.damage
	if mnt == null or dmg == "" or not mnt.has_animation(dmg):
		return
	var resume: = _mcur if _mdmg.is_empty() else str(_mdmg.resume)
	var pos: = mnt.current_animation_position if _mdmg.is_empty() and mnt.is_playing() else float(_mdmg.get("pos", 0.0))
	var t0: = now() if _mdmg.is_empty() else float(_mdmg.t0)
	p_set_loop(mnt.get_animation(dmg), Animation.LOOP_NONE)
	mnt.play(dmg, BLEND)
	mnt.seek(0.0, false)
	_mdmg = {"resume": resume, "pos": pos, "t0": t0, "until": now() + mnt.get_animation(dmg).length * 1000.0}
	_mcur = dmg

func _end_mount_dmg() -> void :
	var o: = _mdmg
	_mdmg = {}
	_mcur = ""
	if mnt == null or str(o.get("resume", "")) == "" or not mnt.has_animation(o.resume):
		_mount_loop(_mrole)
		return
	var ln: = mnt.get_animation(o.resume).length
	mnt.play(o.resume, 0.0)
	mnt.seek(fmod(float(o.pos) + (now() - float(o.t0)) / 1000.0, maxf(ln, 0.001)), true)
	_mcur = o.resume
	_mount_loop(_mrole)

func _on_mnt_finished(name: StringName) -> void :
	var n: = String(name)
	if not _mdmg.is_empty() and n == str(mc.damage):
		_end_mount_dmg()
		return
	if n != "" and n == str(mc.die) and _mcur == n and str(mc.die_loop) != "":
		_mplay(mc.die_loop, true)

func _mount_die() -> void :
	_mdmg = {}
	if str(mc.die) == "":
		mnt.pause()
		return
	_mplay(mc.die, false)




func ride_start(p_mnt: AnimationPlayer) -> void :
	riding = true
	attach_mount(p_mnt)
	_sk = {}
	busy = false
	_ride_lib()
	if not dead:
		_ride_clip(false)


func ride_stop() -> void :
	riding = false
	detach_mount()
	if not dead:
		ap.speed_scale = 1.0
		_rest()



func _ride_lib() -> void :
	if not _ride.is_empty() or ap == null:
		return
	var lib: = _retarget_lib("ride", "res://assets/anims/%s.glb" % ("ride_w" if female else "ride_m"))
	if lib == "":
		return
	for n in ap.get_animation_library(lib).get_animation_list():
		var s: = String(n)
		var i: = s.rfind("ride_")
		_ride[s.substr(i) if i >= 0 else s] = lib + "/" + s



func set_stalling(on: bool, instant: = false) -> void :
	if stalling == on:
		return
	stalling = on
	if ap == null or dead:
		return
	busy = false
	_sk = {}
	if on:
		if instant or not ap.has_animation("sit"):
			_sit_hold()
		else:
			_play("sit", false, func():
				if stalling:
					_sit_hold())
	elif ap.has_animation("sit_stand"):
		_play("sit_stand", false, func():
			if not stalling:
				_rest())
	else:
		_rest()

func _sit_hold() -> void :
	if ap.has_animation("sit_breath"):
		_play("sit_breath", true)
	elif ap.has_animation("sit"):
		_play("sit", false)
		ap.seek(ap.get_animation("sit").length, true)


func _ride_clip(moving: bool) -> void :

	var c: String = _ride.get(("ride_walk" if _ride.has("ride_walk") else "ride_run") if moving else "ride_stand", "")
	if c != "":
		if cur != c:
			_play(c, true)
		return
	if named.has("sit_breath"):
		if cur != "sit_breath":
			_play("sit_breath", true)
	elif named.has("sit") and cur != "sit":
		_play("sit", false)
		ap.seek(ap.get_animation("sit").length, true)


var _p18u_blend: = -1.0

func p18u_idle() -> void :
	if ap == null or dead or busy:
		return
	ap.speed_scale = 0.0
	_p18u_blend = 0.0
	if is_player:
		if riding:
			_mount_loop("idle")
			_ride_clip(false)
		else:
			turning = false
			ge = 0.0
			_loop_state("idle")
	elif m_idle != "" and cur != m_idle:
		_play(m_idle, true)
	if mnt:
		mnt.speed_scale = 1.0
		_mount_loop("idle")
	ap.speed_scale = 1.0
	_p18u_blend = -1.0

func p18u_is_idle() -> bool:
	if not is_player:
		return m_idle != "" and cur == m_idle
	return cur.contains("idle") or cur.contains("stand") or cur.contains("ready")


func p19g_is_loco() -> bool:
	if ap == null or busy or dead:
		return false
	if is_player:
		if riding or stalling:
			return false
		return cur in _f("run") or cur in _f("walk")
	return (m_run != "" and cur == m_run) or (m_walk != "" and cur == m_walk)


func p21_cancel_swing() -> void :
	if ap == null or dead or not busy:
		return
	_gen += 1
	busy = false
	_rest()








static var _p91b_q: Array = []
static var _p91b_busy: = false
static var _p91b_pending: = {}

func p91b_prewarm(groups: Array) -> void :
	if ap == null:
		return
	var prefix: = ""
	for n in ap.get_animation_list():
		var a: = ap.get_animation(n)
		if a.get_track_count() > 0:
			prefix = String(a.track_get_path(0)).split(":")[0]
			break
	for g in groups:
		var def: = skill_def(str(g))
		var clip = def.get("clip")
		if not clip is Dictionary:
			continue
		var glb: = str(clip.get("woman" if female else "man", ""))
		if glb == "":
			continue
		var res: = "res://assets/" + glb
		var key: = prefix + "|" + res
		if _lib_cache.has(key) or _p91b_pending.has(key) or not ResourceLoader.exists(res):
			continue
		_p91b_pending[key] = true
		_p91b_q.append([key, res, prefix])
	_p91b_next()

func _p91b_next() -> void :
	EntAnim.p152_next()

func _p91b_done(key: String, lib: AnimationLibrary) -> void :
	_p91b_busy = false
	_p91b_pending.erase(key)
	if lib != null and not _lib_cache.has(key):
		p_lru_put(key, lib)
	_p91b_next()


static func _p91b_build(res: String, prefix: String) -> AnimationLibrary:
	return p_lib_from(ResourceLoader.load(res, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP), prefix)


static func p_lib_from(ps, prefix: String) -> AnimationLibrary:
	p_dbg_lib[0 if ps is PackedScene else 1] += 1
	if not (ps is PackedScene):
		return null
	var inst: Node = (ps as PackedScene).instantiate()
	var sap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	var lib: = AnimationLibrary.new()
	if sap:
		for n in sap.get_animation_list():
			var a: Animation = sap.get_animation(n).duplicate()
			for t in range(a.get_track_count() - 1, -1, -1):
				var tp: = String(a.track_get_path(t))
				var bone: = tp.split(":")[1] if tp.contains(":") else tp.get_slice("/", tp.get_slice_count("/") - 1)
				if bone == "" or bone == "skill_anim":
					a.remove_track(t)
					continue
				a.track_set_path(t, NodePath(prefix + ":" + bone))
			lib.add_animation(n, a)
	inst.free()
	return lib







var p116_npc: = false
var p116_idles: Array = []
var p116_next: = 0.0
static var _p116_map: = {}

func p116_npc_setup(model_key: String) -> void :
	p116_npc = true
	if _p116_map.is_empty():
		var p: = "res://data/npc_motion.json"
		var j = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
		_p116_map = j if j is Dictionary else {"_none": true}
	var m = _p116_map.get(model_key.to_lower(), _p116_map.get(model_key))
	var file: = _p122_file(model_key)
	if not (m is Dictionary) and file != "":
		m = _p116_map.get(file)
	if m is Dictionary:
		var c0: = str(m.get("0", ""))
		if c0 != "" and ap.has_animation(c0):
			m_idle = c0
		for k in ["122", "61", "81"]:
			var c: = str(m.get(k, ""))
			if c != "" and c != m_idle and ap.has_animation(c) and not (c in p116_idles):
				p116_idles.append(c)
	if m_idle == "":
		var all: = ap.get_animation_list()
		if all.size() == 1:
			m_idle = String(all[0])
	if m_idle != "":
		p_set_loop(ap.get_animation(m_idle), Animation.LOOP_LINEAR)
	p116_next = now() + 10000.0 + float(randi() % 5000)
	if _p122_fx.is_empty():
		var fp: = "res://data/npc_fx.json"
		var fj = JSON.parse_string(FileAccess.get_file_as_string(fp)) if FileAccess.file_exists(fp) else null
		_p122_fx = fj if fj is Dictionary else {"_none": true}
	var rows = _p122_fx.get(file, _p122_fx.get(model_key.to_lower()))
	if rows is Array and m is Dictionary:
		for r in rows:
			var c: = str(m.get(str(r.get("motion", "")), ""))
			if c != "":
				if not p122_clip_fx.has(c):
					p122_clip_fx[c] = []
				p122_clip_fx[c].append(r)


func p116_tick() -> bool:
	if p116_idles.is_empty() or dead:
		return false
	var t: = now()
	if t < p116_next:
		return false
	p116_next = t + 10000.0 + float(randi() % 5000)
	if m_idle == "" or cur != m_idle:
		return false
	busy = true
	var pick: String = p116_idles[randi() % p116_idles.size()]
	if p122_clip_fx.has(pick):
		_p122_fire(p122_clip_fx[pick])
	_play(pick, false, func() -> void :
		busy = false
		if not dead:
			_play(m_idle, true))
	return true



static var _p122_fx: = {}
static var _p122_mm: = {}
var p122_clip_fx: = {}

static func _p122_file(model_key: String) -> String:
	if _p122_mm.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/modelmap.json"))
		_p122_mm = (j.get("models", j) if j is Dictionary else {"_none": true})
	var e = _p122_mm.get(model_key)
	return str(e.get("file", "")).to_lower() if e is Dictionary else ""

func _p122_fire(rows: Array) -> void :
	var ent: Node = ap.get_parent()
	while ent != null and ent.get("kind") == null:
		ent = ent.get_parent()
	if ent == null or not ent.is_inside_tree():
		return
	for r in rows:
		var rr: Dictionary = r
		var eid: = ent.get_instance_id()
		ent.get_tree().create_timer(float(rr.get("atMs", 0)) / 1000.0).timeout.connect( func() -> void :
			var e2 = instance_from_id(eid)
			if e2 == null or not is_instance_valid(e2) or dead:
				return
			var SF = load("res://scripts/fx/skill_fx.gd")
			var at: Array = SF.attach(e2, rr.get("bone"))
			var rot: Array = rr.get("rot", [0, 0, 0])
			FxPlayer.play(str(rr.fx), at[0], {"loop": false, "duration_ms": 3000.0, "frame": at[1], 
				"post_rot": Vector3(float(rot[0]), float(rot[1]), float(rot[2]))}))






static var _p152_at: = 0

static func p152_next() -> void :
	if _p91b_busy and Time.get_ticks_msec() - _p152_at < 20000:
		return
	if _p91b_q.is_empty():
		_p91b_busy = false
		return
	if not _p_lib_cur.is_empty():
		return
	_p91b_busy = true
	_p152_at = Time.get_ticks_msec()
	var it: Array = _p91b_q.pop_front()


	if not ResourceLoader.exists(str(it[1])):
		p152_done.call_deferred(str(it[0]), null)
		return
	ResourceLoader.load_threaded_request(str(it[1]), "", false, ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	_p_lib_cur = it
	(Engine.get_main_loop() as SceneTree).process_frame.connect(p_lib_poll, CONNECT_ONE_SHOT)

static func p152_done(key: String, lib: AnimationLibrary) -> void :
	_p91b_busy = false
	_p91b_pending.erase(key)
	if lib != null and not _lib_cache.has(key):
		p_lru_put(key, lib)
	p152_next()


var p208_wing: = ""

func p208_set_wing(res: String) -> void :
	var clip: = ""
	if res != "" and ap != null:
		var lib: = _retarget_lib("wing_" + res.get_file().get_basename(), res)
		if lib != "" and ap.has_animation(lib + "/run"):
			clip = lib + "/run"
			p_set_loop(ap.get_animation(clip), Animation.LOOP_LINEAR)
	if clip == p208_wing:
		return
	var was_run: = cur != "" and _f("run").has(cur)
	p208_wing = clip
	if was_run and not busy and not dead and not riding:
		_loop_state("run")


const P215_IDLE: = {"inca01_ani": true}






static func p287_loco_body(style: String) -> String:
	if LOCO.has(style):
		return style
	var PB = load("res://scripts/ui/login/preset_body.gd")
	var b: = str(PB.BASES.get(PB.race_of(style) + "|" + PB.gender_of(style), ""))
	return b if LOCO.has(b) else style





const P419_NON_ATTACK: = {"mob_bonelord": ["attack03"], "mob_ivy": ["attack08"], "mob_kerberos": ["attack04"], 
	"mob_tahomet": ["attack03"]}
var p419_auto: Array = []

func p419_auto_pool(model_key: String) -> Array:
	var bad: Array = P419_NON_ATTACK.get(model_key, [])
	if bad.is_empty():
		return []
	var out: Array = []
	for a in m_attack:
		var t: = String(a).to_lower()
		var skip: = false
		for b in bad:
			if t == str(b) or t.ends_with("/" + str(b)) or t.ends_with("_" + str(b)):
				skip = true
		if not skip:
			out.append(a)
	return out


static var now_override: = -1.0



static func p420_b_timing(group: String) -> bool:
	return false





const P_MOB_CUT_MS: = 300.0
var p_mob_act: = false








const P_PF_STANCE: = {"sword": "sword", "blade": "sword", "glavie": "spear", "spear": "spear", "bow": "bow", 
	"eu_tsword": "tsword", "eu_axe": "dual", "eu_dagger": "dagger", "eu_darkstaff": "darkstaff", "eu_tstaff": "tstaff", 
	"eu_staff": "staff", "eu_harp": "harp", "eu_sword": "warrior_onehand", "eu_crossbow": "rog_bow"}
const P_PF_CAP: = 700
const P_PF_CAP_LOW: = 160
static var p_pf_groups: = {}
static var p_pf_low: = -1

func p_cast_prefetch(wt: String) -> void :
	var st: String = P_PF_STANCE.get(wt, "")
	if st == "" or ap == null or not is_player:
		return
	if p_pf_low < 0:
		p_pf_low = 1 if load("res://scripts/settings_store.gd").p_low_ram() else 0
	if _lib_cache.size() + _p91b_q.size() >= mini(P_PF_CAP_LOW if p_pf_low == 1 else P_PF_CAP, p_lru_cap() - 100):
		return
	if not p_pf_groups.has(st):
		skill_def("")
		var out: Array = []
		for g in SKILLS:
			var d: Dictionary = SKILLS[g]
			if str(d.get("stance", "")) == st and d.get("clip") is Dictionary:
				out.append(g)
		p_pf_groups[st] = out
	p91b_prewarm(p_pf_groups[st])

const AnimNativeS: = preload("res://scripts/anim_native.gd")
var p_nat_libs: = {}




static func p_set_loop(a: Animation, lm: Animation.LoopMode) -> void :
	if a != null and a.loop_mode != lm:
		a.loop_mode = lm





static var p_rx: = {}
static var p_lc_cache: = {}
var p_ent_ref: WeakRef = null

static func p_re(pat: String) -> RegEx:
	var r = p_rx.get(pat)
	if r == null:
		r = RegEx.create_from_string(pat)
		p_rx[pat] = r
	return r

func p_lib_clips(lib: String) -> Array:
	var al: = ap.get_animation_library(lib)
	var k: = "%s|%d" % [lib, al.get_instance_id()]
	var c = p_lc_cache.get(k)
	if c != null:
		return c
	var shots: Array = []
	var rdy: = ""
	var wait: = ""
	var r_shot: = p_re("(_|^)shot(_\\d+)?$")
	var r_rw: = p_re("(_|^)(ready|wait)$")
	var r_wait: = p_re("(_|^)wait$")
	for n in al.get_animation_list():
		if r_shot.search(n): shots.append(lib + "/" + n)
		if rdy == "" and r_rw.search(n): rdy = lib + "/" + n
		if wait == "" and r_wait.search(n): wait = lib + "/" + n
	c = [shots, rdy, wait]
	p_lc_cache[k] = c
	return c

func p_logs() -> bool:
	if p_ent_ref == null:
		return true
	var e = p_ent_ref.get_ref()
	return e == null or bool(e.get("is_self"))

static var p_dbg_lib: = [0, 0]






static var _p_lib_cur: Array = []

static func p_lib_poll() -> void :
	if _p_lib_cur.is_empty():
		return
	var it: Array = _p_lib_cur
	var res: = str(it[1])
	if ResourceLoader.load_threaded_get_status(res) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		(Engine.get_main_loop() as SceneTree).process_frame.connect(p_lib_poll, CONNECT_ONE_SHOT)
		return
	_p_lib_cur = []
	var ps = ResourceLoader.load_threaded_get(res)
	WorkerThreadPool.add_task( func() -> void :
		var lib: = EntAnim.p_lib_from(ps, str(it[2]))
		EntAnim.p152_done.call_deferred(str(it[0]), lib))








const P_LRU_CAP: = 900
const P_LRU_CAP_LOW: = 300
const P_LRU_FREE_REFS: = 3

static func p_lru_cap() -> int:
	if p_pf_low < 0:
		p_pf_low = 1 if load("res://scripts/settings_store.gd").p_low_ram() else 0
	return P_LRU_CAP_LOW if p_pf_low == 1 else P_LRU_CAP

static func p_lru_put(key: String, lib: AnimationLibrary) -> void :
	_lib_cache[key] = lib
	if _lib_cache.size() > p_lru_cap():
		p_lru_trim(p_lru_cap())

static func p_lru_touch(key: String) -> void :
	if not _lib_cache.has(key):
		return
	var v = _lib_cache[key]
	_lib_cache.erase(key)
	_lib_cache[key] = v


static func p_lru_trim(keep: int) -> int:
	var n: = 0
	for k in _lib_cache.keys():
		if _lib_cache.size() <= keep:
			break
		var lib = _lib_cache[k]
		if lib == null or (lib as RefCounted).get_reference_count() <= P_LRU_FREE_REFS:
			_lib_cache.erase(k)
			n += 1
	return n
