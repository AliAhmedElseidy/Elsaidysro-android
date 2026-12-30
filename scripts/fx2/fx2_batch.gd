extends MeshInstance3D




const FX2: = preload("res://scripts/fx2/fx2_effect.gd")

func _ready() -> void :
	mesh = ArrayMesh.new()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	process_priority = 100000
	name = "Fx2Batch"

func _process(_dt: float) -> void :





	var gn: = int(ClassDB.class_call_static("EfpNative", "global_count")) if p_has_count else 1
	p_idle = p_idle + 1 if gn == 0 else 0
	if p_idle >= P_SHRINK_AT and mesh.get_surface_count() > 0 and not p_loading():
		mesh = ArrayMesh.new()
		print("JOBSRO fx2 shared mesh released (new mesh, idle %d frames)" % p_idle)
	var created = ClassDB.class_call_static("EfpNative", "flush_global", null if p_idle >= P_HAND_OFF else mesh)
	if created is Array and (created as Array).size() >= 2 and int(created[0]) == -1:

		mesh = ArrayMesh.new()
		created = ClassDB.class_call_static("EfpNative", "flush_global", mesh)
	if created is Array:
		var c: Array = created
		for k in range(0, c.size() - 1, 2):
			var m: = FX2._gmat(int(c[k + 1]))
			if m != null and int(c[k]) < mesh.get_surface_count():
				mesh.surface_set_material(int(c[k]), m)


const P_SHRINK_AT: = 240
const P_HAND_OFF: = 2
var p_idle: = 0
var p_has_count: = ClassDB.class_has_method("EfpNative", "global_count")

func p_loading() -> bool:
	var m = get_tree().current_scene
	return m != null and m.has_method("p_still_covered") and bool(m.p_still_covered())
