extends RefCounted











const T: = {

	"login.title": "JOB SRO MOBILE", 
	"login.tagline": "Where Legends Are Born", 
	"login.sub_register": "Create new account", 
	"login.sub_forgot": "We e-mail your login ID and a reset link.", 
	"login.captcha": "code from the image", 
	"login.send": "Send", 
	"login.new_code": "New code", 
	"login.mail_sent": "If this e-mail is registered, we have sent your login ID and a reset link.", 
	"login.user": "username", 
	"login.pass": "password", 
	"login.pass2": "password (repeat)", 
	"login.mail": "e-mail", 
	"login.answer": "security question answer", 
	"login.code": "Secret Code (min. 6 characters)", 
	"login.mail_opt": "e-mail (optional)", 
	"login.ident": "account name or e-mail", 
	"login.code_hint": "Older accounts: your old security answer is your Secret Code.", 
	"login.code_shown": "Your Secret Code: %s - Write it down - you need it to recover your account.", 
	"login.code_short": "The Secret Code needs at least 6 characters.", 
	"login.new_pass": "new password", 
	"login.new_pass2": "new password (repeat)", 
	"login.question": "Security question", 
	"login.remember": "Remember me", 
	"login.login": "Login", 
	"login.signup": "Sign Up", 
	"login.back": "Back to login", 
	"login.continue": "Continue", 
	"login.change_pw": "Change Password", 
	"login.forgot": "Forgot your password?", 
	"login.mismatch": "Passwords do not match", 
	"login.registered": "Registration complete. You can now log in.", 
	"login.pw_changed": "Your password has been changed. You can now log in.", 
	"login.signing_in": "Signing in…", 

	"cs.title": "Characters", 
	"cs.sub_ch": "Chinese race — seven masteries of the East", 
	"cs.sub_eu": "European race — six masteries of the West", 
	"cs.create_new": "Create New Character", 
	"cs.enter": "Enter World", 
	"cs.delete": "Delete Character", 
	"cs.logout": "Log out", 
	"cs.loading": "Loading characters…", 
	"cs.entering": "Entering the world…", 
	"cs.preview_loading": "loading…", 
	"cs.delete_title": "Delete %s?", 
	"cs.delete_warning": "This character, its items, gold and guild membership will be permanently deleted. Your bank, Silk and account perks are kept.", 
	"cs.delete_type": "Type the character's name to confirm:", 
	"cs.delete_confirm": "Delete Forever", 
	"cs.delete_cancel": "Cancel", 
	"cs.switching": "Switching to CH %d…", 
	"cs.world_lost": "Could not enter the world — try again.", 

	"cc.race_title": "Choose Your Race", 
	"cc.race_sub": "Pick a bloodline — each has its own masteries and homeland", 
	"cc.coming_soon": "Coming Soon", 
	"cc.back": "Back to Characters", 
	"cc.title": "Create a Character", 
	"cc.change_race": "‹ Change Race", 
	"cc.clothes": "Clothes", 
	"cc.weapon": "Weapon", 
	"cc.type": "Type", 
	"cc.gender": "Gender", 
	"cc.male": "Male", 
	"cc.female": "Female", 
	"cc.name_ph": "character name", 
	"cc.create": "Create", 
	"cc.name_rule": "3–16 letters or digits, starting with a letter", 
}

const RACES: = [["chinese", "Chinese", true], ["european", "European", true], ["turkish", "Turk", false], ["arabian", "Arabian", false]]
const ARMORS: = [["heavy", "Heavy Armor"], ["light", "Light Armor"], ["clothes", "Garment"]]
const WEAPONS: = {
	"chinese": [["sword", "Sword & Shield", true], ["blade", "Blade & Shield", true], ["glavie", "Glavie", false], 
		["spear", "Spear", false], ["bow", "Bow", false]], 
	"european": [["eu_sword", "Sword & Shield", true], ["eu_tsword", "Two-hand Sword", false], ["eu_axe", "Axe", false], 
		["eu_dagger", "Dagger", false], ["eu_crossbow", "Crossbow", false], ["eu_darkstaff", "Warlock Rod & Shield", true], 
		["eu_tstaff", "Two-Hand Staff", false], ["eu_staff", "Cleric Rod & Shield", true], ["eu_harp", "Harp", false]], 
}

const PRESETS: = [
	["chinaman_bogy", "Bogy", "male", "chinese"], ["chinaman_fighter", "Fighter", "male", "chinese"], 
	["chinaman_warrior", "Warrior", "male", "chinese"], ["chinaman_adventurer", "Adventurer", "male", "chinese"], 
	["europeman_knight", "Knight", "male", "european"], ["europeman_warrior", "Warrior", "male", "european"], 
	["europeman_gladiator", "Gladiator", "male", "european"], ["europeman_adventurer", "Adventurer", "male", "european"], 
	["chinawoman_fighter", "Fighter", "female", "chinese"], ["chinawoman_warrior", "Warrior", "female", "chinese"], 
	["chinawoman_adventurer", "Adventurer", "female", "chinese"], ["chinawoman_kisaeng", "Kisaeng", "female", "chinese"], 
	["europewoman_knight", "Knight", "female", "european"], ["europewoman_amazoness", "Amazoness", "female", "european"], 
	["europewoman_gladiator", "Gladiator", "female", "european"], ["europewoman_adventurer", "Adventurer", "female", "european"], 
]

const SLOT_ORDER: = ["weapon", "shield", "head", "shoulder", "chest", "gloves", "pants", "boots", 
	"avatarDress", "avatarHat", "avatarAttach", "earring", "necklace", "ringL", "ringR"]
const ARMOR_SLOTS: = ["head", "shoulder", "chest", "pants", "gloves", "boots"]

const NAME_RE: = "^[a-zA-Z][a-zA-Z0-9]{2,15}$"


const RAW: = {
	"Kullanici adi veya sifre hatali": "Wrong user name or password", 
	"Hesap engellenmis": "This account is blocked.", 
	"Oturum gecersiz": "Your session has expired. Please log in again.", 
	"sessionToken gerekli": "Your session has expired. Please log in again.", 
	"Kullanici adi 1-25 karakter, harf/rakam/alt cizgi olmali": "Username must be 1–25 letters, digits or underscores.", 
	"Sifre bos olamaz": "Password cannot be empty.", 
	"Gecersiz e-posta": "Invalid e-mail address.", 
	"Bu kullanici adi alinmis": "That username is already taken.", 
	"Bu e-posta zaten kayitli": "That email is already registered.", 
	"Kayit basarisiz": "Registration failed — try again.", 
	"Bu isim alinmis": "That name is already taken.", 
	"Karakter olusturulamadi": "The character could not be created — try again.", 
	"Kullanici adi gerekli": "Enter your username.", 
	"Bu kullanici icin guvenlik sorusu tanimli degil": "No security question is set for this account.", 
	"Guvenlik sorusu tanimli degil": "No security question is set for this account.", 
	"Kullanici adi ve cevap gerekli": "Enter your username and the answer.", 
	"Yeni sifre bos olamaz": "The new password cannot be empty.", 
	"Guvenlik sorusunun cevabi yanlis": "The answer to the security question is wrong.", 
	"Cok fazla deneme - lutfen biraz bekleyin": "Too many attempts — please wait a moment.", 
	"Veritabani baglanmadi": "The server is starting — try again in a moment.", 
}

const KEYS: = {
	"invalid_credentials": "Wrong user name or password", 
	"name_too_short": "Name must be 3–16 characters.", 
	"bad_name": "Name must be 3–16 characters.", 
	"name_invalid_chars": "Letters and digits only, starting with a letter.", 
	"unknown_style": "Unknown character style.", 
	"bad_style": "Unknown character style.", 
	"race_disabled": "This race is not available yet.", 
	"bad_armor": "Invalid request.", 
	"bad_weapon": "Invalid request.", 
	"char_limit": "Character limit reached.", 
	"name_taken": "That name is already taken.", 
	"not_found": "Character not found.", 
	"no_character": "Character not found.", 
	"invalid_id": "Invalid character id.", 
	"email_not_verified": "Verify your email to enter the game — check your inbox, or manage your account on the account page.", 
	"version_mismatch": "Client update required — restart the app.", 
	"invalid_request": "Invalid request.", 
	"name_mismatch": "The typed name does not match.", 
	"guild_master": "This character leads a guild — transfer leadership or disband it first.", 
	"guild_bank_not_empty": "Empty the guild bank before deleting its last member.", 
	"unauthorized": "Your session has expired. Please log in again.", 
	"server_full": "The server is full — waiting in the queue…", 
}
const GENERIC: = "Request failed — try again."
const OFFLINE: = "Could not reach the server. Check your connection."

static func t(key: String) -> String:
	return str(T.get(key, key))







static func error_of(r: Dictionary, ctx: = "") -> String:
	var shown: = _error_text(r, ctx)
	var body = r.get("body", {})
	print("JOBSRO auth %s -> HTTP %d %s | shown: %s" % [ctx if ctx != "" else "-", int(r.get("code", 0)), 
		JSON.stringify(body).left(240) if body is Dictionary else str(body).left(240), shown])
	return shown

static func _ms_of(r: Dictionary, b: Dictionary) -> float:
	for k in ["remainingMs", "retryAfterMs", "retryMs", "waitMs", "etaMs", "lockedMs"]:
		if b.get(k) != null and float(b[k]) > 0.0:
			return float(b[k])
	for k in ["retryAfter", "retryAfterSec", "waitSec"]:
		if b.get(k) != null and float(b[k]) > 0.0:
			return float(b[k]) * 1000.0
	if r.get("retryAfter") != null and float(r.retryAfter) > 0.0:
		return float(r.retryAfter) * 1000.0
	return 0.0

static func wait_text(ms: float) -> String:
	if ms <= 0.0:
		return "a moment"
	if ms < 60000.0:
		return "%d s" % int(ceil(ms / 1000.0))
	return "%d min" % int(ceil(ms / 60000.0))

static func _error_text(r: Dictionary, ctx: String) -> String:
	var code: = int(r.get("code", 0))
	var b: Dictionary = r.get("body") if r.get("body") is Dictionary else {}
	var p_dg: = p_403_text(r, ctx)
	if p_dg != "":
		return p_dg
	for p335_k in ["err.maintenance", "err.limit.device", "err.limit.ip"]:
		if str(b.get("code", "")) == p335_k or str(b.get("key", "")) == p335_k or str(b.get("error", "")) == p335_k:
			var p330_e: = str(b.get("error", "")).strip_edges() if b.get("error") != null else ""
			if p330_e != "" and p330_e != p335_k:
				return p330_e
			if p335_k == "err.limit.ip":
				return "Too many accounts are online from this connection."
			return P330_MAINTENANCE if p335_k == "err.maintenance" else "Hardware limit reached on this device."
	var p406_t: = p406_text(r, b)
	if p406_t != "":
		return p406_t
	for p316_k in [str(b.get("error", "")), str(b.get("key", "")), str(b.get("code", ""))]:
		if P316_ERR.has(p316_k):
			return P316_ERR[p316_k]
	var e: = str(b.get("error", "")).strip_edges() if b.get("error") != null else ""
	var key: = str(b.get("key", b.get("code", ""))).strip_edges() if (b.get("key") != null or b.get("code") is String) else ""
	var msg: = str(b.get("message", "")).strip_edges() if b.get("message") != null else ""
	var low: = (e + " " + key + " " + msg).to_lower()
	if code == 426 or e == "version_mismatch":
		return KEYS.version_mismatch
	if code == 0:
		return OFFLINE

	if code == 429 or "too many" in low or "rate" == key.to_lower() or e == "Cok fazla deneme - lutfen biraz bekleyin":
		if "regist" in low:
			return "Too many registrations from this connection - try again in %s." % wait_text(_ms_of(r, b))
		return "Too many attempts - try again in %s." % wait_text(_ms_of(r, b))

	if b.get("queue") is Dictionary:
		var q: Dictionary = b.queue
		var qp = q.get("position")
		return "The server is full - you are #%s in the queue (about %s)." % [("%d" % int(float(qp))) if qp != null and str(qp).is_valid_float() else "?", wait_text(_ms_of(r, q))]
	if e == "server_full" or e == "ERR_CHANNEL_FULL" or b.get("full") == true:
		return "The server is full - try again in %s." % wait_text(_ms_of(r, b))

	if e in ["login_elsewhere", "already_logged_in", "account_in_use"] or str(b.get("key", "")) == "err.auth.login_elsewhere" or "elsewhere" in low:
		return "Logged in from another device."
	if "event_only" in low or "not_in_match" in low:
		return P394_EVENT_OVER
	if RAW.has(e) and not (ctx in ["login"] and RAW[e] == KEYS.unauthorized):
		return RAW[e]
	if KEYS.has(e) and e != "unauthorized":
		return KEYS[e]
	match e:
		"invalid_credentials", "wrong_password", "bad_credentials":
			return "Wrong user name or password"
		"account_not_found", "user_not_found", "no_account":
			return "Account not found."
		"registration_closed", "register_closed":
			return "Registration is closed right now."
		"too_many_registrations", "register_limit", "registration_limit":
			return "Too many registrations from this connection - try again later."
		"user_taken", "username_taken", "name_taken":
			return "That user name is already taken."
		"invalid_name", "bad_username", "invalid_username":
			return "Invalid user name - letters, digits and _ only."
		"password_too_short", "weak_password":
			return "The password is too short."
		"blocked", "banned", "account_blocked":
			return "This account is blocked."

	if e != "" and " " in e:
		return e
	if msg != "" and " " in msg:
		return msg
	if code == 401 or code == 403:
		if ctx in ["session", "chars"]:
			return KEYS.unauthorized
		if ctx in ["enter", "create", "delete"]:
			return P394_ENTER_401 if code == 401 else P394_ENTER_403
		if ctx == "login":
			return "Wrong user name or password"
		if ctx in ["reset", "password"]:
			return "The answer or the password is wrong."
	return GENERIC

static func presets(race: String, gender: String) -> Array:
	return PRESETS.filter( func(p): return p[2] == gender and p[3] == race)

static func preset_label(style: String) -> String:
	for p in PRESETS:
		if p[0] == style:
			return p[1]
	return style

static func race_of(style: String) -> String:
	return "european" if style.begins_with("europe") else "chinese"


static func equip_dict(eq) -> Dictionary:
	var out: = {}
	if eq is Dictionary:
		for s in eq:
			var v = eq[s]
			if v is Dictionary:
				v = v.get("itemId", v.get("itemDefId"))
			if v != null and str(v) != "":
				out[str(s)] = str(v)
	elif eq is Array:
		for it in eq:
			if not (it is Dictionary):
				continue
			var i: = int(it.get("slot", -1))
			var id = it.get("itemDefId", it.get("itemId"))
			if i >= 0 and i < SLOT_ORDER.size() and id != null and str(id) != "":
				out[SLOT_ORDER[i]] = str(id)
	return out


static func starting_equip(race: String, armor: String, weapon: String) -> Dictionary:
	var pre: = "eu_" if race == "european" else ""
	var out: = {}
	for s in ARMOR_SLOTS:
		out[s] = "%s%s01_%s" % [pre, armor, s]
	out["weapon"] = weapon + "01"
	for w in WEAPONS.get(race, []):
		if w[0] == weapon and w[2]:
			out["shield"] = pre + "shield01"
	return out

static func name_ok(n: String) -> bool:
	var re: = RegEx.create_from_string(NAME_RE)
	return re.search(n) != null


const P316_ERR: = {
	"err.code.too_short": "The Secret Code needs at least 6 characters.", 
	"err.code.too_long": "The Secret Code is too long (max. 64 characters).", 
	"err.code.bad_password": "Wrong password.", 
	"err.register.bad_name": "Invalid user name - letters, digits and _ only.", 
	"err.register.bad_password": "That password is not allowed - choose another one.", 
	"err.register.bad_email": "That e-mail address is not valid.", 
	"err.register.reserved_name": "That user name is reserved - choose another one.", 
	"err.register.taken": "That user name is already taken.", 
	"err.register.closed": "Registration is closed right now.", 
	"err.register.busy": "The server is busy - try again in a moment.", 
	"err.forgot.bad_input": "Fill in the account name or e-mail, the Secret Code and the new password.", 
	"err.forgot.bad_answer": "Wrong account or Secret Code.", 
	"err.forgot.panel_only_account": "This account can only be reset on the account website.", 
	"panel_only_account": "This account can only be reset on the account website.", 
	"err.forgot.busy": "The server is busy - try again in a moment.", 
	"err.auth.rate_limited": "Too many attempts - try again in a moment.", 
}



const P330_MAINTENANCE: = "Server maintenance - please try again later."


const P394_EVENT_OVER: = "The event has ended - returning to town."
const P394_ENTER_401: = "Could not join the channel - please try again."
const P394_ENTER_403: = "The channel did not let this character in - please try again."





const P406_ERR: = {
	"err.register.email_taken": "That e-mail address is already registered to another account.", 
	"err.register.email_used": "That e-mail address is already registered to another account.", 
	"err.register.email_exists": "That e-mail address is already registered to another account.", 
	"err.register.email_in_use": "That e-mail address is already registered to another account.", 
	"email_taken": "That e-mail address is already registered to another account.", 
	"email_in_use": "That e-mail address is already registered to another account.", 
	"email_exists": "That e-mail address is already registered to another account.", 
	"err.register.name_taken": "That user name is already taken.", 
	"err.register.password_short": "The password is too short.", 
	"err.register.password_weak": "That password is not allowed - choose another one.", 
	"err.channel.dead": "You cannot change channel while dead.", 
}
const P406_SLOW: = ["err.auth.rate_limited", "err.forgot.slow_down", "err.register.slow_down", "rate_limited", "too_many"]

static func p406_text(r: Dictionary, b: Dictionary) -> String:
	var keys: = [str(b.get("code", "")), str(b.get("key", "")), str(b.get("error", ""))]
	for kk in keys:
		if P406_ERR.has(kk):
			return P406_ERR[kk]
	for kk in keys:
		if kk in P406_SLOW:
			var sentence: = str(b.get("message", "")) if str(b.get("message", "")).contains(" ") else (str(b.get("error", "")) if str(b.get("error", "")).contains(" ") else "")
			var wait: = wait_text(_ms_of(r, b))
			if sentence != "" and RegEx.create_from_string("[0-9]+ ?(s\\b|sec|second|min)").search(sentence) != null:
				return sentence
			if sentence != "":
				return "%s (try again in %s)" % [sentence.trim_suffix("."), wait]
			return "Too many attempts - try again in %s." % wait
	return ""




static func p_403_text(r: Dictionary, ctx: String) -> String:
	if int(r.get("code", 0)) != 403 or not (ctx in ["login", "session"]) or not (r.get("body") is Dictionary):
		return ""
	var e = (r.body as Dictionary).get("error")
	var s: = (e as String).strip_edges() if e is String else ""
	if s.contains(" ") and not RAW.has(s) and not KEYS.has(s):
		return s
	return p_block_text(r.body)



static func p_block_text(b: Dictionary) -> String:
	var bc: = str(b.get("code", ""))
	if not (bc == "err.auth.blocked" or str(b.get("key", "")) == "err.auth.blocked"):
		return ""
	var pr: Dictionary = b.get("params") if b.get("params") is Dictionary else {}
	var t: = "This account is blocked."
	var why: = str(pr.get("reason", "")).strip_edges() if pr.get("reason") != null else ""
	if why != "":
		t += " Reason: %s." % why.trim_suffix(".")
	var ms: = float(pr.get("remainingMs")) if (pr.get("remainingMs") is float or pr.get("remainingMs") is int) else -1.0
	if ms > 0.0:
		var m: = int(ceil(ms / 60000.0))
		t += " Time left: %s." % (("%d h %d min" % [m / 60, m % 60]) if m >= 60 else ("%d min" % m))
	return t




const P_ACC: = {"err.account.captcha": "The code from the image is wrong - try the new one.", 
	"err.account.bad_email": "Enter a valid e-mail address.", 
	"err.account.rate_limited": "Too many requests - try again later.", 
	"err.mail.limited": "Too many e-mails were sent - try again later.", 
	"err.mail.budget": "E-mail is busy right now - try again later.", 
	"err.account.no_email": "Your account has no e-mail yet. Add one on the website first.", 
	"err.register.email_required": "An e-mail address is required.", 
	"err.register.ip_limit": "Too many accounts from this connection.", 
	"err.register.email_taken": "That e-mail address is already registered to another account.", 
	"err.register.name_taken": "That account name is already taken.", 
	"err.forgot.use_email": "Use the e-mail reset (Forgot your password).", 
	"err.code.removed": "The Secret Code is no longer used."}

static func p_acc_err(r: Dictionary) -> String:
	var b: Dictionary = r.get("body") if r.get("body") is Dictionary else {}
	var e: = str(b.get("error", "")).strip_edges() if b.get("error") != null else ""
	var c: = str(b.get("code", "")).strip_edges() if b.get("code") is String else ""
	var shown: = ""
	if e != "" and not e.begins_with("err.") and e != c:
		shown = e
	elif P_ACC.has(c):
		shown = P_ACC[c]
	elif P_ACC.has(e):
		shown = P_ACC[e]
	elif int(r.get("code", 0)) == 0:
		shown = OFFLINE
	else:
		shown = _error_text(r, "account")
	if b.get("retryMs") != null and float(b.retryMs) > 0.0 and not ("try again in" in shown):
		shown += " (%s)" % wait_text(float(b.retryMs))
	print("JOBSRO account -> HTTP %d %s | shown: %s" % [int(r.get("code", 0)), JSON.stringify(b).left(200), shown])
	return shown
