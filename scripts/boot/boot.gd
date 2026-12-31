extends Control



















const BAKED_PACKS: = [
	"p0001-c0c0adc59a749db8b41128bff496ace271d1402b3a6c9520a2a2a056484aae12.pck", 
	"p0002-445ab78674cf9dbeb2567be1a98b9caa3ee1108c45dbd1a218e26222f37f1c03.pck", 
	"p0003-bd6a88d4a061ee2d9eed7e2db6410754278ce847177d5d4c0f2d900c50ec05d1.pck", 
	"p0004-65d00c5b458b5787e9c2a8f6670b0569b01a5f563ee60a10eff6ea55a2797e10.pck", 
	"p0005-9b37fc5120ad70ae97c4ace8914e2585d3412314c045a42ddd3d5c449405fa72.pck", 
	"p0006-e1cf7221e1f68108af0eb15211547f7f37e147ca28ee58093d96fa048562aa5c.pck", 
	"p0007-fb476a4ea6327e904e349aa93bb857e8e4edc0d858c50798db84ce55ece5c594.pck", 
	"p0008-cedff35186826f08e3bb343ab1205d792c599dc13101390749670b9800bff760.pck", 
	"p0009-b9452f120693816fae98d0d7b76e8a50493fcf6e578dac9ad5939d570bae15be.pck", 
	"p0010-30caa9c9090beed8f8485dc7e4e7719bd95f28756286da82d3a5ac34e7a4fc5b.pck", 
	"p0011-2316c60312a0ddacc2d1a2e86c087c83caa062b2190ad3505db1db87add5e04f.pck", 
	"p0012-cd7d12b6d2a49369a2875d680fa5af7a97381e61862a919310c4d9c10e8be3f0.pck", 
	"p0013-9a6e2294ae0fc1d268b60cb1ea5988405a1685af35bd2407c43beb4eff1a8f86.pck"]
const SHELL_VERSION: = 4
const BASE: = "https://hag.elsaidy.org"
const PACK_DIR: = "user://packs/"
const CFG: = "user://updater.cfg"




const DISPLAY_CFG: = "user://display.cfg"
const DEFAULT_REFRESH_HZ: = 0
const MAIN_SCENE: = "res://scenes/main.tscn"
const AUTOLOADS: = {"Net": "res://scripts/net.gd", "Bench": "res://scripts/bench.gd"}




var channel: = "staging" if OS.has_feature("staging") else "production"
var base_url: = BASE
var _lbl: Label
var _pack_lbl: Label
var _detail_lbl: Label
var _vbox: VBoxContainer
var _bar: ProgressBar
var _stop: = false

func _ready() -> void :
	load("res://scripts/boot/p24b_safe_boot.gd").run()
	_apply_refresh()

	if get_tree().root.get_node_or_null("RenderGuard") == null:
		var rg: Node = load("res://scripts/boot/render_guard.gd").new()
		rg.name = "RenderGuard"
		get_tree().root.add_child.call_deferred(rg)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg: = ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	if ResourceLoader.exists("res://assets/ui/screens/loading_zangan.webp"):
		var tr: = TextureRect.new()
		tr.texture = load("res://assets/ui/screens/loading_zangan.webp")
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		add_child(tr)
	var panel: = PanelContainer.new()
	var sb: = StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.09, 0.86)
	sb.border_color = Color(0.82, 0.68, 0.34, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = -420
	panel.offset_right = 420
	panel.offset_top = -170
	panel.offset_bottom = -36
	add_child(panel)
	_vbox = VBoxContainer.new()
	_vbox.add_theme_constant_override("separation", 6)
	panel.add_child(_vbox)
	_lbl = Label.new()
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_lbl.add_theme_constant_override("outline_size", 4)
	_lbl.add_theme_font_size_override("font_size", 22)
	_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vbox.add_child(_lbl)
	_pack_lbl = Label.new()
	_pack_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pack_lbl.add_theme_color_override("font_color", Color(0.86, 0.78, 0.56))
	_pack_lbl.add_theme_font_size_override("font_size", 16)
	_pack_lbl.visible = false
	_vbox.add_child(_pack_lbl)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(760, 18)
	var bar_bg: = StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.14, 0.16, 0.22, 1.0)
	bar_bg.set_corner_radius_all(6)
	var bar_fg: = StyleBoxFlat.new()
	bar_fg.bg_color = Color(0.86, 0.68, 0.28, 1.0)
	bar_fg.set_corner_radius_all(6)
	_bar.add_theme_stylebox_override("background", bar_bg)
	_bar.add_theme_stylebox_override("fill", bar_fg)
	_vbox.add_child(_bar)
	_detail_lbl = Label.new()
	_detail_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_lbl.add_theme_color_override("font_color", Color(0.76, 0.82, 0.90))
	_detail_lbl.add_theme_font_size_override("font_size", 15)
	_detail_lbl.visible = false
	_vbox.add_child(_detail_lbl)
	var cf: = ConfigFile.new()
	if cf.load(CFG) == OK:
		var cfg_ch: = str(cf.get_value("updater", "channel", channel))
		if cfg_ch == "staging" and not OS.has_feature("staging"):
			print("JOBSRO boot ignoring stale updater.cfg channel=staging -> production")
			channel = "production"
		else:
			channel = cfg_ch
		base_url = str(cf.get_value("updater", "base", BASE))
	print("JOBSRO boot channel=%s base=%s debug=%s" % [channel, base_url, str(OS.is_debug_build())])
	DirAccess.make_dir_recursive_absolute(PACK_DIR)
	_run.call_deferred()



func _apply_refresh() -> void :
	if not Engine.has_singleton("SroDisplay"):
		return
	var hz: = DEFAULT_REFRESH_HZ
	var cf: = ConfigFile.new()
	if cf.load(DISPLAY_CFG) == OK:
		hz = int(cf.get_value("display", "refresh_hz", DEFAULT_REFRESH_HZ))
	var dp: = Engine.get_singleton("SroDisplay")
	dp.call("set_refresh", hz)
	print("JOBSRO boot display refresh ", hz, " modes ", dp.call("get_modes"))

func _say(t: String, frac: = -1.0, pack_txt: = "", detail_txt: = "") -> void :
	_lbl.text = t
	if _pack_lbl != null:
		_pack_lbl.text = pack_txt
		_pack_lbl.visible = pack_txt != ""
	if _detail_lbl != null:
		_detail_lbl.text = detail_txt
		_detail_lbl.visible = detail_txt != ""
	_bar.visible = frac >= 0.0
	if frac >= 0.0:
		_bar.value = clampf(frac, 0.0, 1.0) * 100.0
	print("JOBSRO boot ", t, (" | " + pack_txt) if pack_txt != "" else "", (" | " + detail_txt) if detail_txt != "" else "")

func _run() -> void :
	if p67_shell() >= 6:
		p6_run()
		return
	_say("Checking for updates…")
	var man = await _fetch_manifest()
	if man == null:
		man = _load_json(PACK_DIR + "current.json")
		if man == null:
			_say("Starting…")
			_start([])
			return
	var ch: = p67_chain(man)
	Engine.set_meta(&"jobsro_version", "%s s%d" % [str(ch.version), p67_shell()])
	if ch.mode == "required":
		_say("A new version of the app is required - please install the update.")
		_stop = true
		return
	if ch.mode == "baked":

		Engine.set_meta(&"jobsro_version", "%s base s%d" % [str(ch.version), p67_shell()])
		if p67_shell() >= 5:
			_cleanup([])
		_say("Starting...")
		_start([])
		return
	var packs: Array = ch.packs
	man = ch.man



	packs = packs.filter( func(p): return not p_baked(str(p.get("file", "") if p is Dictionary else "")))
	var total: = 0
	for p in packs:
		total += int(p.get("size", 0))
	var done: = 0
	var paths: Array = []
	for p in packs:
		var file: = str(p.get("file", ""))
		if file == "" or file.contains("/") or file.contains(".."):
			continue
		var path: = PACK_DIR + file
		if not _pack_ok(path, p):
			var p23o_b = get_node_or_null("/root/Bench")
			if p23o_b != null and p23o_b.has_method("p20zf_crumb") and done == 0:
				p23o_b.p20zf_crumb("UPDATE downloading %s" % str(man.get("version", "")))
			_say("Downloading update %s" % str(man.get("version", "")), float(done) / maxf(1.0, float(total)))
			var ok: bool = await _download(str(man.get("base", "")) + file, path, p)
			if not ok:
				_say("Update download failed - starting with the installed version")
				await get_tree().create_timer(1.0).timeout


				var old = _load_json(PACK_DIR + "current.json")
				var old_paths: Array = _paths_of(old) if old != null else []
				_start(paths if paths.size() >= old_paths.size() else old_paths)
				return
		done += int(p.get("size", 0))
		paths.append(path)
	_save_json(PACK_DIR + "current.json", man)
	_cleanup(packs)
	_start(paths)

func _paths_of(man) -> Array:
	var out: Array = []
	for p in (man.get("packs", []) if man is Dictionary else []):
		var path: String = PACK_DIR + str(p.get("file", ""))
		if _pack_ok(path, p):
			out.append(path)
	return out

func _pack_ok(path: String, p: Dictionary) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f: = FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() != int(p.get("size", -1)):
		return false

	var mark: = path + ".ok"
	if FileAccess.file_exists(mark) and FileAccess.get_file_as_string(mark).strip_edges() == str(p.get("sha256", "")).to_lower():
		return true
	if FileAccess.get_sha256(path).to_lower() != str(p.get("sha256", "")).to_lower():
		return false
	var m: = FileAccess.open(mark, FileAccess.WRITE)
	m.store_string(str(p.get("sha256", "")).to_lower())
	m.close()
	return true

func _fetch_manifest(max_attempts: = -1):
	var t0: = Time.get_ticks_msec()
	var body: = PackedByteArray()
	var waits: = [0.0, 1.0, 1.5, 2.0, 3.0, 3.5, 4.0]
	var limit: = waits.size() if max_attempts <= 0 else mini(max_attempts, waits.size())
	for i in limit:
		if waits[i] > 0.0:
			_say("Checking for updates… (attempt %d)" % (i + 1))
			await get_tree().create_timer(waits[i]).timeout
		var via: = "HTTPClient" if i % 2 == 0 else "HTTPRequest"
		var url: = "%s/godot/%s/manifest.json?t=%d" % [base_url, channel, int(Time.get_unix_time_from_system())]
		var ta: = Time.get_ticks_msec()
		var r: Array
		if i % 2 == 0:
			r = await _p20g_client(url)
		else:
			r = await _p20g_req(url)
		if bool(r[0]):
			body = r[1]
			print("JOBSRO boot manifest ok: attempt %d via %s in %d ms (%d ms since the first)" % [i + 1, via, 
				Time.get_ticks_msec() - ta, Time.get_ticks_msec() - t0])
			break
		Engine.set_meta(&"jobsro_last_manifest_err", str(r[1]))
		print("JOBSRO boot manifest attempt %d via %s FAILED in %d ms: %s" % [i + 1, via, Time.get_ticks_msec() - ta, str(r[1])])


	if body.is_empty():
		print("JOBSRO boot manifest FAILED after %d attempts in %d ms - the installed packs start" % [limit, Time.get_ticks_msec() - t0])
		Engine.set_meta(&"jobsro_update_check", {"ok": false, "at": Time.get_unix_time_from_system()})
		return null
	var m = JSON.parse_string(body.get_string_from_utf8())
	if not (m is Dictionary) or int(m.get("v", 0)) != 1:
		return null
	if not m.has("base"):
		m["base"] = "%s/godot/%s/" % [base_url, channel]
	Engine.set_meta(&"jobsro_update_check", {"ok": true, "version": str(m.get("version", "")), "at": Time.get_unix_time_from_system()})
	return m

var _dl_size: = 1.0

var _dl_now: = 0.0

func _process(_dt: float) -> void :
	if _dl_now > 0.0:
		_bar.value = clampf(_dl_now / _dl_size, 0.0, 1.0) * 100.0





const STALL_S: = 20.0

func _download(url: String, path: String, p: Dictionary) -> bool:
	var part: = path + ".part"
	var size: = int(p.get("size", 0))
	var have: = _fsize(part)
	if have > size:
		DirAccess.remove_absolute(part)
		have = 0
	if size <= 0 or have < size:
		if have > 0:
			print("JOBSRO boot resume %s at %d / %d bytes" % [path.get_file().left(5), have, size])
		var r: Array = await _fetch_to(url, part, have, size)
		if not bool(r[0]):
			print("JOBSRO boot download interrupted %s at %d / %d bytes (%s)" % [path.get_file().left(5), _fsize(part), size, str(r[1])])
			return false
	if FileAccess.get_sha256(part).to_lower() != str(p.get("sha256", "")).to_lower():
		print("JOBSRO boot sha mismatch ", path)
		DirAccess.remove_absolute(part)
		return false
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	DirAccess.rename_absolute(part, path)
	var m: = FileAccess.open(path + ".ok", FileAccess.WRITE)
	m.store_string(str(p.get("sha256", "")).to_lower())
	m.close()
	return true


func _fetch_to(url: String, part: String, have: int, size: int) -> Array:
	var m: = RegEx.create_from_string("^(https?)://([^/:]+)(?::(\\d+))?(/.*)$").search(url)
	if m == null:
		return [false, "bad url"]
	var tls: = m.get_string(1) == "https"
	var host: = m.get_string(2)
	var port: = int(m.get_string(3)) if m.get_string(3) != "" else (443 if tls else 80)
	var hc: = HTTPClient.new()
	if hc.connect_to_host(host, port, load("res://scripts/net/tls_trust.gd").client_or_default() if tls else null) != OK:
		return [false, "connect"]
	var t0: = Time.get_ticks_msec()
	while hc.get_status() == HTTPClient.STATUS_CONNECTING or hc.get_status() == HTTPClient.STATUS_RESOLVING:
		hc.poll()
		if Time.get_ticks_msec() - t0 > STALL_S * 1000.0:
			return [false, "connect timeout"]
		await get_tree().process_frame
	if hc.get_status() != HTTPClient.STATUS_CONNECTED:
		return [false, "connect status %d" % hc.get_status()]
	var headers: = PackedStringArray(["Accept-Encoding: identity"])
	if have > 0:
		headers.append("Range: bytes=%d-" % have)
	if hc.request(HTTPClient.METHOD_GET, m.get_string(4), headers) != OK:
		return [false, "request"]
	t0 = Time.get_ticks_msec()
	while hc.get_status() == HTTPClient.STATUS_REQUESTING:
		hc.poll()
		if Time.get_ticks_msec() - t0 > STALL_S * 1000.0:
			return [false, "request timeout"]
		await get_tree().process_frame
	if not hc.has_response():
		return [false, "no response (status %d)" % hc.get_status()]
	var code: = hc.get_response_code()
	if code == 416 and have > 0:
		return [true, "416 complete"]
	if code != 200 and code != 206:
		return [false, "HTTP %d" % code]
	var f: FileAccess
	if code == 206 and have > 0:
		f = FileAccess.open(part, FileAccess.READ_WRITE)
		if f == null:
			return [false, "open part"]
		f.seek_end()
	else:
		f = FileAccess.open(part, FileAccess.WRITE)
		if f == null:
			return [false, "open part"]
		have = 0
	_dl_size = float(maxi(1, size))
	_dl_now = float(have)
	var last: = Time.get_ticks_msec()
	while hc.get_status() == HTTPClient.STATUS_BODY:
		hc.poll()
		if hc.get_status() != HTTPClient.STATUS_BODY:
			break
		var chunk: = hc.read_response_body_chunk()
		if chunk.size() > 0:
			f.store_buffer(chunk)
			_dl_now += chunk.size()
			last = Time.get_ticks_msec()
		else:
			if Time.get_ticks_msec() - last > STALL_S * 1000.0:
				f.close()
				_dl_now = 0.0
				return [false, "stalled"]
			await get_tree().process_frame
	f.close()
	var got: = int(_dl_now)
	_dl_now = 0.0
	if size > 0 and got < size:
		return [false, "connection closed at %d" % got]
	return [true, "ok"]

static func _fsize(p: String) -> int:
	if not FileAccess.file_exists(p):
		return 0
	var f: = FileAccess.open(p, FileAccess.READ)
	return int(f.get_length()) if f != null else 0

func _cleanup(packs: Array) -> void :
	var keep: = {"current.json": true}
	for p in packs:
		keep[str(p.get("file", ""))] = true
		keep[str(p.get("file", "")) + ".ok"] = true
	var d: = DirAccess.open(PACK_DIR)
	if d == null:
		return
	for f in d.get_files():
		if not keep.has(f):
			d.remove(f)







const RESTART_MARK: = "user://packs/restart.txt"

func _start(paths: Array) -> void :
	if _stop:
		return
	var entries: Array = []
	for path in paths:
		entries.append({"file": str(path).get_file(), "size": _fsize(path)})
	_save_list(p67_mount_file(), entries)
	var early: PackedStringArray = Engine.get_meta(&"jobsro_early_packs", PackedStringArray())
	var want: = PackedStringArray(paths)
	if want != early:
		var last: = float(FileAccess.get_file_as_string(RESTART_MARK)) if FileAccess.file_exists(RESTART_MARK) else 0.0
		var now: = Time.get_unix_time_from_system()
		if Engine.has_meta(&"jobsro_early_tree") and now - last > 90.0:
			var f: = FileAccess.open(RESTART_MARK, FileAccess.WRITE)
			if f:
				f.store_string(str(now))
				f.close()
			print("JOBSRO boot update installed (%d -> %d packs) - restarting to mount it before the scripts start" % [early.size(), want.size()])
			var p20j_b = get_node_or_null("/root/Bench")
			if p20j_b != null and p20j_b.has_method("p20j_event"):
				p20j_b.p20j_event("boot restart for an update")
			if p20j_b != null and p20j_b.has_method("p20zf_crumb"):
				p20j_b.p20zf_crumb("EXIT update restart")
			_say("Update installed - restarting…")
			await get_tree().create_timer(0.4).timeout
			if OS.get_name() == "Android":

				if Engine.has_singleton("SroDisplay"):
					Engine.get_singleton("SroDisplay").relaunch()
					return
			else:
				var p20k_b = get_node_or_null("/root/Bench")
				if OS.get_name() == "Windows" and p20k_b != null and p20k_b.has_method("p20k_exit"):
					p20k_b.p20k_exit(true)
					return
				OS.set_restart_on_exit(true, OS.get_cmdline_args())
				get_tree().quit()
				return
		print("JOBSRO boot packs changed but no restart (early tree %s, last restart %.0f s ago) - the next start mounts them" % [
			str(Engine.has_meta(&"jobsro_early_tree")), now - last])
	print("JOBSRO boot packs loaded ", early.size(), "/", paths.size(), " channel ", channel, " (mounted before the scripts)")
	get_tree().change_scene_to_file(MAIN_SCENE)

func _save_list(path: String, v: Array) -> void :
	var f: = FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(v))
		f.close()

func _load_json(path: String):
	if not FileAccess.file_exists(path):
		return null
	var v = JSON.parse_string(FileAccess.get_file_as_string(path))
	return v if v is Dictionary else null

func _save_json(path: String, v: Dictionary) -> void :
	var f: = FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(v))


const P20G_RESULT: = ["SUCCESS", "CHUNKED_BODY_SIZE_MISMATCH", "CANT_CONNECT", "CANT_RESOLVE", "CONNECTION_ERROR", 
	"TLS_HANDSHAKE_ERROR", "NO_RESPONSE", "BODY_SIZE_LIMIT_EXCEEDED", "BODY_DECOMPRESS_FAILED", "REQUEST_FAILED", 
	"DOWNLOAD_FILE_CANT_OPEN", "DOWNLOAD_FILE_WRITE_ERROR", "REDIRECT_LIMIT_REACHED", "TIMEOUT"]
const P20G_STATUS: = ["DISCONNECTED", "RESOLVING", "CANT_RESOLVE", "CONNECTING", "CANT_CONNECT", "CONNECTED", 
	"REQUESTING", "BODY", "CONNECTION_ERROR", "TLS_HANDSHAKE_ERROR"]


func _p20g_req(url: String) -> Array:
	var req: = HTTPRequest.new()
	var p_tls = load("res://scripts/net/tls_trust.gd").client()
	if p_tls != null:
		req.set_tls_options(p_tls)
	req.timeout = 0.0
	add_child(req)
	var box: = [false, []]
	req.request_completed.connect( func(a, b, c, d) -> void :
		box[0] = true
		box[1] = [a, b, c, d])
	var e: = req.request(url, PackedStringArray(["Accept: application/json", "Cache-Control: no-cache"]))
	if e != OK:
		req.queue_free()
		return [false, "request() error %d" % e]
	var tw: = Time.get_ticks_msec()
	while not box[0]:
		await get_tree().process_frame
		if Time.get_ticks_msec() - tw > 6000:
			req.cancel_request()
			req.queue_free()
			return [false, "wall-clock timeout 6 s"]
	var res: Array = box[1]
	req.queue_free()
	var rc: = int(res[0])
	if rc == HTTPRequest.RESULT_SUCCESS and int(res[1]) == 200:
		return [true, res[3]]
	return [false, "result %d %s, http %d" % [rc, P20G_RESULT[rc] if rc < P20G_RESULT.size() else "?", int(res[1])]]

func _p20g_client(url: String) -> Array:
	var m: = RegEx.create_from_string("^(https?)://([^/:]+)(?::(\\d+))?(/.*)$").search(url)
	if m == null:
		return [false, "bad url"]
	var tls: = m.get_string(1) == "https"
	var hc: = HTTPClient.new()
	var e: = hc.connect_to_host(m.get_string(2), int(m.get_string(3)) if m.get_string(3) != "" else (443 if tls else 80), 
		load("res://scripts/net/tls_trust.gd").client_or_default() if tls else null)
	if e != OK:
		return [false, "connect_to_host error %d" % e]
	var t0: = Time.get_ticks_msec()
	while hc.get_status() == HTTPClient.STATUS_CONNECTING or hc.get_status() == HTTPClient.STATUS_RESOLVING:
		hc.poll()
		if Time.get_ticks_msec() - t0 > 6000:
			return [false, "connect timeout"]
		await get_tree().process_frame
	var st: = hc.get_status()
	if st != HTTPClient.STATUS_CONNECTED:
		return [false, "status %d %s after %d ms" % [st, P20G_STATUS[st] if st < P20G_STATUS.size() else "?", Time.get_ticks_msec() - t0]]
	if hc.request(HTTPClient.METHOD_GET, m.get_string(4), PackedStringArray(["Accept: application/json", "Cache-Control: no-cache"])) != OK:
		return [false, "request error"]
	while hc.get_status() == HTTPClient.STATUS_REQUESTING:
		hc.poll()
		if Time.get_ticks_msec() - t0 > 6000:
			return [false, "request timeout"]
		await get_tree().process_frame
	if not hc.has_response() or hc.get_response_code() != 200:
		return [false, "http %d (status %d)" % [hc.get_response_code(), hc.get_status()]]
	var body: = PackedByteArray()
	while hc.get_status() == HTTPClient.STATUS_BODY:
		hc.poll()
		var chunk: = hc.read_response_body_chunk()
		if chunk.size() > 0:
			body.append_array(chunk)
		else:
			if Time.get_ticks_msec() - t0 > 8000:
				return [false, "body timeout"]
			await get_tree().process_frame
	return [true, body] if not body.is_empty() else [false, "empty body"]







static func p67_shell() -> int:
	return int(Engine.get_meta(&"jobsro_shell", SHELL_VERSION))

static func p67_mount_file() -> String:
	return "user://packs/mount%d.json" % p67_shell()

static func p67_chain(man: Dictionary) -> Dictionary:
	var s: = p67_shell()
	var mn: = int(man.get("minShell", 1))
	if mn > s:
		return {"mode": "required", "packs": [], "version": str(man.get("version", "?")), "man": man}
	var own = man.get("shell%d" % s)
	if s >= 5 and own is Dictionary:
		var m2: Dictionary = man.duplicate()
		m2.packs = own.get("packs", []) if own.get("packs") is Array else []
		m2.version = str(own.get("version", man.get("version", "?")))
		if own.get("base") != null:
			m2.base = own.base
		return {"mode": "chain", "packs": m2.packs, "version": m2.version, "man": m2}
	if s >= 4 and mn < s:
		return {"mode": "baked", "packs": [], "version": "baked", "man": man}
	return {"mode": "chain", "packs": man.get("packs", []) if man.get("packs") is Array else [], "version": str(man.get("version", "?")), "man": man}



static func p_baked(file: String) -> bool:
	if BAKED_PACKS.has(file):
		return true
	var b5 = Engine.get_meta(&"jobsro_baked5", [])
	return (b5 is Array or b5 is PackedStringArray) and file in b5







const P6_C: = "res://scripts/boot/content6.gd"
var p6_btn: Button = null
var p6_go: = false

const WORLD_PROBES: = [
	"res://scenes/main.tscn",
	"res://zones/jangan/heights.bin",
	"res://zones/jangan/nav.bin",
	"res://assets/terrain/tiles_grid.png",
	"res://assets/static/bld_cj_portal.glb",
	"res://assets/characters/chinaman_warrior/base.glb",
	"res://assets/ca_mob/ca_golem_walk.wav",
]

func _p6_mount_and_launch(paths: Array, version_str: String, online: bool) -> bool:
	var entries: Array = []
	for path in paths:
		entries.append({"file": str(path).get_file(), "size": _fsize(path)})
	_save_list(p67_mount_file(), entries)
	var early: PackedStringArray = Engine.get_meta(&"jobsro_early_packs", PackedStringArray())
	if PackedStringArray(paths) == early:
		Engine.set_meta(&"jobsro_update_check", {"ok": true, "version": version_str, "online": online, "at": Time.get_unix_time_from_system()})
		print("JOBSRO boot packs loaded %d/%d channel %s (mounted before the scripts)" % [early.size(), paths.size(), channel])
		_say("Starting…")
		get_tree().change_scene_to_file(MAIN_SCENE)
		return true
	var mounted_now: = PackedStringArray()
	for path in paths:
		if path in early:
			mounted_now.append(path)
		elif ProjectSettings.load_resource_pack(ProjectSettings.globalize_path(path), true):
			mounted_now.append(path)
		else:
			print("JOBSRO boot p6 mount FAILED: ", path)
			await p6_wait("Failed to mount game data (%s).\nTap Retry." % str(path).get_file(), 0)
			return false
	var missing_probes: Array = []
	for p in WORLD_PROBES:
		if not (FileAccess.file_exists(p) or ResourceLoader.exists(p)):
			missing_probes.append(p)
	if not missing_probes.is_empty():
		print("JOBSRO boot p6 probe FAILED: ", missing_probes)
		await p6_wait("Downloaded game data is incomplete.\nTap Retry.", 0)
		return false
	Engine.set_meta(&"jobsro_early_packs", mounted_now)
	Engine.set_meta(&"jobsro_version", "%s s%d" % [version_str, p67_shell()])
	Engine.set_meta(&"jobsro_update_check", {"ok": true, "version": version_str, "online": online, "at": Time.get_unix_time_from_system()})
	print("JOBSRO boot p6: verified & mounted %d/%d external pack(s) from user://packs/ (%s)" % [mounted_now.size(), paths.size(), version_str])
	_say("Starting…")
	get_tree().change_scene_to_file(MAIN_SCENE)
	return true

func p6_run() -> void :
	var C = load(P6_C)
	var sha_fails: = 0
	while true:
		_say("Checking for updates…")
		var man = await _fetch_manifest(4)
		var online: bool = man != null
		if man == null:
			var code_hint0: = str(Engine.get_meta(&"jobsro_last_manifest_err", ""))
			print("JOBSRO boot p6: offline fallback using cached current.json (err=%s)" % code_hint0)
			man = _load_json(PACK_DIR + "current.json")
		if man is Dictionary and int(man.get("minShell", 1)) > p67_shell():
			_say("A new version of the app is required - please install the update.")
			_stop = true
			return
		var v: Dictionary = C.view(man) if man is Dictionary else {}
		if v.is_empty():
			var code_hint: = str(Engine.get_meta(&"jobsro_last_manifest_err", ""))
			print("JOBSRO boot p6: no manifest available (online=%s detail=%s)" % [str(online), code_hint])
			var msg: = ("Game data server is unavailable right now%s.\nCheck your connection and tap Retry." % ((" (" + code_hint + ")") if code_hint != "" else "")) if not online \
				else "The game data manifest is invalid or empty.\nPlease try again later."
			await p6_wait(msg, 15)
			continue
		Engine.set_meta(&"jobsro_version", "%s s%d" % [str(v.version), p67_shell()])
		var missing: Array = (v.packs as Array).filter( func(e): return not C.is_ok(e))
		if missing.is_empty():
			if online:
				_save_json(PACK_DIR + "current.json", man)
			p6_cleanup(C, v)
			if await _p6_mount_and_launch(C.mount_list(v), str(v.version), online):
				return
			continue
		var need_bytes: int = C.bytes_left(missing)
		var need_mb: int = int(ceil(float(need_bytes) / 1048576.0))
		if not online:
			await p6_wait("No connection to resource server.\nGame data needed: %d MB (%d pack(s)).\nConnect and tap Retry." % [need_mb, missing.size()], 15)
			continue
		_save_json(PACK_DIR + "current.json", man)
		p6_cleanup(C, v)
		var short: int = C.space_short(missing)
		if short > 0:
			await p6_wait("Not enough free space on the phone.\nNeed %d MB download; free %d MB more and tap Retry (free now: %d MB)." % [
				need_mb, int(ceil(float(short) / 1048576.0)), int(C.space_left() / 1048576.0)], 0)
			continue
		var grand: = 0
		for e in v.packs:
			grand += int(C._dl_size(e))
		var need_dec_mb: float = float(need_bytes) / 1000000.0
		print("JOBSRO boot p6: downloading %d MiB (%.1f MB, %d missing pack(s) of %d total) from %s" % [need_mb, need_dec_mb, missing.size(), v.packs.size(), str(v.base)])
		_say("Update required: %.1f MB (%d pack(s))" % [float(need_bytes) / 1048576.0, missing.size()], 0.0, "Preparing download…", "Existing packs are kept and will NOT be re-downloaded.")
		await get_tree().process_frame
		var r: String = await p6_fetch(C, missing, str(v.base), grand)
		if r == "":
			continue
		print("JOBSRO boot p6 download stopped: ", r)
		if r.begins_with("disk"):
			await p6_wait("The phone storage is full.\nFree some space and tap Retry - the download continues where it stopped.", 0)
		elif r.begins_with("sha"):
			sha_fails += 1
			if sha_fails >= 3:
				await p6_wait("The download failed SHA-256 verification 3 times - check your connection and tap Retry.", 0)
				sha_fails = 0
			else:
				_say("Checksum mismatch — retrying (%d / 3)…" % sha_fails, 0.0, "", r)
				await get_tree().create_timer(1.5).timeout
		else:
			await p6_wait("Download interrupted (%s).\nIt continues where it stopped." % r, 10)

func p6_fetch(C, missing: Array, base: String, _grand: = 0) -> String:
	var total: int = C.bytes_left(missing)
	var total_mb: float = float(maxi(1, total)) / 1048576.0
	var done: = 0
	var w = C.new()
	var tls = load("res://scripts/net/tls_trust.gd").client_or_default()
	var t_start: = Time.get_ticks_msec()
	var idx: = 0
	for e in missing:
		idx += 1
		var fname: = str(e.get("file", "?"))
		var start_left: int = C.bytes_left([e])
		var dl_size: int = C._dl_size(e)
		var resumed_bytes: int = maxi(0, dl_size - start_left)
		var resume_note: = ("Resuming from %.1f MB" % (float(resumed_bytes) / 1048576.0)) if resumed_bytes > 0 else "Downloading & verifying SHA-256"
		var th: = Thread.new()
		w._w_done = false
		w._w_have = resumed_bytes
		w._w_total = maxi(1, dl_size)
		th.start( func() -> void :
			w._w_result = w.fetch_blocking(e, base, tls)
			w._w_done = true)
		var t_last: = 0
		while not w._w_done:
			await get_tree().process_frame
			var now: = Time.get_ticks_msec()
			if now - t_last < 200:
				continue
			t_last = now
			var cur: int = int(w._w_have) - resumed_bytes
			var got: = clampi(done + maxi(0, cur), 0, total)
			var secs: = (now - t_start) / 1000.0
			var mbps: = float(got) / 1048576.0 / maxf(1.0, secs)
			var pct: = int(100.0 * float(got) / float(maxi(1, total)))
			var spd: = ("  •  %.1f MB/s" % mbps) if secs > 2.0 else ""
			_say(
				"Downloading assets: %.1f / %.1f MB (%d%%)" % [float(got) / 1048576.0, total_mb, pct],
				float(got) / float(maxi(1, total)),
				"Pack %d / %d: %s" % [idx, missing.size(), fname],
				resume_note + spd
			)
		th.wait_to_finish()
		var r: String = w._w_result
		if r != "":
			w.free()
			return r
		done += start_left
	w.free()
	print("JOBSRO boot p6 download complete: %.1f MB in %d s" % [total_mb, int((Time.get_ticks_msec() - t_start) / 1000.0)])
	_say("Download complete — verifying & mounting packs…", 1.0, "%d pack(s) verified" % missing.size(), "SHA-256 matched")
	return ""

func p6_wait(msg: String, auto_s: int) -> void :
	if p6_btn == null:
		p6_btn = Button.new()
		p6_btn.text = "Retry"
		p6_btn.add_theme_font_size_override("font_size", 24)
		p6_btn.custom_minimum_size = Vector2(220, 52)
		p6_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		p6_btn.pressed.connect( func() -> void : p6_go = true)
		_vbox.add_child(p6_btn)
	p6_btn.visible = true
	p6_go = false
	_bar.visible = false
	var t0: = Time.get_ticks_msec()
	while not p6_go:
		var left: = auto_s - int((Time.get_ticks_msec() - t0) / 1000.0)
		if auto_s > 0 and left <= 0:
			break
		_say(msg + ("\n(retrying in %d s)" % left if auto_s > 0 else ""))
		await get_tree().create_timer(0.25).timeout
	p6_btn.visible = false
	pass


func p6_cleanup(C, v: Dictionary) -> void :
	var keep: = {"current.json": true, "mount6.json": true, "restart.txt": true}
	for e in v.get("packs", []):
		var f: = str(e.file)
		for k in [f, f + ".ok", f + ".part"]:
			keep[k] = true
	var d: = DirAccess.open(PACK_DIR)
	if d == null:
		return
	for f in d.get_files():
		if not keep.has(f):
			d.remove(f)
