extends Node





const ID_BASE: = 1900000000
const STYLES: = ["chinaman_bogy", "chinaman_fighter", "chinaman_warrior", "chinaman_adventurer", 
	"chinawoman_fighter", "chinawoman_warrior", "chinawoman_adventurer", "chinawoman_kisaeng", 
	"europeman_knight", "europeman_warrior", "europeman_gladiator", "europeman_adventurer", 
	"europewoman_knight", "europewoman_amazoness", "europewoman_gladiator", "europewoman_adventurer"]
const WEAPONS: = {
	"chinese": [["sword", true], ["blade", true], ["glavie", false], ["spear", false], ["bow", false]], 
	"european": [["eu_sword", true], ["eu_tsword", false], ["eu_axe", false], ["eu_dagger", false], 
		["eu_crossbow", false], ["eu_darkstaff", true], ["eu_tstaff", false], ["eu_staff", true], ["eu_harp", false]], 
}
const ARMOR_CLASSES: = ["heavy", "light", "clothes"]
const ARMOR_SLOTS: = ["head", "shoulder", "chest", "pants", "gloves", "boots"]
const MOBS: = ["mob_mangyang", "mob_bigeyeghost", "mob_gyo", "mob_bandit", "mob_tiger", "mob_yeoha", 
	"mob_waterghost", "mob_tombstone", "mob_stoneghost", "mob_banditarcher"]

var main: Node
var rng_state: = 777
var seq: = 0
var actors: = {}
var _t: = 0.0

func rnd() -> float:
	rng_state = (rng_state * 1664525 + 1013904223) & 4294967295
	return rng_state / 4294967300.0

func pick(a: Array):
	return a[int(rnd() * a.size())]

func tier() -> String:
	return "%02d" % (1 + int(rnd() * 8))

func make_appearance(style: String) -> Dictionary:
	var race: = "european" if style.begins_with("europe") else "chinese"
	var pre: = "eu_" if race == "european" else ""
	var cls: String = pick(ARMOR_CLASSES)
	var w: Array = pick(WEAPONS[race])
	var equip: = {}
	for slot in ARMOR_SLOTS:
		equip[slot] = "%s%s%s_%s" % [pre, cls, tier(), slot]
	equip.weapon = "%s%s" % [w[0], tier()]
	if w[1]:
		equip.shield = "%sshield%s" % [pre, tier()]
	var app: = {"style": style, "equip": equip}
	if p96_full and not p_no_avatar:
		if rnd() < 0.6:
			equip.avatarDress = pick(P96_DRESS)
		if rnd() < 0.5:
			equip.avatarHat = pick(P96_HAT)
		if rnd() < 0.4:
			equip.avatarAttach = pick(P96_ATTACH)
		var pl: = 7 + int(rnd() * 6)
		app.plus = {"weapon": pl, "shield": pl}
		return app
	if plus > 0:
		app.plus = {"weapon": plus, "shield": plus}
	return app

var plus: = 0





func spawn(n: int, m: int, walk_pct: = 25, radius: = 14.0, attack_pct: = 0, seed: = 777) -> void :
	clear()
	var cx: float = main.self_ent.bx
	var cz: float = main.self_ent.bz
	var r: = radius if radius > 0.0 else 14.0
	rng_state = seed
	var pts: = []
	for i in n:
		var ang: = rnd() * TAU
		var d: = 3.0 + sqrt(rnd()) * maxf(0.0, r - 3.0)
		pts.append(Vector2(cx + cos(ang) * d, cz + sin(ang) * d))
	var adds: = []
	for i in n:
		seq += 1
		var id: = ID_BASE + seq
		var style: String = pick(STYLES)
		var app: = make_appearance(style)
		var level: = 1 + int(rnd() * 100)
		var rot: = rnd() * TAU
		adds.append({"id": id, "kind": "player", "modelKey": style, "name": "SIM_%d" % seq, 
			"x": pts[i].x, "z": pts[i].y, "rotY": rot, "level": level, "hp": 1000, "maxHp": 1000, 
			"dead": false, "appearance": app, 
			"hwanOn": p96_full and not p_no_hwan and i % 6 == 1, "devilOn": p96_full and not p_no_devil and i % 6 == 2, "devilStage": 3, 
			"devilColour": ["red", "yellow", "blue"][i % 3]})
		var mode: = "idle"
		if i < n * attack_pct / 100:
			mode = "attack"
		elif i < n * (attack_pct + walk_pct) / 100:
			mode = "walk"
		actors[id] = {"hx": pts[i].x, "hz": pts[i].y, "busy": 0.0, "mode": mode, "w": str(app.equip.weapon)}
	rng_state = 999
	for i in m:
		seq += 1
		var id: = ID_BASE + seq
		var ang: = rnd() * TAU
		var d: = 3.0 + sqrt(rnd()) * maxf(0.0, r - 3.0)
		adds.append({"id": id, "kind": "monster", "modelKey": MOBS[i % MOBS.size()], "name": "SIM_MOB_%d" % seq, 
			"x": cx + cos(ang) * d, "z": cz + sin(ang) * d, "rotY": rnd() * TAU, "level": 10, 
			"hp": 500, "maxHp": 500, "dead": false})
		actors[id] = {"hx": 0.0, "hz": 0.0, "busy": 0.0, "mode": "attack" if p96_full else "idle"}
	p_emit("state.delta", {"add": adds})
	print("JOBSRO crowd spawned players=%d mobs=%d r=%.1f walk=%d%% attack=%d%%" % [n, m, r, walk_pct, attack_pct])

func clear() -> void :
	if actors.is_empty():
		return
	p_emit("state.delta", {"rem": actors.keys()})
	actors.clear()
	_p20l_q.clear()

func _process(dt: float) -> void :
	var p_cw_t: = Time.get_ticks_usec()
	if p_churn:
		p_churn_step(dt)
	p_process_sim(dt)
	p_wire_flush()
	var b = get_node_or_null("/root/Bench")
	if b != null:
		b.padd("crowd_sim", Time.get_ticks_usec() - p_cw_t)

func p_process_sim(dt: float) -> void :
	_p20l_tick()
	_t += dt
	if _t < 0.25 or actors.is_empty():
		return
	_t = 0.0
	var now: = Time.get_ticks_msec()
	for id in actors:
		var a: Dictionary = actors[id]
		if now < a.busy:
			continue
		if a.mode == "attack" and a.has("w") and p20l_skill_pct > 0 and randf() * 100.0 < p20l_skill_pct:
			a.busy = now + _p20l_cast(id)
			continue
		if a.mode == "attack":
			p_emit("auto.windup", {"id": id, "targetId": _nearest(id), "castMs": 600})
			a.busy = now + 1100.0 + rnd() * 400.0
			continue
		if a.mode != "walk":
			continue
		var e = main.ents.get(id)
		if e == null:
			continue
		var ang: = rnd() * TAU
		var d: = sqrt(rnd()) * 20.0
		var tx: float = a.hx + cos(ang) * d
		var tz: float = a.hz + sin(ang) * d
		var fx: float = e.bx
		var fz: float = e.bz
		p_emit("entity.move", {"id": id, "fx": fx, "fz": fz, "tx": tx, "tz": tz, "speed": 7.5})
		if p96_pets.has(id) and main.ents.has(p96_pets[id]):
			var pe = main.ents[p96_pets[id]]
			p_emit("entity.move", {"id": p96_pets[id], "fx": pe.bx, "fz": pe.bz, "tx": tx + 1.2, "tz": tz + 1.2, "speed": 7.5})
		a.busy = now + Vector2(tx - fx, tz - fz).length() / 7.5 * 1000.0 + 150.0 + 300.0 + rnd() * 1500.0

func _nearest(id: int) -> int:
	var e = main.ents.get(id)
	var best: int = main.self_id
	var bd: = 1000000000.0
	for k in actors:
		if k == id:
			continue
		var b = main.ents.get(k)
		if e and b:
			var d: float = absf(b.bx - e.bx) + absf(b.bz - e.bz)
			if d < bd:
				bd = d
				best = k
	return best




const P20L_STANCE: = {"sword": "sword", "blade": "sword", "glavie": "spear", "spear": "spear", "bow": "bow", 
	"eu_tsword": "tsword", "eu_axe": "dual", "eu_dagger": "dagger", "eu_darkstaff": "darkstaff", "eu_tstaff": "tstaff", 
	"eu_staff": "staff", "eu_harp": "harp", "eu_sword": "warrior_onehand", "eu_crossbow": "rog_bow"}
var p20l_skill_pct: = 0
var _p20l_q: Array = []
var _p20l_aid: = 0
var _p20l_lists: = {}

func _p20l_groups(wkey: String) -> Array:
	if _p20l_lists.has(wkey):
		return _p20l_lists[wkey]
	var st: String = P20L_STANCE.get(wkey, "")
	var ch: = not wkey.begins_with("eu_")
	var out: = []
	var gs: Dictionary = SkillFx.data().get("groups", {})
	for gid in gs:
		var g: Dictionary = gs[gid]
		if not (g.get("effects") is Array) or (g.effects as Array).is_empty() or int(g.get("dmgRows", 0)) <= 0:
			continue
		var gst: = str(g.get("stance", ""))
		if (st != "" and gst == st) or (st != "" and str(gid).begins_with(st + "a_"))\
		or (ch and gst == "default" and str(g.get("source", "")).begins_with("vsro:SKILL_CH_")):
			out.append(gid)
	_p20l_lists[wkey] = out
	return out

func _p20l_cast(id: int) -> float:
	var a: Dictionary = actors[id]
	var l: = _p20l_groups(str(a.get("w", "")).rstrip("0123456789"))
	var tid: = _nearest(id)
	if l.is_empty() or tid == int(main.self_id):
		return 1200.0
	var gid: String = l[randi() % l.size()]
	var g: Dictionary = SkillFx.group(gid)
	var sid: = gid + "_1"
	var cast: = float(g.get("castMs", 400.0)) if g.get("castMs") != null else 400.0
	var act: = float(g.get("actionMs", 1000.0)) if g.get("actionMs") != null else 1000.0
	_p20l_aid += 1
	var aid: = 900000 + _p20l_aid
	var now: = Time.get_ticks_msec()
	p_emit("cast.start", {"id": id, "skillId": sid, "groupId": gid, "targetId": tid, "castMs": cast, "aid": aid, 
		"at": Net.server_now()})
	_p20l_q.append([now + int(cast), "skill.fire", {"id": id, "skillId": sid, "targetId": tid, "aid": aid}])
	_p20l_q.append([now + int(cast) + 50, "combat.event", {"src": id, "dst": tid, "dmg": 50, "kind": "skill", "aid": aid, 
		"skillId": sid, "hitIndex": 0}])
	return maxf(act, cast) + 300.0 + randf() * 1200.0

func _p20l_tick() -> void :
	if _p20l_q.is_empty():
		return
	var now: = Time.get_ticks_msec()
	var i: = 0
	while i < _p20l_q.size():
		var ev: Array = _p20l_q[i]
		if now < int(ev[0]):
			i += 1
			continue
		_p20l_q.remove_at(i)
		var who: = int(ev[2].get("id", ev[2].get("src", -1)))
		if actors.has(who) and main.ents.has(who):
			p_emit(ev[1], ev[2])






const P96_DRESS: = ["avatar_pirate_dress", "avatar_admiral_dress", "avatar_halloween_dress", "avatar_carnival_dress", 
	"avatar_angel_wing_dress_dress", "avatar_devil_wing_dress_dress", "avatar_turkey_dress"]
const P96_HAT: = ["avatar_pirate_hat", "avatar_admiral_hat", "avatar_halloween_hat", "avatar_carnival_hat", "avatar_turkey_hat"]
const P96_ATTACH: = ["avatar_pirate_attach", "avatar_admiral_attach", "avatar_halloween_attach", "avatar_carnival_attach"]
const P96_PETS: = ["pet_rabbit", "pet_monkey", "pet_cat", "pet_goldpig", "p_wolf_01", "p_wolf_white_02"]
const P96_CAPES: = ["red", "blue", "yellow", "black"]
var p96_full: = false
var p96_pets: = {}

func p96_spawn(n: int, m: int, radius: = 20.0, skill_pct: = 60) -> void :
	p96_pets.clear()
	p96_full = true
	p20l_skill_pct = skill_pct
	spawn(n, m, 15, radius, 70)
	p96_full = false
	var adds: = []
	var owners: = []
	var k: = 0
	for id in actors.keys():
		if not actors[id].has("w"):
			continue
		k += 1
		if k % 2 == 0:
			seq += 1
			var pid: = ID_BASE + seq
			var a: Dictionary = actors[id]
			adds.append({"id": pid, "kind": "pet", "modelKey": P96_PETS[k % P96_PETS.size()], "name": "SIM_PET_%d" % seq, 
				"x": float(a.hx) + 1.2, "z": float(a.hz) + 1.2, "rotY": 0.0, "level": 10, "hp": 100, "maxHp": 100, 
				"dead": false, "ownerId": id})
			actors[pid] = {"hx": 0.0, "hz": 0.0, "busy": 0.0, "mode": "pet"}
			p96_pets[id] = pid
		if k % 4 == 0:
			owners.append(id)
	if not adds.is_empty():
		p_emit("state.delta", {"add": adds})
	var net = main.get_node_or_null("/root/Net")
	for i in owners.size():
		if net != null:
			net.frame.emit("pvp.cape", {"id": owners[i], "on": true, "colour": P96_CAPES[i % P96_CAPES.size()]})
	print("JOBSRO crowdfull players=%d mobs=%d pets=%d capes=%d r=%.1f skills=%d%%" % [n, m, adds.size(), owners.size(), radius, skill_pct])


static var p_no_avatar: = false
static var p_no_hwan: = false
static var p_no_devil: = false





static var p_wire: = false
var p_wq: Array = []
var p_rec: FileAccess = null
var p_rec_t0: = 0

func p_emit(t: String, d) -> void :
	if not p_wire:
		main._on_frame(t, d)
		return
	p_wq.append({"t": t, "d": d})

func p_wire_flush() -> void :
	if p_wq.is_empty():
		return
	var pkt: = JSON.stringify({"t": "batch", "d": p_wq}).to_utf8_buffer()
	p_wq = []
	if p_rec != null:
		p_rec.store_32(Time.get_ticks_msec() - p_rec_t0)
		p_rec.store_32(pkt.size())
		p_rec.store_buffer(pkt)
	Net.p_wire_in(pkt)

func p_rec_start(path: String) -> void :
	p_rec_stop()
	p_rec = FileAccess.open(path, FileAccess.WRITE)
	p_rec_t0 = Time.get_ticks_msec()

func p_rec_stop() -> void :
	if p_rec != null:
		p_rec.close()
		p_rec = null





const P_CHURN_BUFFS: = ["sword_shield_a", "cold_gigongta_b", "cold_ganggi_c", "cold_shield_d", "lightning_gyeonggong_a", 
	"fire_gigongta_d", "fire_hwabyeok_a", "wizard_eartha_guard_b", "rog_poisona_blade_b", "bard_speedupa_mspeed_a"]
var p_churn: = false
var p_churn_period: = 6.0
var p_churn_t: = 0.0
var p_churn_k: = 0
var p_churn_away: = {}
var p_churn_rows: = {}

func p_churn_set(on: bool, period: float) -> void :
	p_churn = on
	p_churn_period = maxf(1.0, period)
	p_churn_t = 0.0
	if not on:
		return
	p_churn_rows.clear()
	p_churn_away.clear()
	for id in actors.keys():
		if actors[id].has("w") and main.ents.has(id):
			var e = main.ents[id]
			var app = e.get("p398_app") if e.get("p398_app") != null else null
			p_churn_rows[id] = {"id": id, "kind": "player", "modelKey": str(e.get("model_key")) if e.get("model_key") != null else "chinaman_warrior", 
				"name": "SIM_%d" % (id - ID_BASE), "x": float(actors[id].hx), "z": float(actors[id].hz), "rotY": 0.0, "level": 50, 
				"hp": 1000, "maxHp": 1000, "dead": false, "appearance": app if app is Dictionary else make_appearance(str(e.get("model_key")) if e.get("model_key") != null else "chinaman_warrior")}
			p_churn_buffs(id)
	print("JOBSRO crowdchurn on players %d period %.1f s" % [p_churn_rows.size(), p_churn_period])

func p_churn_buffs(id: int) -> void :
	var net = main.get_node_or_null("/root/Net")
	var now: = float(net.server_now()) if net != null and net.has_method("server_now") else Time.get_unix_time_from_system() * 1000.0
	var g1: String = P_CHURN_BUFFS[id % P_CHURN_BUFFS.size()]
	var g2: String = P_CHURN_BUFFS[(id / 3) % P_CHURN_BUFFS.size()]
	var bl: = [{"groupId": g1, "expiresAt": now + 3600000.0}]
	if g2 != g1:
		bl.append({"groupId": g2, "expiresAt": now + 3600000.0})
	if net != null:
		net.frame.emit("buffs.update", {"id": id, "buffs": bl})

func p_churn_step(dt: float) -> void :
	p_churn_t += dt
	if p_churn_t < p_churn_period:
		return
	p_churn_t = 0.0
	p_churn_k += 1
	var ids: = p_churn_rows.keys()
	var back: = []
	for id in p_churn_away.keys():
		back.append(p_churn_rows[id])
		actors[id] = p_churn_away[id]
	p_churn_away.clear()
	if not back.is_empty():
		p_emit("state.delta", {"add": back})
		for r in back:
			p_churn_buffs(int(r.id))
	var rem: = []
	var gear: = 0
	for i in ids.size():
		var id: int = ids[i]
		if (i + p_churn_k) % 3 == 0 and actors.has(id):
			rem.append(id)
			p_churn_away[id] = actors[id]
			actors.erase(id)
		elif (i + p_churn_k) % 3 == 1 and actors.has(id):
			var app: = make_appearance(str(p_churn_rows[id].modelKey))
			p_emit("appearance.update", {"id": id, "equip": app.equip})
			gear += 1
	if not rem.is_empty():
		p_emit("state.delta", {"rem": rem})
	print("JOBSRO crowdchurn step %d back %d left %d gear %d" % [p_churn_k, back.size(), rem.size(), gear])
