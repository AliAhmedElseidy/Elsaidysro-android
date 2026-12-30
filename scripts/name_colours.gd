extends RefCounted


















const WHITE: = Color("#FFFFFF")
const PARTY: = Color("#62F5B1")
const GM: = Color("#FFD87A")
const NPC: = Color("#9ED0FF")
const COS: = Color("#FFFF55")
const ENEMY: = Color("#FF6262")
const PK_PURPLE: = Color("#FF58FE")
const GUILD_OWN: = Color("#FEAD2E")
const GUILD_OTHER: = Color("#66B9FF")
const COS_KINDS: = ["pet", "growth_pet", "cos", "horse", "transport", "mount"]

const DIRTY: = ["zone.init", "party.update", "party.left", "pvp.cape", "pvp.cape.state", "pvp.cape.snapshot", 
	"pvp.capes", "pvp.pk.state", "pvp.pk.snapshot", "pvp.pk.update", "appearance.update", "guild.update", "guild.info", "guild.left"]

var main: Node
var party_ids: = {}
var party_names: = {}

func on_frame(t: String, d) -> bool:
	match t:
		"party.update":
			party_ids.clear()
			party_names.clear()
			if d is Dictionary and d.get("members") is Array:
				for m in d.members:
					if not (m is Dictionary):
						continue
					if m.get("entityId") != null:
						party_ids[int(m.entityId)] = true
					if str(m.get("name", "")) != "":
						party_names[str(m.name)] = true
		"party.left":
			party_ids.clear()
			party_names.clear()
	return t in DIRTY or t.begins_with("event.") or t.begins_with("arena.")

func _self_id() -> int:
	return int(main.self_id) if main != null else -1

func in_party(e) -> bool:
	if int(e.id) == _self_id():
		return false
	return party_ids.has(int(e.id)) or party_names.has(str(e.ename))

func _ctf():
	return load("res://scripts/event_ctf.gd").instance

func _cape():
	return load("res://scripts/pvp_cape.gd").instance


func _arena_enemy(e) -> bool:
	var evc = _ctf()
	return evc != null and bool(evc.in_match) and evc.hostile_player(int(e.id))

func _arena_running() -> bool:
	var evc = _ctf()
	return evc != null and bool(evc.in_match) and str(evc.game.get("state", "")) in ["running", "sudden_death"]



func _cape_relation(e) -> int:
	var pc = _cape()
	if pc == null or not bool(pc.on) or str(pc.colour) == "" or not pc.capes.has(int(e.id)):
		return 0
	var mine: = str(pc.colour)
	var his: = str(pc.capes[int(e.id)])
	if mine == "white" or his == "white" or his != mine:
		return 1
	return -1

func name_colour(e) -> Color:
	var k: = str(e.kind)
	if k == "npc":
		return NPC
	if k in COS_KINDS or str(e.get("model_key")).to_upper().begins_with("COS_T_"):
		return ENEMY if p_job_hostile_owner(e) else (COS if k in COS_KINDS else WHITE)
	if k != "player":
		return WHITE
	if int(e.id) == _self_id():
		return WHITE
	if str(e.ename).begins_with("[GM]"):
		return GM
	var party: = in_party(e)
	if p_duel_enemy():
		return ENEMY if not party else PARTY
	if _arena_running():
		if _arena_enemy(e) and not party:
			return ENEMY
	else:
		var rel: = _cape_relation(e)
		if rel == 1 and not party:
			return ENEMY
		if rel == -1 and not party:
			return WHITE
	if not party and p_job_hostile(int(e.id)):
		return ENEMY
	var pc = _cape()
	if not party and pc != null:
		if pc.has_method("is_murderer") and pc.is_murderer(int(e.id)):
			return PK_PURPLE
		if pc.has_method("is_pk_mode") and pc.is_pk_mode(int(e.id)):
			return PK_PURPLE
	return PARTY if party else WHITE


func owner_line(e) -> Dictionary:
	var oid: = int(e.get("p26_owner")) if e.get("p26_owner") != null else -1
	var nm: = str(e.get("p26_owner_name")) if e.get("p26_owner_name") != null else ""
	var o = main.ents.get(oid) if main != null and oid >= 0 else null
	if o != null and is_instance_valid(o):
		return {"text": str(o.ename), "colour": name_colour(o)}
	if nm != "":
		return {"text": nm, "colour": WHITE}
	return {}

func guild_colour(g: String) -> Color:
	var me = main.self_ent if main != null else null
	var mine: = str(me.get("guild_name")) if me != null and me.get("guild_name") != null else ""
	return GUILD_OWN if mine != "" and g == mine else GUILD_OTHER





func p_duel_enemy() -> bool:
	var aw = load("res://scripts/ui/arena_window.gd").instance
	return aw != null and is_instance_valid(aw) and bool(aw.in_arena) and str(aw.state) == "fight"



func p_job_hostile(other_id: int) -> bool:
	var jc = load("res://scripts/jobs/job_client.gd").instance
	if jc == null or not jc.has_method("job_of"):
		return false
	var me: = _self_id()
	var a: = str(jc.job_of(me, me).get("kind", ""))
	var b: = str(jc.job_of(other_id, me).get("kind", ""))
	if a == "" or b == "":
		return false
	return (a == "thief" and b in ["trader", "hunter"]) or (a in ["trader", "hunter"] and b == "thief")

func p_job_hostile_owner(e) -> bool:
	var ow: = int(e.get("p26_owner")) if e.get("p26_owner") != null else -1
	if ow < 0 or ow == _self_id() or party_ids.has(ow):
		return false
	return p_job_hostile(ow)
