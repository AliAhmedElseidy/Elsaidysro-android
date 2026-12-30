extends RefCounted











const ENV: = "res://scripts/env/env_controller.gd"
const MATFIX: = "res://scripts/matfix.gd"
const STATICS: = "res://scripts/statics.gd"

static var classic: = false



static func apply(want_classic: bool, main: Node) -> void :
	classic = want_classic
	var hi: = not classic
	var E = load(ENV)
	E.p324_classic = classic
	E.p241_on = hi
	E.p296_on = hi
	E.p296_gamma = hi
	E.p297_on = hi
	E.p298_on = hi
	E.p301_linear = hi
	E.p322_on = hi
	E.p244_k = 1.0
	var M = load(MATFIX)
	M.p220_on = hi
	M.p296_gamma = hi
	M.p324_refresh()
	load("res://scripts/character.gd").p_uber_relight()
	var S = load(STATICS)
	S.p324_set(classic)
	if main == null or not is_instance_valid(main):
		return
	var t = main.get("terrain")
	if t != null and is_instance_valid(t) and t.has_method("p324_apply"):
		t.p324_apply(classic)
	_glow(main, hi)
	var env = main.get("env_ctl")
	if env != null and is_instance_valid(env) and env.has_method("force_next"):
		env.force_next()

static func _glow(main: Node, on: bool) -> void :
	var g = main.get("p300_glow")
	if not on:
		if g != null and is_instance_valid(g):
			g.detach()
		main.set("p300_glow", null)
		return
	if (g != null and is_instance_valid(g)) or RenderingServer.get_rendering_device() == null:
		return
	var cam: = main.get_viewport().get_camera_3d()
	if cam == null:
		return
	g = load("res://scripts/post/sro_glow_layer.gd").new()
	main.add_child(g)
	g.attach(cam)
	main.set("p300_glow", g)
