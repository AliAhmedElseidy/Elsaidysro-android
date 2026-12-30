extends "res://scripts/boot/boot.gd"









signal finished(ok: bool)

var reason: = ""
var _retry: Button
var _note: Label

func _ready() -> void :

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim: = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var box: = VBoxContainer.new()


	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = -300
	box.offset_right = 300
	box.offset_top = -70
	box.offset_bottom = 70
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 12)
	add_child(box)
	_lbl = Label.new()
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl.add_theme_color_override("font_color", Color(0.93, 0.93, 0.94))
	_lbl.add_theme_font_size_override("font_size", 22)
	box.add_child(_lbl)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(600, 10)
	_bar.visible = false
	box.add_child(_bar)
	_note = Label.new()
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.add_theme_color_override("font_color", Color(0.75, 0.75, 0.78))
	_note.add_theme_font_size_override("font_size", 15)
	box.add_child(_note)
	_retry = Button.new()
	_retry.text = "Retry"
	_retry.custom_minimum_size = Vector2(220, 52)
	_retry.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_retry.add_theme_font_size_override("font_size", 22)
	_retry.visible = false
	_retry.pressed.connect( func() -> void :
		_retry.visible = false
		_note.text = ""
		_run.call_deferred())
	box.add_child(_retry)
	var cf: = ConfigFile.new()
	if cf.load(CFG) == OK:
		channel = str(cf.get_value("updater", "channel", channel))
		base_url = str(cf.get_value("updater", "base", BASE))
	if OS.has_feature("staging"):
		channel = "staging"
	DirAccess.make_dir_recursive_absolute(PACK_DIR)
	print("JOBSRO update guard open (%s) channel %s" % [reason, channel])
	_run.call_deferred()

func _fail(text: String, note: = "") -> void :
	_bar.visible = false
	_say(text)
	_note.text = note
	_retry.visible = true
	print("JOBSRO update guard: %s %s" % [text, note])
	p396_auto_retry(note)

func _run() -> void :
	_say("Checking for updates…")
	var man = await _fetch_manifest()
	if man == null:
		_fail("Update check failed - Retry", "Check your internet connection.")
		return
	var ch: = p67_chain(man)
	Engine.set_meta(&"jobsro_version", "%s s%d" % [str(ch.version), p67_shell()])
	if ch.mode == "required":
		_bar.visible = false
		_say("A new version of the app is required - please install the update.")
		return
	if ch.mode == "baked":
		_done()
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
			_bar.visible = true
			_say("Downloading update %s" % str(man.get("version", "")), float(done) / maxf(1.0, float(total)))
			var ok: bool = await _download(str(man.get("base", "")) + file, path, p)
			if not ok:
				_fail("Update download failed - Retry", "The download resumes where it stopped.")
				return
		done += int(p.get("size", 0))
		paths.append(path)
	_save_json(PACK_DIR + "current.json", man)
	_start(paths)

func _start(paths: Array) -> void :
	var entries: Array = []
	for path in paths:
		entries.append({"file": str(path).get_file(), "size": _fsize(path)})
	var early: PackedStringArray = Engine.get_meta(&"jobsro_early_packs", PackedStringArray())
	if PackedStringArray(paths) == early:
		if reason == "update_required":

			_fail("This version is outdated - the update is not available yet.", "Try again in a few minutes.")
			return
		_done()
		return
	_save_list(p67_mount_file(), entries)
	print("JOBSRO update guard: installed (%d -> %d packs) - restarting" % [early.size(), paths.size()])
	var p20j_b = get_node_or_null("/root/Bench")
	if p20j_b != null and p20j_b.has_method("p20j_event"):
		p20j_b.p20j_event("update guard restart for an update")
	if p20j_b != null and p20j_b.has_method("p20zf_crumb"):
		p20j_b.p20zf_crumb("EXIT update restart")
	_bar.visible = false
	_say("Update installed - restarting…")
	await get_tree().create_timer(0.6).timeout
	if OS.get_name() == "Android":
		if Engine.has_singleton("SroDisplay"):
			Engine.get_singleton("SroDisplay").relaunch()
			return
		if p20j_b != null and p20j_b.has_method("p_quit"):
			p20j_b.p_quit()
		else:
			get_tree().quit()
		return
	if OS.get_name() == "Windows" and p20j_b != null and p20j_b.has_method("p20k_exit"):
		p20j_b.p20k_exit(true)
		return
	OS.set_restart_on_exit(true, OS.get_cmdline_args())
	if p20j_b != null and p20j_b.has_method("p_quit"):
		p20j_b.p_quit()
	else:
		get_tree().quit()

func _done() -> void :
	print("JOBSRO update guard: up to date (%s)" % str(Engine.get_meta(&"jobsro_update_check", {})))
	finished.emit(true)
	var layer: = get_parent()
	queue_free()
	if layer is CanvasLayer and layer.get_child_count() <= 1:
		layer.queue_free()


static func open(tree: SceneTree, why: String) -> Node:
	var root: = tree.root
	var have: = root.get_node_or_null("P20hUpdateGuard")
	if have != null and have.get_child_count() > 0:
		return have.get_child(0)
	var layer: = CanvasLayer.new()
	layer.name = "P20hUpdateGuard"
	layer.layer = 120
	var g = load("res://scripts/update_guard.gd").new()
	g.reason = why
	layer.add_child(g)
	root.add_child(layer)
	return g




const P396_AUTO_S: = 15
var _p396_gen: = 0

func p396_auto_retry(note: String) -> void :
	_p396_gen += 1
	var gen: = _p396_gen
	for left in range(P396_AUTO_S, 0, -1):
		if gen != _p396_gen or not is_inside_tree() or not _retry.visible:
			return
		_note.text = ("%s  " % note if note != "" else "") + "Trying again in %d s." % left
		await get_tree().create_timer(1.0).timeout
	if gen != _p396_gen or not is_inside_tree() or not _retry.visible:
		return
	_retry.visible = false
	_note.text = ""
	_run()
