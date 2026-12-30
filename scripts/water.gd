extends MeshInstance3D





func build(path: String) -> void :
	if not FileAccess.file_exists(path):
		push_warning("water: missing " + path)
		return
	var _wp = JSON.parse_string(FileAccess.get_file_as_string(path))
	var rects: Array = _wp if _wp is Array else []
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ice: = SurfaceTool.new()
	ice.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_water: = 0
	var n_ice: = 0
	for r in rects:
		var is_ice: = str(r.get("kind", "")) == "ice"
		var s: SurfaceTool = ice if is_ice else st
		var y: float = float(r.y)
		var a: = Vector3(r.x0, y, - r.z0)
		var b: = Vector3(r.x1, y, - r.z0)
		var c: = Vector3(r.x1, y, - r.z1)
		var d: = Vector3(r.x0, y, - r.z1)
		for v in [a, c, b, a, d, c]:
			s.set_normal(Vector3.UP)
			s.add_vertex(v)
		if is_ice:
			n_ice += 1
		else:
			n_water += 1
	if n_water > 0:
		mesh = st.commit()
	var m: = ShaderMaterial.new()
	m.shader = load("res://scripts/water.gdshader")
	m.set_shader_parameter("u_linear_out", RenderingServer.get_current_rendering_method() != "gl_compatibility")
	for k in range(101, 131):
		_frames.append(load("res://assets/water/water%d.png" % k))
	m.set_shader_parameter("water_tex", _frames[0])
	material_override = m
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	if n_ice > 0:
		var im: = MeshInstance3D.new()
		im.name = "ice"
		im.mesh = ice.commit()



		var sm: = ShaderMaterial.new()
		sm.shader = load("res://scripts/water.gdshader")
		sm.set_shader_parameter("u_linear_out", RenderingServer.get_current_rendering_method() != "gl_compatibility")
		sm.set_shader_parameter("water_tex", load("res://assets/water/ice_water201.png"))
		sm.set_shader_parameter("u_tile", 12.0)
		sm.set_shader_parameter("u_alpha", 180.0 / 255.0)
		sm.set_shader_parameter("u_tint", Vector3.ONE)
		im.material_override = sm
		_p21w_ice = sm
		im.cast_shadow = SHADOW_CASTING_SETTING_OFF
		add_child(im)

var _frames: Array = []
var _fi: = -1


func _process(_dt: float) -> void :
	if _frames.is_empty():
		return
	var f: = int(Time.get_ticks_msec() / 100) % _frames.size()
	if f != _fi:
		_fi = f
		if mesh != null:
			(material_override as ShaderMaterial).set_shader_parameter("water_tex", _frames[f])
		if _p21w_ice != null:
			var wm: = material_override as ShaderMaterial
			_p21w_ice.set_shader_parameter("u_fog_color", wm.get_shader_parameter("u_fog_color"))
			_p21w_ice.set_shader_parameter("u_fog_range", wm.get_shader_parameter("u_fog_range"))

var _p21w_ice: ShaderMaterial = null
