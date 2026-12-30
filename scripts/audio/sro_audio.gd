class_name SroAudio
extends Node










static var instance: SroAudio = null

const SND: = "res://assets/audio/vsro/sounds/"
const MUS: = "res://assets/audio/vsro/music/"
const POOL_SFX: = 20
const POOL_FOOT: = 6
const POOL_AMB: = 4

var main: Node
var web: = {}
var v: = {}
var eng: = {}
var enabled: = true
var _sfx: Array[AudioStreamPlayer] = []
var _foot: Array[AudioStreamPlayer] = []
var _amb: Array[AudioStreamPlayer] = []
var _cache: = {}
var _loading: = {}
var _timed: Array = []
var _cd: = {}
var _rng: = RandomNumberGenerator.new()
var stats: = {"plays": 0, "foot": 0}
var _stats_at: = 0.0

class Handle extends RefCounted:
	var cancelled: = false
	var player: AudioStreamPlayer
	func cancel() -> void :
		cancelled = true
		if player != null and player.playing:
			player.stop()

func _ready() -> void :
	instance = self
	_rng.randomize()
	web = JSON.parse_string(FileAccess.get_file_as_string("res://data/audio.json"))
	v = JSON.parse_string(FileAccess.get_file_as_string("res://data/audio_vsro.json"))
	eng = web.engine
	for i in POOL_SFX:
		_sfx.append(_mk_player("SFX"))
	for i in POOL_FOOT:
		_foot.append(_mk_player("Footsteps"))
	for i in POOL_AMB:
		_amb.append(_mk_player("SFX"))
	for i in 2:
		_mus.append(_mk_player("Music"))
	for per in [v.foot.walk, v.foot.run]:
		for arr in per.values():
			for f in arr:
				_request(str(f))
	for k in ["click", "open", "close", "levelup", "pickup"]:
		for f in v.ui.get(k, []):
			_request(str(f))
	get_tree().node_added.connect(_on_node_added)
	_hook_buttons.call_deferred(get_tree().root)

func _hook_buttons(n: Node) -> void :
	_on_node_added(n)
	for c in n.get_children():
		_hook_buttons(c)

func _mk_player(bus: String) -> AudioStreamPlayer:
	var p: = AudioStreamPlayer.new()
	p.bus = bus if AudioServer.get_bus_index(bus) >= 0 else "Master"
	add_child(p)
	return p

func _now() -> float:
	return float(Time.get_ticks_msec())


static var log_play: = false
func play(file: String, gain: = 1.0, delay_ms: = 0.0, bus: = "SFX") -> Handle:
	if log_play and file != "" and bus == "SFX":
		print("JOBSRO snd t=%d %s gain %.2f +%d ms" % [Time.get_ticks_msec(), file.get_file(), gain, delay_ms])
	if not enabled or file == "" or gain <= 0.001:
		return null
	var h: = Handle.new()
	if _cache.has(file):
		_schedule(file, gain, delay_ms, bus, h)
	else:
		_request(file)
		if _loading.has(file):
			_loading[file].append([gain, delay_ms, bus, h])
	return h

func _request(file: String) -> void :
	if _cache.has(file) or _loading.has(file):
		return
	var path: = p_src(file)
	if not ResourceLoader.exists(path):
		_cache[file] = null
		return
	_loading[file] = []
	ResourceLoader.load_threaded_request(path)

func _schedule(file: String, gain: float, delay_ms: float, bus: String, h: Handle) -> void :
	if delay_ms <= 0.0:
		_start(file, gain, bus, h)
	else:
		_timed.append([_now() + delay_ms, file, gain, bus, h])

func _start(file: String, gain: float, bus: String, h: Handle, pool: Array = []) -> void :
	var st = _cache.get(file)
	if st == null or (h != null and h.cancelled):
		return
	if pool.is_empty():
		pool = _foot if bus == "Footsteps" else _sfx
	var p: AudioStreamPlayer = null
	var oldest: = INF
	for q in pool:
		if not q.playing:
			p = q
			break
		var t: = float(q.get_meta("t0", 0.0))
		if t < oldest:
			oldest = t
			p = q
	p.stop()
	p.stream = st
	p.volume_db = linear_to_db(clampf(gain, 0.0001, 4.0)) + p_gain_db(file, st)
	p.set_meta("t0", _now())
	p.play()
	stats.plays += 1
	if bus == "Footsteps":
		stats.foot += 1
	if h != null:
		h.player = p

func _process(_dt: float) -> void :
	var t0: = Time.get_ticks_usec()
	if not _loading.is_empty():
		for file in _loading.keys():
			var path: String = p_src(file)
			var s: = ResourceLoader.load_threaded_get_status(path)
			if s == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				continue
			_cache[file] = ResourceLoader.load_threaded_get(path) if s == ResourceLoader.THREAD_LOAD_LOADED else null
			for q in _loading[file]:
				_schedule(file, q[0], q[1], q[2], q[3])
			_loading.erase(file)
	if not _timed.is_empty():
		var now: = _now()
		var keep: Array = []
		for t in _timed:
			if now >= float(t[0]):
				_start(t[1], t[2], t[3], t[4])
			else:
				keep.append(t)
		_timed = keep
	_zone_tick()
	_foot_tick()
	_stand_tick()
	Bench.padd("audio", Time.get_ticks_usec() - t0)
	if _now() >= _stats_at:
		_stats_at = _now() + 10000.0
		print("JOBSRO audio set %s music %s plays %d foot %d cached %d loading %d" % [_set_name, _mus_name if _mus_name != "" else "-", 
			stats.plays, stats.foot, _cache.size(), _loading.size()])

func set_enabled(on: bool) -> void :
	enabled = on
	if not on:
		for p in _sfx + _foot + _amb + _mus:
			p.stop()
		_mus_name = ""
		_set_idx = -2


func _self():
	return main.get("self_ent") if main != null else null

func is_self(e) -> bool:
	return e != null and e == _self()

func gain_at(x: float, z: float) -> float:
	var s = _self()
	if s == null:
		return 0.0
	return maxf(0.0, 1.0 - Vector2(x - s.bx, z - s.bz).length() / float(eng.maxDistU))

func gain_of(e) -> float:
	if e == null or not is_instance_valid(e):
		return 0.0
	return 1.0 if is_self(e) else gain_at(e.bx, e.bz)

func _pick(arr) -> String:
	if not (arr is Array) or arr.is_empty():
		return ""
	return str(arr[_rng.randi() % arr.size()])

func _pp(arr, gain: float, delay_ms: = 0.0, bus: = "SFX") -> Handle:
	return play(_pick(arr), gain, delay_ms, bus)

func _cool(key: String, ms: float) -> bool:
	var now: = _now()
	p_cd_prune(now)
	if now < float(_cd.get(key, 0.0)):
		return false
	_cd[key] = now + ms
	return true


func _style(e) -> String:
	if e.get("chr") != null and str(e.chr.style) != "":
		return str(e.chr.style)
	return str(e.model_key)


func _bank(e) -> Dictionary:
	if e.kind == "player":
		return v.bodies.get(_style(e), {})
	var mk: = str(e.model_key)
	var b = v.mobs.get(mk)
	if b == null and mk.contains("_clon"):
		b = v.mobs.get(mk.get_slice("_clon", 0))
	if b == null and mk.ends_with("_champ"):
		b = v.mobs.get(mk.trim_suffix("_champ"))
	return b if b is Dictionary else {}

func damage_voice(e, crit: bool) -> void :
	if e == null or not _cool("dmg:%d" % e.get_instance_id(), float(eng.dmgVoiceCdMs)):
		return
	if e.kind == "player" and str(e.get("mount_key")) != "":
		play(_r("cos_horse_moan%d.ogg" % (1 + _rng.randi() % 2)), gain_of(e))
		return
	var b: = _bank(e)
	var arr = b.get("moan_c") if crit and not (b.get("moan_c", []) as Array).is_empty() else b.get("moan_n")
	_pp(arr, gain_of(e))

func avoid_voice(e) -> void :
	if e != null and _cool("avoid:%d" % e.get_instance_id(), 400.0):
		_pp(_bank(e).get("avoid"), gain_of(e))

func death(e) -> void :
	if e == null:
		return
	var b: = _bank(e)
	var g: = gain_of(e)
	_pp(b.get("die"), g)
	_pp(b.get("thud"), g, float(eng.deathThudMs))

func attack_shout(e) -> void :
	if e == null or e.kind == "player" or not _cool("shout:%d" % e.get_instance_id(), float(eng.shoutCdMs)):
		return
	var b: = _bank(e)
	_pp(b.get("shout1") if not (b.get("shout1", []) as Array).is_empty() else b.get("shout2"), gain_of(e))

var _stand_next: = {}
var _stand_tick_at: = 0.0
func _stand_tick() -> void :
	var now: = _now()
	if now < _stand_tick_at or main == null:
		return
	_stand_tick_at = now + 1000.0
	var n: = 0
	var ents: Dictionary = main.get("ents")
	for id in ents:
		var e = ents[id]
		if e == null or e.kind != "monster" or e.dead or e._moving:
			continue
		var k: int = e.get_instance_id()
		if not _stand_next.has(k):
			_stand_next[k] = now + _rng.randf_range(2000.0, 14000.0)
			continue
		if now < float(_stand_next[k]):
			continue
		_stand_next[k] = now + _rng.randf_range(6000.0, 14000.0)
		var g: = gain_of(e)
		if g > 0.01 and n < 2 and _pp(_bank(e).get("stand"), g) != null:
			n += 1


const WKEY: = {"sword": "SWORD", "blade": "BLADE", "spear": "SPEAR", "glavie": "SPEAR", "bow": "BOW", 
	"unarmed": "PUNCH", "eu_sword": "EUSWORD", "eu_tsword": "TSWORD", "eu_axe": "DUELAXE", "eu_dagger": "DAGGER", 
	"eu_crossbow": "CROSSBOW", "eu_darkstaff": "WAND", "eu_staff": "WAND", "eu_tstaff": "STAFF", "eu_harp": "HARP"}

func _w(wt: String) -> Dictionary:
	return v.weapons.get(WKEY.get(wt, "PUNCH"), v.weapons.get("PUNCH", {}))



static var _bz_script: Script = null
static var _dv_script: Script = null
func _hwan(src) -> bool:
	if src == null or src.get("kind") != "player":
		return false
	if _bz_script == null:
		_bz_script = load("res://scripts/berserk.gd")
	var inst = _bz_script.get("instance") if _bz_script != null else null
	return inst != null and inst.on_ids.has(int(src.id))


func swing(src, wt: String, crit: = false) -> void :
	if src == null:
		return
	var g: = gain_of(src)
	if src.kind != "player":
		_pp(_bank(src).get("swing"), g * 0.7)
		return
	var w: = _w(wt)
	var arr = w.get("hw_swing") if _hwan(src) and not (w.get("hw_swing", []) as Array).is_empty() else\
	(w.get("swing2") if crit and not (w.get("swing2", []) as Array).is_empty() else w.get("swing1"))
	_pp(arr, g * 0.7)


func auto_impact(src, dst, wt: String, crit: bool, blocked: bool, delay_ms: = 0.0) -> void :
	var g: = gain_of(src if src != null else dst)
	if blocked:


		var sb: = _buff_block_sound(dst)
		if not sb.is_empty():
			_pp(sb, g, delay_ms)
			return
		var w0: = _w(wt)
		_pp(w0.get("block") if not (w0.get("block", []) as Array).is_empty() else v.block_melee, g, delay_ms)
		return
	var hw: bool = src != null and src.kind == "player" and _hwan(src)
	if src != null and src.kind != "player":
		_pp(_bank(src).get("dmg"), g, delay_ms)
		if crit:
			_pp(v.crit, g, delay_ms)
		return
	var w: = _w(wt)
	if hw:
		_pp(w.get("hw_dmg"), g, delay_ms)
		if crit:
			_pp(v.hw_crit, g, delay_ms)
		return
	var tgt: = "n"
	if dst != null and dst.kind == "monster" and (str(dst.model_key).contains("unique") or str(dst.model_key).ends_with("_champ")):
		tgt = "b"

	var all: Array = w.get("dmg", [])
	var pick: Array
	if crit:
		pick = all.filter( func(f): return str(f).contains("chit"))
		if pick.is_empty():
			pick = all.filter( func(f): return str(f).contains("hit2"))
	else:
		pick = all.filter( func(f): return str(f).contains("hit1") and not str(f).contains("chit"))
	var sized: = pick.filter( func(f): return str(f).get_basename().ends_with(tgt))
	if not sized.is_empty():
		pick = sized
	_pp(pick if not pick.is_empty() else all, g, delay_ms)
	if crit:
		_pp(v.crit, g, delay_ms)



func imbue_hit(src, dst, group: String) -> void :
	var el: = group.get_slice("_", 0)
	el = "light" if el == "lightning" else el
	var g: = 1.0 if is_self(src) else gain_of(dst)
	if el in ["fire", "cold", "light"]:
		play(_r("csk_%s_gigong_hit.ogg" % el), g)
		return
	skill_hit(dst, group, src)





func _r(name: String) -> String:
	if name.contains("/"):
		return name
	return str(v.byname.get(name.to_lower().replace(".wav", ".ogg"), ""))

func _grouped(sounds: Array) -> Array:
	var by: = {}
	for x in sounds:
		var k: = "%s|%s|%s|%s" % [x.get("on", ""), x.get("phase", x.get("group", "")), x.get("atMs", 0), x.get("voice", "sfx")]
		if not by.has(k):
			by[k] = []
		by[k].append(x)
	var out: Array = []
	for k in by:
		out.append(by[k][_rng.randi() % by[k].size()])
	return out

func _skill_sound(caster, x: Dictionary, gain: float, delay_ms: float, handles: Array) -> void :
	var h: Handle
	if x.get("voice") != null and caster != null and caster.kind == "player":
		h = _pp(v.bodies.get(_style(caster), {}).get(str(x.voice)), gain, delay_ms)
	else:
		h = play(_r(str(x.file)), gain, delay_ms)
	if h != null:
		handles.append(h)


static func _okt(g: Dictionary) -> bool:
	var ready: = float(g.get("readyMs", 0))
	return ready > 0.0 and float(g.get("castMs", 0)) > ready + 120.0

func skill_windup(caster, gid: String, g: Dictionary) -> Array:
	var hs: Array = []
	var gain: = de(caster)
	var arr = web.skillSounds.get(gid)
	if arr is Array:
		var okt: = _okt(g)
		for x in _grouped(arr):
			var on: = str(x.get("on", ""))
			var ph: = str(x.get("phase", ""))
			if on == "phase" and (ph == "HIT" or ph == "SHOT"):
				continue
			if on == "anim" and str(x.get("group", "")) == "shot" and okt:
				continue
			var delay: = 0.0
			if on == "anim":
				delay = (float(g.get("readyMs", 0)) if str(x.get("group", "")) == "shot" else 0.0) + float(x.get("atMs", 0))
			elif ph == "DEACT":
				delay = float(g.get("castMs", 0)) + float(g.get("actionMs", 0))
			_skill_sound(caster, x, gain, delay, hs)
		return hs
	var s = v.skills.get(gid)
	if s is Dictionary:
		_add(hs, _pp(s.activate, gain))
		for ph in s.phase:
			if ph in ["READY", "ACT_S", "ACT_OS", "WAIT"]:
				_add(hs, _pp(s.phase[ph], gain, float(g.get("readyMs", 0)) if ph == "WAIT" else 0.0))
		var end_at: = float(g.get("castMs", 0)) + float(g.get("actionMs", 0))
		for ph in s.end:
			_add(hs, _pp(s.end[ph], gain, end_at))
		if s.phase.has("DEACT"):
			_add(hs, _pp(s.phase.DEACT, gain, end_at))
	return hs




func buff_start(e, gid: String) -> void :
	if web.get("skillSounds", {}).get(gid) is Array:
		return
	var s = v.get("skills", {}).get(gid)
	if s is Dictionary:
		for ph in ["ACT_L", "ACT_OL"]:
			if s.phase.has(ph):
				_pp(s.phase[ph], de(e))

func _add(hs: Array, h) -> void :
	if h != null:
		hs.append(h)

func skill_fire(caster, gid: String, g: Dictionary) -> void :
	var gain: = de(caster)
	var arr = web.skillSounds.get(gid)
	if arr is Array:
		var okt: = _okt(g)
		var lead: = maxf(0.0, float(g.get("castMs", 0)) - float(g.get("readyMs", 0)))
		var hs: Array = []
		for x in _grouped(arr):
			var on: = str(x.get("on", ""))
			if on == "phase" and str(x.get("phase", "")) == "SHOT":
				_skill_sound(caster, x, gain, maxf(0.0, float(x.get("atMs", 0)) - lead), hs)
			elif on == "anim" and str(x.get("group", "")) == "shot" and okt:
				_skill_sound(caster, x, gain, float(x.get("atMs", 0)), hs)
		return
	var s = v.skills.get(gid)
	if s is Dictionary:
		_pp(s.swing1, gain)
		if not (s.swing2 as Array).is_empty():
			_pp(s.swing2, gain, 250.0)
		for ph in ["SHOT", "S_RETURN"]:
			if s.phase.has(ph):
				_pp(s.phase[ph], gain)


func skill_hit(dst, gid: String, src) -> void :
	var key: = "shit:%d" % (src.get_instance_id() if src != null else 0)
	var arr = web.skillSounds.get(gid)
	var f: = ""
	if arr is Array:
		var hits: Array = arr.filter( func(x): return str(x.get("on", "")) == "phase" and str(x.get("phase", "")) == "HIT")
		if not hits.is_empty():
			f = _r(str(hits[_rng.randi() % hits.size()].file))
	if f == "":
		var s = v.skills.get(gid)
		if s is Dictionary:
			f = _pick(s.dmg)
	if f == "" or not _cool(key, float(eng.skillHitThrottleMs)):
		return
	play(f, de(dst))



func monster_skill(mob, msk: String, cast_ms: float, contact_ms: float) -> void :
	if mob == null:
		return
	var g: = de(mob)
	var d = web.monsterSkillSounds.get(msk)
	if d is Dictionary and not (d.rows as Array).is_empty():
		for r in d.rows:
			var at: = contact_ms if str(r.where) == "contact" else cast_ms
			for f in r.sounds:
				play(_r(str(f)), g, at)
		return
	_pp(_bank(mob).get("swing"), g * 0.7, cast_ms)

func de(e) -> float:
	if e == null or not is_instance_valid(e):
		return 0.5
	return gain_of(e)


func level_up(e) -> void :
	_pp(v.ui.get("levelup"), gain_of(e))

func item_used(e, group_key: String) -> void :
	if group_key != "":
		_pp(v.ui.get("potion"), gain_of(e))

func pickup(e) -> void :
	_pp(v.ui.get("pickup"), 0.8 * gain_of(e))

var _drop_quiet_until: = 0.0
func zone_init() -> void :
	_drop_quiet_until = _now() + 1500.0

func ground_drop(d: Dictionary) -> void :
	if _now() < _drop_quiet_until:
		return
	var f: = ""
	if float(d.get("gold", 0)) > 0.0:
		f = str(v.ui.drop.get("GOLD", ""))
	elif d.get("seal") != null and str(d.get("seal")) != "":
		f = str(v.ui.drop.get("BOX", ""))
	else:
		f = str(v.ui.drop.get("BAG", ""))
	play(f, 0.8 * gain_at(float(d.get("x", 0)), float(d.get("z", 0))))

func revive(e) -> void :
	_pp(v.ui.get("revive"), gain_of(e))

func warp() -> void :
	_pp(v.ui.get("warp"), 1.0)

func ui_click() -> void :
	if _cool("click", 60.0):
		_pp(v.ui.get("click"), 0.8)

func ui_open() -> void :
	_pp(v.ui.get("open"), 0.8)

func ui_close() -> void :
	_pp(v.ui.get("close"), 0.8)



func elixir(kind: String) -> void :
	_pp(v.ui.get("elixir_" + kind), 0.9)

func ui_error() -> void :
	if _cool("uierr", 300.0):
		_pp(v.ui.get("error"), 0.8)

func _on_node_added(n: Node) -> void :
	if n is BaseButton and not n.has_meta("snd"):
		n.set_meta("snd", true)
		(n as BaseButton).pressed.connect(ui_click)


func hwan_change(on: bool) -> void :
	play(str(v.hwan.change if on else v.hwan["return"]))

func hwan_hit(crit: bool) -> void :
	pass

func devil_on(on: bool) -> void :
	play(str(v.devil.get("avatar_nasrun1_awake1" if on else "avatar_nasrun1_skill1_end1", "")))

func devil_equip(on: bool) -> void :
	play(str(v.devil.get("avatar_nasrun1_equip1" if on else "avatar_nasrun1_unequip1", "")))

func devil_timeout() -> void :
	play(str(v.devil.get("avatar_nasrun1_timeout1", "")))

func devil_activate() -> void :
	devil_on(true)

func _devil_self() -> bool:
	if _dv_script == null:
		_dv_script = load("res://scripts/devil.gd")
	var inst = _dv_script.get("instance") if _dv_script != null else null
	return inst != null and bool(inst.on)


var _mus: Array[AudioStreamPlayer] = []
var _mus_cur: = -1
var _mus_name: = ""
var _mus_fade: = {}
var _set_idx: = -2
var _set_name: = "-"
var _zone_at: = 0.0
var _amb_day: = true
var _amb_next: = {}

func _set_of(x: float, z: float) -> int:
	var rx: = int(floor((x + 38880.0) / 288.0))
	var rz: = int(floor((z + 26496.0) / 288.0))
	return int(v.region_set.get(str((rz << 8) | rx), -1))

func _zone_tick() -> void :
	var now: = _now()
	if now >= _zone_at:
		_zone_at = now + float(eng.musicThrottleMs)
		var idx: = -1
		var s = _self()
		var hud = main.get("hud") if main != null else null
		if enabled and s != null and hud != null and hud.is_visible_in_tree():
			idx = _set_of(s.bx, s.bz)
			if idx < 0:
				idx = _set_idx if _set_idx >= 0 else -1
		var day: = true
		var env = main.get("env_ctl") if main != null else null
		if env != null:
			day = bool(env.sun_visible)
		if idx != _set_idx or day != _amb_day:
			var music_changed: = idx != _set_idx
			_set_idx = idx
			_amb_day = day
			_set_name = str(v.zones[idx].name) if idx >= 0 else "-"
			if music_changed:
				_music_switch(str(v.zones[idx].music).get_basename() if idx >= 0 else "")
			_amb_restart()
	_amb_tick(now)
	var fade_ms: = float(eng.musicFadeS) * 1000.0
	for i in _mus_fade.keys():
		var f: Array = _mus_fade[i]
		var k: = clampf((now - float(f[2])) / fade_ms, 0.0, 1.0)
		var vv: = lerpf(float(f[0]), float(f[1]), k)
		_mus[i].volume_db = linear_to_db(maxf(0.0001, vv * float(eng.musicScale)))
		_mus[i].set_meta("v", vv)
		if k >= 1.0:
			_mus_fade.erase(i)
			if float(f[1]) <= 0.0:
				_mus[i].stop()

func _music_switch(name: String) -> void :
	if name == _mus_name:
		return
	_mus_name = name
	var now: = _now()
	if _mus_cur >= 0:
		_mus_fade[_mus_cur] = [float(_mus[_mus_cur].get_meta("v", 1.0)), 0.0, now]
	if name == "":
		_mus_cur = -1
		return
	var path: = MUS + name + ".ogg"
	if not ResourceLoader.exists(path):
		_mus_cur = -1
		return
	var i: = 1 - _mus_cur if _mus_cur >= 0 else 0
	var st = load(path)
	if st is AudioStreamOggVorbis:
		st.loop = true
	_mus[i].stream = st
	_mus[i].volume_db = linear_to_db(0.0001)
	_mus[i].set_meta("v", 0.0)
	_mus[i].play()
	_mus_fade[i] = [0.0, 1.0, now]
	_mus_cur = i

func _amb_list() -> Array:
	if _set_idx < 0:
		return []
	return v.zones[_set_idx].day if _amb_day else v.zones[_set_idx].night


func _amb_restart() -> void :
	for p in _amb:
		p.stop()
	_amb_next.clear()
	var li: = 0
	var lst: = _amb_list()
	for i in lst.size():
		var e: Dictionary = lst[i]
		if bool(e.loop) and li < _amb.size():
			_request(str(e.f))
			_amb[li].set_meta("loop_file", str(e.f))
			li += 1
		elif not bool(e.loop):
			_amb_next[i] = _now() + 1000.0 * _rng.randf_range(float(e.every[0]), float(e.every[1]))

func _amb_tick(now: float) -> void :
	if not enabled:
		return
	for p in _amb:
		var f: = str(p.get_meta("loop_file", ""))
		if f != "" and not p.playing and _cache.get(f) != null:
			var st = _cache[f]
			if st is AudioStreamOggVorbis:
				st = st.duplicate()
				st.loop = true
			elif st is AudioStreamWAV:
				st = p_wav_loop(st, f)
			p.stream = st
			p.volume_db = linear_to_db(0.6) + p_gain_db(f, st)
			p.play()
	var lst: = _amb_list()
	for i in _amb_next.keys():
		if now < float(_amb_next[i]) or i >= lst.size():
			continue
		var e: Dictionary = lst[i]
		play(str(e.f), 0.6)
		_amb_next[i] = now + 1000.0 * _rng.randf_range(float(e.every[0]), maxf(float(e.every[0]), float(e.every[1])))


var _surf: = PackedByteArray()
var _surf_bpv: = 2
var _surf_zone: = ""
var _pal_class: = PackedByteArray()
var _surf_task: = -1
var _surf_new: = PackedByteArray()
var _foot_state: = {}

func _zone_surfaces() -> void :
	var z: = str(main.get("zone_loaded"))
	if z == _surf_zone or _surf_task >= 0:
		return
	_surf_zone = z
	var zd: Dictionary = main.call("_zone_def", z)
	var pal: Array = zd.get("palette", [])
	var tiles: Dictionary = web.tileSurfaces
	_pal_class = PackedByteArray()
	_pal_class.resize(maxi(1, pal.size()))
	for i in pal.size():
		_pal_class[i] = int(tiles.get(str(pal[i]).get_basename().to_lower(), 0))
	var dir: = str(zd.get("dir", ""))
	_surf = PackedByteArray()
	var box: = [PackedByteArray()]
	p_surf_box = box
	_surf_task = WorkerThreadPool.add_task( func(): box[0] = FileAccess.get_file_as_bytes(dir + "/splat.bin"), false, "audio splat")

func surface_at(x: float, z: float) -> int:
	var t = main.get("terrain")
	if t == null or _surf.is_empty():
		return 0
	var cx: = int(floor((x - float(t.origin_x)) / float(t.cell)))
	var cz: = int(floor((z - float(t.origin_z)) / float(t.cell)))
	var cols: = int(t.cols)
	if cx < 0 or cz < 0 or cx > cols or cz > int(t.rows):
		return 0
	var i: = (cz * (cols + 1) + cx) * _surf_bpv
	if i >= _surf.size():
		return 0
	var tile: = _surf[i]
	return _pal_class[tile] if tile < _pal_class.size() else 0

static var _lcues: = {}
static func _loco_cues() -> Dictionary:
	if _lcues.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/loco_cues.json"))
		_lcues = j.get("bodies", {}) if j is Dictionary else {"-": {}}
	return _lcues

func _foot_tick() -> void :
	if main == null or main.get("terrain") == null or not enabled:
		return
	_zone_surfaces()
	if _surf_task >= 0 and WorkerThreadPool.is_task_completed(_surf_task):
		WorkerThreadPool.wait_for_task_completion(_surf_task)
		_surf_task = -1
		_surf = p_surf_box[0] if p_surf_box.size() == 1 else PackedByteArray()
		_surf_new = PackedByteArray()
		var t = main.get("terrain")
		_surf_bpv = maxi(1, _surf.size() / maxi(1, (int(t.cols) + 1) * (int(t.rows) + 1)))
	var s = _self()
	if s == null:
		return
	var fired: = 0
	var now: = _now()
	var ents: Dictionary = main.get("ents")
	var cues: Dictionary = web.movementCues
	var classes: Array = web.surfaceClasses
	var parity: = Engine.get_process_frames() & 1
	var idx: = -1
	for id in ents:
		if fired >= int(eng.footMaxPerFrame):
			break
		var e = ents[id]
		idx += 1
		if e != s and (idx & 1) != parity:
			continue
		if e == null or e.dead or e.anim == null or ( not e._moving and e != s):
			continue
		var dx: float = e.bx - s.bx
		var dz: float = e.bz - s.bz
		if dx * dx + dz * dz > 1600.0 or e.anim.ap == null:
			continue
		var clip: = str(e.anim.cur)
		var run: = clip.begins_with("run")


		var lk: = clip.substr(5) if clip.begins_with("loco/") else ""
		if lk != "":
			run = lk.ends_with("_7")
			if not run and not lk.ends_with("_1"):
				lk = ""
				clip = ""
		if not run and lk == "" and not clip.begins_with("walk"):
			_foot_state.erase(e.get_instance_id())
			continue
		var ap: AnimationPlayer = e.anim.ap
		var len_ms: = ap.current_animation_length * 1000.0
		if len_ms <= 0.0:
			continue
		var pos: = fmod(ap.current_animation_position * 1000.0, len_ms)
		var k: int = e.get_instance_id()
		var st: Array = _foot_state.get(k, [clip, pos, 0.0])
		var prev: = float(st[1]) if st[0] == clip else pos
		_foot_state[k] = [clip, pos, st[2]]
		if pos == prev:
			continue
		var riding: bool = e.kind == "player" and str(e.get("mount_key")) != ""
		var model: = str(e.mount_key) if riding else (_style(e) if e.kind == "player" else str(e.model_key))
		var times: Array = []
		if lk != "" and not riding:
			var lb: Dictionary = _loco_cues().get(model, {})
			var tl = lb.get(lk, [])
			if not (tl is Array) or tl.is_empty():
				tl = lb.get("default_7" if run else "default_1", [])
			times = tl if tl is Array else []
		else:
			var mc = cues.get(model)
			if not (mc is Dictionary):
				continue
			var n: = 7 if run else 1
			var set_ = mc.sets.get(clip.substr(clip.find("_") + 1) + ":%d" % n, mc.sets.get("default:%d" % n))
			if not (set_ is Dictionary):
				continue
			for c in set_.cues:
				times.append(float(c.atMs))
		var hit: = false
		for at_ in times:
			var at: = float(at_)
			if (prev < pos and at > prev and at <= pos) or (prev > pos and (at > prev or at <= pos)):
				hit = true
				break
		if not hit or now - float(st[2]) < float(eng.footMinGapMs):
			continue
		_foot_state[k][2] = now
		var arr = null
		if e.kind == "player" and not riding:
			if e == s and _devil_self():
				arr = v.devil.values().filter( func(f): return str(f).contains("mvnasrunmove"))
			else:
				var cls: String = str(classes[surface_at(e.bx, e.bz)]) if classes.size() > 0 else "DIRT"
				arr = (v.foot.run if run else v.foot.walk).get(cls, v.foot.walk.get("DIRT"))
		elif riding:
			var mb = v.get("mounts", {}).get(str(e.mount_key), v.get("mounts", {}).get("mount_c_horse1", {}))
			arr = mb.get("run" if run else "walk") if mb is Dictionary else null
		else:
			var b: = _bank(e)
			arr = b.get("run") if run and not (b.get("run", []) as Array).is_empty() else b.get("walk")
		var g: = float(eng.selfFootGain) if e == s else gain_at(e.bx, e.bz)
		if g < float(eng.footMinGain):
			continue
		if _pp(arr, g, 0.0, "Footsteps") != null:
			fired += 1



func _buff_block_sound(dst) -> Array:
	if dst == null or not is_instance_valid(dst) or dst.get("id") == null:
		return []
	var bf = load("res://scripts/fx/buff_fx.gd").instance
	if bf == null:
		return []
	var have = bf.buffs.get(int(dst.id))
	if not (have is Dictionary):
		return []
	for gid in have:
		var s = v.get("skills", {}).get(str(gid))
		if s is Dictionary and s.get("block") is Array and not (s.block as Array).is_empty():
			return s.block
	return []







func _exit_tree() -> void :
	if _surf_task >= 0:
		var ab = get_node_or_null("/root/Bench")
		if ab != null and ab.has_method("p20zf_crumb") and not WorkerThreadPool.is_task_completed(_surf_task):
			ab.p20zf_crumb("EXIT audio leaves its splat read to Bench")
		if ab != null and ab.has_method("p_orphan"):
			ab.p_orphan(_surf_task)
		else:
			WorkerThreadPool.wait_for_task_completion(_surf_task)
		_surf_task = -1
	if instance == self:
		instance = null


var p_surf_box: Array = []






const P_SNDW: = "res://assets/audio/vsro/sounds_wav/"
static var p_wav: = {}
static var p_wav_frames: = {}
static var p_wav_ok: = false

func p_wav_boot() -> void :
	if p_wav_ok:
		return
	p_wav_ok = true
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/audio_wav_gain.json")) if FileAccess.file_exists("res://data/audio_wav_gain.json") else null
	if j is Dictionary:
		p_wav = j.get("gain_db", {})
		p_wav_frames = j.get("frames", {})

func p_src(file: String) -> String:
	p_wav_boot()
	if p_wav_frames.has(file):
		var w: = P_SNDW + file.get_basename() + ".wav"
		if ResourceLoader.exists(w):
			return w
	var p_exact: = SND + file
	if ResourceLoader.exists(p_exact):
		return p_exact
	var p_ogg: = SND + file.get_basename() + ".ogg"
	if ResourceLoader.exists(p_ogg):
		return p_ogg
	var bn: = file.get_file()
	var p_root: = "res://assets/" + bn
	if ResourceLoader.exists(p_root):
		return p_root
	var p_root_ogg: = "res://assets/" + bn.get_basename() + ".ogg"
	if ResourceLoader.exists(p_root_ogg):
		return p_root_ogg
	return p_exact

func p_gain_db(file: String, st) -> float:
	if not (st is AudioStreamWAV):
		return 0.0
	p_wav_boot()
	return float(p_wav.get(file, 0.0))

func p_wav_loop(st: AudioStreamWAV, file: String) -> AudioStreamWAV:
	var w: = st.duplicate() as AudioStreamWAV
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = int(p_wav_frames.get(file, 0))
	return w


var p_cd_next: = 0.0

func p_forget(e) -> void :
	if e != null and is_instance_valid(e):
		_foot_state.erase(e.get_instance_id())

func p_cd_prune(now: float) -> void :
	if now < p_cd_next:
		return
	p_cd_next = now + 30000.0
	for k in _cd.keys():
		if now >= float(_cd[k]):
			_cd.erase(k)


const PBG_DB: = preload("res://scripts/ui/item_db.gd")
const PBG_WEAPON: = {"sword": "SWORD", "blade": "BLADE", "spear": "SPEAR", "glavie": "TBLADE", "bow": "BOW", "eu_sword": "SWORD", 
	"eu_tsword": "TSWORD", "eu_axe": "DUELAXE", "eu_dagger": "DAGGER", "eu_crossbow": "CROSSBOW", "eu_darkstaff": "WAND", 
	"eu_tstaff": "STAFF", "eu_staff": "STAFF", "eu_harp": "HARP"}
const PBG_HEAVY: = {"head": "HELM", "chest": "BREASTPLATE", "pants": "CUISSE", "legs": "CUISSE", "shoulder": "PAULDRONS", 
	"gloves": "GAUNTLET", "boots": "GREAVE"}
const PBG_SOFT: = {"head": "CAP", "chest": "ROBE", "pants": "ROBE", "legs": "ROBE", "shoulder": "ROBE", "gloves": "GLOVES", "boots": "SHOES"}

static func pbg_key(item_id: String) -> String:
	var d: = PBG_DB.def(item_id)
	var t: = str(d.get("type", ""))
	var sl: = str(d.get("slot", ""))
	match t:
		"weapon":
			return str(PBG_WEAPON.get(str(d.get("weaponType", "")), "METAL"))
		"shield":
			return "SHIELD"
		"armor":
			return str((PBG_HEAVY if item_id.contains("heavy") else PBG_SOFT).get(sl, "ROBE"))
		"accessory":
			return "RING" if sl == "ring" else ("EARRING" if sl == "earring" else "NECKLACE")
		"consumable", "petConsumable":
			return "POTION" if (d.get("restoreHp") != null or d.get("restoreMp") != null or d.get("restoreHpPct") != null or d.get("restoreMpPct") != null) else "HERB"
		"elixir":
			return "TABLET"
		"magicstone", "powder", "material":
			return "METAL"
	return "SCROLL" if item_id.contains("scroll") or t.contains("Scroll") else ""

func item_pick(item_id: String) -> void :
	var k: = pbg_key(item_id)
	var tab = v.ui.get("equip") if v.ui.get("equip") is Dictionary else {}
	var f: = str(tab.get(k, "")) if k != "" else ""
	if f != "":
		play(f, 0.8)
	else:
		_pp(v.ui.get("pickup"), 0.8)
