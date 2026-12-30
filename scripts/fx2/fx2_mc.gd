extends Node




const FX2: = preload("res://scripts/fx2/fx2_effect.gd")

func _ready() -> void :
	process_priority = 99999
	name = "Fx2Mc"

func _process(_dt: float) -> void :
	FX2.p_mc_drive()
